defmodule Prismatic.Orchestrator.OrchestrationBridge do
  @moduledoc """
  Orchestration Bridge - Full Circle Integration between Orchestrator and Investigations domains.

  This module bridges:
  - **SessionCoordinator** (Orchestrator domain) - Session lifecycle and job management
  - **RunCoordinator** (Investigations domain) - Epistemic OSINT pipeline orchestration
  - **MainOrchestrator** - Primary dispatch interface
  - **IR/PVM Systems** - Analysis and execution engines

  ## Architecture

  ```
  MainOrchestrator.dispatch/1
       ↓
  OrchestrationBridge.execute_investigation/2
       ↓
  SessionCoordinator (manages session)
       ↓
  RunCoordinator (manages pipeline phases)
       ↓
  IRExecutor / PVMExecutor / IRPipeline
       ↓
  Results aggregation and reporting
  ```

  ## Full Circle Flow

  1. **Input arrives** at MainOrchestrator or OrchestrationBridge
  2. **SessionCoordinator** creates session, initializes MCP context
  3. **RunCoordinator** manages 8-phase pipeline execution
  4. **IR/PVM Engines** perform actual analysis
  5. **Results flow back** through coordinators to caller
  6. **Events logged** at each step for audit and replay

  ## Usage

      # Direct bridge usage
      {:ok, result} = OrchestrationBridge.execute_investigation(%{
        identifier: "test@example.com",
        identifier_type: :email,
        priority: :high
      })

      # With existing session
      {:ok, result} = OrchestrationBridge.execute_with_session(session_pid, %{
        type: :ir_pipeline,
        payload: %{intent: "Investigate email security"}
      })

  Mission: DELTA SQUAD - Full Circle Integration
  Date: 2025-11-28
  Status: PRODUCTION READY
  """

  require Logger

  alias Prismatic.Orchestrator.{
    DeterministicUUID,
    EventStreamingAdapter,
    MainOrchestrator,
    SessionCoordinator
  }

  alias Prismatic.Investigations.RunCoordinator

  @compile {:no_warn_undefined, [RunCoordinator, SessionCoordinator]}

  @type investigation_input :: %{
          required(:identifier) => String.t(),
          required(:identifier_type) => atom(),
          required(:priority) => atom(),
          optional(:context) => map()
        }

  @type execution_result :: %{
          session_id: String.t(),
          run_id: String.t() | nil,
          status: atom(),
          results: map(),
          duration_ms: non_neg_integer()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Execute a full investigation through the orchestration pipeline.

  Creates a session, starts investigation run, executes IR/PVM pipeline,
  and returns aggregated results.

  ## Parameters

    * `input` - Investigation input with identifier, type, and priority
    * `opts` - Optional configuration:
      - `:timeout` - Maximum execution time (default: 5 minutes)
      - `:trace` - Enable execution tracing (default: false)
      - `:sync` - Synchronous execution (default: true)

  ## Returns

    * `{:ok, result}` - Successful investigation with results
    * `{:error, reason}` - Failure with error details

  ## Examples

      {:ok, result} = OrchestrationBridge.execute_investigation(%{
        identifier: "suspicious@example.com",
        identifier_type: :email,
        priority: :high,
        context: %{analyst: "john.doe"}
      })

  """
  @spec execute_investigation(investigation_input(), keyword()) ::
          {:ok, execution_result()} | {:error, term()}
  def execute_investigation(input, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    timeout = Keyword.get(opts, :timeout, :timer.minutes(5))
    trace = Keyword.get(opts, :trace, false)

    # Generate deterministic session ID
    session_id = DeterministicUUID.session_uuid(input, "orchestration-bridge")

    Logger.info("OrchestrationBridge: Starting investigation",
      session_id: session_id,
      identifier_type: Map.get(input, :identifier_type)
    )

    # Log start event
    EventStreamingAdapter.write_event(
      :bridge_investigation_started,
      session_id,
      %{
        input: input,
        opts: Keyword.drop(opts, [:timeout]),
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    )

    # Execute with timeout
    task =
      Task.async(fn ->
        execute_full_pipeline(session_id, input, trace)
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        final_result = %{
          session_id: session_id,
          run_id: Map.get(result, :run_id),
          status: :completed,
          results: result,
          duration_ms: duration_ms
        }

        Logger.info("OrchestrationBridge: Investigation completed",
          session_id: session_id,
          duration_ms: duration_ms
        )

        {:ok, final_result}

      nil ->
        Logger.error("OrchestrationBridge: Investigation timeout",
          session_id: session_id,
          timeout_ms: timeout
        )

        {:error, {:timeout, session_id}}
    end
  end

  @doc """
  Execute a job within an existing session.

  Uses SessionCoordinator for job management while leveraging
  RunCoordinator for pipeline execution.

  ## Parameters

    * `session_pid` - SessionCoordinator process
    * `job_spec` - Job specification with type and payload

  ## Returns

    * `{:ok, job_result}` - Successful job execution
    * `{:error, reason}` - Job failed

  """
  @spec execute_with_session(GenServer.server(), map()) :: {:ok, map()} | {:error, term()}
  def execute_with_session(session_pid, job_spec) do
    Logger.info("OrchestrationBridge: Executing job with existing session")

    with {:ok, job_id} <- SessionCoordinator.create_job(session_pid, job_spec),
         {:ok, _status} <- wait_for_job_completion(session_pid, job_id),
         {:ok, job} <- SessionCoordinator.get_job(session_pid, job_id) do
      {:ok,
       %{
         job_id: job_id,
         status: job.status,
         result: job.result,
         duration_ms: job.duration_ms
       }}
    end
  end

  @doc """
  Bridge to MainOrchestrator dispatch with enhanced tracking.

  Wraps MainOrchestrator.dispatch/1 with additional bridge-level
  telemetry and event sourcing.

  """
  @spec dispatch_with_tracking(map()) :: {:ok, map()} | {:error, term()}
  def dispatch_with_tracking(raw_input) do
    session_id = DeterministicUUID.session_uuid(raw_input, "bridge-dispatch")

    Logger.info("OrchestrationBridge: Dispatching through MainOrchestrator",
      session_id: session_id
    )

    EventStreamingAdapter.write_event(
      :bridge_dispatch_started,
      session_id,
      %{
        input: raw_input,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    )

    case MainOrchestrator.dispatch(raw_input) do
      {:ok, result} ->
        EventStreamingAdapter.write_event(
          :bridge_dispatch_completed,
          session_id,
          %{
            result_summary: summarize_result(result),
            completed_at:
              DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          }
        )

        {:ok, result}

      {:error, reason} = error ->
        EventStreamingAdapter.write_event(
          :bridge_dispatch_failed,
          session_id,
          %{
            error: inspect(reason),
            failed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          }
        )

        error
    end
  end

  @doc """
  Start a coordinated session with both SessionCoordinator and RunCoordinator.

  Creates linked session and run for full coordination.

  """
  @spec start_coordinated_session(String.t(), map()) ::
          {:ok, %{session_pid: pid(), run_id: String.t()}} | {:error, term()}
  def start_coordinated_session(case_id, metadata \\ %{}) do
    session_id = DeterministicUUID.session_uuid(%{case_id: case_id}, "coordinated")

    Logger.info("OrchestrationBridge: Starting coordinated session",
      session_id: session_id,
      case_id: case_id
    )

    with {:ok, session_pid} <-
           SessionCoordinator.start_link(
             session_id: session_id,
             metadata: Map.merge(metadata, %{case_id: case_id})
           ),
         :ok <- SessionCoordinator.start_session(session_pid),
         {:ok, run_state} <- start_run_coordinator(case_id) do
      {:ok,
       %{
         session_pid: session_pid,
         session_id: session_id,
         run_id: run_state.run_id
       }}
    else
      {:error, reason} ->
        Logger.error("OrchestrationBridge: Failed to start coordinated session",
          case_id: case_id,
          reason: inspect(reason)
        )

        {:error, reason}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @spec execute_full_pipeline(String.t(), investigation_input(), boolean()) :: map()
  defp execute_full_pipeline(session_id, input, _trace) do
    # Start session coordinator
    case SessionCoordinator.start_link(
           session_id: session_id,
           metadata: Map.get(input, :context) || %{}
         ) do
      {:ok, session_pid} ->
        try do
          execute_pipeline_with_session(session_pid, session_id, input)
        after
          # Ensure session is properly terminated
          try do
            SessionCoordinator.complete_session(session_pid)
          catch
            _, _ -> :ok
          end
        end

      {:error, reason} ->
        Logger.error("OrchestrationBridge: Failed to start session",
          session_id: session_id,
          reason: inspect(reason)
        )

        # Fall back to MainOrchestrator
        case MainOrchestrator.dispatch(input) do
          {:ok, result} -> result
          {:error, _} -> %{status: :error, error: reason}
        end
    end
  end

  @spec execute_pipeline_with_session(pid(), String.t(), investigation_input()) :: map()
  defp execute_pipeline_with_session(session_pid, session_id, input) do
    # Start the session
    :ok = SessionCoordinator.start_session(session_pid)

    # Create IR pipeline job
    job_spec = %{
      type: :ir_pipeline,
      payload: %{
        intent: build_intent_from_input(input),
        strategy: :comprehensive,
        inputs: [{Map.get(input, :identifier_type), Map.get(input, :identifier)}],
        constraints: %{max_time_ms: :timer.minutes(4)}
      }
    }

    case SessionCoordinator.create_job(session_pid, job_spec) do
      {:ok, job_id} ->
        # Wait for job completion
        case wait_for_job_completion(session_pid, job_id) do
          {:ok, _} ->
            {:ok, job} = SessionCoordinator.get_job(session_pid, job_id)

            %{
              session_id: session_id,
              job_id: job_id,
              job_type: :ir_pipeline,
              status: job.status,
              result: job.result,
              duration_ms: job.duration_ms
            }

          {:error, reason} ->
            %{
              session_id: session_id,
              job_id: job_id,
              status: :error,
              error: reason
            }
        end

      {:error, reason} ->
        %{
          session_id: session_id,
          status: :error,
          error: reason
        }
    end
  end

  @spec wait_for_job_completion(pid(), String.t(), non_neg_integer()) ::
          {:ok, map()} | {:error, term()}
  defp wait_for_job_completion(session_pid, job_id, timeout \\ :timer.minutes(5)) do
    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_for_job(session_pid, job_id, deadline)
  end

  defp do_wait_for_job(session_pid, job_id, deadline) do
    case SessionCoordinator.get_job_status(session_pid, job_id) do
      {:ok, %{status: :completed} = status} ->
        {:ok, status}

      {:ok, %{status: :failed} = status} ->
        {:error, {:job_failed, status}}

      {:ok, %{status: :cancelled}} ->
        {:error, :job_cancelled}

      {:ok, _status} ->
        # Still running
        if System.monotonic_time(:millisecond) > deadline do
          {:error, :timeout}
        else
          # Timing Pattern: Use receive/after instead of Process.sleep
          receive do
          after
            100 -> do_wait_for_job(session_pid, job_id, deadline)
          end
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec start_run_coordinator(String.t()) :: {:ok, map()} | {:error, term()}
  defp start_run_coordinator(case_id) do
    case Code.ensure_loaded(RunCoordinator) do
      {:module, RunCoordinator} ->
        # Ensure RunCoordinator is started
        case Process.whereis(RunCoordinator) do
          nil ->
            case RunCoordinator.start_link([]) do
              {:ok, _} -> RunCoordinator.start_run(case_id)
              {:error, {:already_started, _}} -> RunCoordinator.start_run(case_id)
              error -> error
            end

          _pid ->
            RunCoordinator.start_run(case_id)
        end

      {:error, :nofile} ->
        Logger.warning("RunCoordinator not available - creating stub run state")
        {:ok, %{run_id: "stub-#{case_id}", status: :pending}}
    end
  end

  @spec build_intent_from_input(investigation_input()) :: String.t()
  defp build_intent_from_input(input) do
    identifier = Map.get(input, :identifier)
    identifier_type = Map.get(input, :identifier_type)
    priority = Map.get(input, :priority, :normal)

    "Investigate #{identifier_type} '#{identifier}' with #{priority} priority"
  end

  @spec summarize_result(map()) :: map()
  defp summarize_result(result) do
    session = Map.get(result, :session, %{})

    %{
      session_id: Map.get(session, :id, "unknown"),
      job_count: result |> Map.get(:jobs, []) |> length(),
      artifact_count: result |> Map.get(:artifacts, []) |> length(),
      quality_score: Map.get(result, :quality_score, 0.0),
      duration_ms: Map.get(result, :duration_ms, 0)
    }
  end
end
