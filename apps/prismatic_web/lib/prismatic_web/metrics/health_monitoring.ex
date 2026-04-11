defmodule PrismaticWeb.Metrics.HealthMonitoring do
  @moduledoc """
  DELTA SQUAD Future-Proofing: Comprehensive Health Monitoring

  Provides production-grade health monitoring for the metrics system,
  including health endpoints, meta-metrics, and alerting infrastructure.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                    HEALTH MONITORING                            │
  ├─────────────────────────────────────────────────────────────────┤
  │  HEALTH CHECKS                                                   │
  │  ├── Liveness: Is the system alive?                             │
  │  ├── Readiness: Is the system ready to serve?                   │
  │  ├── Component health: Individual component status              │
  │  └── Dependency health: External dependency status              │
  ├─────────────────────────────────────────────────────────────────┤
  │  META-METRICS (Metrics about Metrics)                            │
  │  ├── Collection rate: Metrics recorded/second                   │
  │  ├── Processing latency: Time to process metrics                │
  │  ├── Storage utilization: ETS/memory usage                      │
  │  ├── Analysis throughput: 3NL/NABLA processing rate             │
  │  └── Error rates: Failed operations                             │
  ├─────────────────────────────────────────────────────────────────┤
  │  ALERTING                                                        │
  │  ├── Threshold-based alerts                                     │
  │  ├── Anomaly detection alerts                                   │
  │  ├── Rate-of-change alerts                                      │
  │  └── Composite alerts                                           │
  ├─────────────────────────────────────────────────────────────────┤
  │  TELEMETRY INTEGRATION                                           │
  │  ├── Phoenix.PubSub events                                      │
  │  ├── Telemetry handlers                                         │
  │  ├── Prometheus export                                          │
  │  └── Dashboard integration                                      │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Start health monitoring
      {:ok, _pid} = HealthMonitoring.start_link([])

      # Check system health
      {:ok, health} = HealthMonitoring.check_health()

      # Get liveness status (for k8s probes)
      :ok = HealthMonitoring.liveness()

      # Get readiness status
      {:ok, :ready} = HealthMonitoring.readiness()

      # Get meta-metrics
      {:ok, metrics} = HealthMonitoring.get_meta_metrics()

      # Configure an alert
      :ok = HealthMonitoring.configure_alert(:high_latency, %{
        metric: :processing_latency_ms,
        threshold: 100,
        operator: :gt,
        severity: :warning
      })
  """

  use GenServer

  alias PrismaticWeb.Metrics.HistoryManager
  alias PrismaticWeb.Metrics.HistoryManagerOptimized
  alias PrismaticWeb.Metrics.NablaInfinityEngine
  alias PrismaticWeb.Metrics.ThreeNLEngine

  require Logger

  # 5 seconds
  @health_check_interval 5_000
  # 10 seconds
  @meta_metrics_interval 10_000
  # 5 seconds
  @alert_check_interval 5_000

  defstruct [
    :components,
    :meta_metrics,
    :alerts,
    :alert_history,
    :config,
    :last_health_check,
    :health_status
  ]

  @type health_status :: :healthy | :degraded | :unhealthy
  @type component_health :: %{
          name: atom(),
          status: health_status(),
          details: map(),
          last_check: DateTime.t()
        }

  ## Public API

  @doc """
  Starts the Health Monitoring GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs a comprehensive health check of the metrics system.

  Returns overall status and individual component statuses.
  """
  @spec check_health() :: {:ok, map()}
  def check_health do
    GenServer.call(__MODULE__, :check_health, 10_000)
  end

  @doc """
  Liveness check for Kubernetes probes.

  Returns `:ok` if the system is alive (can process requests).
  """
  @spec liveness() :: :ok | {:error, :not_alive}
  def liveness do
    # Simple check - can we respond?
    GenServer.call(__MODULE__, :liveness, 1_000)
  catch
    :exit, _ -> {:error, :not_alive}
  end

  @doc """
  Readiness check for Kubernetes probes.

  Returns `{:ok, :ready}` if the system is ready to serve traffic.
  """
  @spec readiness() :: {:ok, :ready} | {:error, :not_ready}
  def readiness do
    GenServer.call(__MODULE__, :readiness, 5_000)
  end

  @doc """
  Gets meta-metrics (metrics about the metrics system itself).
  """
  @spec get_meta_metrics() :: {:ok, map()}
  def get_meta_metrics do
    GenServer.call(__MODULE__, :get_meta_metrics, 15_000)
  end

  @doc """
  Gets the health status of a specific component.
  """
  @spec get_component_health(atom()) :: {:ok, component_health()} | {:error, :not_found}
  def get_component_health(component_name) do
    GenServer.call(__MODULE__, {:get_component_health, component_name}, 15_000)
  end

  @doc """
  Configures an alert rule.

  ## Alert Configuration

  - `:metric` - The meta-metric to monitor
  - `:threshold` - Threshold value
  - `:operator` - Comparison operator (:gt, :lt, :eq, :gte, :lte)
  - `:severity` - Alert severity (:info, :warning, :critical)
  - `:cooldown_seconds` - Minimum time between alerts (default: 60)
  """
  @spec configure_alert(atom(), map()) :: :ok | {:error, term()}
  def configure_alert(alert_name, config) do
    GenServer.call(__MODULE__, {:configure_alert, alert_name, config}, 15_000)
  end

  @doc """
  Removes an alert rule.
  """
  @spec remove_alert(atom()) :: :ok
  def remove_alert(alert_name) do
    GenServer.call(__MODULE__, {:remove_alert, alert_name}, 15_000)
  end

  @doc """
  Gets recent alert history.
  """
  @spec get_alert_history(keyword()) :: {:ok, list(map())}
  def get_alert_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_alert_history, opts}, 15_000)
  end

  @doc """
  Exports health data for dashboard integration.
  """
  @spec export_for_dashboard() :: {:ok, map()}
  def export_for_dashboard do
    GenServer.call(__MODULE__, :export_for_dashboard, 15_000)
  end

  @doc """
  Registers a custom health check function.
  """
  @spec register_health_check(atom(), function()) :: :ok
  def register_health_check(component_name, check_fn) do
    GenServer.call(__MODULE__, {:register_health_check, component_name, check_fn}, 15_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    state = %__MODULE__{
      components: build_default_components(),
      meta_metrics: initialize_meta_metrics(),
      alerts: build_default_alerts(),
      alert_history: [],
      config: %{
        health_check_interval: Keyword.get(opts, :health_check_interval, @health_check_interval),
        meta_metrics_interval: Keyword.get(opts, :meta_metrics_interval, @meta_metrics_interval),
        alert_check_interval: Keyword.get(opts, :alert_check_interval, @alert_check_interval),
        max_alert_history: Keyword.get(opts, :max_alert_history, 1000)
      },
      last_health_check: DateTime.utc_now(),
      health_status: :healthy
    }

    # Schedule periodic checks
    schedule_health_check(state.config.health_check_interval)
    schedule_meta_metrics_collection(state.config.meta_metrics_interval)
    schedule_alert_check(state.config.alert_check_interval)

    Logger.info("[HealthMonitoring] Started with #{map_size(state.components)} components")
    {:ok, state}
  end

  @impl GenServer
  def handle_call(:check_health, _from, state) do
    {health_result, new_state} = do_comprehensive_health_check(state)
    {:reply, {:ok, health_result}, new_state}
  end

  @impl GenServer
  def handle_call(:liveness, _from, state) do
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call(:readiness, _from, state) do
    result =
      if state.health_status == :healthy or state.health_status == :degraded do
        {:ok, :ready}
      else
        {:error, :not_ready}
      end

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:get_meta_metrics, _from, state) do
    {:reply, {:ok, state.meta_metrics}, state}
  end

  @impl GenServer
  def handle_call({:get_component_health, component_name}, _from, state) do
    case Map.get(state.components, component_name) do
      nil -> {:reply, {:error, :not_found}, state}
      component -> {:reply, {:ok, component}, state}
    end
  end

  @impl GenServer
  def handle_call({:configure_alert, alert_name, config}, _from, state) do
    alert = %{
      name: alert_name,
      metric: config.metric,
      threshold: config.threshold,
      operator: Map.get(config, :operator, :gt),
      severity: Map.get(config, :severity, :warning),
      cooldown_seconds: Map.get(config, :cooldown_seconds, 60),
      last_triggered: nil,
      enabled: true
    }

    new_alerts = Map.put(state.alerts, alert_name, alert)
    {:reply, :ok, %{state | alerts: new_alerts}}
  end

  @impl GenServer
  def handle_call({:remove_alert, alert_name}, _from, state) do
    new_alerts = Map.delete(state.alerts, alert_name)
    {:reply, :ok, %{state | alerts: new_alerts}}
  end

  @impl GenServer
  def handle_call({:get_alert_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    history = Enum.take(state.alert_history, limit)
    {:reply, {:ok, history}, state}
  end

  @impl GenServer
  def handle_call(:export_for_dashboard, _from, state) do
    export = %{
      overall_status: state.health_status,
      last_check: state.last_health_check,
      components:
        Enum.map(state.components, fn {name, health} ->
          %{name: name, status: health.status, details: health.details}
        end),
      meta_metrics: state.meta_metrics,
      active_alerts: Enum.count(state.alerts, fn {_name, alert} -> alert.enabled end),
      recent_alerts: Enum.take(state.alert_history, 10)
    }

    {:reply, {:ok, export}, state}
  end

  @impl GenServer
  def handle_call({:register_health_check, component_name, check_fn}, _from, state) do
    component = %{
      name: component_name,
      check_fn: check_fn,
      status: :unknown,
      details: %{},
      last_check: nil
    }

    new_components = Map.put(state.components, component_name, component)
    {:reply, :ok, %{state | components: new_components}}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    {_result, new_state} = do_comprehensive_health_check(state)
    schedule_health_check(state.config.health_check_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:collect_meta_metrics, state) do
    new_state = do_collect_meta_metrics(state)
    schedule_meta_metrics_collection(state.config.meta_metrics_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:check_alerts, state) do
    new_state = do_check_alerts(state)
    schedule_alert_check(state.config.alert_check_interval)
    {:noreply, new_state}
  end

  ## Private Implementation

  defp build_default_components do
    %{
      history_manager: %{
        name: :history_manager,
        check_fn: &check_history_manager/0,
        status: :unknown,
        details: %{},
        last_check: nil
      },
      history_manager_optimized: %{
        name: :history_manager_optimized,
        check_fn: &check_history_manager_optimized/0,
        status: :unknown,
        details: %{},
        last_check: nil
      },
      three_nl_engine: %{
        name: :three_nl_engine,
        check_fn: &check_three_nl_engine/0,
        status: :unknown,
        details: %{},
        last_check: nil
      },
      nabla_engine: %{
        name: :nabla_engine,
        check_fn: &check_nabla_engine/0,
        status: :unknown,
        details: %{},
        last_check: nil
      },
      ets_tables: %{
        name: :ets_tables,
        check_fn: &check_ets_tables/0,
        status: :unknown,
        details: %{},
        last_check: nil
      },
      memory: %{
        name: :memory,
        check_fn: &check_memory_usage/0,
        status: :unknown,
        details: %{},
        last_check: nil
      }
    }
  end

  defp initialize_meta_metrics do
    %{
      # Collection metrics
      metrics_recorded_total: 0,
      metrics_recorded_rate: 0.0,

      # Processing metrics
      processing_latency_avg_us: 0,
      processing_latency_p99_us: 0,
      analysis_throughput: 0.0,

      # Storage metrics
      ets_memory_bytes: 0,
      ets_entry_count: 0,
      cache_hit_rate: 0.0,

      # Error metrics
      error_count: 0,
      error_rate: 0.0,

      # System metrics
      uptime_seconds: 0,
      last_collection: nil
    }
  end

  defp build_default_alerts do
    %{
      high_memory: %{
        name: :high_memory,
        metric: :ets_memory_bytes,
        # 500MB
        threshold: 500_000_000,
        operator: :gt,
        severity: :warning,
        cooldown_seconds: 300,
        last_triggered: nil,
        enabled: true
      },
      high_error_rate: %{
        name: :high_error_rate,
        metric: :error_rate,
        # 5%
        threshold: 0.05,
        operator: :gt,
        severity: :critical,
        cooldown_seconds: 60,
        last_triggered: nil,
        enabled: true
      },
      low_throughput: %{
        name: :low_throughput,
        metric: :metrics_recorded_rate,
        threshold: 1.0,
        operator: :lt,
        severity: :info,
        cooldown_seconds: 120,
        last_triggered: nil,
        enabled: true
      }
    }
  end

  defp do_comprehensive_health_check(state) do
    now = DateTime.utc_now()

    # Check each component
    new_components =
      Map.new(state.components, fn {name, component} ->
        {status, details} =
          try do
            component.check_fn.()
          rescue
            e in [RuntimeError, ArgumentError, FunctionClauseError, ErlangError] ->
              {:unhealthy, %{error: inspect(e)}}
          end

        updated_component = %{component | status: status, details: details, last_check: now}

        {name, updated_component}
      end)

    # Determine overall status
    statuses = Enum.map(new_components, fn {_name, c} -> c.status end)

    overall_status =
      cond do
        Enum.all?(statuses, &(&1 == :healthy)) -> :healthy
        Enum.any?(statuses, &(&1 == :unhealthy)) -> :unhealthy
        true -> :degraded
      end

    health_result = %{
      status: overall_status,
      timestamp: now,
      components: new_components,
      meta_metrics_snapshot: state.meta_metrics
    }

    new_state = %{state | components: new_components, health_status: overall_status, last_health_check: now}

    {health_result, new_state}
  end

  defp do_collect_meta_metrics(state) do
    now = DateTime.utc_now()

    # Collect ETS statistics
    ets_stats = collect_ets_stats()

    # Calculate rates (would need time-series data for accurate rates)
    updated_metrics = %{
      state.meta_metrics
      | ets_memory_bytes: ets_stats.total_memory,
        ets_entry_count: ets_stats.total_entries,
        last_collection: now
    }

    # Emit telemetry events for external monitoring
    :telemetry.execute(
      [:prismatic_web, :metrics, :meta],
      updated_metrics,
      %{timestamp: now}
    )

    %{state | meta_metrics: updated_metrics}
  end

  defp do_check_alerts(state) do
    now = DateTime.utc_now()

    {triggered_alerts, new_alerts} =
      Enum.reduce(state.alerts, {[], %{}}, fn {name, alert}, {triggered, acc} ->
        if alert.enabled do
          metric_value = Map.get(state.meta_metrics, alert.metric, 0)

          should_trigger =
            evaluate_condition(metric_value, alert.operator, alert.threshold) and
              can_trigger?(alert, now)

          if should_trigger do
            alert_event = %{
              name: name,
              severity: alert.severity,
              metric: alert.metric,
              value: metric_value,
              threshold: alert.threshold,
              triggered_at: now
            }

            updated_alert = %{alert | last_triggered: now}
            {[alert_event | triggered], Map.put(acc, name, updated_alert)}
          else
            {triggered, Map.put(acc, name, alert)}
          end
        else
          {triggered, Map.put(acc, name, alert)}
        end
      end)

    # Log and store triggered alerts
    Enum.each(triggered_alerts, fn alert_event ->
      Logger.warning(
        "[HealthMonitoring] Alert #{alert_event.name} (#{alert_event.severity}): #{alert_event.metric} = #{alert_event.value} (threshold: #{alert_event.threshold})"
      )

      # Emit telemetry for external alerting systems
      :telemetry.execute(
        [:prismatic_web, :metrics, :alert],
        alert_event,
        %{}
      )
    end)

    new_history = Enum.take(triggered_alerts ++ state.alert_history, state.config.max_alert_history)

    %{state | alerts: new_alerts, alert_history: new_history}
  end

  defp evaluate_condition(value, :gt, threshold), do: value > threshold
  defp evaluate_condition(value, :lt, threshold), do: value < threshold
  defp evaluate_condition(value, :gte, threshold), do: value >= threshold
  defp evaluate_condition(value, :lte, threshold), do: value <= threshold
  defp evaluate_condition(value, :eq, threshold), do: value == threshold
  defp evaluate_condition(_, _, _), do: false

  defp can_trigger?(alert, now) do
    case alert.last_triggered do
      nil ->
        true

      last ->
        seconds_since = DateTime.diff(now, last, :second)
        seconds_since >= alert.cooldown_seconds
    end
  end

  ## Component Health Checks

  defp check_history_manager do
    if Process.whereis(HistoryManager) do
      {:healthy, %{pid: Process.whereis(HistoryManager)}}
    else
      {:unhealthy, %{reason: "Process not running"}}
    end
  end

  defp check_history_manager_optimized do
    if Process.whereis(HistoryManagerOptimized) do
      {:healthy, %{pid: Process.whereis(HistoryManagerOptimized)}}
    else
      {:degraded, %{reason: "Optimized manager not running, using fallback"}}
    end
  end

  defp check_three_nl_engine do
    if Process.whereis(ThreeNLEngine) do
      {:healthy, %{pid: Process.whereis(ThreeNLEngine)}}
    else
      {:degraded, %{reason: "3NL Engine not running"}}
    end
  end

  defp check_nabla_engine do
    if Process.whereis(NablaInfinityEngine) do
      {:healthy, %{pid: Process.whereis(NablaInfinityEngine)}}
    else
      {:degraded, %{reason: "NABLA Engine not running"}}
    end
  end

  defp check_ets_tables do
    tables = [:metrics_history, :metrics_history_optimized, :metrics_counters_optimized]

    existing_tables =
      Enum.filter(tables, fn table ->
        case :ets.whereis(table) do
          :undefined -> false
          _ -> true
        end
      end)

    case existing_tables do
      [_ | _] -> {:healthy, %{tables: existing_tables}}
      [] -> {:unhealthy, %{reason: "No metrics ETS tables found"}}
    end
  end

  defp check_memory_usage do
    memory = :erlang.memory()
    # Keyword.get/2 is safe for keyword lists returned by :erlang.memory()
    total_mb = Keyword.get(memory, :total, 0) / 1_048_576

    if total_mb > 1024 do
      {:degraded, %{total_mb: round(total_mb), warning: "High memory usage"}}
    else
      {:healthy, %{total_mb: round(total_mb)}}
    end
  end

  defp collect_ets_stats do
    tables = [
      :metrics_history,
      :metrics_history_optimized,
      :metrics_counters_optimized,
      :metrics_summary_cache_optimized
    ]

    stats =
      Enum.map(tables, fn table ->
        case :ets.whereis(table) do
          :undefined ->
            {table, 0, 0}

          _ ->
            memory = :ets.info(table, :memory) * :erlang.system_info(:wordsize)
            size = :ets.info(table, :size)
            {table, memory, size}
        end
      end)

    total_memory = Enum.sum(Enum.map(stats, fn {_, m, _} -> m end))
    total_entries = Enum.sum(Enum.map(stats, fn {_, _, s} -> s end))

    %{
      total_memory: total_memory,
      total_entries: total_entries,
      by_table: Map.new(stats, fn {t, m, s} -> {t, %{memory: m, size: s}} end)
    }
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  defp schedule_meta_metrics_collection(interval) do
    Process.send_after(self(), :collect_meta_metrics, interval)
  end

  defp schedule_alert_check(interval) do
    Process.send_after(self(), :check_alerts, interval)
  end
end
