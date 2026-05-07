defmodule PrismaticStorage.Telemetry.PrometheusExporter do
  @moduledoc """
  Prometheus metrics exporter for PrismaticStorage telemetry data.

  This module converts telemetry data from various collectors into Prometheus
  text format for scraping by Prometheus servers.

  ## Prometheus Format

  The exporter produces metrics in Prometheus text exposition format:

      # HELP metric_name Description of the metric
      # TYPE metric_name metric_type
      metric_name{label1="value1",label2="value2"} metric_value timestamp

  ## Metric Types

  - **Counter**: Cumulative metric that only increases (operation counts, errors)
  - **Gauge**: Metric that can go up or down (memory usage, active connections)
  - **Histogram**: Samples observations and counts them in buckets (latency)
  - **Summary**: Similar to histogram but calculates quantiles

  ## Usage

      # Get all metrics in Prometheus format
      metrics_text = PrometheusExporter.export()

      # Get metrics with custom timestamp
      metrics_text = PrometheusExporter.export(timestamp: System.system_time(:millisecond))
  """

  alias PrismaticStorage.Telemetry
  alias PrismaticStorage.TelemetryCoordinator

  @doc """
  Exports all telemetry metrics in Prometheus text format.

  ## Options

  - `:timestamp` - Custom timestamp in milliseconds (default: current time)
  - `:include_help` - Include HELP and TYPE comments (default: true)

  ## Examples

      iex> output = PrismaticStorage.Telemetry.PrometheusExporter.export()
      iex> is_binary(output)
      true

      iex> output = PrismaticStorage.Telemetry.PrometheusExporter.export(include_help: false)
      iex> is_binary(output)
      true
  """
  @spec export(term()) :: term()
  def export(opts \\ []) do
    timestamp = Keyword.get(opts, :timestamp, System.system_time(:millisecond))
    include_help = Keyword.get(opts, :include_help, true)

    metrics = collect_all_metrics()

    metrics
    |> format_metrics(timestamp, include_help)
    |> Enum.join("\n")
    |> Kernel.<>("\n")
  end

  @doc """
  Collects all metrics from telemetry sources.

  Returns a structured map of metrics categorized by type.
  """
  @spec collect_all_metrics() :: term()
  def collect_all_metrics do
    %{
      vm: collect_vm_metrics(),
      adapters: collect_adapter_metrics(),
      operations: collect_operation_metrics(),
      latency: collect_latency_metrics(),
      health: collect_health_metrics()
    }
  end

  ## Private Functions - Metric Collection

  defp collect_vm_metrics do
    vm_stats = Telemetry.get_vm_stats()

    %{
      memory_total: {vm_stats.memory_total, :gauge, "Total memory usage in bytes"},
      memory_processes: {vm_stats.memory_processes, :gauge, "Memory used by processes in bytes"},
      memory_binary: {vm_stats.memory_binary, :gauge, "Memory used by binaries in bytes"},
      memory_ets: {vm_stats.memory_ets, :gauge, "Memory used by ETS tables in bytes"},
      process_count: {vm_stats.process_count, :gauge, "Number of active processes"},
      run_queue: {vm_stats.run_queue, :gauge, "Length of the run queue"},
      uptime: {vm_stats.uptime, :counter, "System uptime in milliseconds"},
      scheduler_count: {vm_stats.scheduler_count, :gauge, "Number of schedulers"}
    }
  end

  defp collect_adapter_metrics do
    adapter_metrics = Telemetry.collect_adapter_metrics()

    Enum.flat_map(adapter_metrics, fn {adapter_name, metrics} ->
      [
        {{:adapter_healthy, adapter_name},
         {if(metrics.healthy, do: 1, else: 0), :gauge,
          "Adapter health status (1=healthy, 0=unhealthy)"}},
        {{:adapter_response_time, adapter_name},
         {metrics.response_time || 0, :gauge, "Adapter response time in milliseconds"}},
        {{:adapter_operations, adapter_name},
         {metrics.operations || 0, :counter, "Total operations performed by adapter"}},
        {{:adapter_error_rate, adapter_name},
         {metrics.error_rate || 0, :gauge, "Adapter error rate (0-1)"}},
        {{:adapter_p95_latency, adapter_name},
         {metrics.p95_latency || 0, :gauge, "Adapter 95th percentile latency in milliseconds"}},
        {{:adapter_p99_latency, adapter_name},
         {metrics.p99_latency || 0, :gauge, "Adapter 99th percentile latency in milliseconds"}},
        {{:adapter_memory_usage, adapter_name},
         {metrics.memory_usage || 0, :gauge, "Adapter memory usage in bytes"}},
        {{:adapter_active_connections, adapter_name},
         {metrics.active_connections || 0, :gauge, "Number of active connections"}}
      ]
    end)
    |> Map.new()
  end

  defp collect_operation_metrics do
    operations_data = TelemetryCoordinator.get_operations_metrics()

    %{
      operations_total:
        {Map.get(operations_data, :total_operations, 0), :counter,
         "Total number of storage operations"},
      operations_success:
        {Map.get(operations_data, :successful_operations, 0), :counter,
         "Number of successful operations"},
      operations_failed:
        {Map.get(operations_data, :failed_operations, 0), :counter, "Number of failed operations"}
    }
  end

  defp collect_latency_metrics do
    latency_data = TelemetryCoordinator.get_latency_metrics()

    %{
      latency_p50:
        {Map.get(latency_data, :p50, 0), :gauge, "50th percentile latency in milliseconds"},
      latency_p95:
        {Map.get(latency_data, :p95, 0), :gauge, "95th percentile latency in milliseconds"},
      latency_p99:
        {Map.get(latency_data, :p99, 0), :gauge, "99th percentile latency in milliseconds"},
      latency_max: {Map.get(latency_data, :max, 0), :gauge, "Maximum latency in milliseconds"},
      latency_avg: {Map.get(latency_data, :avg, 0), :gauge, "Average latency in milliseconds"}
    }
  end

  defp collect_health_metrics do
    health_report = TelemetryCoordinator.get_health_report()

    total_adapters = map_size(health_report)

    # Health report values can be either maps with :status key or atoms directly
    healthy_adapters =
      Enum.count(health_report, fn {_name, h} ->
        case h do
          %{status: status} -> status == :healthy
          :healthy -> true
          _ -> false
        end
      end)

    %{
      health_total_adapters: {total_adapters, :gauge, "Total number of adapters"},
      health_healthy_adapters: {healthy_adapters, :gauge, "Number of healthy adapters"},
      health_unhealthy_adapters:
        {total_adapters - healthy_adapters, :gauge, "Number of unhealthy adapters"}
    }
  end

  ## Private Functions - Metric Formatting

  defp format_metrics(metrics_map, timestamp, include_help) do
    metrics_map
    |> Enum.flat_map(fn {category, category_metrics} ->
      format_category(category, category_metrics, timestamp, include_help)
    end)
  end

  defp format_category(category, metrics, timestamp, include_help) when is_map(metrics) do
    metrics
    |> Enum.flat_map(fn
      {{metric_name, label}, {value, type, help}} ->
        format_metric_with_label(
          category,
          metric_name,
          label,
          value,
          type,
          help,
          timestamp,
          include_help
        )

      {metric_name, {value, type, help}} ->
        format_metric(category, metric_name, value, type, help, timestamp, include_help)
    end)
  end

  defp format_metric(category, metric_name, value, type, help, timestamp, include_help) do
    metric_full_name = "prismatic_storage_#{category}_#{metric_name}"

    lines =
      if include_help do
        [
          "# HELP #{metric_full_name} #{help}",
          "# TYPE #{metric_full_name} #{type}"
        ]
      else
        []
      end

    metric_line = "#{metric_full_name} #{format_value(value)} #{timestamp}"
    lines ++ [metric_line]
  end

  defp format_metric_with_label(
         category,
         metric_name,
         label,
         value,
         type,
         help,
         timestamp,
         include_help
       ) do
    metric_full_name = "prismatic_storage_#{category}_#{metric_name}"

    lines =
      if include_help do
        [
          "# HELP #{metric_full_name} #{help}",
          "# TYPE #{metric_full_name} #{type}"
        ]
      else
        []
      end

    metric_line = "#{metric_full_name}{adapter=\"#{label}\"} #{format_value(value)} #{timestamp}"
    lines ++ [metric_line]
  end

  defp format_value(value) when is_float(value) do
    :erlang.float_to_binary(value, [:compact, {:decimals, 2}])
  end

  defp format_value(value) when is_integer(value), do: Integer.to_string(value)
  defp format_value(value) when is_boolean(value), do: if(value, do: "1", else: "0")
  defp format_value(_), do: "0"

  @doc """
  Returns the content type for Prometheus metrics.

  This should be used as the HTTP Content-Type header when serving metrics.

  ## Examples

      iex> PrismaticStorage.Telemetry.PrometheusExporter.content_type()
      "text/plain; version=0.0.4; charset=utf-8"
  """
  @spec content_type() :: term()
  def content_type do
    "text/plain; version=0.0.4; charset=utf-8"
  end

  @doc """
  Validates that the exported metrics are in valid Prometheus format.

  Returns `{:ok, metrics}` if valid, `{:error, reason}` otherwise.

  ## Example

      metrics_text = "prismatic_storage_operations_total 100"
      {:ok, ^metrics_text} = PrismaticStorage.Telemetry.PrometheusExporter.validate(metrics_text)

  """
  @spec validate(term()) :: term()
  def validate(metrics_text) when is_binary(metrics_text) do
    lines = String.split(metrics_text, "\n", trim: true)

    with :ok <- validate_lines(lines) do
      {:ok, metrics_text}
    end
  end

  defp validate_lines(lines) do
    Enum.reduce_while(lines, :ok, fn line, :ok ->
      cond do
        String.starts_with?(line, "#") ->
          {:cont, :ok}

        String.contains?(line, " ") ->
          [_metric, _value | _] = String.split(line, " ")
          {:cont, :ok}

        true ->
          {:halt, {:error, "Invalid metric line: #{line}"}}
      end
    end)
  end
end
