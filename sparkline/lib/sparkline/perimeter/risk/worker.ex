defmodule Sparkline.Perimeter.Risk.Worker do
  @moduledoc """
  Individual worker process for risk assessment tasks.

  Each worker maintains its own state and queue, executing tasks
  in isolation with proper error handling and metrics tracking.
  """

  use GenServer
  require Logger

  defstruct [
    :name,
    :pool,
    :current_task,
    :task_queue,
    :metrics,
    :status
  ]

  # Client API

  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: {:via, Registry, {Registry.RiskWorkers, name}})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    state = %__MODULE__{
      name: Keyword.fetch!(opts, :name),
      pool: Keyword.get(opts, :pool),
      current_task: nil,
      task_queue: :queue.new(),
      metrics: %{
        tasks_completed: 0,
        tasks_failed: 0,
        total_execution_time: 0
      },
      status: :idle
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:execute, fun}, from, state) do
    # Add task to queue
    updated_queue = :queue.in({fun, from}, state.task_queue)
    new_state = %{state | task_queue: updated_queue}

    # Process queue if idle
    if state.status == :idle do
      process_next_task(new_state)
    else
      {:noreply, new_state}
    end
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_load, _from, state) do
    load = :queue.len(state.task_queue) + if(state.status == :busy, do: 1, else: 0)
    {:reply, load, state}
  end

  @impl true
  def handle_call(:is_busy?, _from, state) do
    {:reply, state.status == :busy, state}
  end

  @impl true
  def handle_call(:queue_length, _from, state) do
    {:reply, :queue.len(state.task_queue), state}
  end

  @impl true
  def handle_info({:task_complete, result}, state) do
    # Update metrics
    new_metrics = %{
      state.metrics |
      tasks_completed: state.metrics.tasks_completed + 1
    }

    # Send result to caller
    if state.current_task do
      GenServer.reply(state.current_task, result)
    end

    # Process next task
    new_state = %{state |
      current_task: nil,
      status: :idle,
      metrics: new_metrics
    }

    process_next_task(new_state)
  end

  @impl true
  def handle_info({:task_failed, error}, state) do
    # Update metrics
    new_metrics = %{
      state.metrics |
      tasks_failed: state.metrics.tasks_failed + 1
    }

    # Send error to caller
    if state.current_task do
      GenServer.reply(state.current_task, {:error, error})
    end

    # Process next task
    new_state = %{state |
      current_task: nil,
      status: :idle,
      metrics: new_metrics
    }

    process_next_task(new_state)
  end

  # Private functions

  defp process_next_task(state) do
    case :queue.out(state.task_queue) do
      {{:value, {fun, from}}, new_queue} ->
        # Execute task asynchronously
        worker_pid = self()
        Task.start_link(fn ->
          try do
            result = fun.()
            send(worker_pid, {:task_complete, {:ok, result}})
          catch
            kind, reason ->
              send(worker_pid, {:task_failed, {kind, reason}})
          end
        end)

        {:noreply, %{state |
          task_queue: new_queue,
          current_task: from,
          status: :busy
        }}

      {:empty, _} ->
        {:noreply, %{state | status: :idle}}
    end
  end
end