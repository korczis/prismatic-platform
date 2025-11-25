defmodule Prismatic.Orchestration.IRExecutor do
  @moduledoc """
  Canonical IR/PVM job execution for orchestration pipeline.

  This is the ONLY entry point for IR/PVM execution in the platform.
  All IR/PVM jobs MUST go through this module to ensure:

  - Consistent job lifecycle management
  - Proper artifact creation and tracking
  - Integration with SessionContext.IRBridge
  - Telemetry and audit trail
  - Error handling and recovery

  ## Invariants Enforced

  1. Job MUST have `kind: :ir_eval`
  2. Job MUST be in `:running` status (not :queued, :completed, :failed)
  3. Session context MUST exist for the job's session_id
  4. All IR outputs MUST be captured as orchestration Artifacts
  5. Job status MUST be updated atomically after execution
  6. IR state MUST be persisted via SessionContext.IRBridge

  ## Architecture

  ```
  ExecutionEngine → IRExecutor → OrchestrationAdapter → IRBridge → PVM
                                                             ↓
                                                       Artifacts
  ```

  ## Example Usage

      # Enqueue IR/PVM job
      {:ok, job} = Job.enqueue("sess-123", :ir_eval, %{
        graph_id: "graph-456",
        analysis_type: :osint_reasoning,
        depth: 3
      })

      # Start job execution
      {:ok, running_job} = Job.start(job)

      # Execute IR/PVM (ONLY through this module)
      {:ok, completed_job, artifacts} = IRExecutor.execute_ir_job(running_job)

      # Artifacts created:
      # - IR graph snapshot
      # - Execution traces
      # - Analysis results
      # - Confidence scores

  ## Relationship to Other Modules

  - `OrchestrationAdapter.execute_ir_job/2` - Delegates actual execution
  - `SessionContext.IRBridge` - Persists IR state and execution traces
  - `Job` - Lifecycle management (enqueue, start, complete, fail)
  - `Artifact` - Output capture and indexing
  - `PrismaticIRPVM` - Actual PVM execution (umbrella app)

  """

  require Logger

  alias Prismatic.Orchestration.{Job, Artifact, OrchestrationAdapter}
  alias Prismatic.SessionContext

  @doc """
  Execute IR/PVM job with canonical orchestration integration.

  This is the ONLY function that should be called to execute IR/PVM jobs.
  Enforces strict invariants and provides comprehensive error handling.

  ## Parameters

  - `job` - Job struct with `kind: :ir_eval` and `status: :running`
  - `context` - Optional execution context map (default: %{})

  ## Returns

  - `{:ok, completed_job, artifacts}` on successful execution
  - `{:error, reason}` on failure

  ## Invariants Enforced

  - Job kind MUST be `:ir_eval`
  - Job status MUST be `:running`
  - Session context MUST exist
  - Artifacts MUST be created for all outputs
  - Job status MUST be updated atomically

  ## Example

      {:ok, job, artifacts} = IRExecutor.execute_ir_job(running_job, %{
        timeout: 30_000,
        max_depth: 5
      })

  """
  @spec execute_ir_job(Job.t(), map()) :: {:ok, Job.t(), [Artifact.t()]} | {:error, term()}
  def execute_ir_job(job, context \\ %{})

  def execute_ir_job(%Job{kind: :ir_eval, status: :running} = job, context) do
    Logger.info("🎯 Executing IR/PVM job #{job.id} via canonical IRExecutor")

    # Enforce: Session context MUST exist
    case validate_session_context(job.session_id) do
      :ok ->
        # Delegate to OrchestrationAdapter with strict invariants
        case OrchestrationAdapter.execute_ir_job(job, context) do
          {:ok, completed_job, artifacts} ->
            Logger.info("✅ IR/PVM job #{job.id} completed successfully")
            Logger.info("   Status: #{completed_job.status}")
            Logger.info("   Artifacts: #{length(artifacts)}")
            {:ok, completed_job, artifacts}

          {:error, failed_job} when is_struct(failed_job, Job) ->
            Logger.error("❌ IR/PVM job #{job.id} failed: #{inspect(failed_job.error)}")
            {:error, failed_job}

          {:error, reason} = error ->
            Logger.error("❌ IR/PVM job #{job.id} failed: #{inspect(reason)}")
            error
        end

      {:error, :session_not_found} = error ->
        Logger.error(
          "❌ Cannot execute IR/PVM job #{job.id}: session not found (session_id: #{job.session_id})"
        )

        error
    end
  end

  # Enforce: Job kind MUST be :ir_eval
  def execute_ir_job(%Job{kind: kind}, _context) do
    Logger.error("❌ Invalid job kind for IR/PVM execution: #{kind} (expected: :ir_eval)")
    {:error, {:invalid_job_kind, kind, expected: :ir_eval}}
  end

  # Enforce: Job status MUST be :running
  def execute_ir_job(%Job{status: status}, _context) do
    Logger.error("❌ Invalid job status for IR/PVM execution: #{status} (expected: :running)")
    {:error, {:invalid_job_status, status, expected: :running}}
  end

  @doc """
  Validate that IR/PVM job can be executed.

  Checks all preconditions before execution.

  ## Examples

      iex> IRExecutor.validate_ir_job(job)
      :ok

      iex> IRExecutor.validate_ir_job(invalid_job)
      {:error, :invalid_job_kind}

  """
  @spec validate_ir_job(Job.t()) :: :ok | {:error, term()}
  def validate_ir_job(%Job{kind: :ir_eval, status: :running, session_id: session_id})
      when is_binary(session_id) do
    validate_session_context(session_id)
  end

  def validate_ir_job(%Job{kind: kind}) when kind != :ir_eval do
    {:error, :invalid_job_kind}
  end

  def validate_ir_job(%Job{status: status}) when status != :running do
    {:error, :invalid_job_status}
  end

  def validate_ir_job(%Job{session_id: session_id})
      when is_nil(session_id) or session_id == "" do
    {:error, :invalid_session_id}
  end

  @doc """
  Estimate IR/PVM job duration based on spec.

  Provides rough estimate for resource planning.

  ## Examples

      iex> IRExecutor.estimate_duration(%{depth: 3, graph_size: 100})
      {:ok, 5000}  # 5 seconds

  """
  @spec estimate_duration(map()) :: {:ok, non_neg_integer()} | {:error, term()}
  def estimate_duration(job_spec) when is_map(job_spec) do
    # Simple heuristic: 1 second base + 100ms per depth level + 10ms per graph node
    base_ms = 1000
    depth_ms = Map.get(job_spec, :depth, 1) * 100
    graph_size = Map.get(job_spec, :graph_size, 10)
    graph_ms = graph_size * 10

    total_ms = base_ms + depth_ms + graph_ms

    Logger.debug(
      "Estimated IR/PVM duration: #{total_ms}ms (depth: #{Map.get(job_spec, :depth)}, graph_size: #{graph_size})"
    )

    {:ok, total_ms}
  end

  # Private Functions

  @spec validate_session_context(String.t()) :: :ok | {:error, :session_not_found}
  defp validate_session_context(session_id) when is_binary(session_id) do
    case SessionContext.Store.load_session(session_id) do
      {:ok, _session_context} ->
        :ok

      {:error, :not_found} ->
        {:error, :session_not_found}
    end
  end
end
