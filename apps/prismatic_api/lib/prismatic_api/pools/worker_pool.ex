defmodule PrismaticApi.Pools.WorkerPool do
  @moduledoc """
  Background job processing pool for expensive API operations.

  Provides a configurable pool of worker processes for:
  - Async endpoint discovery and scanning
  - Background cache warming
  - Periodic maintenance tasks
  - Rate-limited external calls

  ## Architecture

  Uses a pool of Task.Supervisor children with configurable size:

  ```
  WorkerPool (GenServer)
        |
        +---> Task.Supervisor
                  |
                  +---> Worker 1
                  +---> Worker 2
                  +---> Worker N (configurable)
  ```

  ## Configuration

  ```elixir
  config :prismatic_api, PrismaticApi.Pools.WorkerPool,
    size: 10,               # Number of worker processes
    max_overflow: 5,        # Additional workers under load
    checkout_timeout: 5000, # Timeout for getting a worker
    max_queue_size: 100     # Max pending jobs before rejection
  ```

  ## Usage

  ```elixir
  # Execute async work
  {:ok, result} = WorkerPool.async(fn -> expensive_operation() end)

  # Execute with timeout
  {:ok, result} = WorkerPool.async(fn -> slow_operation() end, timeout: 30_000)

  # Fire and forget
  :ok = WorkerPool.cast(fn -> background_task() end)
  ```

  ## Telemetry Events

  - `[:prismatic_api, :worker_pool, :execute, :start]` - Job started
  - `[:prismatic_api, :worker_pool, :execute, :stop]` - Job completed
  - `[:prismatic_api, :worker_pool, :execute, :exception]` - Job failed
  - `[:prismatic_api, :worker_pool, :queue, :overflow]` - Queue overflow
  """

  use GenServer

  require Logger

  @type work_fn :: (-> term())
  @type async_opts :: [timeout: non_neg_integer(), priority: :high | :normal | :low]

  # Client API

  @doc """
  Starts the WorkerPool GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Executes a function asynchronously and waits for the result.

  Returns `{:ok, result}` on success, `{:error, reason}` on failure.

  ## Options

  - `:timeout` - Maximum time to wait (default: 5000ms)
  - `:priority` - Job priority: `:high`, `:normal`, `:low` (default: `:normal`)
  """
  @spec async(work_fn(), async_opts()) :: {:ok, term()} | {:error, term()}
  def async(fun, opts \\ []) when is_function(fun, 0) do
    timeout = Keyword.get(opts, :timeout, 5_000)

    try do
      # GenServer uses deferred reply pattern - it will reply with the result
      # when the task completes via handle_info
      GenServer.call(__MODULE__, {:async, fun, opts}, timeout + 1_000)
    catch
      :exit, {:timeout, _} ->
        {:error, :timeout}

      :exit, reason ->
        {:error, {:exit, reason}}
    end
  end

  @doc """
  Executes a function asynchronously without waiting for result.

  Use for fire-and-forget background tasks.
  """
  @spec cast(work_fn(), keyword()) :: :ok | {:error, :queue_full}
  def cast(fun, opts \\ []) when is_function(fun, 0) do
    GenServer.call(__MODULE__, {:cast, fun, opts}, 15_000)
  end

  @doc """
  Returns the current pool statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  @doc """
  Returns true if the pool has available workers.
  """
  @spec available?() :: boolean()
  def available? do
    case stats() do
      %{available: available} when available > 0 -> true
      _ -> false
    end
  end

  @doc """
  Drains the pool, waiting for all current jobs to complete.

  Used during graceful shutdown.
  """
  @spec drain(timeout :: non_neg_integer()) :: :ok | {:error, :timeout}
  def drain(timeout \\ 30_000) do
    GenServer.call(__MODULE__, {:drain, timeout}, timeout + 1_000)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    config = %{
      size: Keyword.get(opts, :size, 10),
      max_overflow: Keyword.get(opts, :max_overflow, 5),
      checkout_timeout: Keyword.get(opts, :checkout_timeout, 5_000),
      max_queue_size: Keyword.get(opts, :max_queue_size, 100)
    }

    # Start the Task.Supervisor
    {:ok, task_sup} = Task.Supervisor.start_link(name: PrismaticApi.Pools.WorkerTaskSupervisor)

    state = %{
      config: config,
      task_supervisor: task_sup,
      active_tasks: %{},
      queue: :queue.new(),
      stats: %{
        total_executed: 0,
        total_succeeded: 0,
        total_failed: 0,
        total_timeouts: 0,
        total_rejected: 0,
        current_active: 0,
        current_queue_size: 0,
        peak_active: 0,
        peak_queue_size: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:async, fun, opts}, from, state) do
    if can_accept_work?(state) do
      task = start_task(fun, opts, state)
      active_tasks = Map.put(state.active_tasks, task.ref, {from, task, System.monotonic_time()})

      new_stats = update_stats(state.stats, :task_started)

      {:noreply, %{state | active_tasks: active_tasks, stats: new_stats}}
    else
      # Try to queue the work
      if queue_size(state) < state.config.max_queue_size do
        queue = :queue.in({:async, fun, opts, from}, state.queue)
        new_stats = update_stats(state.stats, :queued)
        {:noreply, %{state | queue: queue, stats: new_stats}}
      else
        emit_queue_overflow()
        new_stats = update_stats(state.stats, :rejected)
        {:reply, {:error, :queue_full}, %{state | stats: new_stats}}
      end
    end
  end

  @impl true
  def handle_call({:cast, fun, opts}, _from, state) do
    if can_accept_work?(state) do
      task = start_task(fun, opts, state)
      active_tasks = Map.put(state.active_tasks, task.ref, {:cast, task, System.monotonic_time()})
      new_stats = update_stats(state.stats, :task_started)

      {:reply, :ok, %{state | active_tasks: active_tasks, stats: new_stats}}
    else
      if queue_size(state) < state.config.max_queue_size do
        queue = :queue.in({:cast, fun, opts}, state.queue)
        new_stats = update_stats(state.stats, :queued)
        {:reply, :ok, %{state | queue: queue, stats: new_stats}}
      else
        emit_queue_overflow()
        new_stats = update_stats(state.stats, :rejected)
        {:reply, {:error, :queue_full}, %{state | stats: new_stats}}
      end
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      state.stats
      |> Map.put(:current_active, map_size(state.active_tasks))
      |> Map.put(:current_queue_size, queue_size(state))
      |> Map.put(:pool_size, state.config.size)
      |> Map.put(:max_overflow, state.config.max_overflow)
      |> Map.put(
        :available,
        max(0, state.config.size + state.config.max_overflow - map_size(state.active_tasks))
      )

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:drain, timeout}, _from, state) do
    # Wait for all active tasks to complete
    deadline = System.monotonic_time(:millisecond) + timeout

    case drain_loop(state, deadline) do
      {:ok, new_state} -> {:reply, :ok, new_state}
      {:error, :timeout} -> {:reply, {:error, :timeout}, state}
    end
  end

  @impl true
  def handle_info({ref, result}, state) when is_reference(ref) do
    # Task completed successfully
    Process.demonitor(ref, [:flush])

    case Map.pop(state.active_tasks, ref) do
      {{from, _task, start_time}, active_tasks} when is_tuple(from) ->
        # Async task - reply to caller
        duration = System.monotonic_time() - start_time
        emit_task_stop(duration, :ok)
        GenServer.reply(from, {:ok, result})

        new_stats = update_stats(state.stats, :succeeded)
        state = %{state | active_tasks: active_tasks, stats: new_stats}

        # Process queued work
        {:noreply, maybe_process_queue(state)}

      {{:cast, _task, start_time}, active_tasks} ->
        # Cast task - no reply needed
        duration = System.monotonic_time() - start_time
        emit_task_stop(duration, :ok)

        new_stats = update_stats(state.stats, :succeeded)
        state = %{state | active_tasks: active_tasks, stats: new_stats}

        {:noreply, maybe_process_queue(state)}

      {nil, _} ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:DOWN, ref, :process, _pid, reason}, state) do
    # Task crashed
    case Map.pop(state.active_tasks, ref) do
      {{from, _task, start_time}, active_tasks} when is_tuple(from) ->
        duration = System.monotonic_time() - start_time
        emit_task_exception(duration, reason)
        GenServer.reply(from, {:error, {:exit, reason}})

        new_stats = update_stats(state.stats, :failed)
        state = %{state | active_tasks: active_tasks, stats: new_stats}

        {:noreply, maybe_process_queue(state)}

      {{:cast, _task, start_time}, active_tasks} ->
        duration = System.monotonic_time() - start_time
        emit_task_exception(duration, reason)
        Logger.warning("Background task failed: #{inspect(reason)}")

        new_stats = update_stats(state.stats, :failed)
        state = %{state | active_tasks: active_tasks, stats: new_stats}

        {:noreply, maybe_process_queue(state)}

      {nil, _} ->
        {:noreply, state}
    end
  end

  # Handle gen_call messages that arrive during drain_loop
  def handle_info({:"$gen_call", from, :stats}, state) do
    GenServer.reply(from, {:ok, state.stats})
    {:noreply, state}
  end

  def handle_info({:"$gen_call", _from, _msg}, state) do
    {:noreply, state}
  end

  # Private functions

  defp can_accept_work?(state) do
    current = map_size(state.active_tasks)
    max_workers = state.config.size + state.config.max_overflow
    current < max_workers
  end

  defp queue_size(state) do
    :queue.len(state.queue)
  end

  defp start_task(fun, _opts, state) do
    emit_task_start()

    Task.Supervisor.async_nolink(state.task_supervisor, fn ->
      try do
        fun.()
      rescue
        e in [RuntimeError, ArgumentError, ErlangError] -> {:error, Exception.message(e)}
      end
    end)
  end

  defp maybe_process_queue(state) do
    if can_accept_work?(state) and not :queue.is_empty(state.queue) do
      case :queue.out(state.queue) do
        {{:value, {:async, fun, opts, from}}, queue} ->
          task = start_task(fun, opts, state)

          active_tasks =
            Map.put(state.active_tasks, task.ref, {from, task, System.monotonic_time()})

          new_stats = update_stats(state.stats, :task_started)

          maybe_process_queue(%{
            state
            | active_tasks: active_tasks,
              queue: queue,
              stats: new_stats
          })

        {{:value, {:cast, fun, opts}}, queue} ->
          task = start_task(fun, opts, state)

          active_tasks =
            Map.put(state.active_tasks, task.ref, {:cast, task, System.monotonic_time()})

          new_stats = update_stats(state.stats, :task_started)

          maybe_process_queue(%{
            state
            | active_tasks: active_tasks,
              queue: queue,
              stats: new_stats
          })

        {:empty, _} ->
          state
      end
    else
      state
    end
  end

  defp drain_loop(state, deadline) do
    if map_size(state.active_tasks) == 0 do
      {:ok, state}
    else
      remaining = deadline - System.monotonic_time(:millisecond)

      if remaining <= 0 do
        {:error, :timeout}
      else
        receive do
          msg ->
            {:noreply, new_state} = handle_info(msg, state)
            drain_loop(new_state, deadline)
        after
          min(remaining, 100) ->
            drain_loop(state, deadline)
        end
      end
    end
  end

  defp update_stats(stats, :task_started) do
    current = stats.current_active + 1

    %{
      stats
      | total_executed: stats.total_executed + 1,
        current_active: current,
        peak_active: max(stats.peak_active, current)
    }
  end

  defp update_stats(stats, :queued) do
    queue_size = stats.current_queue_size + 1

    %{
      stats
      | current_queue_size: queue_size,
        peak_queue_size: max(stats.peak_queue_size, queue_size)
    }
  end

  defp update_stats(stats, :succeeded) do
    %{
      stats
      | total_succeeded: stats.total_succeeded + 1,
        current_active: max(0, stats.current_active - 1)
    }
  end

  defp update_stats(stats, :failed) do
    %{
      stats
      | total_failed: stats.total_failed + 1,
        current_active: max(0, stats.current_active - 1)
    }
  end

  defp update_stats(stats, :rejected) do
    %{stats | total_rejected: stats.total_rejected + 1}
  end

  # Telemetry

  defp emit_task_start do
    :telemetry.execute(
      [:prismatic_api, :worker_pool, :execute, :start],
      %{system_time: System.system_time()},
      %{}
    )
  end

  defp emit_task_stop(duration, status) do
    :telemetry.execute(
      [:prismatic_api, :worker_pool, :execute, :stop],
      %{duration: duration},
      %{status: status}
    )
  end

  defp emit_task_exception(duration, reason) do
    :telemetry.execute(
      [:prismatic_api, :worker_pool, :execute, :exception],
      %{duration: duration},
      %{reason: reason}
    )
  end

  defp emit_queue_overflow do
    :telemetry.execute(
      [:prismatic_api, :worker_pool, :queue, :overflow],
      %{count: 1},
      %{}
    )
  end
end
