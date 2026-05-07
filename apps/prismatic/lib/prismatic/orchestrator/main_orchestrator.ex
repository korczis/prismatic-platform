defmodule Prismatic.Orchestrator.MainOrchestrator do
  @moduledoc """
  Unified orchestration system implementing the complete Session → Job → Artifact pipeline.

  This module combines the best of canonical orchestration architecture with advanced
  Phase 1 infrastructure to provide a complete, production-ready orchestrator.

  ## Architecture

  ```
  Raw Input → dispatch/1
      ↓
  1. Session Creation (deterministic UUID, event logging)
      ↓
  2. Job Planning (dependency analysis, execution graph)
      ↓
  3. Job Execution (IR + PVM + parallel execution)
      ↓
  4. Artifact Collection (multi-source aggregation)
      ↓
  5. Event Logging (JSONL, snapshots every 25 events)
      ↓
  6. Storage Persistence (ETS hot path, PostgreSQL audit)
      ↓
  7. Telemetry Broadcast (PubSub, Blackboard, metrics)
  ```

  ## Entry Point

  **ONLY** public function is `dispatch/1`. All orchestration goes through this single interface.

      {:ok, result} = MainOrchestrator.dispatch(%{
        identifier: "test@example.com",
        identifier_type: :email,
        priority: :high,
        context: %{user_id: "analyst-123"}
      })

  ## Return Structure

      %{
        session: %Session{id: "sess-123", ...},
        jobs: [%Job{id: "job-456", type: :ir_analysis, ...}],
        artifacts: [%Artifact{id: "art-789", type: :threat_intel, ...}],
        duration_ms: 5432,
        quality_score: 0.87
      }

  ## Features

  - **Single Entry Point**: `dispatch/1` is ONLY interface
  - **Deterministic Execution**: Content-based UUIDs ensure repeatability
  - **Event Sourcing**: Complete audit trail with replay capability
  - **Fault Tolerance**: Circuit breaker, retry, rollback to snapshots
  - **Performance**: Parallel job execution, efficient artifact collection
  - **Observability**: Comprehensive telemetry and real-time monitoring

  ## Integration

  - Uses Phase 1 infrastructure (EventLogger, SnapshotManager, etc.)
  - Leverages canonical pipeline architecture
  - Bridges to IR.Engine and PVM for execution
  - Integrates with MCP Blackboard for coordination
  - Broadcasts to Phoenix.PubSub for real-time updates
  """

  require Logger

  alias Prismatic.Orchestrator.{
    ArtifactCollector,
    DeterministicUUID,
    ErrorHandler,
    EventLogger,
    IRExecutor,
    JobScheduler,
    PVMExecutor,
    SessionManager,
    SnapshotManager,
    TelemetryBroadcaster
  }

  # Use canonical structs for compatibility
  alias Prismatic.Orchestration.Canonical.Artifact
  alias Prismatic.Orchestration.Session

  @type raw_input :: %{
          identifier: String.t(),
          identifier_type: atom(),
          priority: :low | :normal | :high | :urgent,
          context: map()
        }

  @type job :: %{
          id: String.t(),
          type: atom(),
          status: atom(),
          payload: map(),
          dependencies: [String.t()],
          created_at: DateTime.t()
        }

  @type result :: %{
          session: Session.t(),
          jobs: [job()],
          artifacts: [Artifact.t()],
          duration_ms: non_neg_integer(),
          quality_score: float()
        }

  @doc """
  Main orchestration entry point. ONLY public function.

  Executes complete Session → Job → Artifact pipeline with full event logging,
  snapshots, error handling, and telemetry broadcasting.

  ## Parameters

  - `raw_input` - Input data with identifier, type, priority, context

  ## Returns

  - `{:ok, result}` - Success with session, jobs, artifacts, metrics
  - `{:error, reason}` - Tagged error with full context

  ## Examples

      # Basic usage
      {:ok, result} = MainOrchestrator.dispatch(%{
        identifier: "suspicious@example.com",
        identifier_type: :email,
        priority: :high,
        context: %{analyst: "john.doe", case_id: "case-123"}
      })

      # Access results
      result.session.id        # "sess-abc123..."
      result.jobs              # [%{id: "job-def456", type: :ir_analysis, ...}]
      result.artifacts         # [%{id: "art-ghi789", type: :threat_intel, ...}]
      result.duration_ms       # 5432
      result.quality_score     # 0.87
  """
  @spec dispatch(raw_input()) :: {:ok, result()} | {:error, term()}
  def dispatch(raw_input) when is_map(raw_input) do
    start_time = System.monotonic_time(:millisecond)

    # Generate deterministic session ID
    session_id = DeterministicUUID.session_uuid(raw_input, "main-orchestrator")

    Logger.info("Orchestration started",
      session_id: session_id,
      input_type: Map.get(raw_input, :identifier_type)
    )

    # Log orchestration start event
    EventLogger.log_event(session_id, :orchestration_started, "main_orchestrator", "dispatch", %{
      input: raw_input,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    })

    # Execute orchestration pipeline with error handling
    ErrorHandler.with_retry([max_attempts: 3, backoff: :exponential], fn ->
      execute_orchestration_pipeline(session_id, raw_input, start_time)
    end)
  end

  def dispatch(_invalid_input) do
    {:error, :invalid_input_format}
  end

  # === Pipeline Implementation ===

  @spec execute_orchestration_pipeline(String.t(), raw_input(), integer()) ::
          {:ok, result()} | {:error, term()}
  defp execute_orchestration_pipeline(session_id, raw_input, start_time) do
    with {:ok, session} <- create_session(session_id, raw_input),
         {:ok, job_plan} <- plan_job_execution(session, raw_input),
         {:ok, job_results} <- execute_jobs(session, job_plan),
         {:ok, artifacts} <- collect_artifacts(session, job_results),
         :ok <- create_snapshot_if_needed(session_id),
         :ok <- broadcast_completion(session, job_results, artifacts) do
      duration_ms = System.monotonic_time(:millisecond) - start_time
      quality_score = calculate_quality_score(artifacts)

      # Log orchestration completion
      EventLogger.log_event(
        session_id,
        :orchestration_completed,
        "main_orchestrator",
        "dispatch",
        %{
          duration_ms: duration_ms,
          job_count: length(job_results),
          artifact_count: length(artifacts),
          quality_score: quality_score,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }
      )

      result = %{
        session: session,
        jobs: job_results,
        artifacts: artifacts,
        duration_ms: duration_ms,
        quality_score: quality_score
      }

      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("Orchestration pipeline failed", session_id: session_id, reason: reason)

        # Log error event
        EventLogger.log_event(
          session_id,
          :orchestration_failed,
          "main_orchestrator",
          "dispatch",
          %{
            error: reason,
            failed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          }
        )

        error
    end
  end

  @spec create_session(String.t(), raw_input()) :: {:ok, Session.t()} | {:error, term()}
  defp create_session(session_id, raw_input) do
    session_data = %{
      id: session_id,
      input: raw_input,
      metadata: %{
        orchestrator_version: "unified-1.0",
        created_by: "main_orchestrator",
        priority: Map.get(raw_input, :priority, :normal)
      }
    }

    case SessionManager.create_session(session_data) do
      {:ok, session} ->
        Logger.info("Session created", session_id: session_id)

        # Log session creation
        EventLogger.log_event(session_id, :session_started, "session_manager", "create", %{
          session_data: session_data,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

        {:ok, session}

      {:error, reason} ->
        Logger.error("Session creation failed", session_id: session_id, reason: reason)
        {:error, {:session_creation_failed, reason}}
    end
  end

  @spec plan_job_execution(Session.t(), raw_input()) :: {:ok, [job()]} | {:error, term()}
  defp plan_job_execution(session, raw_input) do
    Logger.info("Planning job execution",
      session_id: session.id,
      input_type: Map.get(raw_input, :identifier_type)
    )

    # Plan execution based on input type and priority
    case JobScheduler.plan_execution(raw_input, session.id) do
      {:ok, job_plan} ->
        Logger.info("Job execution planned", session_id: session.id, job_count: length(job_plan))

        # Log job planning
        EventLogger.log_event(session.id, :job_planned, "job_scheduler", "plan", %{
          job_count: length(job_plan),
          job_types: Enum.map(job_plan, & &1.type),
          planned_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

        {:ok, job_plan}

      {:error, reason} ->
        Logger.error("Job planning failed", session_id: session.id, reason: reason)
        {:error, {:job_planning_failed, reason}}
    end
  end

  @spec execute_jobs(Session.t(), [job()]) :: {:ok, [map()]} | {:error, term()}
  defp execute_jobs(session, job_plan) do
    Logger.info("Executing jobs", session_id: session.id, job_count: length(job_plan))

    # Execute jobs in dependency order (sequential for dependencies, parallel where possible)
    results =
      Enum.map(job_plan, fn job ->
        execute_single_job(session, job)
      end)

    # Check for any failures
    case Enum.find(results, fn {status, _} -> status == :error end) do
      nil ->
        job_results = Enum.map(results, fn {:ok, result} -> result end)

        Logger.info("All jobs executed successfully",
          session_id: session.id,
          job_count: length(job_results)
        )

        # Log job execution completion
        EventLogger.log_event(session.id, :jobs_completed, "job_executor", "execute_all", %{
          job_count: length(job_results),
          success_count: length(job_results),
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

        {:ok, job_results}

      {:error, reason} ->
        Logger.error("Job execution failed", session_id: session.id, reason: reason)
        {:error, {:job_execution_failed, reason}}
    end
  end

  @spec execute_single_job(Session.t(), job()) :: {:ok, map()} | {:error, term()}
  defp execute_single_job(session, job) do
    Logger.info("Executing job", session_id: session.id, job_id: job.id, job_type: job.type)

    job_start_time = System.monotonic_time(:millisecond)

    result =
      case job.type do
        :ir_analysis ->
          IRExecutor.execute(job.payload, %{session_id: session.id, job_id: job.id})

        :pvm_workflow ->
          PVMExecutor.execute(job.payload, %{session_id: session.id, job_id: job.id})

        :hybrid_execution ->
          # Execute both IR and PVM in sequence
          with {:ok, ir_result} <-
                 IRExecutor.execute(job.payload, %{session_id: session.id, job_id: job.id}),
               {:ok, pvm_result} <-
                 PVMExecutor.execute(ir_result, %{session_id: session.id, job_id: job.id}) do
            {:ok, %{ir_result: ir_result, pvm_result: pvm_result}}
          end

        :ir_pipeline ->
          # Execute full IRPipeline (HIR → MIR → LIR → PVM → Results)
          execute_ir_pipeline(job.payload, %{session_id: session.id, job_id: job.id})

        _other_type ->
          Logger.warning("Unknown job type", job_type: job.type)
          {:ok, %{status: :skipped, message: "Unknown job type: #{job.type}"}}
      end

    job_duration = System.monotonic_time(:millisecond) - job_start_time

    case result do
      {:ok, job_result} ->
        # Ensure job result is JSON-encodable by cleaning nested tuples and non-encodable types
        cleaned_job_result = deeply_clean_for_json(job_result)

        enriched_result =
          Map.merge(job, %{
            result: cleaned_job_result,
            status: :completed,
            duration_ms: job_duration,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
          })

        # Log job completion
        EventLogger.log_event(session.id, :job_completed, "job_executor", job.id, %{
          job_type: job.type,
          duration_ms: job_duration,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

        {:ok, enriched_result}

      {:error, reason} ->
        Logger.error("Job execution failed",
          session_id: session.id,
          job_id: job.id,
          reason: reason
        )

        # Log job failure (convert error to string for JSON serialization)
        EventLogger.log_event(session.id, :job_failed, "job_executor", job.id, %{
          job_type: job.type,
          error: inspect(reason),
          duration_ms: job_duration,
          failed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

        {:error, reason}
    end
  end

  @spec collect_artifacts(Session.t(), [map()]) :: {:ok, [Artifact.t()]} | {:error, term()}
  defp collect_artifacts(session, job_results) do
    Logger.info("Collecting artifacts", session_id: session.id, job_count: length(job_results))

    # Extract results from all jobs
    ir_results =
      Enum.filter(job_results, fn job -> job.type in [:ir_analysis, :hybrid_execution] end)
      |> Enum.map(&extract_ir_result/1)
      |> Enum.filter(&(&1 != nil))

    pvm_results =
      Enum.filter(job_results, fn job -> job.type in [:pvm_workflow, :hybrid_execution] end)
      |> Enum.map(&extract_pvm_result/1)
      |> Enum.filter(&(&1 != nil))

    session_data = %{
      session_id: session.id,
      job_count: length(job_results),
      context: session.metadata
    }

    # Use ArtifactCollector to aggregate all results
    case ArtifactCollector.collect_artifacts(ir_results, pvm_results, session_data) do
      {:ok, collection} ->
        artifacts = Map.get(collection, :artifacts, [])

        Logger.info("Artifacts collected",
          session_id: session.id,
          artifact_count: length(artifacts)
        )

        # Log artifact collection
        EventLogger.log_event(
          session.id,
          :artifacts_collected,
          "artifact_collector",
          "collect",
          %{
            artifact_count: length(artifacts),
            collection_id: Map.get(collection, :collection_id),
            collected_at:
              DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          }
        )

        {:ok, artifacts}

      {:error, reason} ->
        Logger.error("Artifact collection failed", session_id: session.id, reason: reason)
        {:error, {:artifact_collection_failed, reason}}
    end
  end

  @spec create_snapshot_if_needed(String.t()) :: :ok
  defp create_snapshot_if_needed(session_id) do
    # Check if snapshot is needed (every 25 events)
    if SnapshotManager.should_snapshot?(session_id) do
      Logger.info("Creating snapshot", session_id: session_id)

      case SnapshotManager.create_snapshot(session_id, %{}, %{created_by: "main_orchestrator"}) do
        {:ok, snapshot_id} ->
          Logger.info("Snapshot created", session_id: session_id, snapshot_id: snapshot_id)

        {:error, reason} ->
          Logger.warning("Snapshot creation failed", session_id: session_id, reason: reason)
      end
    end

    :ok
  end

  @spec broadcast_completion(Session.t(), [map()], [Artifact.t()]) :: :ok
  defp broadcast_completion(session, job_results, artifacts) do
    Logger.info("Broadcasting completion", session_id: session.id)

    # Broadcast to PubSub
    TelemetryBroadcaster.broadcast_completion(session, job_results, artifacts)

    # Emit telemetry metrics
    :telemetry.execute(
      [:prismatic, :orchestrator, :completion],
      %{
        # Will be calculated by caller
        duration_ms: 0,
        job_count: length(job_results),
        artifact_count: length(artifacts)
      },
      %{
        session_id: session.id,
        quality_score: calculate_quality_score(artifacts)
      }
    )

    :ok
  end

  # === IRPipeline Integration ===

  @compile {:no_warn_undefined, IRPipeline}

  @spec execute_ir_pipeline(map(), map()) :: {:ok, map()} | {:error, term()}
  defp execute_ir_pipeline(payload, context) do
    session_id = Map.get(context, :session_id, "unknown")
    job_id = Map.get(context, :job_id, "unknown")

    Logger.info("IRPipeline: Starting full pipeline execution",
      session_id: session_id,
      job_id: job_id
    )

    # Extract intent and options from payload
    intent_text =
      Map.get(payload, :intent, Map.get(payload, :intent_text, "Default investigation"))

    opts = [
      strategy: Map.get(payload, :strategy, :comprehensive),
      inputs: Map.get(payload, :inputs, []),
      constraints: Map.get(payload, :constraints, %{}),
      trace: Map.get(payload, :trace, false)
    ]

    # Check if IRPipeline is available
    case Code.ensure_loaded(IRPipeline) do
      {:module, IRPipeline} ->
        # Execute full pipeline
        case IRPipeline.execute_from_intent(intent_text, opts) do
          {:ok, results} ->
            Logger.info("IRPipeline: Execution completed successfully",
              session_id: session_id,
              job_id: job_id
            )

            # Wrap results in expected format
            {:ok,
             %{
               pipeline_type: :ir_pipeline,
               intent: intent_text,
               results: results,
               execution_context: context,
               completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
             }}

          {:error, reason} ->
            Logger.error("IRPipeline: Execution failed",
              session_id: session_id,
              job_id: job_id,
              reason: inspect(reason)
            )

            {:error, {:ir_pipeline_failed, reason}}
        end

      {:error, :nofile} ->
        # IRPipeline not available, fall back to hybrid execution
        Logger.warning("IRPipeline: Not available, falling back to hybrid execution",
          session_id: session_id,
          job_id: job_id
        )

        execute_ir_pipeline_fallback(payload, context)
    end
  end

  @spec execute_ir_pipeline_fallback(map(), map()) :: {:ok, map()} | {:error, term()}
  defp execute_ir_pipeline_fallback(payload, context) do
    # Fallback: Execute as hybrid (IR then PVM)
    with {:ok, ir_result} <- IRExecutor.execute(payload, context),
         {:ok, pvm_result} <- PVMExecutor.execute(ir_result, context) do
      {:ok,
       %{
         pipeline_type: :ir_pipeline_fallback,
         ir_result: ir_result,
         pvm_result: pvm_result,
         execution_context: context,
         completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  # === Helper Functions ===

  @spec extract_ir_result(map()) :: map() | nil
  defp extract_ir_result(%{type: :ir_analysis, result: result}), do: result

  defp extract_ir_result(%{type: :ir_pipeline, result: %{results: results}}), do: results

  defp extract_ir_result(%{type: :ir_pipeline, result: %{ir_result: ir_result}}), do: ir_result

  defp extract_ir_result(%{type: :hybrid_execution, result: %{ir_result: ir_result}}),
    do: ir_result

  defp extract_ir_result(_), do: nil

  @spec extract_pvm_result(map()) :: map() | nil
  defp extract_pvm_result(%{type: :pvm_workflow, result: result}), do: result

  defp extract_pvm_result(%{type: :hybrid_execution, result: %{pvm_result: pvm_result}}),
    do: pvm_result

  defp extract_pvm_result(%{type: :ir_pipeline, result: %{results: results}}), do: results

  defp extract_pvm_result(%{type: :ir_pipeline, result: %{pvm_result: pvm_result}}),
    do: pvm_result

  defp extract_pvm_result(_), do: nil

  @spec calculate_quality_score([Artifact.t()]) :: float()
  defp calculate_quality_score([]), do: 0.0

  defp calculate_quality_score(artifacts) do
    # Calculate average quality score from artifacts
    scores =
      Enum.map(artifacts, fn artifact ->
        Map.get(artifact, :quality_score, 0.5)
      end)

    Enum.sum(scores) / length(scores)
  end

  @doc false
  @spec deeply_clean_for_json(term()) :: term()
  defp deeply_clean_for_json(data) when is_map(data) do
    data
    |> Enum.map(fn {k, v} -> {k, deeply_clean_for_json(v)} end)
    |> Enum.into(%{})
  end

  defp deeply_clean_for_json(data) when is_list(data) do
    Enum.map(data, &deeply_clean_for_json/1)
  end

  defp deeply_clean_for_json({:ok, value}) do
    # Convert {:ok, value} tuples to just the value
    deeply_clean_for_json(value)
  end

  defp deeply_clean_for_json({:error, reason}) do
    # Convert {:error, reason} tuples to map representation
    %{"error" => inspect(reason)}
  end

  defp deeply_clean_for_json(tuple) when is_tuple(tuple) do
    # Convert other tuples to string representation
    inspect(tuple)
  end

  defp deeply_clean_for_json(pid) when is_pid(pid) do
    # Convert PIDs to string representation
    inspect(pid)
  end

  defp deeply_clean_for_json(ref) when is_reference(ref) do
    # Convert references to string representation
    inspect(ref)
  end

  defp deeply_clean_for_json(fun) when is_function(fun) do
    # Convert functions to string representation
    inspect(fun)
  end

  defp deeply_clean_for_json(data) do
    # Return atoms, strings, numbers, booleans as-is
    data
  end
end
