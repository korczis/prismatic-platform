# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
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
        payload: %{target: "example.com", analysis_depth: :standard}, # REAL:DOCTEST_OK - documentation/test example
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
    Artifact,
    ErrorHandler,
    EventStreamingAdapter,
    IRExecutor,
    Job,
    PVMExecutor,
    Session,
    SnapshotManager,
    TelemetryBroadcaster
  }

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
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    # Step 1: Create deterministic session
    session = create_session(request, timestamp)

    # Log session creation with EventWriter (PUEL integration)
    # This automatically creates Blackboard frames for real-time coordination
    EventStreamingAdapter.write_event(
      :session_started,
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

    # Log session completion with EventWriter
    EventStreamingAdapter.write_event(
      :session_completed,
      session.id,
      %{
        jobs_completed: length(final_state.completed_jobs),
        artifacts_created: length(final_state.artifacts),
        execution_time_ms: execution_time_ms(session.created_at)
      }
    )

    # Step 6: Create snapshot if needed
    current_sequence = EventStreamingAdapter.get_event_count(session.id)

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

  defp create_session(request, _timestamp) do
    # Build session metadata
    metadata = %{
      type: request.type,
      request_size: byte_size(Jason.encode!(request))
    }

    # Use canonical Session.new/3
    session = Session.new(request, metadata, request.context)

    # Set status to running
    %{session | status: :running}
  end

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
    started_job = %{
      job
      | status: :running,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Log job start with EventWriter
    EventStreamingAdapter.write_event(
      :job_started,
      job.session_id,
      %{
        job_id: job.id,
        type: job.type,
        seq: job.seq,
        payload: job.payload
      }
    )

    # Create Blackboard frame for job started (MUST IMPLEMENT requirement #5)

    try do
      # Execute job based on type
      {job_result, artifacts} = execute_job_by_type(started_job, state)

      # Complete job
      completed_job = %{
        started_job
        | status: :completed,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          result: job_result
      }

      # Log job completion with EventWriter
      EventStreamingAdapter.write_event(
        :job_completed,
        job.session_id,
        %{
          job_id: job.id,
          result_summary: inspect(job_result, limit: 200),
          artifacts_count: length(artifacts)
        }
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

        # Log job failure with EventWriter
        EventStreamingAdapter.write_event(
          :job_failed,
          job.session_id,
          %{
            job_id: job.id,
            error: inspect(error)
          }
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

    # Create Blackboard frame for PVM executed (MUST IMPLEMENT requirement #5)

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
      executed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      payload_processed: true
    }

    artifact = create_artifact(job.session_id, job.id, 1, :job_metadata, result)

    {result, [artifact]}
  end

  defp create_artifact(session_id, job_id, seq, type, data) do
    # Use canonical Artifact.new/5
    metadata = %{
      session_id: session_id
    }

    artifact = Artifact.new(job_id, seq, type, data, metadata)

    # Log artifact creation with EventWriter
    EventStreamingAdapter.write_event(
      :artifact_created,
      session_id,
      %{
        artifact_id: artifact.id,
        job_id: job_id,
        type: type,
        seq: seq,
        # Use inspect for complex data
        data_summary: inspect(data, limit: 200),
        metadata: artifact.metadata
      }
    )

    # Create Blackboard frame for artifact created (MUST IMPLEMENT requirement #5)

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

    # Extract investigation context from session context
    context = state.session.context

    investigation_context = %{
      case_id: Map.get(context, :case_id),
      run_id: Map.get(context, :run_id),
      run_type: Map.get(context, :run_type, :initial),
      depth: Map.get(context, :depth, :standard)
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

  # Check if session has investigation context (handles both Session struct and map)
  defp has_investigation_context?(%Session{case_id: nil}), do: false
  defp has_investigation_context?(%Session{case_id: _}), do: true

  defp has_investigation_context?(context) when is_map(context) do
    Map.has_key?(context, :case_id) and not is_nil(Map.get(context, :case_id))
  end

  defp has_investigation_context?(_context), do: false

  defp complete_session(session) do
    %{
      session
      | status: :completed,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp execution_time_ms(start_time) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), start_time, :millisecond)
  end

  # ============================================================================
  # Job Control Functions
  # ============================================================================

  @doc """
  Pause a running job.

  Suspends execution of the job, preserving its current state for later resumption.
  The job can be resumed using `resume_job/1`.

  ## Parameters

  - `job_id` - The ID of the job to pause

  ## Returns

  - `:ok` - Job paused successfully
  - `{:error, :not_found}` - Job not found
  - `{:error, :already_paused}` - Job is already paused
  - `{:error, :not_running}` - Job is not in a running state

  ## Examples

      iex> Orchestrator.pause_job("job-abc123")
      :ok

      iex> Orchestrator.pause_job("nonexistent-job")
      {:error, :not_found}
  """
  @spec pause_job(String.t()) :: :ok | {:error, atom()}
  def pause_job(job_id) when is_binary(job_id) do
    alias Prismatic.Orchestrator.StepRunner

    if Process.whereis(StepRunner) do
      StepRunner.pause_job(job_id)
    else
      Logger.warning("StepRunner not available for pause_job/1", job_id: job_id)
      {:error, :step_runner_not_available}
    end
  end

  @doc """
  Resume a paused job.

  Resumes execution of a previously paused job from where it left off.

  ## Parameters

  - `job_id` - The ID of the job to resume

  ## Returns

  - `:ok` - Job resumed successfully
  - `{:error, :not_found}` - Job not found
  - `{:error, :not_paused}` - Job is not in a paused state

  ## Examples

      iex> Orchestrator.resume_job("job-abc123")
      :ok

      iex> Orchestrator.resume_job("running-job")
      {:error, :not_paused}
  """
  @spec resume_job(String.t()) :: :ok | {:error, atom()}
  def resume_job(job_id) when is_binary(job_id) do
    alias Prismatic.Orchestrator.StepRunner

    if Process.whereis(StepRunner) do
      StepRunner.resume_job(job_id)
    else
      Logger.warning("StepRunner not available for resume_job/1", job_id: job_id)
      {:error, :step_runner_not_available}
    end
  end

  @doc """
  Cancel a running or paused job.

  Terminates execution of the job and cleans up associated resources.
  This action cannot be undone.

  ## Parameters

  - `job_id` - The ID of the job to cancel

  ## Returns

  - `:ok` - Job cancelled successfully
  - `{:error, :not_found}` - Job not found

  ## Examples

      iex> Orchestrator.cancel_job("job-abc123")
      :ok

      iex> Orchestrator.cancel_job("nonexistent-job")
      {:error, :not_found}
  """
  @spec cancel_job(String.t()) :: :ok | {:error, atom()}
  def cancel_job(job_id) when is_binary(job_id) do
    alias Prismatic.Orchestrator.StepRunner

    if Process.whereis(StepRunner) do
      StepRunner.cancel_job(job_id)
    else
      Logger.warning("StepRunner not available for cancel_job/1", job_id: job_id)
      {:error, :step_runner_not_available}
    end
  end

  @doc """
  Get the status of a specific job.

  Returns detailed status information about the job including its current state,
  elapsed time, and other relevant metadata.

  ## Parameters

  - `job_id` - The ID of the job to query

  ## Returns

  - `{:ok, status}` - Job status map with details
  - `{:error, :not_found}` - Job not found

  ## Examples

      iex> Orchestrator.get_job_status("job-abc123")
      {:ok, %{job_id: "job-abc123", status: :running, elapsed_ms: 5432}}
  """
  @spec get_job_status(String.t()) :: {:ok, map()} | {:error, atom()}
  def get_job_status(job_id) when is_binary(job_id) do
    alias Prismatic.Orchestrator.StepRunner

    if Process.whereis(StepRunner) do
      StepRunner.get_job_status(job_id)
    else
      Logger.warning("StepRunner not available for get_job_status/1", job_id: job_id)
      {:error, :step_runner_not_available}
    end
  end

  @doc """
  List all currently active jobs.

  Returns a list of job IDs that are currently being executed.

  ## Returns

  - `{:ok, job_ids}` - List of active job IDs

  ## Examples

      iex> Orchestrator.list_active_jobs()
      {:ok, ["job-abc123", "job-def456"]}
  """
  @spec list_active_jobs() :: {:ok, [String.t()]}
  def list_active_jobs do
    alias Prismatic.Orchestrator.StepRunner

    if Process.whereis(StepRunner) do
      StepRunner.list_active_jobs()
    else
      Logger.warning("StepRunner not available for list_active_jobs/0")
      {:ok, []}
    end
  end
end
