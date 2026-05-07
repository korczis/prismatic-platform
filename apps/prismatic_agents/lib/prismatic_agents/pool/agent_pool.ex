defmodule PrismaticAgents.Pool.AgentPool do
  @moduledoc """
  Agent Pool for efficient resource management and scaling.

  Implements a GenServer-based worker pool with:
  - Dynamic pool sizing based on load
  - Checkout/checkin mechanism for agent instances
  - Overflow handling for burst capacity
  - Comprehensive telemetry and metrics
  - Waiting queue for requests when pool is exhausted

  ## Architecture

  The pool maintains three categories of workers:
  - **Core workers**: Permanent workers up to `size` limit
  - **Overflow workers**: Temporary workers up to `overflow` limit
  - **Waiting queue**: Requests queued when all workers are busy

  ## Usage

      # Start a pool
      {:ok, pool} = AgentPool.start_link(
        name: :osint_pool,
        worker_module: MyAgent,
        size: 10,
        overflow: 5
      )

      # Checkout a worker
      {:ok, worker} = AgentPool.checkout(:osint_pool)

      # Use the worker
      result = GenServer.call(worker, :do_work, 5_000)

      # Return the worker
      :ok = AgentPool.checkin(:osint_pool, worker)

  ## Configuration Options

  - `:name` - Pool name (required for named pools)
  - `:worker_module` - Module implementing worker behavior (required)
  - `:worker_args` - Arguments passed to worker init (default: [])
  - `:size` - Core pool size (default: 10)
  - `:overflow` - Maximum overflow workers (default: 5)
  - `:checkout_timeout` - Timeout for checkout requests (default: 5000ms)
  - `:max_waiting` - Maximum queued requests (default: 100)

  ## Telemetry Events

  - `[:prismatic_agents, :pool, :checkout]` - Worker checked out
  - `[:prismatic_agents, :pool, :checkin]` - Worker checked in
  - `[:prismatic_agents, :pool, :overflow_started]` - Overflow worker started
  - `[:prismatic_agents, :pool, :overflow_stopped]` - Overflow worker terminated
  - `[:prismatic_agents, :pool, :waiting_added]` - Request added to waiting queue
  - `[:prismatic_agents, :pool, :waiting_timeout]` - Waiting request timed out
  - `[:prismatic_agents, :pool, :metrics]` - Periodic metrics collection
  """

  use GenServer

  require Logger

  alias PrismaticAgents.Pool.PoolSupervisor

  @type pool_name :: atom() | pid() | {:via, module(), term()}
  @type worker :: pid()
  @type checkout_result :: {:ok, worker()} | {:error, :timeout | :full | :no_workers}

  @default_size 10
  @default_overflow 5
  @default_checkout_timeout 5_000
  @default_max_waiting 100
  @metrics_interval 30_000

  defstruct [
    :name,
    :worker_module,
    :worker_args,
    :supervisor,
    :size,
    :overflow,
    :checkout_timeout,
    :max_waiting,
    available: [],
    in_use: %{},
    overflow_count: 0,
    waiting: :queue.new(),
    monitors: %{},
    stats: %{
      total_checkouts: 0,
      total_checkins: 0,
      total_timeouts: 0,
      total_overflow_started: 0,
      total_overflow_stopped: 0,
      max_concurrent: 0
    }
  ]

  # Client API

  @doc """
  Starts the agent pool.

  ## Options

  - `:name` - Pool name for registration
  - `:worker_module` - Worker module (required)
  - `:worker_args` - Arguments for worker init
  - `:size` - Core pool size
  - `:overflow` - Maximum overflow workers
  - `:checkout_timeout` - Default checkout timeout
  - `:max_waiting` - Maximum waiting requests

  ## Examples

      {:ok, pool} = AgentPool.start_link(
        name: :my_pool,
        worker_module: MyWorker,
        size: 10
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name)

    gen_opts =
      if name do
        [name: name]
      else
        []
      end

    GenServer.start_link(__MODULE__, opts, gen_opts)
  end

  @doc """
  Checks out a worker from the pool.

  Returns `{:ok, worker_pid}` if a worker is available, or blocks until
  one becomes available or the timeout expires.

  ## Options

  - `:timeout` - Checkout timeout in milliseconds (default: pool's checkout_timeout)

  ## Examples

      {:ok, worker} = AgentPool.checkout(:my_pool)
      {:ok, worker} = AgentPool.checkout(:my_pool, timeout: 10_000)
      {:error, :timeout} = AgentPool.checkout(:my_pool, timeout: 0)
  """
  # Pool checkout should complete quickly; if not, there's a queue issue
  @checkout_timeout 60_000

  @spec checkout(pool_name(), keyword()) :: checkout_result()
  def checkout(pool, opts \\ []) do
    timeout = Keyword.get(opts, :timeout)
    GenServer.call(pool, {:checkout, self(), timeout}, @checkout_timeout)
  end

  @doc """
  Returns a worker to the pool.

  The worker will be made available for future checkouts.
  If there are waiting requests, the worker is immediately
  assigned to the next request in queue.

  ## Examples

      :ok = AgentPool.checkin(:my_pool, worker_pid)
  """
  @spec checkin(pool_name(), worker()) :: :ok
  def checkin(pool, worker) when is_pid(worker) do
    GenServer.cast(pool, {:checkin, worker})
  end

  @doc """
  Gets the current status of the pool.

  Returns a map with pool statistics including:
  - Available workers
  - Workers in use
  - Overflow count
  - Waiting queue length
  - Historical statistics

  ## Examples

      status = AgentPool.status(:my_pool)
      %{
        available: 5,
        in_use: 3,
        overflow: 2,
        waiting: 0,
        size: 10,
        max_overflow: 5
      } = status
  """
  @spec status(pool_name()) :: map()
  def status(pool) do
    GenServer.call(pool, :status, 5_000)
  end

  @doc """
  Resizes the pool dynamically.

  Adjusts the core pool size. If reducing size, excess workers
  will be terminated as they are checked in.

  ## Examples

      :ok = AgentPool.resize(:my_pool, 20)
  """
  @spec resize(pool_name(), pos_integer()) :: :ok
  def resize(pool, new_size) when is_integer(new_size) and new_size > 0 do
    GenServer.call(pool, {:resize, new_size}, 5_000)
  end

  @doc """
  Stops the pool and terminates all workers.

  ## Examples

      :ok = AgentPool.stop(:my_pool)
  """
  @spec stop(pool_name()) :: :ok
  def stop(pool) do
    GenServer.stop(pool, :normal)
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    Process.flag(:trap_exit, true)

    worker_module = Keyword.fetch!(opts, :worker_module)
    worker_args = Keyword.get(opts, :worker_args, [])
    size = Keyword.get(opts, :size, @default_size)
    overflow = Keyword.get(opts, :overflow, @default_overflow)
    checkout_timeout = Keyword.get(opts, :checkout_timeout, @default_checkout_timeout)
    max_waiting = Keyword.get(opts, :max_waiting, @default_max_waiting)
    name = Keyword.get(opts, :name)

    # Start the pool supervisor
    {:ok, supervisor} = PoolSupervisor.start_link(
      worker_module: worker_module,
      worker_args: worker_args
    )

    state = %__MODULE__{
      name: name,
      worker_module: worker_module,
      worker_args: worker_args,
      supervisor: supervisor,
      size: size,
      overflow: overflow,
      checkout_timeout: checkout_timeout,
      max_waiting: max_waiting
    }

    # Start core workers
    state = start_core_workers(state)

    # Schedule metrics collection
    schedule_metrics()

    Logger.info("AgentPool started: #{inspect(name)} with #{size} workers, #{overflow} overflow")

    emit_pool_event(:started, state)

    {:ok, state}
  end

  @impl true
  def handle_call({:checkout, caller, timeout}, from, state) do
    timeout = timeout || state.checkout_timeout

    cond do
      # Workers available - immediate checkout
      not Enum.empty?(state.available) ->
        [worker | rest] = state.available
        state = checkout_worker(state, worker, caller, rest)
        {:reply, {:ok, worker}, state}

      # Can start overflow worker
      state.overflow_count < state.overflow ->
        case start_overflow_worker(state) do
          {:ok, worker, new_state} ->
            new_state = checkout_worker(new_state, worker, caller, new_state.available)
            {:reply, {:ok, worker}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      # Add to waiting queue if not full
      :queue.len(state.waiting) < state.max_waiting ->
        state = add_to_waiting(state, from, caller, timeout)
        {:noreply, state}

      # Pool exhausted
      true ->
        {:reply, {:error, :full}, state}
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      name: state.name,
      available: length(state.available),
      in_use: map_size(state.in_use),
      overflow: state.overflow_count,
      waiting: :queue.len(state.waiting),
      size: state.size,
      max_overflow: state.overflow,
      max_waiting: state.max_waiting,
      stats: state.stats
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:resize, new_size}, _from, state) do
    state = do_resize(state, new_size)
    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:checkin, worker}, state) do
    state = do_checkin(state, worker)
    {:noreply, state}
  end

  @impl true
  def handle_info({:DOWN, ref, :process, pid, _reason}, state) do
    state = handle_worker_down(state, ref, pid)
    {:noreply, state}
  end

  @impl true
  def handle_info({:EXIT, pid, reason}, state) do
    state = handle_worker_exit(state, pid, reason)
    {:noreply, state}
  end

  @impl true
  def handle_info({:checkout_timeout, ref}, state) do
    state = handle_checkout_timeout(state, ref)
    {:noreply, state}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    emit_pool_metrics(state)
    schedule_metrics()
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("AgentPool #{inspect(state.name)} terminating: #{inspect(reason)}")

    # Stop all workers via supervisor
    if state.supervisor && Process.alive?(state.supervisor) do
      Supervisor.stop(state.supervisor, :shutdown)
    end

    emit_pool_event(:stopped, state)
    :ok
  end

  # Private Functions

  defp start_core_workers(state) do
    workers =
      for _ <- 1..state.size do
        {:ok, worker} = PoolSupervisor.start_worker(state.supervisor)
        worker
      end

    %{state | available: workers}
  end

  defp start_overflow_worker(state) do
    case PoolSupervisor.start_worker(state.supervisor) do
      {:ok, worker} ->
        new_state = %{
          state
          | overflow_count: state.overflow_count + 1,
            stats: update_stat(state.stats, :total_overflow_started)
        }

        emit_pool_event(:overflow_started, new_state, %{worker: worker})
        {:ok, worker, new_state}

      {:error, reason} ->
        Logger.error("Failed to start overflow worker: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp checkout_worker(state, worker, caller, remaining_available) do
    # Monitor the caller
    ref = Process.monitor(caller)

    new_in_use = Map.put(state.in_use, worker, {caller, ref})
    new_monitors = Map.put(state.monitors, ref, worker)

    current_in_use = map_size(new_in_use)
    max_concurrent = max(state.stats.max_concurrent, current_in_use)

    new_stats =
      state.stats
      |> update_stat(:total_checkouts)
      |> Map.put(:max_concurrent, max_concurrent)

    emit_pool_event(:checkout, state, %{
      worker: worker,
      caller: caller,
      available: length(remaining_available),
      in_use: current_in_use
    })

    %{
      state
      | available: remaining_available,
        in_use: new_in_use,
        monitors: new_monitors,
        stats: new_stats
    }
  end

  defp do_checkin(state, worker) do
    case Map.pop(state.in_use, worker) do
      {{_caller, ref}, new_in_use} ->
        # Demonitor the caller
        Process.demonitor(ref, [:flush])
        new_monitors = Map.delete(state.monitors, ref)

        new_stats = update_stat(state.stats, :total_checkins)

        emit_pool_event(:checkin, state, %{
          worker: worker,
          available: length(state.available) + 1,
          in_use: map_size(new_in_use)
        })

        state = %{
          state
          | in_use: new_in_use,
            monitors: new_monitors,
            stats: new_stats
        }

        # Check if there are waiting requests
        state = maybe_serve_waiting(state, worker)
        state

      {nil, _} ->
        # Worker not in use - might be a duplicate checkin
        Logger.warning("Checkin for unknown worker: #{inspect(worker)}")
        state
    end
  end

  defp maybe_serve_waiting(state, worker) do
    case :queue.out(state.waiting) do
      {{:value, {from, caller, timer_ref}}, new_waiting} ->
        # Cancel the timeout timer
        Process.cancel_timer(timer_ref)

        # Checkout to waiting caller
        state = %{state | waiting: new_waiting}
        state = checkout_worker(state, worker, caller, state.available)

        # Reply to waiting caller
        GenServer.reply(from, {:ok, worker})
        state

      {:empty, _} ->
        # No waiting requests - handle overflow or add to available
        maybe_stop_overflow_or_add_available(state, worker)
    end
  end

  defp maybe_stop_overflow_or_add_available(state, worker) do
    # If we have overflow workers and core pool is full, stop overflow worker
    if state.overflow_count > 0 and length(state.available) >= state.size do
      PoolSupervisor.stop_worker(state.supervisor, worker)

      new_stats = update_stat(state.stats, :total_overflow_stopped)

      emit_pool_event(:overflow_stopped, state, %{worker: worker})

      %{
        state
        | overflow_count: state.overflow_count - 1,
          stats: new_stats
      }
    else
      %{state | available: [worker | state.available]}
    end
  end

  defp add_to_waiting(state, from, caller, timeout) do
    timer_ref = Process.send_after(self(), {:checkout_timeout, make_ref()}, timeout)

    new_waiting = :queue.in({from, caller, timer_ref}, state.waiting)

    emit_pool_event(:waiting_added, state, %{
      caller: caller,
      queue_length: :queue.len(new_waiting)
    })

    %{state | waiting: new_waiting}
  end

  defp handle_checkout_timeout(state, _ref) do
    # Find and remove the timed out request from waiting queue
    {timed_out, remaining} =
      :queue.fold(
        fn {from, _caller, timer_ref} = item, {found, acc} ->
          if found do
            {found, :queue.in(item, acc)}
          else
            # Check if timer is still active (not our timeout)
            case Process.read_timer(timer_ref) do
              false ->
                GenServer.reply(from, {:error, :timeout})
                {true, acc}

              _ ->
                {false, :queue.in(item, acc)}
            end
          end
        end,
        {false, :queue.new()},
        state.waiting
      )

    if timed_out do
      new_stats = update_stat(state.stats, :total_timeouts)

      emit_pool_event(:waiting_timeout, state, %{
        remaining_waiting: :queue.len(remaining)
      })

      %{state | waiting: remaining, stats: new_stats}
    else
      state
    end
  end

  defp handle_worker_down(state, ref, pid) do
    case Map.pop(state.monitors, ref) do
      {worker, new_monitors} when is_pid(worker) ->
        # Caller process died while holding a worker
        Logger.warning("Caller #{inspect(pid)} died while holding worker #{inspect(worker)}")

        new_in_use = Map.delete(state.in_use, worker)
        state = %{state | in_use: new_in_use, monitors: new_monitors}

        # Check if worker is still alive and return it to pool
        if Process.alive?(worker) do
          maybe_serve_waiting(state, worker)
        else
          # Worker also died, start a replacement
          maybe_replace_worker(state)
        end

      {nil, _} ->
        state
    end
  end

  defp handle_worker_exit(state, worker_pid, reason) do
    Logger.warning("Worker #{inspect(worker_pid)} exited: #{inspect(reason)}")

    # Remove from available if it was there
    new_available = List.delete(state.available, worker_pid)

    # Remove from in_use if it was checked out
    {removed_info, new_in_use} = Map.pop(state.in_use, worker_pid)

    # Clean up monitor if worker was in use
    new_monitors =
      case removed_info do
        {_caller, ref} ->
          Process.demonitor(ref, [:flush])
          Map.delete(state.monitors, ref)

        nil ->
          state.monitors
      end

    state = %{
      state
      | available: new_available,
        in_use: new_in_use,
        monitors: new_monitors
    }

    # Start replacement worker
    maybe_replace_worker(state)
  end

  defp maybe_replace_worker(state) do
    current_total = length(state.available) + map_size(state.in_use)

    if current_total < state.size do
      case PoolSupervisor.start_worker(state.supervisor) do
        {:ok, worker} ->
          maybe_serve_waiting(state, worker)

        {:error, reason} ->
          Logger.error("Failed to start replacement worker: #{inspect(reason)}")
          state
      end
    else
      state
    end
  end

  defp do_resize(state, new_size) do
    current_total = length(state.available) + map_size(state.in_use)

    cond do
      new_size > state.size ->
        # Growing - start additional workers
        to_start = new_size - current_total

        new_workers =
          for _ <- 1..max(to_start, 0) do
            case PoolSupervisor.start_worker(state.supervisor) do
              {:ok, worker} -> worker
              {:error, _} -> nil
            end
          end
          |> Enum.reject(&is_nil/1)

        %{state | size: new_size, available: state.available ++ new_workers}

      new_size < state.size ->
        # Shrinking - excess workers will be terminated on checkin
        %{state | size: new_size}

      true ->
        state
    end
  end

  defp update_stat(stats, key) do
    Map.update(stats, key, 1, &(&1 + 1))
  end

  defp schedule_metrics do
    Process.send_after(self(), :collect_metrics, @metrics_interval)
  end

  defp emit_pool_event(event, state, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic_agents, :pool, event],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      Map.merge(
        %{
          pool_name: state.name,
          size: state.size,
          overflow: state.overflow
        },
        metadata
      )
    )
  end

  defp emit_pool_metrics(state) do
    :telemetry.execute(
      [:prismatic_agents, :pool, :metrics],
      %{
        available: length(state.available),
        in_use: map_size(state.in_use),
        overflow_active: state.overflow_count,
        waiting: :queue.len(state.waiting),
        total_checkouts: state.stats.total_checkouts,
        total_checkins: state.stats.total_checkins,
        total_timeouts: state.stats.total_timeouts,
        max_concurrent: state.stats.max_concurrent
      },
      %{
        pool_name: state.name,
        size: state.size,
        max_overflow: state.overflow
      }
    )
  end
end
