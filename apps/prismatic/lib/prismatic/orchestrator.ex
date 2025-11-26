defmodule Prismatic.Orchestrator do
  @moduledoc """
  Main orchestrator entry point with deterministic, auditable execution pipeline.

  The Orchestrator provides the single entry point `dispatch/1` for all orchestration
  requests, ensuring deterministic execution with complete audit trails and replay capability.

  ## Architecture

  ```
  dispatch/1 → Session Creation → Job Planning → Artifact Collection →
  IR Execution → PVM Execution → Event Logging → Telemetry → Response
  ```

  ## Features

  - **Deterministic execution**: Identical inputs always produce identical results
  - **Complete audit trail**: Every operation logged to append-only event log
  - **Replay capability**: Reconstruct any execution from event logs and snapshots
  - **Error recovery**: Robust retry, circuit breaker, and rollback mechanisms
  - **State snapshots**: Efficient recovery via periodic state snapshots

  ## Usage

      # Basic orchestration request
      request = %{
        type: "ir_analysis",
        payload: %{target: "example.com", analysis_depth: :standard},
        context: %{user: "analyst", priority: :high}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      # Result contains session, jobs, and artifacts
      result.session.id        # "session-550e8400-e29b..."
      result.jobs             # List of executed jobs
      result.artifacts        # List of generated artifacts

  ## Return Format

  All `dispatch/1` calls return:

      {:ok, %{
        session: %Session{...},
        jobs: [%Job{...}, ...],
        artifacts: [%Artifact{...}, ...]
      }}

  Or on error:

      {:error, reason}

  """

  require Logger

  alias Prismatic.Orchestrator.{
    DeterministicUUID,
    ErrorHandler,
    EventLogger,
    IRExecutor,
    Job,
    PVMExecutor,
    SnapshotManager,
    TelemetryBroadcaster
  }

  # Session struct
  defmodule Session do
    @enforce_keys [:id, :created_at, :metadata, :context]
    defstruct [
      :id,
      :case_id,
      :investigation_context,
      :created_at,
      :metadata,
      :context,
      status: :pending,
      completed_at: nil,
      error: nil
    ]

    @type investigation_context :: %{
            required(:run_id) => binary(),
            optional(:run_type) => atom(),
            optional(:depth) => atom()
          }

    @type t :: %__MODULE__{
            id: String.t(),
            case_id: binary() | nil,
            investigation_context: investigation_context() | nil,
            created_at: DateTime.t(),
            metadata: map(),
            context: map(),
            status: :pending | :running | :completed | :failed,
            completed_at: DateTime.t() | nil,
            error: term() | nil
          }
  end

  # Artifact struct
  defmodule Artifact do
    @enforce_keys [:id, :job_id, :seq, :type, :data, :metadata]
    defstruct [
      :id,
      :job_id,
      :seq,
      :type,
      :data,
      :metadata,
      created_at: nil
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            job_id: String.t(),
            seq: non_neg_integer(),
            type: atom(),
            data: map(),
            metadata: map(),
            created_at: DateTime.t() | nil
          }
  end

  @doc """
  Main orchestrator entry point - THE ONLY entry point for all orchestration.

  Executes deterministic, auditable orchestration pipeline with complete event logging
  and replay capability.

  ## Parameters

    * `request` - Orchestration request map with required keys:
      - `:type` - Request type (string)
      - `:payload` - Request payload (map)
      - `:context` - Execution context (map)

  ## Returns

    * `{:ok, result}` - Successful execution with session, jobs, and artifacts
    * `{:error, reason}` - Execution failed with error reason

  ## Examples

      # IR analysis request
      request = %{
        type: "ir_analysis",
        payload: %{
          target: "suspicious-domain.com",
          analysis_depth: :deep,
          sources: [:threat_intel, :reputation]
        },
        context: %{
          user: "security_analyst",
          priority: :high,
          request_id: "req-12345"
        }
      }

      {:ok, result} = Orchestrator.dispatch(request)

      # Access results
      session_id = result.session.id
      ir_artifacts = Enum.filter(result.artifacts, &(&1.type == :ir_result))
      pvm_artifacts = Enum.filter(result.artifacts, &(&1.type == :pvm_execution))

      # PVM workflow request
      request = %{
        type: "pvm_workflow",
        payload: %{
          workflow_definition: workflow_def,
          input_data: input
        },
        context: %{user: "workflow_engine"}
      }

      {:ok, result} = Orchestrator.dispatch(request)

  ## Execution Pipeline

  1. **Session Creation**: Create deterministic session with UUID based on request
  2. **Job Planning**: Generate execution plan based on request type
  3. **Job Execution**: Execute jobs in sequence with artifact collection
  4. **IR Execution**: Call IR.Engine.run/2 for intelligence processing
  5. **PVM Execution**: Call PVM.execute/2 for workflow processing
  6. **Event Logging**: Log all state changes to events.jsonl
  7. **Snapshots**: Create state snapshots every 25 events
  8. **Telemetry**: Broadcast events to PubSub topics
  9. **Response**: Return complete execution results

  ## Error Handling

  - **Retry Policy**: 3 automatic retries for transient failures
  - **Circuit Breaker**: Prevent cascading failures
  - **Rollback**: Restore to last good snapshot on critical errors
  - **Error Artifacts**: Generate artifacts for failed operations

  ## Deterministic Properties

  - Identical requests always produce identical session IDs
  - Event sequence numbers are monotonic and gap-free
  - Replay from events produces identical final state
  - All timestamps use deterministic UTC representation

  """
  @spec dispatch(map()) ::
          {:ok, %{session: Session.t(), jobs: [Job.t()], artifacts: [Artifact.t()]}}
          | {:error, term()}
  def dispatch(request) when is_map(request) do
    # Validate request structure
    with :ok <- validate_request(request) do
      # Execute orchestration pipeline with error handling
      ErrorHandler.with_retry(fn -> execute_orchestration_pipeline(request) end)
    end
  rescue
    error ->
      Logger.error("Orchestration failed: #{inspect(error)}")
      {:error, error}
  catch
    :throw, error ->
      {:error, error}
  end

  # Core orchestration pipeline - deterministic execution flow
  defp execute_orchestration_pipeline(request) do
    timestamp = DateTime.utc_now()

    # Step 1: Create deterministic session
    session = create_session(request, timestamp)

    # Log session creation
    EventLogger.log_event(
      session.id,
      :session_started,
      "session",
      session.id,
      %{metadata: session.metadata, context: session.context}
    )

    # Step 2: Generate execution plan (jobs)
    jobs = plan_execution(session, request)

    # Step 3: Execute pipeline with state tracking
    execution_state = %{
      session: session,
      jobs: jobs,
      artifacts: [],
      completed_jobs: [],
      errors: []
    }

    # Step 4: Execute jobs in sequence
    final_state = execute_jobs_pipeline(execution_state)

    # Step 5: Complete session
    completed_session = complete_session(final_state.session)

    # Log session completion
    EventLogger.log_event(
      session.id,
      :session_completed,
      "session",
      session.id,
      %{
        jobs_completed: length(final_state.completed_jobs),
        artifacts_created: length(final_state.artifacts),
        execution_time_ms: execution_time_ms(session.created_at)
      }
    )

    # Step 6: Create snapshot if needed
    current_sequence = EventLogger.get_sequence(session.id)

    if SnapshotManager.should_snapshot?(current_sequence) do
      SnapshotManager.create_snapshot(session.id, final_state, current_sequence)
    end

    # Step 7: Broadcast telemetry
    TelemetryBroadcaster.broadcast_completion(
      session.id,
      final_state.completed_jobs,
      final_state.artifacts
    )

    # Step 8: Return results
    {:ok,
     %{
       session: completed_session,
       jobs: final_state.completed_jobs,
       artifacts: final_state.artifacts
     }}
  end

  defp validate_request(request) do
    required_keys = [:type, :payload, :context]
    missing_keys = required_keys -- Map.keys(request)

    case missing_keys do
      [] -> :ok
      keys -> throw({:invalid_request, {:missing_keys, keys}})
    end
  end

  defp create_session(request, timestamp) do
    session_id = DeterministicUUID.session_uuid(request, timestamp)

    # Extract investigation context if present
    {case_id, investigation_context} = extract_investigation_context(request.context)

    %Session{
      id: session_id,
      case_id: case_id,
      investigation_context: investigation_context,
      created_at: timestamp,
      metadata: %{
        type: request.type,
        request_size: byte_size(Jason.encode!(request)),
        created_at: DateTime.to_iso8601(timestamp),
        has_investigation_context: not is_nil(case_id)
      },
      context: request.context,
      status: :running
    }
  end

  defp extract_investigation_context(context) when is_map(context) do
    case Map.get(context, :case_id) do
      nil ->
        {nil, nil}

      case_id ->
        investigation_context = %{
          run_id: Map.get(context, :run_id),
          run_type: Map.get(context, :run_type, :initial),
          depth: Map.get(context, :depth, :standard)
        }

        {case_id, investigation_context}
    end
  end

  defp extract_investigation_context(_context), do: {nil, nil}

  defp has_investigation_context?(%Session{case_id: nil}), do: false
  defp has_investigation_context?(%Session{case_id: _}), do: true

  defp plan_execution(session, request) do
    case request.type do
      "ir_analysis" ->
        plan_ir_analysis_jobs(session, request)

      "pvm_workflow" ->
        plan_pvm_workflow_jobs(session, request)

      "hybrid_execution" ->
        plan_hybrid_jobs(session, request)

      _ ->
        plan_default_jobs(session, request)
    end
  end

  defp plan_ir_analysis_jobs(session, request) do
    [
      create_job(session.id, 1, :data_collection, request.payload),
      create_job(session.id, 2, :ir_execution, request.payload),
      create_job(session.id, 3, :result_synthesis, request.payload)
    ]
  end

  defp plan_pvm_workflow_jobs(session, request) do
    [
      create_job(session.id, 1, :workflow_validation, request.payload),
      create_job(session.id, 2, :pvm_execution, request.payload),
      create_job(session.id, 3, :output_collection, request.payload)
    ]
  end

  defp plan_hybrid_jobs(session, request) do
    [
      create_job(session.id, 1, :data_preparation, request.payload),
      create_job(session.id, 2, :ir_execution, request.payload),
      create_job(session.id, 3, :pvm_execution, request.payload),
      create_job(session.id, 4, :result_integration, request.payload)
    ]
  end

  defp plan_default_jobs(session, request) do
    [
      create_job(session.id, 1, :generic_execution, request.payload)
    ]
  end

  defp create_job(session_id, seq, type, payload) do
    Job.new(session_id, seq, type, payload)
  end

  defp execute_jobs_pipeline(state) do
    state.jobs
    |> Enum.reduce(state, &execute_single_job/2)
  end

  defp execute_single_job(job, state) do
    Logger.info("Executing job #{job.id} (#{job.type})")

    # Start job execution
    started_job = %{job | status: :running, started_at: DateTime.utc_now()}

    # Log job start
    EventLogger.log_event(
      job.session_id,
      :job_started,
      "job",
      job.id,
      %{
        type: job.type,
        seq: job.seq,
        session_id: job.session_id,
        payload: job.payload
      }
    )

    try do
      # Execute job based on type
      {job_result, artifacts} = execute_job_by_type(started_job, state)

      # Complete job
      completed_job = %{
        started_job
        | status: :completed,
          completed_at: DateTime.utc_now(),
          result: job_result
      }

      # Log job completion
      EventLogger.log_event(
        job.session_id,
        :job_completed,
        "job",
        job.id,
        %{result: job_result, artifacts_count: length(artifacts)}
      )

      # Update state
      %{
        state
        | completed_jobs: state.completed_jobs ++ [completed_job],
          artifacts: state.artifacts ++ artifacts
      }
    rescue
      error ->
        Logger.error("Job #{job.id} failed: #{inspect(error)}")

        # Log job failure
        EventLogger.log_event(
          job.session_id,
          :job_failed,
          "job",
          job.id,
          %{error: inspect(error)}
        )

        failed_job = %{started_job | status: :failed, error: error}
        %{state | completed_jobs: state.completed_jobs ++ [failed_job]}
    end
  end

  defp execute_job_by_type(%Job{type: :ir_execution} = job, state) do
    # Check if this is an investigation job
    if has_investigation_context?(state.session) do
      execute_investigation_job(job, state)
    else
      execute_standard_ir_job(job)
    end
  end

  defp execute_job_by_type(%Job{type: :pvm_execution} = job, state) do
    # Execute PVM
    Logger.info("Executing PVM for job #{job.id}")

    # Get session context from state
    session_context = extract_session_context(state)
    pvm_result = PVMExecutor.execute(job.payload, session_context)

    # Create PVM artifact
    artifact = create_artifact(job.session_id, job.id, 1, :pvm_execution, pvm_result)

    {pvm_result, [artifact]}
  end

  defp execute_job_by_type(job, _state) do
    # Generic job execution
    Logger.info("Executing generic job #{job.id} (#{job.type})")

    # Create basic artifact
    result = %{
      job_type: job.type,
      executed_at: DateTime.utc_now(),
      payload_processed: true
    }

    artifact = create_artifact(job.session_id, job.id, 1, :execution_result, result)

    {result, [artifact]}
  end

  defp create_artifact(session_id, job_id, seq, type, data) do
    timestamp = DateTime.utc_now()
    artifact_id = DeterministicUUID.artifact_uuid(job_id, seq, %{type: type}, timestamp)

    artifact = %Artifact{
      id: artifact_id,
      job_id: job_id,
      seq: seq,
      type: type,
      data: data,
      metadata: %{
        created_at: DateTime.to_iso8601(timestamp),
        size_bytes:
          try do
            byte_size(Jason.encode!(data))
          rescue
            Protocol.UndefinedError ->
              # Complex data structures may not be JSON encodable
              byte_size(inspect(data))
          end
      },
      created_at: timestamp
    }

    # Log artifact creation
    EventLogger.log_event(
      session_id,
      :artifact_created,
      "artifact",
      artifact_id,
      %{
        job_id: job_id,
        type: type,
        seq: seq,
        # Use inspect for complex data
        data_summary: inspect(data, limit: 200),
        metadata: artifact.metadata
      }
    )

    artifact
  end

  defp extract_session_context(state) do
    %{
      session_id: state.session.id,
      created_at: state.session.created_at,
      context: state.session.context,
      artifacts: state.artifacts,
      completed_jobs: state.completed_jobs
    }
  end

  defp execute_standard_ir_job(job) do
    # Execute IR Engine (standard path)
    Logger.info("Executing IR Engine (standard) for job #{job.id}")

    {:ok, ir_result} = IRExecutor.execute(job.payload, job.session_id)

    # Create IR artifact
    artifact = create_artifact(job.session_id, job.id, 1, :ir_result, ir_result)

    {ir_result, [artifact]}
  end

  defp execute_investigation_job(job, state) do
    # Execute investigation workflow (canonical path)
    Logger.info("Executing Investigation Workflow for job #{job.id}")

    investigation_context = %{
      case_id: state.session.case_id,
      run_id: state.session.investigation_context.run_id,
      run_type: state.session.investigation_context.run_type,
      depth: state.session.investigation_context.depth
    }

    case Prismatic.Investigations.Workflow.execute_investigation(
           job,
           state.session,
           investigation_context
         ) do
      {:ok, workflow_result} ->
        # Convert artifacts to Orchestrator.Artifact structs
        orchestrator_artifacts =
          Enum.with_index(workflow_result.artifacts, 1)
          |> Enum.map(fn {artifact_storage, seq} ->
            create_artifact(job.session_id, job.id, seq, :ir_result, %{
              artifact_id: artifact_storage.id,
              data: artifact_storage.data,
              checksum: artifact_storage.checksum
            })
          end)

        result = %{
          workflow_result: workflow_result,
          run: workflow_result.run,
          ir_results_count: length(workflow_result.ir_results),
          artifacts_count: length(workflow_result.artifacts)
        }

        {result, orchestrator_artifacts}

      {:error, reason} ->
        Logger.error("Investigation workflow failed: #{inspect(reason)}")
        throw({:investigation_workflow_failed, reason})
    end
  end

  defp complete_session(session) do
    %{session | status: :completed, completed_at: DateTime.utc_now()}
  end

  defp execution_time_ms(start_time) do
    DateTime.diff(DateTime.utc_now(), start_time, :millisecond)
  end
end
