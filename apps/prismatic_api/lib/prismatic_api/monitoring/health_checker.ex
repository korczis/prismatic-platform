defmodule PrismaticApi.Monitoring.HealthChecker do
  @moduledoc """
  Comprehensive health monitoring for Prismatic API.

  Provides multi-level health checking:
  - **Liveness**: Is the process alive?
  - **Readiness**: Is the service ready to accept traffic?
  - **Deep**: Are all dependencies healthy?

  ## Health Check Types

  | Type | Endpoint | Purpose |
  |------|----------|---------|
  | Liveness | `/health/live` | Kubernetes liveness probe |
  | Readiness | `/health/ready` | Kubernetes readiness probe |
  | Deep | `/health/deep` | Full dependency check |
  | Metrics | `/health/metrics` | Prometheus metrics |

  ## Response Format

  ```json
  {
    "status": "healthy",
    "timestamp": "2026-01-31T10:00:00Z",
    "checks": {
      "registry": {"status": "healthy", "latency_ms": 1},
      "cache": {"status": "healthy", "entries": 1234},
      "database": {"status": "healthy", "latency_ms": 5}
    },
    "version": "1.0.0"
  }
  ```

  ## Configuration

  ```elixir
  config :prismatic_api, PrismaticApi.Monitoring.HealthChecker,
    check_interval_ms: 30_000,
    timeout_ms: 5_000,
    checks: [:registry, :cache, :worker_pool, :resource_monitor]
  ```

  ## Telemetry Events

  - `[:prismatic_api, :health, :check]` - Health check performed
  - `[:prismatic_api, :health, :degraded]` - Health degraded
  - `[:prismatic_api, :health, :recovered]` - Health recovered
  """

  use GenServer

  require Logger

  @type health_status :: :healthy | :degraded | :unhealthy
  @type check_result :: %{
          status: health_status(),
          latency_ms: non_neg_integer(),
          details: map()
        }

  # Client API

  @doc """
  Starts the HealthChecker GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs a liveness check.

  Returns `true` if the process is alive and responsive.
  """
  @spec liveness() :: boolean()
  def liveness do
    try do
      GenServer.call(__MODULE__, :liveness, 1_000)
    catch
      :exit, _ -> false
    end
  end

  @doc """
  Performs a readiness check.

  Returns `true` if the service is ready to accept traffic.
  """
  @spec readiness() :: boolean()
  def readiness do
    try do
      GenServer.call(__MODULE__, :readiness, 5_000)
    catch
      :exit, _ -> false
    end
  end

  @doc """
  Performs a deep health check of all components.
  """
  @spec deep_check() :: map()
  def deep_check do
    GenServer.call(__MODULE__, :deep_check, 30_000)
  end

  @doc """
  Returns the current cached health status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  @doc """
  Returns the overall health status as an atom.
  """
  @spec overall_status() :: health_status()
  def overall_status do
    case status() do
      %{status: status} -> status
      _ -> :unknown
    end
  end

  @doc """
  Registers a custom health check.
  """
  @spec register_check(atom(), (-> check_result())) :: :ok
  def register_check(name, check_fn) when is_atom(name) and is_function(check_fn, 0) do
    GenServer.cast(__MODULE__, {:register_check, name, check_fn})
  end

  # Server callbacks

  @impl true
  def init(opts) do
    config = %{
      check_interval_ms: Keyword.get(opts, :check_interval_ms, 30_000),
      timeout_ms: Keyword.get(opts, :timeout_ms, 5_000),
      checks: Keyword.get(opts, :checks, [:registry, :cache, :worker_pool, :resource_monitor])
    }

    state = %{
      config: config,
      last_check: nil,
      last_status: :unknown,
      check_results: %{},
      custom_checks: %{},
      consecutive_failures: 0
    }

    # Schedule first check
    send(self(), :perform_check)

    {:ok, state}
  end

  @impl true
  def handle_call(:liveness, _from, state) do
    # Simple liveness - just respond
    {:reply, true, state}
  end

  @impl true
  def handle_call(:readiness, _from, state) do
    # Check if we're ready to serve traffic
    ready =
      case state.last_status do
        :healthy -> true
        :degraded -> true
        _ -> false
      end

    # Also check circuit breaker
    ready =
      ready and
        try do
          PrismaticApi.Pools.ResourceMonitor.can_accept_work?()
        rescue
          _ -> true
        end

    {:reply, ready, state}
  end

  @impl true
  def handle_call(:deep_check, _from, state) do
    # Perform fresh deep check
    {results, overall} = perform_all_checks(state)
    now = DateTime.utc_now()

    response = %{
      status: overall,
      timestamp: DateTime.to_iso8601(now),
      checks: results,
      version: Application.spec(:prismatic_api, :vsn) |> to_string(),
      uptime_seconds: uptime_seconds()
    }

    new_state = %{
      state
      | last_check: now,
        last_status: overall,
        check_results: results
    }

    {:reply, response, new_state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    response = %{
      status: state.last_status,
      timestamp: state.last_check && DateTime.to_iso8601(state.last_check),
      checks: state.check_results,
      consecutive_failures: state.consecutive_failures
    }

    {:reply, response, state}
  end

  @impl true
  def handle_cast({:register_check, name, check_fn}, state) do
    custom_checks = Map.put(state.custom_checks, name, check_fn)
    {:noreply, %{state | custom_checks: custom_checks}}
  end

  @impl true
  def handle_info(:perform_check, state) do
    {results, overall} = perform_all_checks(state)
    now = DateTime.utc_now()

    # Track status transitions
    previous_status = state.last_status

    consecutive_failures =
      case overall do
        :unhealthy -> state.consecutive_failures + 1
        _ -> 0
      end

    # Emit telemetry
    emit_health_check(overall, results)

    # Emit status change events
    if previous_status != overall and previous_status != :unknown do
      if overall in [:degraded, :unhealthy] do
        emit_health_degraded(overall, results)
      else
        emit_health_recovered(previous_status, results)
      end
    end

    new_state = %{
      state
      | last_check: now,
        last_status: overall,
        check_results: results,
        consecutive_failures: consecutive_failures
    }

    # Schedule next check
    schedule_check(state.config.check_interval_ms)

    {:noreply, new_state}
  end

  # Handle async task results (from timed-out checks that complete late)
  def handle_info({ref, _result}, state) when is_reference(ref) do
    Process.demonitor(ref, [:flush])
    {:noreply, state}
  end

  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state) do
    {:noreply, state}
  end

  # Private functions

  defp perform_all_checks(state) do
    # Built-in checks
    built_in_results =
      state.config.checks
      |> Enum.map(fn check ->
        {check, perform_check(check, state.config.timeout_ms)}
      end)
      |> Map.new()

    # Custom checks
    custom_results =
      state.custom_checks
      |> Enum.map(fn {name, check_fn} ->
        result = safe_run_check(check_fn, state.config.timeout_ms)
        {name, result}
      end)
      |> Map.new()

    all_results = Map.merge(built_in_results, custom_results)

    # Determine overall status
    overall = determine_overall_status(all_results)

    {all_results, overall}
  end

  defp perform_check(:registry, timeout) do
    start = System.monotonic_time(:millisecond)

    result =
      Task.async(fn ->
        count = PrismaticApi.Discovery.Registry.count()
        health = PrismaticApi.Discovery.Registry.health()
        {count, health}
      end)
      |> Task.yield(timeout)

    case result do
      {:ok, {count, :ok}} ->
        latency = System.monotonic_time(:millisecond) - start

        %{
          status: if(count > 0, do: :healthy, else: :degraded),
          latency_ms: latency,
          details: %{endpoint_count: count}
        }

      {:ok, {_count, :error}} ->
        %{status: :unhealthy, latency_ms: timeout, details: %{error: "registry unhealthy"}}

      nil ->
        %{status: :unhealthy, latency_ms: timeout, details: %{error: "timeout"}}
    end
  rescue
    e in [RuntimeError, ErlangError, ArgumentError] ->
      %{status: :unhealthy, latency_ms: 0, details: %{error: Exception.message(e)}}
  end

  defp perform_check(:cache, timeout) do
    start = System.monotonic_time(:millisecond)

    result =
      Task.async(fn ->
        PrismaticApi.Cache.CacheManager.stats()
      end)
      |> Task.yield(timeout)

    case result do
      {:ok, stats} ->
        latency = System.monotonic_time(:millisecond) - start

        %{
          status: :healthy,
          latency_ms: latency,
          details: %{
            l2_size: Map.get(stats, :l2_size, 0),
            l2_memory_mb: Float.round(Map.get(stats, :l2_memory_bytes, 0) / 1_048_576, 2)
          }
        }

      nil ->
        %{status: :degraded, latency_ms: timeout, details: %{error: "timeout"}}
    end
  rescue
    e in [RuntimeError, ErlangError, ArgumentError] ->
      %{status: :degraded, latency_ms: 0, details: %{error: Exception.message(e)}}
  end

  defp perform_check(:worker_pool, timeout) do
    start = System.monotonic_time(:millisecond)

    result =
      Task.async(fn ->
        PrismaticApi.Pools.WorkerPool.stats()
      end)
      |> Task.yield(timeout)

    case result do
      {:ok, stats} ->
        latency = System.monotonic_time(:millisecond) - start

        status =
          cond do
            stats.available == 0 -> :degraded
            stats.current_queue_size > stats.pool_size -> :degraded
            true -> :healthy
          end

        %{
          status: status,
          latency_ms: latency,
          details: %{
            active: stats.current_active,
            available: stats.available,
            queue_size: stats.current_queue_size
          }
        }

      nil ->
        %{status: :degraded, latency_ms: timeout, details: %{error: "timeout"}}
    end
  rescue
    e in [RuntimeError, ErlangError, ArgumentError] ->
      %{status: :degraded, latency_ms: 0, details: %{error: Exception.message(e)}}
  end

  defp perform_check(:resource_monitor, timeout) do
    start = System.monotonic_time(:millisecond)

    result =
      Task.async(fn ->
        PrismaticApi.Pools.ResourceMonitor.stats()
      end)
      |> Task.yield(timeout)

    case result do
      {:ok, stats} ->
        latency = System.monotonic_time(:millisecond) - start

        status =
          case stats.circuit_state do
            :closed -> :healthy
            :half_open -> :degraded
            :open -> :unhealthy
          end

        %{
          status: status,
          latency_ms: latency,
          details: %{
            circuit_state: stats.circuit_state,
            memory_mb: stats.memory_mb,
            cpu_percent: stats.cpu_percent
          }
        }

      nil ->
        %{status: :degraded, latency_ms: timeout, details: %{error: "timeout"}}
    end
  rescue
    e in [RuntimeError, ErlangError, ArgumentError] ->
      %{status: :degraded, latency_ms: 0, details: %{error: Exception.message(e)}}
  end

  defp perform_check(unknown, _timeout) do
    %{status: :unhealthy, latency_ms: 0, details: %{error: "unknown check: #{unknown}"}}
  end

  defp safe_run_check(check_fn, timeout) do
    Task.async(fn -> check_fn.() end)
    |> Task.yield(timeout)
    |> case do
      {:ok, result} -> result
      nil -> %{status: :unhealthy, latency_ms: timeout, details: %{error: "timeout"}}
    end
  rescue
    e in [RuntimeError, ErlangError, ArgumentError] ->
      %{status: :unhealthy, latency_ms: 0, details: %{error: Exception.message(e)}}
  end

  defp determine_overall_status(results) do
    statuses = Enum.map(results, fn {_name, %{status: status}} -> status end)

    cond do
      :unhealthy in statuses -> :unhealthy
      :degraded in statuses -> :degraded
      Enum.all?(statuses, &(&1 == :healthy)) -> :healthy
      true -> :degraded
    end
  end

  defp uptime_seconds do
    {uptime, _} = :erlang.statistics(:wall_clock)
    div(uptime, 1000)
  end

  defp schedule_check(interval) do
    Process.send_after(self(), :perform_check, interval)
  end

  # Telemetry

  defp emit_health_check(status, results) do
    :telemetry.execute(
      [:prismatic_api, :health, :check],
      %{check_count: map_size(results)},
      %{status: status, results: results}
    )
  end

  defp emit_health_degraded(status, results) do
    :telemetry.execute(
      [:prismatic_api, :health, :degraded],
      %{count: 1},
      %{status: status, results: results}
    )

    Logger.warning("Health status degraded to #{status}")
  end

  defp emit_health_recovered(previous_status, results) do
    :telemetry.execute(
      [:prismatic_api, :health, :recovered],
      %{count: 1},
      %{previous_status: previous_status, results: results}
    )

    Logger.info("Health status recovered from #{previous_status}")
  end
end
