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
  use PrismaticCore.InvariantAnnotation

  alias PrismaticIntelligenceFusion.{
    AcademyContextInjector,
    DdIntegrator,
    KnowledgeGraphUpdater,
    OsintAdapter,
    SessionRegistry,
    TrinityGateVerifier
  }

  require Logger

  invariant(:health_status_bounded,
    level: :L1,
    description: "Health status is bounded to :healthy, :degraded, :unhealthy",
    verification: :test
  )

  invariant(:check_interval_positive,
    level: :L1,
    description: "Health check interval is always positive",
    verification: :test
  )

  # 30 seconds
  @health_check_interval 30_000
  # 1 minute
  @performance_check_interval 60_000
  # 1 hour
  @metrics_retention_minutes 60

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

    {:noreply, %{state | last_health_check: DateTime.utc_now(), health_status: health_status, current_alerts: alerts}}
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

    {:noreply, %{state | last_performance_check: DateTime.utc_now(), performance_metrics: metrics}}
  end

  ## Private Functions

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp schedule_performance_check do
    Process.send_after(self(), :performance_check, @performance_check_interval)
  end

  defp perform_full_health_check do
    # Run all component health checks in parallel with 4s timeout per check
    component_names = [
      :session_registry,
      :osint_adapter,
      :dd_integrator,
      :academy_injector,
      :trinity_verifier,
      :knowledge_graph
    ]

    components =
      component_names
      |> Task.async_stream(
        fn name -> {name, check_component_health(name)} end,
        timeout: 4_000,
        on_timeout: :kill_task,
        ordered: false
      )
      |> Enum.reduce(%{}, fn
        {:ok, {name, result}}, acc -> Map.put(acc, name, result)
        {:exit, _reason}, acc -> acc
      end)
      |> then(fn results ->
        # Fill in defaults for any timed-out checks
        Enum.reduce(component_names, results, fn name, acc ->
          Map.put_new(acc, name, %{status: :timeout, error: "Health check timed out"})
        end)
      end)

    %{
      overall_status: :healthy,
      timestamp: DateTime.utc_now(),
      components: components,
      system_metrics: collect_system_metrics(),
      pipeline_stats: collect_pipeline_stats()
    }
    |> calculate_overall_status()
  end

  defp check_component_health(:session_registry) do
    case SessionRegistry.health_check() do
      {:ok, stats} ->
        # health_check/0 returns {healthy_sessions, unhealthy_sessions, dead_sessions_cleaned};
        # active_sessions/total_sessions live on get_statistics/0. Merge defensively.
        extra =
          case SessionRegistry.get_statistics() do
            {:ok, s} -> s
            _ -> %{}
          end

        %{
          status: :healthy,
          active_sessions: Map.get(extra, :active_sessions, Map.get(stats, :healthy_sessions, 0)),
          total_sessions: Map.get(extra, :total_sessions, 0),
          memory_usage: Map.get(extra, :memory_usage, 0),
          healthy_sessions: Map.get(stats, :healthy_sessions, 0),
          dead_sessions_cleaned: Map.get(stats, :dead_sessions_cleaned, 0),
          response_time_ms: measure_response_time(fn -> SessionRegistry.get_statistics() end)
        }

      {:error, reason} ->
        %{status: :unhealthy, error: reason}
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError, KeyError] ->
      %{status: :error, error: inspect(e)}
  catch
    :exit, reason -> %{status: :error, error: inspect(reason)}
  end

  defp check_component_health(:osint_adapter) do
    response_time =
      measure_response_time(fn ->
        GenServer.call(OsintAdapter, :health_check, 5_000)
      end)

    %{
      status: :healthy,
      response_time_ms: response_time,
      tool_registry_size: get_tool_registry_size(),
      active_executions: get_active_osint_executions()
    }
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] -> %{status: :error, error: inspect(e)}
  catch
    :exit, reason -> %{status: :error, error: inspect(reason)}
  end

  defp check_component_health(:dd_integrator) do
    response_time =
      measure_response_time(fn ->
        GenServer.call(DdIntegrator, :health_check, 5_000)
      end)

    %{
      status: :healthy,
      response_time_ms: response_time,
      pending_integrations: get_pending_dd_integrations(),
      integration_success_rate: get_dd_integration_success_rate()
    }
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] -> %{status: :error, error: inspect(e)}
  catch
    :exit, reason -> %{status: :error, error: inspect(reason)}
  end

  defp check_component_health(:academy_injector) do
    response_time =
      measure_response_time(fn ->
        GenServer.call(AcademyContextInjector, :health_check, 5_000)
      end)

    %{
      status: :healthy,
      response_time_ms: response_time,
      pending_generations: get_pending_academy_generations(),
      generation_success_rate: get_academy_generation_success_rate()
    }
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] -> %{status: :error, error: inspect(e)}
  catch
    :exit, reason -> %{status: :error, error: inspect(reason)}
  end

  defp check_component_health(:trinity_verifier) do
    response_time =
      measure_response_time(fn ->
        GenServer.call(TrinityGateVerifier, :health_check, 5_000)
      end)

    %{
      status: :healthy,
      response_time_ms: response_time,
      verification_queue_size: get_verification_queue_size(),
      verification_success_rate: get_verification_success_rate()
    }
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] -> %{status: :error, error: inspect(e)}
  catch
    :exit, reason -> %{status: :error, error: inspect(reason)}
  end

  defp check_component_health(:knowledge_graph) do
    response_time =
      measure_response_time(fn ->
        GenServer.call(KnowledgeGraphUpdater, :health_check, 5_000)
      end)

    %{
      status: :healthy,
      response_time_ms: response_time,
      pending_updates: get_pending_graph_updates(),
      update_success_rate: get_graph_update_success_rate()
    }
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] -> %{status: :error, error: inspect(e)}
  catch
    :exit, reason -> %{status: :error, error: inspect(reason)}
  end

  defp collect_system_metrics do
    memory_areas = :erlang.system_info(:allocated_areas)

    total_memory =
      memory_areas
      |> Enum.map(fn
        {_name, size} when is_integer(size) -> size
        {_name, size, _} when is_integer(size) -> size
        _ -> 0
      end)
      |> Enum.sum()

    %{
      memory_usage_mb: total_memory / (1024 * 1024),
      process_count: :erlang.system_info(:process_count),
      scheduler_utilization: get_scheduler_utilization(),
      ets_table_count: length(:ets.all()),
      message_queue_lengths: get_message_queue_lengths()
    }
  end

  defp collect_pipeline_stats do
    sessions =
      case SessionRegistry.list_sessions() do
        {:ok, s} -> s
        _ -> []
      end

    %{
      active_sessions: length(sessions),
      sessions_by_status: group_sessions_by_status(sessions),
      average_session_age: calculate_average_session_age(sessions),
      pipeline_throughput: calculate_pipeline_throughput()
    }
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError, UndefinedFunctionError] ->
      Logger.debug("Pipeline stats collection failed: #{inspect(e)}")
      %{active_sessions: 0, sessions_by_status: %{}, average_session_age: 0, pipeline_throughput: 0}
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
    unhealthy_components =
      components
      |> Enum.filter(fn {_name, status} -> status.status != :healthy end)
      |> Enum.map(fn {name, _status} -> name end)

    overall_status =
      cond do
        unhealthy_components == [] -> :healthy
        length(unhealthy_components) < 3 -> :degraded
        true -> :unhealthy
      end

    Map.merge(health, %{overall_status: overall_status, unhealthy_components: unhealthy_components})
  end

  defp generate_alerts(health_status) do
    []
    |> check_response_time_alerts(health_status)
    |> check_memory_usage_alerts(health_status)
    |> check_error_rate_alerts(health_status)
    |> check_component_health_alerts(health_status)
  end

  defp check_response_time_alerts(alerts, health_status) do
    slow_components =
      health_status.components
      |> Enum.filter(fn {_name, status} ->
        Map.get(status, :response_time_ms, 0) > @thresholds.osint_execution_ms
      end)

    case slow_components do
      [] ->
        alerts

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

  @spec check_error_rate_alerts([map()], map()) :: [map()]
  defp check_error_rate_alerts(alerts, health_status) do
    error_metrics = Map.get(health_status, :pipeline_stats, %{})
    error_rate = get_pipeline_error_rate(error_metrics)

    if error_rate > @thresholds.error_rate_percent do
      alert = %{
        type: :error_rate,
        severity: :warning,
        message: "High error rate detected: #{Float.round(error_rate, 2)}%",
        details: %{error_rate_percent: error_rate, threshold_percent: @thresholds.error_rate_percent},
        timestamp: DateTime.utc_now()
      }

      [alert | alerts]
    else
      alerts
    end
  end

  @spec get_pipeline_error_rate(map()) :: float()
  defp get_pipeline_error_rate(pipeline_stats) do
    sessions_by_status = Map.get(pipeline_stats, :sessions_by_status, %{})
    failed = Map.get(sessions_by_status, :failed, 0) + Map.get(sessions_by_status, :error, 0)
    total = sessions_by_status |> Map.values() |> Enum.sum()

    if total > 0 do
      failed / total * 100.0
    else
      0.0
    end
  rescue
    e in [RuntimeError, ArgumentError, ArithmeticError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0.0
  end

  defp check_component_health_alerts(alerts, health_status) do
    unhealthy_components = Map.get(health_status, :unhealthy_components, [])

    case unhealthy_components do
      [] ->
        alerts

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
      Logger.warning("Intelligence Fusion Alert: #{alert.message}", alert: alert, component: :intelligence_fusion)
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
    cutoff =
      DateTime.utc_now()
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
    case :ets.info(:osint_tool_registry) do
      :undefined -> 0
      info -> Keyword.get(info, :size, 0)
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0
  end

  @spec get_active_osint_executions() :: non_neg_integer()
  defp get_active_osint_executions do
    # Query the OsintAdapter's ETS run map for active (in-flight) runs
    case :ets.info(:fusion_osint_run_map) do
      :undefined -> 0
      info -> Keyword.get(info, :size, 0)
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0
  end

  @spec get_pending_dd_integrations() :: non_neg_integer()
  defp get_pending_dd_integrations do
    # Check DD Scheduler status for pending/running groups
    if Process.whereis(PrismaticDd.Scheduler) do
      case PrismaticDd.Scheduler.status() do
        {:ok, status} ->
          schedules = Map.get(status, :schedules, %{})

          schedules
          |> Map.values()
          |> Enum.count(fn schedule ->
            Map.get(schedule, :status) == :running or Map.get(schedule, :status) == :pending
          end)

        _ ->
          0
      end
    else
      0
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0
  end

  @spec get_dd_integration_success_rate() :: float()
  defp get_dd_integration_success_rate do
    if Process.whereis(DdIntegrator) do
      case DdIntegrator.get_statistics() do
        {:ok, stats} ->
          created = Map.get(stats, :entities_created, 0)
          correlated = Map.get(stats, :entities_correlated, 0)
          failed = Map.get(stats, :entities_failed, 0)
          total = created + correlated + failed

          if total > 0 do
            Float.round((created + correlated) / total * 100.0, 1)
          else
            100.0
          end

        _ ->
          100.0
      end
    else
      100.0
    end
  rescue
    e in [RuntimeError, ArgumentError, ArithmeticError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      100.0
  end

  @spec get_pending_academy_generations() :: non_neg_integer()
  defp get_pending_academy_generations do
    # Check active sessions that are in the academy_generating phase
    case :ets.info(:intelligence_sessions) do
      :undefined ->
        0

      _info ->
        :intelligence_sessions
        |> :ets.tab2list()
        |> Enum.count(fn {_session_id, pid, _metadata} ->
          try do
            if Process.alive?(pid) do
              state = GenServer.call(pid, :get_state, 1_000)
              state.status == :academy_generating
            else
              false
            end
          catch
            :exit, _ -> false
          end
        end)
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0
  end

  @spec get_academy_generation_success_rate() :: float()
  defp get_academy_generation_success_rate do
    if Process.whereis(AcademyContextInjector) do
      case AcademyContextInjector.get_statistics() do
        {:ok, stats} ->
          generated = Map.get(stats, :cases_generated, 0)
          failed = Map.get(stats, :cases_failed, 0)
          total = generated + failed

          if total > 0 do
            Float.round(generated / total * 100.0, 1)
          else
            100.0
          end

        _ ->
          100.0
      end
    else
      100.0
    end
  rescue
    e in [RuntimeError, ArgumentError, ArithmeticError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      100.0
  end

  @spec get_verification_queue_size() :: non_neg_integer()
  defp get_verification_queue_size do
    if Process.whereis(TrinityGateVerifier) do
      # Check the GenServer's message queue length as proxy for pending verifications
      case Process.info(Process.whereis(TrinityGateVerifier), :message_queue_len) do
        {:message_queue_len, len} -> len
        nil -> 0
      end
    else
      0
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0
  end

  @spec get_verification_success_rate() :: float()
  defp get_verification_success_rate do
    if Process.whereis(TrinityGateVerifier) do
      case TrinityGateVerifier.get_statistics() do
        {:ok, stats} ->
          Map.get(stats, :pass_rate_pct, 100.0)

        _ ->
          100.0
      end
    else
      100.0
    end
  rescue
    e in [RuntimeError, ArgumentError, ArithmeticError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      100.0
  end

  @spec get_pending_graph_updates() :: non_neg_integer()
  defp get_pending_graph_updates do
    if Process.whereis(KnowledgeGraphUpdater) do
      # Check the GenServer's message queue as proxy for pending graph operations
      case Process.info(Process.whereis(KnowledgeGraphUpdater), :message_queue_len) do
        {:message_queue_len, len} -> len
        nil -> 0
      end
    else
      0
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0
  end

  @spec get_graph_update_success_rate() :: float()
  defp get_graph_update_success_rate do
    if Process.whereis(KnowledgeGraphUpdater) do
      case KnowledgeGraphUpdater.get_statistics() do
        {:ok, stats} ->
          persisted = Map.get(stats, :sessions_persisted, 0)
          failed = Map.get(stats, :updates_failed, 0)
          total = persisted + failed

          if total > 0 do
            Float.round(persisted / total * 100.0, 1)
          else
            100.0
          end

        _ ->
          100.0
      end
    else
      100.0
    end
  rescue
    e in [RuntimeError, ArgumentError, ArithmeticError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      100.0
  end

  @spec get_scheduler_utilization() :: float()
  defp get_scheduler_utilization do
    scheduler_count = :erlang.system_info(:schedulers_online)

    # Use :recon_alloc or scheduler wall time if available, otherwise
    # approximate from run queue length as a non-blocking alternative
    run_queue_len = :erlang.statistics(:total_run_queue_lengths_all)

    # Approximate utilization: run_queue_length / scheduler_count * 100
    # This gives a snapshot without requiring Process.sleep between samples
    utilization = run_queue_len / max(scheduler_count, 1) * 100.0

    # Cap at 100%
    min(utilization, 100.0) |> Float.round(2)
  rescue
    e in [RuntimeError, ArgumentError, ArithmeticError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0.0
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
    |> Map.new(fn {status, group} -> {status, length(group)} end)
  end

  defp calculate_average_session_age(sessions) do
    case sessions do
      [] ->
        0

      _ ->
        now = DateTime.utc_now()

        total_age =
          sessions
          |> Enum.map(fn session -> DateTime.diff(now, session.started_at, :second) end)
          |> Enum.sum()

        round(total_age / length(sessions))
    end
  end

  @spec calculate_pipeline_throughput() :: float()
  defp calculate_pipeline_throughput do
    if Process.whereis(SessionRegistry) do
      case SessionRegistry.get_statistics() do
        {:ok, stats} ->
          total = Map.get(stats, :total_sessions, 0)
          uptime_seconds = Map.get(stats, :uptime_seconds, 0)

          if uptime_seconds > 0 do
            # Sessions per minute
            Float.round(total / uptime_seconds * 60.0, 2)
          else
            0.0
          end

        _ ->
          0.0
      end
    else
      0.0
    end
  rescue
    e in [RuntimeError, ArgumentError, ArithmeticError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0.0
  end

  @spec get_session_performance_metrics() :: map()
  defp get_session_performance_metrics do
    if Process.whereis(SessionRegistry) do
      case SessionRegistry.get_statistics() do
        {:ok, stats} ->
          %{
            average_startup_time:
              measure_response_time(fn ->
                SessionRegistry.get_statistics()
              end),
            average_completion_time: Map.get(stats, :average_completion_time, 0),
            success_rate: Map.get(stats, :success_rate, 0.0),
            active_sessions: Map.get(stats, :active_sessions, 0),
            total_sessions: Map.get(stats, :total_sessions, 0),
            sessions_by_status: Map.get(stats, :sessions_by_status, %{})
          }

        _ ->
          default_session_metrics()
      end
    else
      default_session_metrics()
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Session performance metrics failed: #{inspect(e)}")
      default_session_metrics()
  end

  @spec default_session_metrics() :: map()
  defp default_session_metrics do
    %{
      average_startup_time: 0,
      average_completion_time: 0,
      success_rate: 0.0,
      active_sessions: 0,
      total_sessions: 0,
      sessions_by_status: %{}
    }
  end

  @spec get_component_performance_metrics() :: map()
  defp get_component_performance_metrics do
    # Measure real response times for each component's statistics call
    osint_time = measure_component_time(OsintAdapter)
    dd_time = measure_component_time(DdIntegrator)
    academy_time = measure_component_time(AcademyContextInjector)
    trinity_time = measure_component_time(TrinityGateVerifier)

    %{
      osint_average_execution_time: osint_time,
      dd_average_integration_time: dd_time,
      academy_average_generation_time: academy_time,
      trinity_average_verification_time: trinity_time
    }
  end

  @spec measure_component_time(module()) :: non_neg_integer()
  defp measure_component_time(module) do
    if Process.whereis(module) do
      measure_response_time(fn ->
        GenServer.call(module, :get_statistics, 5_000)
      end)
    else
      0
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0
  end

  @spec get_error_metrics() :: map()
  defp get_error_metrics do
    # Collect error counts from each component's statistics
    osint_errors = get_component_error_count(OsintAdapter, :executions_failed)
    dd_errors = get_component_error_count(DdIntegrator, :entities_failed)
    academy_errors = get_component_error_count(AcademyContextInjector, :cases_failed)
    trinity_errors = get_component_error_count(TrinityGateVerifier, :verifications_failed)
    graph_errors = get_component_error_count(KnowledgeGraphUpdater, :updates_failed)

    total_errors = osint_errors + dd_errors + academy_errors + trinity_errors + graph_errors

    # Calculate overall error rate from session statistics
    error_rate =
      try do
        if Process.whereis(SessionRegistry) do
          case SessionRegistry.get_statistics() do
            {:ok, stats} ->
              total_sessions = Map.get(stats, :total_sessions, 0)

              if total_sessions > 0 do
                Float.round(total_errors / total_sessions * 100.0, 2)
              else
                0.0
              end

            _ ->
              0.0
          end
        else
          0.0
        end
      rescue
        e in [RuntimeError, ArgumentError, ArithmeticError] ->
          Logger.debug("Error rate calculation failed: #{inspect(e)}")
          0.0
      end

    %{
      total_errors: total_errors,
      error_rate: error_rate,
      errors_by_component: %{
        osint_adapter: osint_errors,
        dd_integrator: dd_errors,
        academy_injector: academy_errors,
        trinity_verifier: trinity_errors,
        knowledge_graph: graph_errors
      }
    }
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Error metrics collection failed: #{inspect(e)}")

      %{
        total_errors: 0,
        error_rate: 0.0,
        errors_by_component: %{}
      }
  end

  @spec get_component_error_count(module(), atom()) :: non_neg_integer()
  defp get_component_error_count(module, error_key) do
    if Process.whereis(module) do
      case GenServer.call(module, :get_statistics, 3_000) do
        {:ok, stats} -> Map.get(stats, error_key, 0)
        _ -> 0
      end
    else
      0
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      Logger.debug("Health monitor helper failed: #{inspect(e)}")
      0
  end
end
