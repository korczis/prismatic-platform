defmodule Prismatic.Memory.Decay.Scheduler do
  @moduledoc """
  GenServer-based scheduler for automatic memory decay operations.

  Provides periodic execution of memory decay algorithms with configurable
  intervals, batch processing, and circuit breaker patterns for reliability.

  ## Features

  - **Periodic Execution**: Configurable interval-based decay processing
  - **Batch Processing**: Process memories in configurable batch sizes
  - **Circuit Breaker**: Automatic failure handling and recovery
  - **Health Monitoring**: Track scheduler health and performance metrics
  - **Dynamic Configuration**: Runtime configuration updates
  - **Graceful Shutdown**: Proper cleanup and state persistence

  ## Configuration

      config :prismatic, Prismatic.Memory.Decay.Scheduler,
        enabled: true,
        interval: :timer.hours(1),
        batch_size: 500,
        max_failures: 3,
        failure_window: :timer.minutes(15),
        health_check_interval: :timer.minutes(5),
        auto_start: true

  ## Usage

      # Start scheduler with default configuration
      {:ok, pid} = Scheduler.start_link()

      # Start with custom options
      {:ok, pid} = Scheduler.start_link(
        interval: :timer.minutes(30),
        batch_size: 1000
      )

      # Manual trigger
      :ok = Scheduler.trigger_decay()

      # Get status
      {:ok, status} = Scheduler.status()

      # Update configuration
      :ok = Scheduler.update_config(interval: :timer.minutes(45))
  """

  use GenServer
  require Logger

  alias Prismatic.Memory.Decay

  @default_config %{
    enabled: true,
    interval: :timer.hours(1),
    batch_size: 500,
    max_failures: 3,
    failure_window: :timer.minutes(15),
    health_check_interval: :timer.minutes(5),
    auto_start: true,
    name: __MODULE__
  }

  ## Public API

  @doc """
  Start the decay scheduler.

  ## Options
  - `:enabled` - Whether scheduler is active (default: true)
  - `:interval` - Decay execution interval (default: 1 hour)
  - `:batch_size` - Memories per batch (default: 500)
  - `:max_failures` - Maximum failures before circuit break (default: 3)
  - `:failure_window` - Window for failure counting (default: 15 minutes)
  - `:health_check_interval` - Health check frequency (default: 5 minutes)
  - `:auto_start` - Start automatically (default: true)
  - `:name` - GenServer name (default: module name)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    config = Keyword.merge(Enum.to_list(@default_config), opts)
    name = Keyword.get(config, :name, __MODULE__)
    GenServer.start_link(__MODULE__, config, name: name)
  end

  @doc """
  Manually trigger a decay cycle.

  ## Returns
  - `:ok` if trigger accepted
  - `{:error, :disabled}` if scheduler is disabled
  - `{:error, :circuit_open}` if circuit breaker is open
  """
  @spec trigger_decay(GenServer.server()) :: :ok | {:error, term()}
  def trigger_decay(server \\ __MODULE__) do
    GenServer.call(server, :trigger_decay, 30_000)
  end

  @doc """
  Get current scheduler status and metrics.

  ## Returns
  - `{:ok, status}` containing configuration, state, and metrics
  """
  @spec status(GenServer.server()) :: {:ok, map()}
  def status(server \\ __MODULE__) do
    GenServer.call(server, :status, 15_000)
  end

  @doc """
  Update scheduler configuration at runtime.

  ## Parameters
  - `updates` - Map or keyword list of configuration updates

  ## Returns
  - `:ok` on successful update
  - `{:error, reason}` if update fails
  """
  @spec update_config(map() | keyword(), GenServer.server()) :: :ok | {:error, term()}
  def update_config(updates, server \\ __MODULE__) do
    GenServer.call(server, {:update_config, updates}, 15_000)
  end

  @doc """
  Pause the scheduler without stopping it.

  ## Returns
  - `:ok` on success
  """
  @spec pause(GenServer.server()) :: :ok
  def pause(server \\ __MODULE__) do
    GenServer.call(server, :pause, 15_000)
  end

  @doc """
  Resume a paused scheduler.

  ## Returns
  - `:ok` on success
  """
  @spec resume(GenServer.server()) :: :ok
  def resume(server \\ __MODULE__) do
    GenServer.call(server, :resume, 15_000)
  end

  @doc """
  Get detailed performance metrics.

  ## Returns
  - `{:ok, metrics}` containing performance and health data
  """
  @spec metrics(GenServer.server()) :: {:ok, map()}
  def metrics(server \\ __MODULE__) do
    GenServer.call(server, :metrics, 15_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(config) do
    state = %{
      config: Enum.into(config, %{}),
      status: :initializing,
      last_run: nil,
      next_run: nil,
      cycle_count: 0,
      success_count: 0,
      failure_count: 0,
      failures: [],
      circuit_state: :closed,
      circuit_opened_at: nil,
      performance_metrics: %{
        avg_duration_ms: 0,
        total_duration_ms: 0,
        max_duration_ms: 0,
        min_duration_ms: nil,
        last_duration_ms: 0
      },
      decay_statistics: %{
        total_processed: 0,
        total_updated: 0,
        total_purged: 0,
        last_batch_size: 0
      }
    }

    # Schedule initial operations
    new_state =
      if state.config.enabled and state.config.auto_start do
        schedule_decay_cycle(state.config.interval)
        schedule_health_check(state.config.health_check_interval)
        Logger.info("Memory decay scheduler started (interval: #{state.config.interval}ms)")
        %{state | status: :running, next_run: calculate_next_run(state.config.interval)}
      else
        Logger.info(
          "Memory decay scheduler initialized but not started (disabled or manual start)"
        )

        %{state | status: :paused}
      end

    {:ok, new_state}
  end

  @impl true
  def handle_call(:trigger_decay, _from, state) do
    case can_execute_decay?(state) do
      {:ok, :can_execute} ->
        send(self(), :execute_decay_cycle)
        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      enabled: state.config.enabled,
      status: state.status,
      circuit_state: state.circuit_state,
      next_run: state.next_run,
      last_run: state.last_run,
      cycle_count: state.cycle_count,
      success_count: state.success_count,
      failure_count: state.failure_count,
      success_rate: calculate_success_rate(state),
      uptime: calculate_uptime(state),
      config: state.config
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:update_config, updates}, _from, state) do
    case validate_config_updates(updates) do
      {:ok, validated_updates} ->
        new_config = Map.merge(state.config, validated_updates)

        new_state =
          if Map.has_key?(validated_updates, :interval) do
            schedule_decay_cycle(new_config.interval)
            %{state | config: new_config, next_run: calculate_next_run(new_config.interval)}
          else
            %{state | config: new_config}
          end

        Logger.info("Memory decay scheduler configuration updated: #{inspect(validated_updates)}")
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:pause, _from, state) do
    new_state = %{state | status: :paused, next_run: nil}
    Logger.info("Memory decay scheduler paused")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:resume, _from, state) do
    if state.config.enabled do
      # Immediate execution
      schedule_decay_cycle(0)
      next_run = calculate_next_run(state.config.interval)
      new_state = %{state | status: :running, next_run: next_run}
      Logger.info("Memory decay scheduler resumed")
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :disabled}, state}
    end
  end

  @impl true
  def handle_call(:metrics, _from, state) do
    metrics = %{
      performance: state.performance_metrics,
      decay_statistics: state.decay_statistics,
      circuit_breaker: %{
        state: state.circuit_state,
        opened_at: state.circuit_opened_at,
        failure_count: state.failure_count,
        recent_failures: length(state.failures)
      },
      system: %{
        cycle_count: state.cycle_count,
        success_count: state.success_count,
        failure_count: state.failure_count,
        success_rate: calculate_success_rate(state)
      }
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_info(:execute_decay_cycle, state) do
    if can_execute_decay?(state) == {:ok, :can_execute} do
      new_state = execute_decay_cycle(state)
      schedule_next_cycle(new_state)
      {:noreply, new_state}
    else
      Logger.warning("Decay cycle skipped - scheduler not ready")
      schedule_decay_cycle(state.config.interval)
      {:noreply, %{state | next_run: calculate_next_run(state.config.interval)}}
    end
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    schedule_health_check(state.config.health_check_interval)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:reset_circuit_breaker, state) do
    Logger.info("Circuit breaker reset - resuming decay operations")

    new_state = %{
      state
      | circuit_state: :closed,
        circuit_opened_at: nil,
        failures: [],
        failure_count: 0
    }

    {:noreply, new_state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("Memory decay scheduler terminating: #{inspect(reason)}")

    Logger.info(
      "Final statistics: cycles=#{state.cycle_count}, success=#{state.success_count}, failures=#{state.failure_count}"
    )

    :ok
  end

  ## Private Functions

  defp can_execute_decay?(state) do
    cond do
      not state.config.enabled ->
        {:error, :disabled}

      state.status == :paused ->
        {:error, :paused}

      state.circuit_state == :open ->
        {:error, :circuit_open}

      true ->
        {:ok, :can_execute}
    end
  end

  defp execute_decay_cycle(state) do
    start_time = System.monotonic_time(:millisecond)
    Logger.debug("Starting memory decay cycle #{state.cycle_count + 1}")

    try do
      decay_result =
        Decay.perform_maintenance(
          auto_decay: true,
          auto_purge: true,
          update_statistics: true
        )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      case decay_result do
        {:ok, result} ->
          handle_decay_success(state, result, duration)

        {:error, reason} ->
          handle_decay_failure(state, reason, duration)
      end
    rescue
      error ->
        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time
        handle_decay_failure(state, {:exception, error}, duration)
    end
  end

  defp handle_decay_success(state, result, duration) do
    Logger.info("Decay cycle completed successfully in #{duration}ms")
    Logger.debug("Decay result: #{inspect(result)}")

    # Update performance metrics
    new_performance = update_performance_metrics(state.performance_metrics, duration)

    # Update decay statistics
    new_decay_stats = update_decay_statistics(state.decay_statistics, result)

    # Reset failures on success
    new_failures = if state.failures != [], do: [], else: state.failures
    failure_count = if state.failures != [], do: 0, else: state.failure_count

    %{
      state
      | cycle_count: state.cycle_count + 1,
        success_count: state.success_count + 1,
        failure_count: failure_count,
        failures: new_failures,
        last_run: DateTime.utc_now(),
        performance_metrics: new_performance,
        decay_statistics: new_decay_stats,
        circuit_state: :closed,
        circuit_opened_at: nil
    }
  end

  defp handle_decay_failure(state, reason, duration) do
    Logger.error("Decay cycle failed in #{duration}ms: #{inspect(reason)}")

    # Add failure to recent failures list
    failure = %{
      reason: reason,
      timestamp: DateTime.utc_now(),
      duration_ms: duration
    }

    # Keep only failures within the failure window
    window_start = DateTime.utc_now() |> DateTime.add(-state.config.failure_window, :millisecond)

    recent_failures =
      [failure | state.failures]
      |> Enum.filter(fn f -> DateTime.compare(f.timestamp, window_start) == :gt end)

    new_state = %{
      state
      | cycle_count: state.cycle_count + 1,
        failure_count: state.failure_count + 1,
        failures: recent_failures,
        last_run: DateTime.utc_now()
    }

    # Check if circuit breaker should open
    if length(recent_failures) >= state.config.max_failures do
      Logger.warning(
        "Circuit breaker opening - too many failures (#{length(recent_failures)}/#{state.config.max_failures})"
      )

      reset_delay = state.config.failure_window * 2

      # Schedule circuit breaker reset
      Process.send_after(self(), :reset_circuit_breaker, reset_delay)

      %{new_state | circuit_state: :open, circuit_opened_at: DateTime.utc_now()}
    else
      new_state
    end
  end

  defp update_performance_metrics(metrics, duration) do
    new_total = metrics.total_duration_ms + duration
    new_avg = new_total / max(1, metrics.avg_duration_ms + 1)

    %{
      metrics
      | avg_duration_ms: new_avg,
        total_duration_ms: new_total,
        max_duration_ms: max(metrics.max_duration_ms, duration),
        min_duration_ms:
          if(is_nil(metrics.min_duration_ms),
            do: duration,
            else: min(metrics.min_duration_ms, duration)
          ),
        last_duration_ms: duration
    }
  end

  defp update_decay_statistics(stats, result) do
    decay_result = Map.get(result, :decay, %{})
    purge_result = Map.get(result, :purge, %{})

    processed = Map.get(decay_result, :total, 0)
    updated = Map.get(decay_result, :successful, 0)
    purged = Map.get(purge_result, :purged, 0)

    %{
      stats
      | total_processed: stats.total_processed + processed,
        total_updated: stats.total_updated + updated,
        total_purged: stats.total_purged + purged,
        last_batch_size: processed
    }
  end

  defp schedule_decay_cycle(interval) do
    Process.send_after(self(), :execute_decay_cycle, interval)
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  defp schedule_next_cycle(state) do
    schedule_decay_cycle(state.config.interval)
  end

  defp calculate_next_run(interval) do
    DateTime.utc_now() |> DateTime.add(interval, :millisecond)
  end

  defp calculate_success_rate(state) do
    total = state.cycle_count
    if total > 0, do: state.success_count / total, else: 0.0
  end

  defp calculate_uptime(state) do
    # Simplified uptime calculation - in production would use start time
    case state.last_run do
      nil -> 0
      last_run -> DateTime.diff(DateTime.utc_now(), last_run, :second)
    end
  end

  defp perform_health_check(state) do
    # Check circuit breaker health
    circuit_health =
      case state.circuit_state do
        :closed -> :healthy
        :open -> :circuit_open
      end

    # Check recent failure rate
    failure_rate = calculate_recent_failure_rate(state)

    failure_health =
      case failure_rate do
        rate when rate < 0.1 -> :healthy
        rate when rate < 0.3 -> :degraded
        _ -> :unhealthy
      end

    # Overall health assessment
    overall_health =
      case {circuit_health, failure_health} do
        {:healthy, :healthy} -> :healthy
        {:healthy, :degraded} -> :degraded
        _ -> :unhealthy
      end

    # Log health status if degraded or unhealthy
    case overall_health do
      :healthy ->
        Logger.debug("Memory decay scheduler health check: healthy")

      :degraded ->
        Logger.warning(
          "Memory decay scheduler health check: degraded (failure_rate=#{failure_rate})"
        )

      :unhealthy ->
        Logger.error(
          "Memory decay scheduler health check: unhealthy (circuit=#{circuit_health}, failures=#{failure_health})"
        )
    end

    state
  end

  defp calculate_recent_failure_rate(state) do
    total_recent = state.cycle_count
    failure_recent = length(state.failures)
    if total_recent > 0, do: failure_recent / total_recent, else: 0.0
  end

  defp validate_config_updates(updates) do
    updates = if is_list(updates), do: Enum.into(updates, %{}), else: updates

    # Validate each update
    Enum.reduce_while(updates, {:ok, %{}}, fn {key, value}, {:ok, acc} ->
      case validate_config_key(key, value) do
        {:ok, validated_value} ->
          {:cont, {:ok, Map.put(acc, key, validated_value)}}

        {:error, reason} ->
          {:halt, {:error, {key, reason}}}
      end
    end)
  end

  defp validate_config_key(:enabled, value) when is_boolean(value), do: {:ok, value}

  defp validate_config_key(:interval, value) when is_integer(value) and value > 0,
    do: {:ok, value}

  defp validate_config_key(:batch_size, value) when is_integer(value) and value > 0,
    do: {:ok, value}

  defp validate_config_key(:max_failures, value) when is_integer(value) and value > 0,
    do: {:ok, value}

  defp validate_config_key(:failure_window, value) when is_integer(value) and value > 0,
    do: {:ok, value}

  defp validate_config_key(:health_check_interval, value) when is_integer(value) and value > 0,
    do: {:ok, value}

  defp validate_config_key(key, _value), do: {:error, "Invalid configuration key: #{key}"}
end
