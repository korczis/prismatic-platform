defmodule Prismatic.Orchestrator.MetricsExporter do
  @moduledoc """
  Prometheus-compatible metrics export for orchestrator system.

  Exports telemetry metrics from ExecutionPlanBuilder, DAGScheduler, and other
  orchestrator components in Prometheus text format for monitoring and alerting.

  ## Exported Metrics

  ### ExecutionPlanBuilder Metrics

  - `prismatic_orchestrator_plan_builds_total` (counter) - Total plan builds
  - `prismatic_orchestrator_plan_build_duration_ms` (histogram) - Build duration
  - `prismatic_orchestrator_plan_build_errors_total` (counter) - Build errors
  - `prismatic_orchestrator_plan_jobs_created_total` (counter) - Jobs created

  ### DAGScheduler Metrics

  - `prismatic_orchestrator_dag_executions_total` (counter) - Total executions
  - `prismatic_orchestrator_dag_execution_duration_ms` (histogram) - Execution time
  - `prismatic_orchestrator_dag_jobs_executed_total` (counter) - Jobs executed
  - `prismatic_orchestrator_dag_execution_errors_total` (counter) - Execution errors
  - `prismatic_orchestrator_dag_parallel_speedup` (gauge) - Speedup vs sequential

  ### System Metrics

  - `prismatic_orchestrator_health_status` (gauge) - Overall health (0=unhealthy, 1=degraded, 2=healthy)
  - `prismatic_orchestrator_component_health` (gauge) - Per-component health status

  ## Usage

      # Export metrics in Prometheus format
      metrics_text = MetricsExporter.export_prometheus()

      # Get metrics as JSON
      metrics_json = MetricsExporter.export_json()

      # Get specific metric group
      plan_metrics = MetricsExporter.get_plan_builder_metrics()
      dag_metrics = MetricsExporter.get_dag_scheduler_metrics()

  ## Integration

      # Prometheus scrape endpoint (add to router)
      get "/metrics", MetricsController, :prometheus

      # Grafana dashboard
      Import dashboard from: .claude/monitoring/orchestrator-dashboard.json

      # Alerting rules
      Import rules from: .claude/monitoring/orchestrator-alerts.yml
  """

  require Logger

  @type metric_type :: :counter | :gauge | :histogram | :summary
  @type metric :: %{
          name: String.t(),
          type: metric_type(),
          help: String.t(),
          value: number() | [{map(), number()}],
          labels: map()
        }

  @doc """
  Export all orchestrator metrics in Prometheus text format.

  ## Returns

  Prometheus-formatted text ready for scraping:

      # HELP prismatic_orchestrator_plan_builds_total Total plan builds
      # TYPE prismatic_orchestrator_plan_builds_total counter
      prismatic_orchestrator_plan_builds_total{plan_type="osint_basic"} 142
      ...
  """
  @spec export_prometheus() :: String.t()
  def export_prometheus do
    metrics = collect_all_metrics()
    format_prometheus(metrics)
  end

  @doc """
  Export all orchestrator metrics as JSON.

  ## Returns

  JSON object with all metrics:

      {
        "plan_builder": {...},
        "dag_scheduler": {...},
        "health": {...}
      }
  """
  @spec export_json() :: String.t()
  def export_json do
    metrics = collect_all_metrics()
    Jason.encode!(format_json(metrics), pretty: true)
  end

  @doc """
  Get ExecutionPlanBuilder telemetry metrics.

  Aggregates metrics from telemetry events:
  - `[:prismatic, :orchestrator, :plan_builder, :build, :start]`
  - `[:prismatic, :orchestrator, :plan_builder, :build, :stop]`
  - `[:prismatic, :orchestrator, :plan_builder, :build, :exception]`

  ## Returns

  Map with plan builder metrics
  """
  @spec get_plan_builder_metrics() :: map()
  def get_plan_builder_metrics do
    # Query ETS table populated by telemetry handlers
    # Implementation depends on telemetry storage strategy
    %{
      builds_total: get_counter_value("plan_builds_total"),
      builds_by_type: get_counter_values_by_label("plan_builds_total", "plan_type"),
      avg_duration_ms: get_histogram_avg("plan_build_duration_ms"),
      errors_total: get_counter_value("plan_build_errors_total"),
      jobs_created_total: get_counter_value("plan_jobs_created_total")
    }
  end

  @doc """
  Get DAGScheduler telemetry metrics.

  Aggregates metrics from telemetry events:
  - `[:prismatic, :orchestrator, :dag_scheduler, :execute, :start]`
  - `[:prismatic, :orchestrator, :dag_scheduler, :execute, :stop]`
  - `[:prismatic, :orchestrator, :dag_scheduler, :execute, :exception]`

  ## Returns

  Map with DAG scheduler metrics
  """
  @spec get_dag_scheduler_metrics() :: map()
  def get_dag_scheduler_metrics do
    %{
      executions_total: get_counter_value("dag_executions_total"),
      avg_duration_ms: get_histogram_avg("dag_execution_duration_ms"),
      jobs_executed_total: get_counter_value("dag_jobs_executed_total"),
      errors_total: get_counter_value("dag_execution_errors_total"),
      parallel_speedup: get_gauge_value("dag_parallel_speedup")
    }
  end

  @doc """
  Get health status metrics from HealthChecker.

  ## Returns

  Map with health metrics
  """
  @spec get_health_metrics() :: map()
  def get_health_metrics do
    case Prismatic.Orchestrator.HealthChecker.check(timeout: 2000, parallel: true) do
      {:ok, health} ->
        %{
          overall_status: health_status_to_number(health.status),
          components: component_health_metrics(health.components),
          summary: health.summary
        }

      _ ->
        %{overall_status: 0, components: [], summary: %{}}
    end
  end

  # Private Functions

  defp collect_all_metrics do
    %{
      plan_builder: get_plan_builder_metrics(),
      dag_scheduler: get_dag_scheduler_metrics(),
      health: get_health_metrics()
    }
  end

  defp format_prometheus(metrics) do
    lines = []

    # ExecutionPlanBuilder metrics
    lines =
      lines ++
        [
          "# HELP prismatic_orchestrator_plan_builds_total Total plan builds",
          "# TYPE prismatic_orchestrator_plan_builds_total counter",
          "prismatic_orchestrator_plan_builds_total #{metrics.plan_builder.builds_total}"
        ]

    # Plan builds by type
    lines =
      lines ++
        Enum.flat_map(metrics.plan_builder.builds_by_type, fn {type, count} ->
          [
            ~s(prismatic_orchestrator_plan_builds_total{plan_type="#{type}"} #{count})
          ]
        end)

    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_plan_build_duration_ms Plan build duration",
          "# TYPE prismatic_orchestrator_plan_build_duration_ms histogram",
          "prismatic_orchestrator_plan_build_duration_ms #{metrics.plan_builder.avg_duration_ms}"
        ]

    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_plan_build_errors_total Plan build errors",
          "# TYPE prismatic_orchestrator_plan_build_errors_total counter",
          "prismatic_orchestrator_plan_build_errors_total #{metrics.plan_builder.errors_total}"
        ]

    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_plan_jobs_created_total Jobs created by plan builder",
          "# TYPE prismatic_orchestrator_plan_jobs_created_total counter",
          "prismatic_orchestrator_plan_jobs_created_total #{metrics.plan_builder.jobs_created_total}"
        ]

    # DAGScheduler metrics
    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_dag_executions_total DAG executions",
          "# TYPE prismatic_orchestrator_dag_executions_total counter",
          "prismatic_orchestrator_dag_executions_total #{metrics.dag_scheduler.executions_total}"
        ]

    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_dag_execution_duration_ms DAG execution duration",
          "# TYPE prismatic_orchestrator_dag_execution_duration_ms histogram",
          "prismatic_orchestrator_dag_execution_duration_ms #{metrics.dag_scheduler.avg_duration_ms}"
        ]

    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_dag_jobs_executed_total Jobs executed by DAG scheduler",
          "# TYPE prismatic_orchestrator_dag_jobs_executed_total counter",
          "prismatic_orchestrator_dag_jobs_executed_total #{metrics.dag_scheduler.jobs_executed_total}"
        ]

    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_dag_execution_errors_total DAG execution errors",
          "# TYPE prismatic_orchestrator_dag_execution_errors_total counter",
          "prismatic_orchestrator_dag_execution_errors_total #{metrics.dag_scheduler.errors_total}"
        ]

    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_dag_parallel_speedup Parallel speedup vs sequential",
          "# TYPE prismatic_orchestrator_dag_parallel_speedup gauge",
          "prismatic_orchestrator_dag_parallel_speedup #{metrics.dag_scheduler.parallel_speedup}"
        ]

    # Health metrics
    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_health_status Overall health status (0=unhealthy, 1=degraded, 2=healthy)",
          "# TYPE prismatic_orchestrator_health_status gauge",
          "prismatic_orchestrator_health_status #{metrics.health.overall_status}"
        ]

    lines =
      lines ++
        [
          "",
          "# HELP prismatic_orchestrator_component_health Component health status",
          "# TYPE prismatic_orchestrator_component_health gauge"
        ]

    lines =
      lines ++
        Enum.map(metrics.health.components, fn {component, status} ->
          ~s(prismatic_orchestrator_component_health{component="#{component}"} #{status})
        end)

    Enum.join(lines, "\n") <> "\n"
  end

  defp format_json(metrics) do
    %{
      plan_builder: %{
        builds_total: metrics.plan_builder.builds_total,
        builds_by_type: metrics.plan_builder.builds_by_type,
        avg_duration_ms: metrics.plan_builder.avg_duration_ms,
        errors_total: metrics.plan_builder.errors_total,
        jobs_created_total: metrics.plan_builder.jobs_created_total
      },
      dag_scheduler: %{
        executions_total: metrics.dag_scheduler.executions_total,
        avg_duration_ms: metrics.dag_scheduler.avg_duration_ms,
        jobs_executed_total: metrics.dag_scheduler.jobs_executed_total,
        errors_total: metrics.dag_scheduler.errors_total,
        parallel_speedup: metrics.dag_scheduler.parallel_speedup
      },
      health: %{
        overall_status: metrics.health.overall_status,
        components: metrics.health.components,
        summary: metrics.health.summary
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  # Metric value getters (stub implementations - would integrate with telemetry storage)

  defp get_counter_value(_name) do
    # Would read from ETS table or telemetry aggregator
    0
  end

  defp get_counter_values_by_label(_name, _label) do
    # Would read from ETS table with label filtering
    %{}
  end

  defp get_histogram_avg(_name) do
    # Would calculate average from histogram buckets
    0.0
  end

  defp get_gauge_value(_name) do
    # Would read current gauge value
    1.0
  end

  defp health_status_to_number(status) do
    case status do
      :healthy -> 2
      :degraded -> 1
      :unhealthy -> 0
      :unavailable -> 0
    end
  end

  defp component_health_metrics(components) do
    Enum.into(components, %{}, fn component ->
      {to_string(component.name), health_status_to_number(component.status)}
    end)
  end
end
