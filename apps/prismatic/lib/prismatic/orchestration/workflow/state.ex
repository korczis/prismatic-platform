# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestration.Workflow.State do
  @moduledoc """
  Workflow execution state management.

  Tracks runtime state for workflow executions including job states,
  outputs, errors, and execution metadata. Provides real-time status
  and supports state persistence for recovery.

  ## Workflow Run Lifecycle

  1. **Initialization** - Create WorkflowRun with :pending status
  2. **Start** - Transition to :running, record start time
  3. **Execution** - Update job states, collect outputs
  4. **Completion** - Finalize with :completed/:failed status
  5. **Recovery** - Restore from persisted state (optional)

  ## State Structure

  - **WorkflowRun**: Overall workflow execution context
  - **JobState**: Individual job execution state and output
  - **ExecutionPhase**: Current phase (:init, :osint, :analysis, :synthesis, :complete)

  ## Usage

      # Create new workflow run
      run = State.new_workflow_run("osint_investigation", "sess-123", %{target: "example.com"}) # REAL:DOCTEST_OK - documentation/test example

      # Start execution
      run = State.start_execution(run, execution_plan)

      # Update job state
      run = State.update_job_state(run, "dns_lookup", :running)

      # Record job output
      run = State.record_job_output(run, "dns_lookup", %{records: [...]})

      # Complete workflow
      run = State.complete_workflow(run)

  """

  alias Prismatic.Orchestration.Workflow.Scheduler

  require Logger

  @enforce_keys [:id, :workflow_name, :session_id, :status]
  defstruct [
    :id,
    :workflow_name,
    :session_id,
    :status,
    :started_at,
    :finished_at,
    :params,
    :job_states,
    :execution_plan,
    :current_phase,
    :error,
    :metadata
  ]

  @type status :: :pending | :running | :paused | :completed | :failed | :cancelled

  @type execution_phase ::
          :init | :osint_collection | :ir_analysis | :validation | :synthesis | :complete

  @type t :: %__MODULE__{
          id: String.t(),
          workflow_name: String.t(),
          session_id: String.t(),
          status: status(),
          started_at: DateTime.t() | nil,
          finished_at: DateTime.t() | nil,
          params: map(),
          job_states: %{String.t() => JobState.t()},
          execution_plan: Scheduler.execution_plan() | nil,
          current_phase: execution_phase() | nil,
          error: String.t() | nil,
          metadata: map()
        }

  defmodule JobState do
    @moduledoc """
    Individual job execution state.

    Tracks job lifecycle, output, errors, and timing information.
    """

    defstruct [
      :id,
      :status,
      :started_at,
      :finished_at,
      :output,
      :error,
      :retry_count,
      :agent_id,
      :metadata
    ]

    @type status :: :pending | :running | :completed | :failed | :skipped

    @type t :: %__MODULE__{
            id: String.t(),
            status: status(),
            started_at: DateTime.t() | nil,
            finished_at: DateTime.t() | nil,
            output: term() | nil,
            error: String.t() | nil,
            retry_count: non_neg_integer(),
            agent_id: String.t() | nil,
            metadata: map()
          }
  end

  @doc """
  Create new workflow run.

  Initializes WorkflowRun in :pending status with provided params.

  ## Example

      run = State.new_workflow_run("osint_investigation", "sess-abc", %{
        target: "example.com" # REAL:DOCTEST_OK - documentation/test example
      })

  """
  @spec new_workflow_run(String.t(), String.t(), map()) :: t()
  def new_workflow_run(workflow_name, session_id, params \\ %{}) do
    %__MODULE__{
      id: generate_run_id(),
      workflow_name: workflow_name,
      session_id: session_id,
      status: :pending,
      started_at: nil,
      finished_at: nil,
      params: params,
      job_states: %{},
      execution_plan: nil,
      current_phase: :init,
      error: nil,
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @doc """
  Start workflow execution.

  Transitions to :running status and initializes job states from execution plan.

  ## Example

      {:ok, plan} = Scheduler.create_execution_plan(workflow)
      run = State.start_execution(run, plan)

  """
  @spec start_execution(t(), Scheduler.execution_plan()) :: t()
  def start_execution(%__MODULE__{status: :pending} = run, execution_plan) do
    # Initialize job states from plan
    job_states =
      Enum.into(execution_plan.workflow.jobs, %{}, fn %{id: id, agent: agent} ->
        {id,
         %JobState{
           id: id,
           status: :pending,
           started_at: nil,
           finished_at: nil,
           output: nil,
           error: nil,
           retry_count: 0,
           agent_id: agent,
           metadata: %{}
         }}
      end)

    %{
      run
      | status: :running,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        job_states: job_states,
        execution_plan: execution_plan,
        current_phase: :osint_collection
    }
  end

  @doc """
  Update job state.

  Transitions job to new status and updates timestamps.

  ## Example

      run = State.update_job_state(run, "dns_lookup", :running)

  """
  @spec update_job_state(t(), String.t(), JobState.status()) :: t()
  def update_job_state(%__MODULE__{} = run, job_id, new_status) do
    case Map.get(run.job_states, job_id) do
      nil ->
        Logger.warning("Job #{job_id} not found in workflow run #{run.id}")
        run

      job_state ->
        updated_job_state = %{
          job_state
          | status: new_status,
            started_at:
              if(new_status == :running,
                do: DateTime.utc_now() |> DateTime.truncate(:second),
                else: job_state.started_at
              ),
            finished_at:
              if(new_status in [:completed, :failed, :skipped],
                do: DateTime.utc_now() |> DateTime.truncate(:second),
                else: nil
              )
        }

        updated_job_states = Map.put(run.job_states, job_id, updated_job_state)

        Logger.debug("Job #{job_id} transitioned to #{new_status}")

        %{run | job_states: updated_job_states}
    end
  end

  @doc """
  Record job output.

  Stores job execution output and marks job as completed.

  ## Example

      run = State.record_job_output(run, "dns_lookup", %{
        records: [%{type: "A", value: "1.2.3.4"}]
      })

  """
  @spec record_job_output(t(), String.t(), term()) :: t()
  def record_job_output(%__MODULE__{} = run, job_id, output) do
    case Map.get(run.job_states, job_id) do
      nil ->
        Logger.warning("Job #{job_id} not found in workflow run #{run.id}")
        run

      job_state ->
        updated_job_state = %{
          job_state
          | status: :completed,
            output: output,
            finished_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        updated_job_states = Map.put(run.job_states, job_id, updated_job_state)

        Logger.debug("Job #{job_id} output recorded: #{inspect(output, limit: 50)}")

        %{run | job_states: updated_job_states}
    end
  end

  @doc """
  Record job error.

  Stores job error and marks job as failed. Increments retry count.

  ## Example

      run = State.record_job_error(run, "whois_query", "Connection timeout")

  """
  @spec record_job_error(t(), String.t(), String.t()) :: t()
  def record_job_error(%__MODULE__{} = run, job_id, error) do
    case Map.get(run.job_states, job_id) do
      nil ->
        Logger.warning("Job #{job_id} not found in workflow run #{run.id}")
        run

      job_state ->
        updated_job_state = %{
          job_state
          | status: :failed,
            error: error,
            retry_count: job_state.retry_count + 1,
            finished_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        updated_job_states = Map.put(run.job_states, job_id, updated_job_state)

        Logger.error("Job #{job_id} failed (attempt #{updated_job_state.retry_count}): #{error}")

        %{run | job_states: updated_job_states}
    end
  end

  @doc """
  Update execution phase.

  Transitions workflow to new execution phase.

  ## Example

      run = State.update_phase(run, :ir_analysis)

  """
  @spec update_phase(t(), execution_phase()) :: t()
  def update_phase(%__MODULE__{} = run, new_phase) do
    Logger.info("Workflow #{run.id} transitioning to phase: #{new_phase}")

    %{run | current_phase: new_phase}
  end

  @doc """
  Complete workflow execution.

  Marks workflow as completed and records finish time.

  ## Example

      run = State.complete_workflow(run)

  """
  @spec complete_workflow(t()) :: t()
  def complete_workflow(%__MODULE__{status: :running} = run) do
    %{
      run
      | status: :completed,
        finished_at: DateTime.utc_now() |> DateTime.truncate(:second),
        current_phase: :complete
    }
  end

  @doc """
  Fail workflow execution.

  Marks workflow as failed with error message.

  ## Example

      run = State.fail_workflow(run, "Too many job failures")

  """
  @spec fail_workflow(t(), String.t()) :: t()
  def fail_workflow(%__MODULE__{} = run, error) do
    Logger.error("Workflow #{run.id} failed: #{error}")

    %{
      run
      | status: :failed,
        error: error,
        finished_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Cancel workflow execution.

  Marks workflow as cancelled.

  ## Example

      run = State.cancel_workflow(run)

  """
  @spec cancel_workflow(t()) :: t()
  def cancel_workflow(%__MODULE__{} = run) do
    Logger.info("Workflow #{run.id} cancelled")

    %{run | status: :cancelled, finished_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  @doc """
  Pause workflow execution.

  Transitions workflow from :running to :paused state. Running jobs are
  allowed to complete, but no new jobs will be started.

  ## Example

      run = State.pause_workflow(run)

  """
  @spec pause_workflow(t()) :: t()
  def pause_workflow(%__MODULE__{status: :running} = run) do
    Logger.info("Workflow #{run.id} paused")

    %{run | status: :paused}
  end

  @doc """
  Resume workflow execution.

  Transitions workflow from :paused back to :running state, allowing
  execution to continue where it left off.

  ## Example

      run = State.resume_workflow(run)

  """
  @spec resume_workflow(t()) :: t()
  def resume_workflow(%__MODULE__{status: :paused} = run) do
    Logger.info("Workflow #{run.id} resumed")

    %{run | status: :running}
  end

  @doc """
  Get workflow execution summary.

  Returns map with high-level execution statistics.

  ## Example

      summary = State.get_summary(run)
      # => %{
      #   duration_ms: 45_000,
      #   jobs_completed: 7,
      #   jobs_failed: 0,
      #   jobs_skipped: 0,
      #   ...
      # }

  """
  @spec get_summary(t()) :: map()
  def get_summary(%__MODULE__{} = run) do
    duration_ms =
      if run.started_at != nil and run.finished_at != nil do
        DateTime.diff(run.finished_at, run.started_at, :millisecond)
      else
        nil
      end

    job_counts =
      Enum.reduce(run.job_states, %{}, fn {_id, job_state}, acc ->
        Map.update(acc, job_state.status, 1, &(&1 + 1))
      end)

    %{
      run_id: run.id,
      workflow_name: run.workflow_name,
      session_id: run.session_id,
      status: run.status,
      current_phase: run.current_phase,
      duration_ms: duration_ms,
      jobs_completed: Map.get(job_counts, :completed, 0),
      jobs_failed: Map.get(job_counts, :failed, 0),
      jobs_skipped: Map.get(job_counts, :skipped, 0),
      jobs_running: Map.get(job_counts, :running, 0),
      jobs_pending: Map.get(job_counts, :pending, 0),
      error: run.error
    }
  end

  @doc """
  Get job output by ID.

  Returns job output if available, nil otherwise.

  ## Example

      output = State.get_job_output(run, "dns_lookup")
      # => %{records: [...]}

  """
  @spec get_job_output(t(), String.t()) :: term() | nil
  def get_job_output(%__MODULE__{} = run, job_id) do
    case Map.get(run.job_states, job_id) do
      nil -> nil
      job_state -> job_state.output
    end
  end

  @doc """
  Check if job should be retried.

  Returns true if job failed but retry count < max_attempts.

  ## Example

      should_retry = State.should_retry_job?(run, "whois_query", max_attempts: 3)

  """
  @spec should_retry_job?(t(), String.t(), keyword()) :: boolean()
  def should_retry_job?(%__MODULE__{} = run, job_id, opts \\ []) do
    max_attempts = Keyword.get(opts, :max_attempts, 1)

    case Map.get(run.job_states, job_id) do
      nil -> false
      %JobState{status: :failed, retry_count: count} -> count < max_attempts
      _ -> false
    end
  end

  @doc """
  Get job definition from execution plan.

  Returns the job definition for the given job_id, or nil if not found.
  Job definition includes agent assignment and other job metadata.

  ## Example

      job_def = State.get_job_definition(run, "whois_query")
      agent = Map.get(job_def, :agent, "unknown")

  """
  @spec get_job_definition(t(), String.t()) :: map() | nil
  def get_job_definition(%__MODULE__{execution_plan: nil}, _job_id), do: nil

  def get_job_definition(%__MODULE__{execution_plan: plan} = _run, job_id) do
    case plan.workflow.jobs do
      jobs when is_list(jobs) ->
        Enum.find(jobs, fn job -> job.id == job_id end)

      _ ->
        nil
    end
  end

  @doc """
  Get job retry count.

  Returns the retry count for a specific job.

  ## Example

      retry_count = State.get_job_retry_count(run, "whois_query")

  """
  @spec get_job_retry_count(t(), String.t()) :: integer()
  def get_job_retry_count(%__MODULE__{} = run, job_id) do
    case Map.get(run.job_states, job_id) do
      nil -> 0
      job_state -> job_state.retry_count
    end
  end

  @doc """
  Increment job retry count.

  Increments the retry count for a specific job without changing its status.

  ## Example

      run = State.increment_job_retry_count(run, "whois_query")

  """
  @spec increment_job_retry_count(t(), String.t()) :: t()
  def increment_job_retry_count(%__MODULE__{} = run, job_id) do
    case Map.get(run.job_states, job_id) do
      nil ->
        Logger.warning("Job #{job_id} not found in workflow run #{run.id}")
        run

      job_state ->
        updated_job_state = %{job_state | retry_count: job_state.retry_count + 1}
        updated_job_states = Map.put(run.job_states, job_id, updated_job_state)
        %{run | job_states: updated_job_states}
    end
  end

  # Private Functions

  defp generate_run_id do
    "run-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end
end
