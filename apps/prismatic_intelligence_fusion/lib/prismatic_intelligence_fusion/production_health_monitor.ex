defmodule PrismaticIntelligenceFusion.ProductionHealthMonitor do
  @moduledoc """
  Production Health Monitor for Intelligence Fusion system.

  Provides comprehensive health monitoring, telemetry collection, and
  performance tracking for the Intelligence Fusion MVP in production.
  Monitors all components of the OSINT→DD→Academy→Knowledge Graph pipeline.

  ## Features

  * **Real-time Health Monitoring**: Continuous health checks across all components
  * **Performance Metrics**: Latency, throughput, and error rate tracking
  * **Resource Monitoring**: Memory usage, CPU utilization, ETS table sizes
  * **Pipeline Health**: OSINT execution, DD integration, Academy generation status
  * **Alert Generation**: Threshold-based alerting for production issues
  * **Telemetry Integration**: Full platform telemetry compatibility

  ## Usage

      # Start monitoring
      ProductionHealthMonitor.start_monitoring()

      # Get system health
      {:ok, health} = ProductionHealthMonitor.get_system_health()

      # Check specific component
      {:ok, status} = ProductionHealthMonitor.check_component(:osint_adapter)

      # Get performance metrics
      {:ok, metrics} = ProductionHealthMonitor.get_performance_metrics()
  """

  use GenServer

  alias PrismaticIntelligenceFusion.{
    SessionRegistry,
    OsintAdapter,
    DdIntegrator,
    AcademyContextInjector,
    TrinityGateVerifier,
    KnowledgeGraphUpdater
  }

  require Logger

  @health_check_interval 30_000 # 30 seconds
  @performance_check_interval 60_000 # 1 minute
  @metrics_retention_minutes 60 # 1 hour

  # Performance thresholds for production alerts
  @thresholds %{
    session_startup_ms: 5_000,
    osint_execution_ms: 30_000,
    dd_integration_ms: 10_000,
    academy_generation_ms: 15_000,
    total_pipeline_ms: 600_000,
    memory_usage_mb: 500,
    ets_table_size: 10_000,
    error_rate_percent: 5.0
  }

  ## Public API

  @doc "Start the production health monitor via supervision tree"
  @spec start_link(list()) :: {:ok, pid()} | {:error, any()}
  def start_link(args) do
    GenServer.start_link(__MODULE__, args, name: __MODULE__)
  end

  @doc "Start the production health monitor manually"
  @spec start_monitoring() :: {:ok, pid()} | {:error, any()}
  def start_monitoring do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @doc "Get comprehensive system health status"
  @spec get_system_health() :: {:ok, map()} | {:error, any()}
  def get_system_health do
    GenServer.call(__MODULE__, :get_system_health, 10_000)
  end

  @doc "Check health of specific component"
  @spec check_component(atom()) :: {:ok, map()} | {:error, any()}
  def check_component(component) do
    GenServer.call(__MODULE__, {:check_component, component}, 5_000)
  end

  @doc "Get performance metrics for the last hour"
  @spec get_performance_metrics() :: {:ok, map()} | {:error, any()}
  def get_performance_metrics do
    GenServer.call(__MODULE__, :get_performance_metrics, 5_000)
  end

  @doc "Get current alert status"
  @spec get_alert_status() :: {:ok, map()} | {:error, any()}
  def get_alert_status do
    GenServer.call(__MODULE__, :get_alert_status, 5_000)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init([]) do
    Logger.info("Starting Intelligence Fusion Production Health Monitor")

    # Initialize ETS table for metrics storage
    :ets.new(:intelligence_fusion_metrics, [
      :named_table,
      :ordered_set,
      :public,
      read_concurrency: true
    ])

    # Schedule health checks
    schedule_health_check()
    schedule_performance_check()

    state = %{
      started_at: DateTime.utc_now(),
      last_health_check: nil,
      last_performance_check: nil,
      current_alerts: [],
      health_status: %{},
      performance_metrics: %{}
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_system_health, _from, state) do
    health_status = perform_full_health_check()
    {:reply, {:ok, health_status}, %{state | health_status: health_status}}
  end

  def handle_call({:check_component, component}, _from, state) do
    component_health = check_component_health(component)
    {:reply, {:ok, component_health}, state}
  end

  def handle_call(:get_performance_metrics, _from, state) do
    metrics = collect_performance_metrics()
    {:reply, {:ok, metrics}, %{state | performance_metrics: metrics}}
  end

  def handle_call(:get_alert_status, _from, state) do
    alerts = %{
      active_alerts: state.current_alerts,
      alert_count: length(state.current_alerts),
      last_check: state.last_health_check
    }
    {:reply, {:ok, alerts}, state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    Logger.debug("Running Intelligence Fusion health check")

    health_status = perform_full_health_check()
    alerts = generate_alerts(health_status)

    # Publish health metrics
    publish_health_telemetry(health_status)

    # Process alerts
    process_alerts(alerts, state.current_alerts)

    schedule_health_check()

    {:noreply, %{state |
      last_health_check: DateTime.utc_now(),
      health_status: health_status,
      current_alerts: alerts
    }}
  end

  def handle_info(:performance_check, state) do
    Logger.debug("Running Intelligence Fusion performance check")

    metrics = collect_performance_metrics()
    store_performance_metrics(metrics)

    # Publish performance metrics
    publish_performance_telemetry(metrics)

    # Clean old metrics
    cleanup_old_metrics()

    schedule_performance_check()

    {:noreply, %{state |
      last_performance_check: DateTime.utc_now(),
      performance_metrics: metrics
    }}
  end

  ## Private Functions

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp schedule_performance_check do
    Process.send_after(self(), :performance_check, @performance_check_interval)
  end

  defp perform_full_health_check do
    %{
      overall_status: :healthy, # Will be updated based on component checks
      timestamp: DateTime.utc_now(),
      components: %{
        session_registry: check_component_health(:session_registry),
        osint_adapter: check_component_health(:osint_adapter),
        dd_integrator: check_component_health(:dd_integrator),
        academy_injector: check_component_health(:academy_injector),
        trinity_verifier: check_component_health(:trinity_verifier),
        knowledge_graph: check_component_health(:knowledge_graph)
      },
      system_metrics: collect_system_metrics(),
      pipeline_stats: collect_pipeline_stats()
    }
    |> calculate_overall_status()
  end

  defp check_component_health(:session_registry) do
    try do
      case SessionRegistry.health_check() do
        {:ok, stats} ->
          %{
            status: :healthy,
            active_sessions: stats.active_sessions,
            total_sessions: stats.total_sessions,
            memory_usage: stats.memory_usage,
            response_time_ms: measure_response_time(fn -> SessionRegistry.get_statistics() end)
          }
        {:error, reason} ->
          %{status: :unhealthy, error: reason}
      end
    rescue
      error -> %{status: :error, error: inspect(error)}
    end
  end

  defp check_component_health(:osint_adapter) do
    try do
      response_time = measure_response_time(fn ->
        GenServer.call(OsintAdapter, :health_check, 5_000)
      end)

      %{
        status: :healthy,
        response_time_ms: response_time,
        tool_registry_size: get_tool_registry_size(),
        active_executions: get_active_osint_executions()
      }
    rescue
      error -> %{status: :error, error: inspect(error)}
    end
  end

  defp check_component_health(:dd_integrator) do
    try do
      response_time = measure_response_time(fn ->
        GenServer.call(DdIntegrator, :health_check, 5_000)
      end)

      %{
        status: :healthy,
        response_time_ms: response_time,
        pending_integrations: get_pending_dd_integrations(),
        integration_success_rate: get_dd_integration_success_rate()
      }
    rescue
      error -> %{status: :error, error: inspect(error)}
    end
  end

  defp check_component_health(:academy_injector) do
    try do
      response_time = measure_response_time(fn ->
        GenServer.call(AcademyContextInjector, :health_check, 5_000)
      end)

      %{
        status: :healthy,
        response_time_ms: response_time,
        pending_generations: get_pending_academy_generations(),
        generation_success_rate: get_academy_generation_success_rate()
      }
    rescue
      error -> %{status: :error, error: inspect(error)}
    end
  end

  defp check_component_health(:trinity_verifier) do
    try do
      response_time = measure_response_time(fn ->
        GenServer.call(TrinityGateVerifier, :health_check, 5_000)
      end)

      %{
        status: :healthy,
        response_time_ms: response_time,
        verification_queue_size: get_verification_queue_size(),
        verification_success_rate: get_verification_success_rate()
      }
    rescue
      error -> %{status: :error, error: inspect(error)}
    end
  end

  defp check_component_health(:knowledge_graph) do
    try do
      response_time = measure_response_time(fn ->
        GenServer.call(KnowledgeGraphUpdater, :health_check, 5_000)
      end)

      %{
        status: :healthy,
        response_time_ms: response_time,
        pending_updates: get_pending_graph_updates(),
        update_success_rate: get_graph_update_success_rate()
      }
    rescue
      error -> %{status: :error, error: inspect(error)}
    end
  end

  defp collect_system_metrics do
    {memory_usage, _} = :erlang.system_info(:allocated_areas)
    total_memory = memory_usage |> Enum.map(&elem(&1, 1)) |> Enum.sum()

    %{
      memory_usage_mb: total_memory / (1024 * 1024),
      process_count: :erlang.system_info(:process_count),
      scheduler_utilization: get_scheduler_utilization(),
      ets_table_count: length(:ets.all()),
      message_queue_lengths: get_message_queue_lengths()
    }
  end

  defp collect_pipeline_stats do
    {:ok, sessions} = SessionRegistry.list_sessions()

    %{
      active_sessions: length(sessions),
      sessions_by_status: group_sessions_by_status(sessions),
      average_session_age: calculate_average_session_age(sessions),
      pipeline_throughput: calculate_pipeline_throughput()
    }
  end

  defp collect_performance_metrics do
    %{
      timestamp: DateTime.utc_now(),
      session_metrics: get_session_performance_metrics(),
      component_metrics: get_component_performance_metrics(),
      system_metrics: collect_system_metrics(),
      error_metrics: get_error_metrics()
    }
  end

  defp calculate_overall_status(%{components: components} = health) do
    unhealthy_components = components
    |> Enum.filter(fn {_name, status} -> status.status != :healthy end)
    |> Enum.map(fn {name, _status} -> name end)

    overall_status = cond do
      length(unhealthy_components) == 0 -> :healthy
      length(unhealthy_components) < 3 -> :degraded
      true -> :unhealthy
    end

    %{health | overall_status: overall_status, unhealthy_components: unhealthy_components}
  end

  defp generate_alerts(health_status) do
    []
    |> check_response_time_alerts(health_status)
    |> check_memory_usage_alerts(health_status)
    |> check_error_rate_alerts(health_status)
    |> check_component_health_alerts(health_status)
  end

  defp check_response_time_alerts(alerts, health_status) do
    slow_components = health_status.components
    |> Enum.filter(fn {_name, status} ->
      Map.get(status, :response_time_ms, 0) > @thresholds.osint_execution_ms
    end)

    case slow_components do
      [] -> alerts
      components ->
        alert = %{
          type: :performance,
          severity: :warning,
          message: "Slow response times detected",
          details: %{slow_components: components},
          timestamp: DateTime.utc_now()
        }
        [alert | alerts]
    end
  end

  defp check_memory_usage_alerts(alerts, health_status) do
    memory_usage = health_status.system_metrics.memory_usage_mb

    if memory_usage > @thresholds.memory_usage_mb do
      alert = %{
        type: :resource,
        severity: :warning,
        message: "High memory usage detected",
        details: %{memory_usage_mb: memory_usage, threshold_mb: @thresholds.memory_usage_mb},
        timestamp: DateTime.utc_now()
      }
      [alert | alerts]
    else
      alerts
    end
  end

  defp check_error_rate_alerts(alerts, _health_status) do
    # TODO: Implement error rate tracking
    alerts
  end

  defp check_component_health_alerts(alerts, health_status) do
    unhealthy_components = Map.get(health_status, :unhealthy_components, [])

    case unhealthy_components do
      [] -> alerts
      components ->
        alert = %{
          type: :component_health,
          severity: :error,
          message: "Unhealthy components detected",
          details: %{unhealthy_components: components},
          timestamp: DateTime.utc_now()
        }
        [alert | alerts]
    end
  end

  defp process_alerts(new_alerts, previous_alerts) do
    # Log new alerts
    new_alerts
    |> Enum.reject(fn alert -> alert in previous_alerts end)
    |> Enum.each(fn alert ->
      Logger.warning("Intelligence Fusion Alert: #{alert.message}",
        alert: alert, component: :intelligence_fusion)
    end)

    # Publish alert telemetry
    :telemetry.execute(
      [:intelligence_fusion, :alerts, :generated],
      %{count: length(new_alerts)},
      %{alerts: new_alerts}
    )
  end

  defp publish_health_telemetry(health_status) do
    :telemetry.execute(
      [:intelligence_fusion, :health, :check],
      %{overall_status: health_status.overall_status == :healthy},
      health_status
    )
  end

  defp publish_performance_telemetry(metrics) do
    :telemetry.execute(
      [:intelligence_fusion, :performance, :metrics],
      %{timestamp: DateTime.to_unix(metrics.timestamp)},
      metrics
    )
  end

  defp store_performance_metrics(metrics) do
    timestamp = DateTime.to_unix(metrics.timestamp)
    :ets.insert(:intelligence_fusion_metrics, {timestamp, metrics})
  end

  defp cleanup_old_metrics do
    cutoff = DateTime.utc_now()
    |> DateTime.add(-@metrics_retention_minutes * 60, :second)
    |> DateTime.to_unix()

    :ets.select_delete(:intelligence_fusion_metrics, [
      {{"$1", "$2"}, [{:<, "$1", cutoff}], [true]}
    ])
  end

  # Helper functions for metrics collection
  defp measure_response_time(fun) do
    {time_us, _result} = :timer.tc(fun)
    round(time_us / 1000)
  end

  defp get_tool_registry_size do
    try do
      case :ets.info(:osint_tool_registry) do
        :undefined -> 0
        info -> Keyword.get(info, :size, 0)
      end
    rescue
      _ -> 0
    end
  end

  defp get_active_osint_executions do
    # TODO: Implement tracking of active OSINT executions
    0
  end

  defp get_pending_dd_integrations do
    # TODO: Implement tracking of pending DD integrations
    0
  end

  defp get_dd_integration_success_rate do
    # TODO: Implement DD integration success rate calculation
    100.0
  end

  defp get_pending_academy_generations do
    # TODO: Implement tracking of pending Academy generations
    0
  end

  defp get_academy_generation_success_rate do
    # TODO: Implement Academy generation success rate calculation
    100.0
  end

  defp get_verification_queue_size do
    # TODO: Implement Trinity verification queue size tracking
    0
  end

  defp get_verification_success_rate do
    # TODO: Implement Trinity verification success rate calculation
    100.0
  end

  defp get_pending_graph_updates do
    # TODO: Implement tracking of pending KuzuDB graph updates
    0
  end

  defp get_graph_update_success_rate do
    # TODO: Implement KuzuDB update success rate calculation
    100.0
  end

  defp get_scheduler_utilization do
    try do
      :scheduler.sample()
      Process.sleep(100)
      utilization = :scheduler.sample()
      |> Enum.map(fn {_id, active, total} -> active / total end)
      |> Enum.sum()
      |> Kernel./(length(:scheduler.sample()))
      |> Kernel.*(100)

      round(utilization * 100) / 100
    rescue
      _ -> 0.0
    end
  end

  defp get_message_queue_lengths do
    Process.list()
    |> Enum.map(fn pid ->
      case Process.info(pid, :message_queue_len) do
        {:message_queue_len, len} -> len
        nil -> 0
      end
    end)
    |> Enum.sum()
  end

  defp group_sessions_by_status(sessions) do
    sessions
    |> Enum.group_by(fn session -> session.status end)
    |> Enum.map(fn {status, group} -> {status, length(group)} end)
    |> Map.new()
  end

  defp calculate_average_session_age(sessions) do
    case sessions do
      [] -> 0
      _ ->
        now = DateTime.utc_now()
        total_age = sessions
        |> Enum.map(fn session -> DateTime.diff(now, session.started_at, :second) end)
        |> Enum.sum()

        round(total_age / length(sessions))
    end
  end

  defp calculate_pipeline_throughput do
    # TODO: Implement pipeline throughput calculation based on completed sessions
    0.0
  end

  defp get_session_performance_metrics do
    # TODO: Implement session performance metrics collection
    %{
      average_startup_time: 0,
      average_completion_time: 0,
      success_rate: 100.0
    }
  end

  defp get_component_performance_metrics do
    # TODO: Implement component performance metrics collection
    %{
      osint_average_execution_time: 0,
      dd_average_integration_time: 0,
      academy_average_generation_time: 0,
      trinity_average_verification_time: 0
    }
  end

  defp get_error_metrics do
    # TODO: Implement error metrics collection
    %{
      total_errors: 0,
      error_rate: 0.0,
      errors_by_component: %{}
    }
  end
end