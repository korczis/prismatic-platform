# Adapter Metrics Panel Benchmark Suite
#
# Run with: mix run bench/adapter_metrics_panel_bench.exs
#
# Benchmarks metrics panel rendering performance:
# - Number formatting functions
# - Metrics extraction and transformation
# - Template rendering performance

IO.puts("""

========================================
Adapter Metrics Panel Benchmark Suite
========================================

""")

# Ensure required services are started
Application.ensure_all_started(:prismatic_web)

# Helper module with functions to benchmark
defmodule AdapterMetricsBench do
  @moduledoc false

  # Number formatting benchmarks
  def format_metric_number(num) when is_float(num) and num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  def format_metric_number(num) when is_float(num) and num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  def format_metric_number(num) when is_float(num) do
    "#{Float.round(num, 1)}"
  end

  def format_metric_number(num) when is_integer(num) and num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  def format_metric_number(num) when is_integer(num) and num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  def format_metric_number(num) when is_integer(num), do: to_string(num)

  def format_metric_number(num) when is_nil(num), do: "0"

  def format_metric_number(num), do: to_string(num)

  # Metrics extraction with defaults
  def extract_metrics(adapter_metrics) do
    %{
      operations_per_sec: Map.get(adapter_metrics, :operations_per_sec, 0),
      avg_latency_ms: Map.get(adapter_metrics, :avg_latency_ms, 0),
      total_operations: Map.get(adapter_metrics, :total_operations, 0),
      error_rate: Map.get(adapter_metrics, :error_rate, 0.0),
      uptime: Map.get(adapter_metrics, :uptime, 0.0),
      throughput: Map.get(adapter_metrics, :throughput, 0),
      cache_hit_rate: Map.get(adapter_metrics, :cache_hit_rate, 0.0),
      memory_usage_mb: Map.get(adapter_metrics, :memory_usage_mb, 0.0),
      p95_latency_ms: Map.get(adapter_metrics, :p95_latency_ms, 0),
      p99_latency_ms: Map.get(adapter_metrics, :p99_latency_ms, 0)
    }
  end

  # Threshold calculations
  def calculate_thresholds(metrics) do
    %{
      error_rate_class: if(metrics.error_rate > 5.0, do: :warning, else: :normal),
      cache_hit_rate_class: if(metrics.cache_hit_rate >= 80.0, do: :success, else: :warning),
      uptime_class: if(metrics.uptime >= 99.0, do: :excellent, else: :normal),
      latency_class: categorize_latency(metrics.avg_latency_ms)
    }
  end

  defp categorize_latency(ms) when ms < 10, do: :excellent
  defp categorize_latency(ms) when ms < 50, do: :good
  defp categorize_latency(ms) when ms < 100, do: :moderate
  defp categorize_latency(_ms), do: :slow

  # Full metrics processing pipeline
  def full_metrics_pipeline(adapter) do
    adapter
    |> Map.get(:metrics, %{})
    |> extract_metrics()
    |> then(fn metrics -> {metrics, calculate_thresholds(metrics)} end)
  end
end

# Test data generators
large_integer = 2_500_000
large_float = 2_500_000.5
medium_integer = 2_500
medium_float = 2_500.5
small_integer = 500
small_float = 99.5

full_metrics = %{
  operations_per_sec: 2500,
  avg_latency_ms: 12,
  total_operations: 1_500_000,
  error_rate: 0.5,
  uptime: 99.9,
  throughput: 2300,
  cache_hit_rate: 85.5,
  memory_usage_mb: 256.5,
  p95_latency_ms: 25,
  p99_latency_ms: 50
}

partial_metrics = %{
  operations_per_sec: 1000,
  avg_latency_ms: 15
}

empty_metrics = %{}

adapter_with_metrics = %{
  id: "adapter_1",
  name: "ETS Cache",
  type: :ets,
  status: :active,
  metrics: full_metrics
}

adapter_no_metrics = %{
  id: "adapter_2",
  name: "Database",
  type: :ecto,
  status: :active
}

Benchee.run(
  %{
    # Number formatting benchmarks
    "format_large_integer" => fn -> AdapterMetricsBench.format_metric_number(large_integer) end,
    "format_large_float" => fn -> AdapterMetricsBench.format_metric_number(large_float) end,
    "format_medium_integer" => fn -> AdapterMetricsBench.format_metric_number(medium_integer) end,
    "format_medium_float" => fn -> AdapterMetricsBench.format_metric_number(medium_float) end,
    "format_small_integer" => fn -> AdapterMetricsBench.format_metric_number(small_integer) end,
    "format_small_float" => fn -> AdapterMetricsBench.format_metric_number(small_float) end,
    "format_nil" => fn -> AdapterMetricsBench.format_metric_number(nil) end,

    # Metrics extraction benchmarks
    "extract_full_metrics" => fn -> AdapterMetricsBench.extract_metrics(full_metrics) end,
    "extract_partial_metrics" => fn -> AdapterMetricsBench.extract_metrics(partial_metrics) end,
    "extract_empty_metrics" => fn -> AdapterMetricsBench.extract_metrics(empty_metrics) end,

    # Threshold calculation benchmarks
    "calculate_thresholds" => fn ->
      full_metrics
      |> AdapterMetricsBench.extract_metrics()
      |> AdapterMetricsBench.calculate_thresholds()
    end,

    # Full pipeline benchmarks
    "full_pipeline_with_metrics" => fn ->
      AdapterMetricsBench.full_metrics_pipeline(adapter_with_metrics)
    end,
    "full_pipeline_no_metrics" => fn ->
      AdapterMetricsBench.full_metrics_pipeline(adapter_no_metrics)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.HTML, file: "bench/output/adapter_metrics_panel_benchmark.html"}
  ],
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: true
  ]
)

IO.puts("""

========================================
Benchmark Analysis
========================================

Key Metrics to Monitor:
1. Number formatting speed (should be < 1μs)
2. Metrics extraction overhead
3. Full pipeline latency
4. Memory allocation per render

Performance Targets:
- Number formatting: < 500ns
- Metrics extraction: < 2μs
- Full pipeline: < 5μs
- Memory per render: < 1KB

""")
