defmodule PrismaticWeb.ChartDataController do
  @moduledoc """
  API controller for serving real-time chart data to the dashboard and analytics views.

  This controller provides endpoints for:
  - Real-time system metrics
  - Adapter performance data
  - Historical trends
  - Latency distributions
  - Operations analytics
  """

  use PrismaticWeb, :controller

  require Logger

  # Security: Whitelists for API parameter validation (prevents atom exhaustion)
  @valid_metric_types ~w(all cpu memory storage network)a
  @valid_adapter_names ~w(all ets database search graph cache)a
  @valid_metric_names ~w(operations latency errors throughput performance health capacity)a
  @valid_time_ranges ~w(last_hour last_6hours last_24hours last_week last_month)a

  @doc """
  GET /api/chart-data/realtime
  Returns comprehensive real-time data for all dashboard charts.
  """
  @spec realtime(term(), term()) :: term()
  def realtime(conn, _params) do
    chart_data = PrismaticStorage.ChartData.get_realtime_data()

    json(conn, %{
      data: chart_data,
      status: "ok",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
    # error response regardless of what fails inside the ChartData aggregation
    # pipeline (large ETS-backed/computed data module with chained map access).
  rescue
    error ->
      Logger.error("Failed to get realtime chart data: #{inspect(error)}")

      conn
      |> put_status(:internal_server_error)
      |> json(%{error: "Failed to retrieve chart data", status: "error"})
  end

  @doc """
  GET /api/chart-data/system-health
  Returns system health metrics (CPU, Memory, Storage).
  """
  @spec system_health(term(), term()) :: term()
  def system_health(conn, params) do
    # Security: Validate metric type against whitelist
    metric_type_str = Map.get(params, "type", "all")
    metric_type = Support.AtomValidator.validate_atom(metric_type_str, @valid_metric_types, :all)

    try do
      system_data = PrismaticStorage.ChartData.get_system_health_data(metric_type)

      json(conn, %{
        data: system_data,
        status: "ok",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
      # error response regardless of what fails inside the ChartData aggregation
      # pipeline (large ETS-backed/computed data module with chained map access).
    rescue
      error ->
        Logger.error("Failed to get system health data: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to retrieve system health data", status: "error"})
    end
  end

  @doc """
  GET /api/chart-data/adapter-performance
  Returns adapter-specific performance metrics.
  """
  @spec adapter_performance(term(), term()) :: term()
  def adapter_performance(conn, params) do
    # Security: Validate adapter name against whitelist
    adapter_name =
      case Map.get(params, "adapter") do
        nil -> :all
        "all" -> :all
        name -> Support.AtomValidator.validate_atom(name, @valid_adapter_names, :all)
      end

    try do
      performance_data = PrismaticStorage.ChartData.get_adapter_performance_data(adapter_name)

      json(conn, %{
        data: performance_data,
        status: "ok",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
      # error response regardless of what fails inside the ChartData aggregation
      # pipeline (large ETS-backed/computed data module with chained map access).
    rescue
      error ->
        Logger.error("Failed to get adapter performance data: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to retrieve adapter performance data", status: "error"})
    end
  end

  @doc """
  GET /api/chart-data/operations-analytics
  Returns operations per second analytics and trends.
  """
  @spec operations_analytics(term(), term()) :: term()
  def operations_analytics(conn, _params) do
    operations_data = PrismaticStorage.ChartData.get_operations_analytics_data()

    json(conn, %{
      data: operations_data,
      status: "ok",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
    # error response regardless of what fails inside the ChartData aggregation
    # pipeline (large ETS-backed/computed data module with chained map access).
  rescue
    error ->
      Logger.error("Failed to get operations analytics data: #{inspect(error)}")

      conn
      |> put_status(:internal_server_error)
      |> json(%{error: "Failed to retrieve operations analytics data", status: "error"})
  end

  @doc """
  GET /api/chart-data/latency-analytics
  Returns latency analytics and distribution data.
  """
  @spec latency_analytics(term(), term()) :: term()
  def latency_analytics(conn, _params) do
    latency_data = PrismaticStorage.ChartData.get_latency_analytics_data()

    json(conn, %{
      data: latency_data,
      status: "ok",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
    # error response regardless of what fails inside the ChartData aggregation
    # pipeline (large ETS-backed/computed data module with chained map access).
  rescue
    error ->
      Logger.error("Failed to get latency analytics data: #{inspect(error)}")

      conn
      |> put_status(:internal_server_error)
      |> json(%{error: "Failed to retrieve latency analytics data", status: "error"})
  end

  @doc """
  GET /api/chart-data/historical
  Returns historical trend data for specific metrics.
  """
  @spec historical(term(), term()) :: term()
  def historical(conn, params) do
    # Security: Validate parameters against whitelists
    metric_name_str = Map.get(params, "metric", "operations")
    metric_name = Support.AtomValidator.validate_atom(metric_name_str, @valid_metric_names, :operations)

    time_range_str = Map.get(params, "range", "last_hour")
    time_range = Support.AtomValidator.validate_atom(time_range_str, @valid_time_ranges, :last_hour)

    try do
      historical_data = PrismaticStorage.ChartData.get_historical_data(metric_name, time_range)

      json(conn, %{
        data: historical_data,
        status: "ok",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
      # error response regardless of what fails inside the ChartData aggregation
      # pipeline (large ETS-backed/computed data module with chained map access).
    rescue
      error ->
        Logger.error("Failed to get historical data: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to retrieve historical data", status: "error"})
    end
  end

  @doc """
  GET /api/chart-data/capacity-planning
  Returns capacity planning data and projections.
  """
  @spec capacity_planning(term(), term()) :: term()
  def capacity_planning(conn, _params) do
    capacity_data = PrismaticStorage.ChartData.get_capacity_planning_data()

    json(conn, %{
      data: capacity_data,
      status: "ok",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
    # error response regardless of what fails inside the ChartData aggregation
    # pipeline (large ETS-backed/computed data module with chained map access).
  rescue
    error ->
      Logger.error("Failed to get capacity planning data: #{inspect(error)}")

      conn
      |> put_status(:internal_server_error)
      |> json(%{error: "Failed to retrieve capacity planning data", status: "error"})
  end

  @doc """
  GET /api/chart-data/migration-metrics
  Returns migration progress and statistics.
  """
  @spec migration_metrics(term(), term()) :: term()
  def migration_metrics(conn, _params) do
    migration_data = PrismaticStorage.ChartData.get_migration_chart_data()

    json(conn, %{
      data: migration_data,
      status: "ok",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
    # error response regardless of what fails inside the ChartData aggregation
    # pipeline (large ETS-backed/computed data module with chained map access).
  rescue
    error ->
      Logger.error("Failed to get migration metrics: #{inspect(error)}")

      conn
      |> put_status(:internal_server_error)
      |> json(%{error: "Failed to retrieve migration metrics", status: "error"})
  end

  @doc """
  GET /api/chart-data/adapter/:adapter_name
  Returns detailed metrics for a specific adapter.
  """
  @spec adapter_detail(term(), term()) :: term()
  def adapter_detail(conn, %{"adapter_name" => adapter_name}) do
    # Security: Validate adapter name against whitelist
    adapter_atom = Support.AtomValidator.validate_atom(adapter_name, @valid_adapter_names, :all)

    try do
      adapter_data = PrismaticStorage.ChartData.get_adapter_performance_data(adapter_atom)

      json(conn, %{
        data: adapter_data,
        status: "ok",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
      # error response regardless of what fails inside the ChartData aggregation
      # pipeline (large ETS-backed/computed data module with chained map access).
    rescue
      error ->
        Logger.error("Failed to get adapter detail data: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to retrieve adapter data", status: "error"})
    end
  end

  @doc """
  GET /api/chart-data/health-summary
  Returns a health summary suitable for status displays.
  """
  @spec health_summary(term(), term()) :: term()
  def health_summary(conn, _params) do
    chart_data = PrismaticStorage.ChartData.get_realtime_data()

    summary = %{
      overall_status: determine_overall_status(chart_data),
      total_operations: chart_data.operations_analytics.current_ops_per_second,
      average_latency: chart_data.latency_analytics.average_latency,
      error_rate: chart_data.error_tracking.total_error_rate,
      healthy_adapters: chart_data.adapter_performance.summary.healthy_adapters,
      total_adapters: chart_data.adapter_performance.summary.total_adapters,
      cpu_usage: chart_data.system_health.cpu.utilization,
      memory_usage: chart_data.system_health.memory.utilization,
      alerts_count: length(chart_data.capacity_planning.memory.capacity_alerts),
      uptime: chart_data.system_health.uptime
    }

    json(conn, %{
      data: summary,
      status: "ok",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
    # error response regardless of what fails inside the ChartData aggregation
    # pipeline (large ETS-backed/computed data module with chained map access).
  rescue
    error ->
      Logger.error("Failed to get health summary: #{inspect(error)}")

      conn
      |> put_status(:internal_server_error)
      |> json(%{error: "Failed to retrieve health summary", status: "error"})
  end

  @doc """
  POST /api/chart-data/webhook
  Webhook endpoint for external systems to push metrics.
  """
  @spec webhook(term(), term()) :: term()
  def webhook(conn, params) do
    # Validate webhook payload
    case validate_webhook_payload(params) do
      {:ok, metrics} ->
        # Process the metrics (this would integrate with the telemetry system)
        process_webhook_metrics(metrics)
        json(conn, %{status: "ok", message: "Metrics received"})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason, status: "error"})
    end

    # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
    # error response regardless of what fails while processing an externally
    # supplied webhook payload and its downstream telemetry emission.
  rescue
    error ->
      Logger.error("Failed to process webhook: #{inspect(error)}")

      conn
      |> put_status(:internal_server_error)
      |> json(%{error: "Failed to process webhook", status: "error"})
  end

  # Private helper functions

  defp determine_overall_status(chart_data) do
    error_rate = chart_data.error_tracking.total_error_rate
    cpu_usage = chart_data.system_health.cpu.utilization
    memory_usage = chart_data.system_health.memory.utilization
    healthy_adapters = chart_data.adapter_performance.summary.healthy_adapters
    total_adapters = chart_data.adapter_performance.summary.total_adapters

    cond do
      error_rate > 5 or cpu_usage > 80 or memory_usage > 90 ->
        "critical"

      error_rate > 2 or cpu_usage > 60 or memory_usage > 75 or healthy_adapters < total_adapters ->
        "warning"

      true ->
        "healthy"
    end
  end

  defp validate_webhook_payload(params) do
    required_fields = ["timestamp", "metrics"]

    if Enum.all?(required_fields, &Map.has_key?(params, &1)) do
      {:ok, params["metrics"]}
    else
      {:error, "Missing required fields: #{inspect(required_fields)}"}
    end
  end

  defp process_webhook_metrics(metrics) do
    # This would integrate with the telemetry system to store the metrics
    # For now, just log the received metrics
    Logger.info("Received webhook metrics: #{inspect(metrics)}")

    # Emit telemetry event for the received metrics
    :telemetry.execute(
      [:prismatic_storage, :webhook, :metrics_received],
      %{count: length(metrics)},
      %{source: "external", timestamp: DateTime.truncate(DateTime.utc_now(), :second)}
    )
  end
end
