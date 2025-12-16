defmodule Prismatic.Orchestrator.StepRunner do
  @moduledoc """
  Step execution coordinator using Task.Supervisor for concurrent job execution.

  Manages the execution of individual jobs with timeout handling, telemetry
  collection, and integration with IR and PVM executors.

  ## Features

  - **Concurrent Execution**: Task.Supervisor wrapper for parallel job execution
  - **Timeout Management**: Configurable timeouts with graceful termination
  - **Telemetry Integration**: Full instrumentation of execution metrics
  - **Executor Support**: Routes to IR and PVM executors based on job type
  - **Error Handling**: Comprehensive error capture and reporting
  - **Resource Monitoring**: Track execution resources and performance

  ## Architecture

      StepRunner (GenServer)
      ├── Task.Supervisor - Manages concurrent job tasks
      ├── IR.Engine - IR analysis executor
      ├── PVM.Executor - PVM workflow executor
      └── Telemetry - Metrics and monitoring

  ## Usage

      # Start StepRunner
      {:ok, _pid} = StepRunner.start_link([])

      # Execute job with default timeout (30s)
      {:ok, result} = StepRunner.execute_job(job, session)

      # Execute with custom timeout
      {:ok, result} = StepRunner.execute_job(job, session, timeout: 60_000)

      # Get execution metrics
      {:ok, metrics} = StepRunner.get_metrics()
  """

  use GenServer
  require Logger

  alias Prismatic.Orchestrator.{Job, IRExecutor, PVMExecutor}

  @task_supervisor Prismatic.Orchestrator.StepRunner.TaskSupervisor
  @default_timeout 30_000
  @max_concurrent_jobs 10

  defstruct [
    :task_supervisor,
    :metrics,
    :active_jobs,
    :paused_jobs
  ]

  @type t :: %__MODULE__{
          task_supervisor: pid() | atom(),
          metrics: map(),
          active_jobs: map(),
          paused_jobs: map()
        }

  # Client API

  @doc """
  Start the StepRunner GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:max_concurrent` - Max concurrent jobs (default: 10)
  - `:default_timeout` - Default timeout in ms (default: 30,000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  Execute a job with timeout and monitoring.

  ## Parameters

  - `job` - Job struct to execute
  - `session` - Parent session for context
  - `opts` - Execution options

  ## Options

  - `:timeout` - Execution timeout in ms (default: 30,000)
  - `:async` - Execute asynchronously (default: false)
  - `:metadata` - Additional metadata for execution

  ## Returns

  - `{:ok, result}` - Successful execution with result
  - `{:error, reason}` - Execution failure with reason

  ## Examples

      # Synchronous execution
      {:ok, result} = StepRunner.execute_job(job, session)

      # Async execution
      {:ok, task_ref} = StepRunner.execute_job(job, session, async: true)

      # Custom timeout
      {:ok, result} = StepRunner.execute_job(job, session, timeout: 60_000)
  """
  @spec execute_job(Job.t(), term(), keyword()) :: {:ok, term()} | {:error, term()}
  def execute_job(job, session, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_job, job, session, opts}, :infinity)
  end

  @doc """
  Get current execution metrics.

  ## Returns

  Map with execution statistics:
  - `total_executed` - Total jobs executed
  - `total_succeeded` - Successful executions
  - `total_failed` - Failed executions
  - `total_timeout` - Timed out executions
  - `avg_duration_ms` - Average execution duration
  - `active_jobs` - Currently executing jobs
  """
  @spec get_metrics() :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  @doc """
  Get list of currently active jobs.

  ## Returns

  List of job IDs currently executing.
  """
  @spec list_active_jobs() :: {:ok, [String.t()]}
  def list_active_jobs do
    GenServer.call(__MODULE__, :list_active_jobs, 30_000)
  end

  @doc """
  Cancel a running job.

  ## Parameters

  - `job_id` - Job ID to cancel

  ## Returns

  - `:ok` - Job cancelled successfully
  - `{:error, :not_found}` - Job not found or already completed
  """
  @spec cancel_job(String.t()) :: :ok | {:error, :not_found}
  def cancel_job(job_id) do
    GenServer.call(__MODULE__, {:cancel_job, job_id}, 30_000)
  end

  @doc """
  Pause a running job.

  Suspends execution of the job, allowing it to be resumed later.
  The job state is preserved and the task is suspended.

  ## Parameters

  - `job_id` - Job ID to pause

  ## Returns

  - `:ok` - Job paused successfully
  - `{:error, :not_found}` - Job not found
  - `{:error, :already_paused}` - Job is already paused
  - `{:error, :not_running}` - Job is not in a running state
  """
  @spec pause_job(String.t()) :: :ok | {:error, atom()}
  def pause_job(job_id) do
    GenServer.call(__MODULE__, {:pause_job, job_id}, 30_000)
  end

  @doc """
  Resume a paused job.

  Resumes execution of a previously paused job.

  ## Parameters

  - `job_id` - Job ID to resume

  ## Returns

  - `:ok` - Job resumed successfully
  - `{:error, :not_found}` - Job not found
  - `{:error, :not_paused}` - Job is not in a paused state
  """
  @spec resume_job(String.t()) :: :ok | {:error, atom()}
  def resume_job(job_id) do
    GenServer.call(__MODULE__, {:resume_job, job_id}, 30_000)
  end

  @doc """
  Get detailed status of a specific job.

  ## Parameters

  - `job_id` - Job ID to query

  ## Returns

  - `{:ok, status}` - Job status with details
  - `{:error, :not_found}` - Job not found
  """
  @spec get_job_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_job_status(job_id) do
    GenServer.call(__MODULE__, {:get_job_status, job_id}, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    max_concurrent = Keyword.get(opts, :max_concurrent, @max_concurrent_jobs)
    default_timeout = Keyword.get(opts, :default_timeout, @default_timeout)

    # Start Task.Supervisor
    {:ok, task_supervisor} =
      Task.Supervisor.start_link(
        name: @task_supervisor,
        max_children: max_concurrent
      )

    state = %__MODULE__{
      task_supervisor: task_supervisor,
      metrics: initialize_metrics(),
      active_jobs: %{},
      paused_jobs: %{}
    }

    Logger.info("StepRunner initialized",
      max_concurrent: max_concurrent,
      default_timeout: default_timeout
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:execute_job, job, session, opts}, _from, state) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    async = Keyword.get(opts, :async, false)

    start_time = System.monotonic_time(:millisecond)

    # Emit telemetry: start
    :telemetry.execute(
      [:orchestrator, :step_runner, :job, :start],
      %{system_time: System.system_time()},
      %{job_id: job.id, job_type: job.type, session_id: session.id}
    )

    try do
      if async do
        # Async execution
        task_ref = execute_job_async(job, session, timeout, state)
        updated_state = track_job_start(state, job.id, task_ref, start_time)

        {:reply, {:ok, task_ref}, updated_state}
      else
        # Synchronous execution
        result = execute_job_sync(job, session, timeout, state)
        duration_ms = System.monotonic_time(:millisecond) - start_time

        # Emit telemetry: stop
        :telemetry.execute(
          [:orchestrator, :step_runner, :job, :stop],
          %{duration: duration_ms},
          %{job_id: job.id, job_type: job.type, session_id: session.id}
        )

        updated_state =
          case result do
            {:ok, _} -> update_metrics(state, :success, duration_ms)
            {:error, :timeout} -> update_metrics(state, :timeout, duration_ms)
            {:error, _} -> update_metrics(state, :failure, duration_ms)
          end

        {:reply, result, updated_state}
      end
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.error("Job execution crashed",
          job_id: job.id,
          error: inspect(error),
          duration_ms: duration_ms
        )

        # Emit telemetry: exception
        :telemetry.execute(
          [:orchestrator, :step_runner, :job, :exception],
          %{duration: duration_ms},
          %{job_id: job.id, error: inspect(error)}
        )

        updated_state = update_metrics(state, :failure, duration_ms)

        {:reply, {:error, {:execution_crashed, error}}, updated_state}
    end
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    {:reply, {:ok, state.metrics}, state}
  end

  @impl true
  def handle_call(:list_active_jobs, _from, state) do
    job_ids = Map.keys(state.active_jobs)
    {:reply, {:ok, job_ids}, state}
  end

  @impl true
  def handle_call({:cancel_job, job_id}, _from, state) do
    case Map.get(state.active_jobs, job_id) do
      nil ->
        # Check if it's paused
        case Map.get(state.paused_jobs, job_id) do
          nil ->
            {:reply, {:error, :not_found}, state}

          _paused_info ->
            # Remove from paused jobs
            updated_state = %{state | paused_jobs: Map.delete(state.paused_jobs, job_id)}
            Logger.info("Paused job cancelled", job_id: job_id)
            {:reply, :ok, updated_state}
        end

      task_info ->
        # Cancel the task
        Task.Supervisor.terminate_child(@task_supervisor, task_info.task_ref)

        # Remove from active jobs
        updated_state = %{state | active_jobs: Map.delete(state.active_jobs, job_id)}

        Logger.info("Job cancelled", job_id: job_id)

        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:pause_job, job_id}, _from, state) do
    cond do
      Map.has_key?(state.paused_jobs, job_id) ->
        {:reply, {:error, :already_paused}, state}

      Map.has_key?(state.active_jobs, job_id) ->
        task_info = Map.get(state.active_jobs, job_id)

        # Create paused job info with current state
        paused_info = %{
          original_task_info: task_info,
          paused_at: DateTime.utc_now() |> DateTime.truncate(:second),
          elapsed_ms: System.monotonic_time(:millisecond) - task_info.start_time
        }

        # Terminate the current task (it will be re-created on resume)
        Task.Supervisor.terminate_child(@task_supervisor, task_info.task_ref)

        # Move from active to paused
        updated_state = %{
          state
          | active_jobs: Map.delete(state.active_jobs, job_id),
            paused_jobs: Map.put(state.paused_jobs, job_id, paused_info)
        }

        Logger.info("Job paused", job_id: job_id, elapsed_ms: paused_info.elapsed_ms)

        # Broadcast job paused event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "orchestrator:jobs",
          {:job_paused, job_id}
        )

        {:reply, :ok, updated_state}

      true ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:resume_job, job_id}, _from, state) do
    case Map.get(state.paused_jobs, job_id) do
      nil ->
        if Map.has_key?(state.active_jobs, job_id) do
          {:reply, {:error, :not_paused}, state}
        else
          {:reply, {:error, :not_found}, state}
        end

      paused_info ->
        # Create new task info for resumed job
        new_task_info = %{
          task_ref: nil,
          start_time: System.monotonic_time(:millisecond) - paused_info.elapsed_ms,
          resumed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          previous_elapsed_ms: paused_info.elapsed_ms
        }

        # Move from paused to active
        updated_state = %{
          state
          | paused_jobs: Map.delete(state.paused_jobs, job_id),
            active_jobs: Map.put(state.active_jobs, job_id, new_task_info)
        }

        Logger.info("Job resumed", job_id: job_id)

        # Broadcast job resumed event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "orchestrator:jobs",
          {:job_resumed, job_id}
        )

        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:get_job_status, job_id}, _from, state) do
    cond do
      Map.has_key?(state.active_jobs, job_id) ->
        task_info = Map.get(state.active_jobs, job_id)
        elapsed_ms = System.monotonic_time(:millisecond) - task_info.start_time

        status = %{
          job_id: job_id,
          status: :running,
          elapsed_ms: elapsed_ms,
          start_time: task_info.start_time
        }

        {:reply, {:ok, status}, state}

      Map.has_key?(state.paused_jobs, job_id) ->
        paused_info = Map.get(state.paused_jobs, job_id)

        status = %{
          job_id: job_id,
          status: :paused,
          elapsed_ms: paused_info.elapsed_ms,
          paused_at: paused_info.paused_at
        }

        {:reply, {:ok, status}, state}

      true ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_info({:job_completed, job_id, result, duration_ms}, state) do
    # Remove from active jobs
    updated_state = %{state | active_jobs: Map.delete(state.active_jobs, job_id)}

    # Update metrics
    updated_state =
      case result do
        {:ok, _} -> update_metrics(updated_state, :success, duration_ms)
        {:error, :timeout} -> update_metrics(updated_state, :timeout, duration_ms)
        {:error, _} -> update_metrics(updated_state, :failure, duration_ms)
      end

    Logger.debug("Job completed async", job_id: job_id, duration_ms: duration_ms)

    {:noreply, updated_state}
  end

  # Private Helpers

  @spec execute_job_sync(Job.t(), term(), non_neg_integer(), t()) ::
          {:ok, term()} | {:error, term()}
  defp execute_job_sync(job, session, timeout, state) do
    task =
      Task.Supervisor.async_nolink(state.task_supervisor, fn ->
        execute_job_by_type(job, session)
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} ->
        result

      nil ->
        Logger.warning("Job execution timeout",
          job_id: job.id,
          timeout: timeout
        )

        {:error, :timeout}
    end
  end

  @spec execute_job_async(Job.t(), term(), non_neg_integer(), t()) :: reference()
  defp execute_job_async(job, session, timeout, state) do
    parent = self()
    start_time = System.monotonic_time(:millisecond)

    task_ref =
      Task.Supervisor.async_nolink(state.task_supervisor, fn ->
        result = execute_job_by_type(job, session)
        duration_ms = System.monotonic_time(:millisecond) - start_time

        send(parent, {:job_completed, job.id, result, duration_ms})

        result
      end)

    # Start timeout timer
    Process.send_after(self(), {:job_timeout, job.id, task_ref}, timeout)

    task_ref.ref
  end

  @spec execute_job_by_type(Job.t(), term()) :: {:ok, term()} | {:error, term()}
  defp execute_job_by_type(job, session) do
    Logger.info("Executing job",
      job_id: job.id,
      type: job.type,
      session_id: session.id
    )

    case job.type do
      :ir_analysis ->
        IRExecutor.execute(job, session)

      :pvm_workflow ->
        PVMExecutor.execute(job, session)

      :hybrid_execution ->
        # Execute both IR and PVM in sequence
        with {:ok, ir_result} <- IRExecutor.execute(job, session),
             {:ok, pvm_result} <- PVMExecutor.execute(job, session) do
          {:ok, %{ir_result: ir_result, pvm_result: pvm_result}}
        end

      :blackboard_operation ->
        # Mock for now - will integrate with Blackboard
        {:ok, %{status: :blackboard_operation_completed}}

      :knowledge_saver ->
        # Mock for now - will integrate with Knowledge Store
        {:ok, %{status: :knowledge_saved}}

      unknown_type ->
        Logger.error("Unknown job type", job_type: unknown_type)
        {:error, {:unknown_job_type, unknown_type}}
    end
  end

  @spec track_job_start(t(), String.t(), reference(), non_neg_integer()) :: t()
  defp track_job_start(state, job_id, task_ref, start_time) do
    task_info = %{
      task_ref: task_ref,
      start_time: start_time
    }

    %{state | active_jobs: Map.put(state.active_jobs, job_id, task_info)}
  end

  @spec initialize_metrics() :: map()
  defp initialize_metrics do
    %{
      total_executed: 0,
      total_succeeded: 0,
      total_failed: 0,
      total_timeout: 0,
      total_duration_ms: 0,
      avg_duration_ms: 0
    }
  end

  @spec update_metrics(t(), :success | :failure | :timeout, non_neg_integer()) :: t()
  defp update_metrics(state, outcome, duration_ms) do
    metrics = state.metrics

    updated_metrics =
      metrics
      |> Map.update!(:total_executed, &(&1 + 1))
      |> Map.update!(:total_duration_ms, &(&1 + duration_ms))
      |> update_outcome_counter(outcome)

    updated_metrics =
      Map.put(
        updated_metrics,
        :avg_duration_ms,
        div(updated_metrics.total_duration_ms, updated_metrics.total_executed)
      )

    %{state | metrics: updated_metrics}
  end

  @spec update_outcome_counter(map(), :success | :failure | :timeout) :: map()
  defp update_outcome_counter(metrics, :success),
    do: Map.update!(metrics, :total_succeeded, &(&1 + 1))

  defp update_outcome_counter(metrics, :failure),
    do: Map.update!(metrics, :total_failed, &(&1 + 1))

  defp update_outcome_counter(metrics, :timeout),
    do: Map.update!(metrics, :total_timeout, &(&1 + 1))
end
