defmodule PrismaticApi.Pools.ResourceMonitor do
  @moduledoc """
  Memory and CPU monitoring with circuit breakers for Prismatic API.

  Provides real-time resource monitoring with:
  - Memory usage tracking and alerting
  - CPU utilization monitoring
  - Circuit breaker pattern for overload protection
  - Automatic load shedding under pressure

  ## Circuit Breaker States

  ```
  CLOSED (normal) --> OPEN (tripped) --> HALF_OPEN (testing)
       ^                   |                   |
       |                   v                   |
       +------- success ---+<---- success -----+
                           |
                           v failure
                         OPEN
  ```

  ## Configuration

  ```elixir
  config :prismatic_api, PrismaticApi.Pools.ResourceMonitor,
    memory_threshold_mb: 1024,      # Open circuit at 1GB
    memory_critical_mb: 1536,       # Emergency GC at 1.5GB
    cpu_threshold_percent: 80,      # Open circuit at 80% CPU
    check_interval_ms: 5000,        # Check every 5 seconds
    circuit_reset_timeout_ms: 30000 # Try reset after 30s
  ```

  ## Telemetry Events

  - `[:prismatic_api, :resource_monitor, :memory]` - Memory check
  - `[:prismatic_api, :resource_monitor, :cpu]` - CPU check
  - `[:prismatic_api, :resource_monitor, :circuit, :open]` - Circuit opened
  - `[:prismatic_api, :resource_monitor, :circuit, :close]` - Circuit closed
  - `[:prismatic_api, :resource_monitor, :gc]` - Emergency GC triggered
  """

  use GenServer

  require Logger

  @type circuit_state :: :closed | :open | :half_open
  @type resource_type :: :memory | :cpu | :combined

  # Client API

  @doc """
  Starts the ResourceMonitor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if the system can accept new work.

  Returns `true` if circuits are closed, `false` if overloaded.
  """
  @spec can_accept_work?() :: boolean()
  def can_accept_work? do
    GenServer.call(__MODULE__, :can_accept_work?, 15_000)
  end

  @doc """
  Returns the current circuit breaker state.
  """
  @spec circuit_state() :: circuit_state()
  def circuit_state do
    GenServer.call(__MODULE__, :circuit_state, 15_000)
  end

  @doc """
  Returns current resource usage statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  @doc """
  Manually trips the circuit breaker (for testing or emergency).
  """
  @spec trip_circuit(resource_type()) :: :ok
  def trip_circuit(resource_type \\ :combined) do
    GenServer.cast(__MODULE__, {:trip_circuit, resource_type})
  end

  @doc """
  Manually resets the circuit breaker.
  """
  @spec reset_circuit() :: :ok
  def reset_circuit do
    GenServer.cast(__MODULE__, :reset_circuit)
  end

  @doc """
  Forces garbage collection across all processes.

  Use sparingly - only in emergency situations.
  """
  @spec force_gc() :: :ok
  def force_gc do
    GenServer.cast(__MODULE__, :force_gc)
  end

  @doc """
  Registers a callback to be called when circuit state changes.
  """
  @spec register_callback((circuit_state() -> any())) :: :ok
  def register_callback(callback) when is_function(callback, 1) do
    GenServer.cast(__MODULE__, {:register_callback, callback})
  end

  # Server callbacks

  @impl true
  def init(opts) do
    config = %{
      memory_threshold_mb: Keyword.get(opts, :memory_threshold_mb, 1024),
      memory_critical_mb: Keyword.get(opts, :memory_critical_mb, 1536),
      cpu_threshold_percent: Keyword.get(opts, :cpu_threshold_percent, 80),
      check_interval_ms: Keyword.get(opts, :check_interval_ms, 5_000),
      circuit_reset_timeout_ms: Keyword.get(opts, :circuit_reset_timeout_ms, 30_000),
      half_open_requests: Keyword.get(opts, :half_open_requests, 5)
    }

    state = %{
      config: config,
      circuit_state: :closed,
      circuit_reason: nil,
      circuit_opened_at: nil,
      half_open_successes: 0,
      callbacks: [],
      stats: %{
        memory_mb: 0,
        memory_percent: 0,
        cpu_percent: 0,
        scheduler_utilization: 0,
        process_count: 0,
        port_count: 0,
        ets_memory_mb: 0,
        last_check: nil,
        circuit_trips: 0,
        gc_triggers: 0
      }
    }

    # Schedule first check
    schedule_check(config.check_interval_ms)

    # Start scheduler wall time collection
    :erlang.system_flag(:scheduler_wall_time, true)

    {:ok, state}
  end

  @impl true
  def handle_call(:can_accept_work?, _from, state) do
    result =
      case state.circuit_state do
        :closed -> true
        :half_open -> state.half_open_successes < state.config.half_open_requests
        :open -> false
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:circuit_state, _from, state) do
    {:reply, state.circuit_state, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    full_stats =
      state.stats
      |> Map.put(:circuit_state, state.circuit_state)
      |> Map.put(:circuit_reason, state.circuit_reason)
      |> Map.put(:thresholds, %{
        memory_mb: state.config.memory_threshold_mb,
        memory_critical_mb: state.config.memory_critical_mb,
        cpu_percent: state.config.cpu_threshold_percent
      })

    {:reply, full_stats, state}
  end

  @impl true
  def handle_cast({:trip_circuit, reason}, state) do
    new_state = open_circuit(state, reason)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:reset_circuit, state) do
    new_state = close_circuit(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:force_gc, state) do
    perform_emergency_gc()
    new_stats = Map.update!(state.stats, :gc_triggers, &(&1 + 1))
    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def handle_cast({:register_callback, callback}, state) do
    {:noreply, %{state | callbacks: [callback | state.callbacks]}}
  end

  @impl true
  def handle_info(:check_resources, state) do
    # Collect metrics
    memory_info = collect_memory_info()
    cpu_info = collect_cpu_info()

    new_stats = %{
      state.stats
      | memory_mb: memory_info.total_mb,
        memory_percent: memory_info.percent,
        cpu_percent: cpu_info.percent,
        scheduler_utilization: cpu_info.scheduler_utilization,
        process_count: :erlang.system_info(:process_count),
        port_count: :erlang.system_info(:port_count),
        ets_memory_mb: memory_info.ets_mb,
        last_check: DateTime.utc_now()
    }

    # Emit telemetry
    emit_memory_check(memory_info)
    emit_cpu_check(cpu_info)

    # Check thresholds and update circuit state
    state = %{state | stats: new_stats}
    state = check_thresholds(state, memory_info, cpu_info)

    # Check for half-open reset
    state = maybe_try_reset(state)

    # Schedule next check
    schedule_check(state.config.check_interval_ms)

    {:noreply, state}
  end

  @impl true
  def handle_info(:try_reset, state) do
    if state.circuit_state == :open do
      Logger.info("Circuit breaker entering half-open state")
      new_state = %{state | circuit_state: :half_open, half_open_successes: 0}
      notify_callbacks(new_state.callbacks, :half_open)
      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  # Private functions

  defp collect_memory_info do
    # Get Erlang memory stats
    memory = :erlang.memory()
    total_bytes = Keyword.get(memory, :total, 0)
    total_mb = total_bytes / 1_048_576

    # Get system memory if available
    system_mb =
      case :memsup.get_system_memory_data() do
        data when is_list(data) ->
          total_memory = Keyword.get(data, :total_memory, 0)
          if total_memory > 0, do: total_mb / (total_memory / 1_048_576) * 100, else: 0

        _ ->
          0
      end

    ets_bytes = Keyword.get(memory, :ets, 0)
    ets_mb = ets_bytes / 1_048_576

    %{
      total_mb: Float.round(total_mb, 2),
      total_bytes: total_bytes,
      percent: Float.round(system_mb, 1),
      ets_mb: Float.round(ets_mb, 2),
      processes_mb: Float.round(Keyword.get(memory, :processes, 0) / 1_048_576, 2),
      binary_mb: Float.round(Keyword.get(memory, :binary, 0) / 1_048_576, 2)
    }
  rescue
    _e in [RuntimeError, ArithmeticError] ->
      %{
        total_mb: 0,
        total_bytes: 0,
        percent: 0,
        ets_mb: 0,
        processes_mb: 0,
        binary_mb: 0
      }
  end

  defp collect_cpu_info do
    # Get scheduler utilization
    utilization =
      case :scheduler.utilization(1) do
        [{:total, total, _} | _] -> Float.round(total * 100, 1)
        _ -> 0.0
      end

    # Get load average (Unix-like systems)
    load =
      case :cpu_sup.avg1() do
        avg when is_number(avg) -> avg / 256 * 100
        _ -> 0.0
      end

    %{
      percent: Float.round(max(utilization, load), 1),
      scheduler_utilization: utilization,
      load_average: Float.round(load, 1)
    }
  rescue
    _e in [RuntimeError, ArithmeticError, ErlangError] ->
      %{
        percent: 0.0,
        scheduler_utilization: 0.0,
        load_average: 0.0
      }
  end

  defp check_thresholds(state, memory_info, cpu_info) do
    cond do
      # Critical memory - emergency action
      memory_info.total_mb >= state.config.memory_critical_mb ->
        Logger.error("Critical memory threshold exceeded: #{memory_info.total_mb}MB")
        perform_emergency_gc()
        open_circuit(state, :memory_critical)

      # Memory threshold
      memory_info.total_mb >= state.config.memory_threshold_mb and state.circuit_state == :closed ->
        Logger.warning("Memory threshold exceeded: #{memory_info.total_mb}MB")
        open_circuit(state, :memory)

      # CPU threshold
      cpu_info.percent >= state.config.cpu_threshold_percent and state.circuit_state == :closed ->
        Logger.warning("CPU threshold exceeded: #{cpu_info.percent}%")
        open_circuit(state, :cpu)

      # Resources normalized - try to close circuit
      state.circuit_state == :half_open and
        memory_info.total_mb < state.config.memory_threshold_mb * 0.8 and
          cpu_info.percent < state.config.cpu_threshold_percent * 0.8 ->
        new_successes = state.half_open_successes + 1

        if new_successes >= state.config.half_open_requests do
          Logger.info("Circuit breaker closing - resources normalized")
          close_circuit(state)
        else
          %{state | half_open_successes: new_successes}
        end

      true ->
        state
    end
  end

  defp maybe_try_reset(state) do
    if state.circuit_state == :open and state.circuit_opened_at do
      elapsed = System.monotonic_time(:millisecond) - state.circuit_opened_at

      if elapsed >= state.config.circuit_reset_timeout_ms do
        Process.send(self(), :try_reset, [])
      end
    end

    state
  end

  defp open_circuit(state, reason) do
    if state.circuit_state != :open do
      Logger.warning("Opening circuit breaker: #{reason}")
      emit_circuit_open(reason)
      notify_callbacks(state.callbacks, :open)

      new_stats = Map.update!(state.stats, :circuit_trips, &(&1 + 1))

      %{
        state
        | circuit_state: :open,
          circuit_reason: reason,
          circuit_opened_at: System.monotonic_time(:millisecond),
          stats: new_stats
      }
    else
      state
    end
  end

  defp close_circuit(state) do
    if state.circuit_state != :closed do
      Logger.info("Closing circuit breaker")
      emit_circuit_close()
      notify_callbacks(state.callbacks, :closed)

      %{
        state
        | circuit_state: :closed,
          circuit_reason: nil,
          circuit_opened_at: nil,
          half_open_successes: 0
      }
    else
      state
    end
  end

  defp perform_emergency_gc do
    Logger.warning("Performing emergency garbage collection")
    emit_gc()

    # Trigger GC on all processes
    for pid <- Process.list() do
      try do
        :erlang.garbage_collect(pid)
      catch
        _, _ -> :ok
      end
    end

    # Force hibernate on the largest processes
    :erlang.garbage_collect()
  end

  defp notify_callbacks(callbacks, state) do
    Enum.each(callbacks, fn callback ->
      try do
        callback.(state)
      catch
        _, _ -> :ok
      end
    end)
  end

  defp schedule_check(interval) do
    Process.send_after(self(), :check_resources, interval)
  end

  # Telemetry

  defp emit_memory_check(info) do
    :telemetry.execute(
      [:prismatic_api, :resource_monitor, :memory],
      %{
        total_mb: info.total_mb,
        percent: info.percent,
        ets_mb: info.ets_mb
      },
      %{}
    )
  end

  defp emit_cpu_check(info) do
    :telemetry.execute(
      [:prismatic_api, :resource_monitor, :cpu],
      %{
        percent: info.percent,
        scheduler_utilization: info.scheduler_utilization
      },
      %{}
    )
  end

  defp emit_circuit_open(reason) do
    :telemetry.execute(
      [:prismatic_api, :resource_monitor, :circuit, :open],
      %{count: 1},
      %{reason: reason}
    )
  end

  defp emit_circuit_close do
    :telemetry.execute(
      [:prismatic_api, :resource_monitor, :circuit, :close],
      %{count: 1},
      %{}
    )
  end

  defp emit_gc do
    :telemetry.execute(
      [:prismatic_api, :resource_monitor, :gc],
      %{count: 1},
      %{}
    )
  end
end
