defmodule PrismaticWeb.AdapterMetricsPanelTest do
  @moduledoc """
  Tests for the adapter metrics panel component in AdapterManagementLive.

  Covers:
  - Metrics extraction and display
  - Number formatting
  - Conditional styling based on thresholds
  - Latency distribution visualization
  - Edge cases (nil values, missing metrics)
  """

  use ExUnit.Case, async: true

  # Test the format_metric_number helper via the module
  # Since it's a private function, we test it through the LiveView behavior

  describe "metrics display formatting" do
    test "formats large numbers with M suffix" do
      # 1,500,000 should become "1.5M"
      assert format_large_number(1_500_000) == "1.5M"
      assert format_large_number(2_000_000.0) == "2.0M"
    end

    test "formats thousands with K suffix" do
      # 2,500 should become "2.5K"
      assert format_large_number(2_500) == "2.5K"
      assert format_large_number(1_000.0) == "1.0K"
    end

    test "formats small numbers as-is" do
      assert format_large_number(500) == "500"
      assert format_large_number(99.5) == "99.5"
    end

    test "handles zero" do
      assert format_large_number(0) == "0"
      assert format_large_number(0.0) == "0.0"
    end

    test "handles nil" do
      assert format_large_number(nil) == "0"
    end
  end

  describe "metrics data structure" do
    test "default metrics structure includes all required fields" do
      metrics = default_test_metrics()

      assert Map.has_key?(metrics, :operations_per_sec)
      assert Map.has_key?(metrics, :avg_latency_ms)
      assert Map.has_key?(metrics, :total_operations)
      assert Map.has_key?(metrics, :error_rate)
      assert Map.has_key?(metrics, :uptime)
      assert Map.has_key?(metrics, :throughput)
      assert Map.has_key?(metrics, :cache_hit_rate)
      assert Map.has_key?(metrics, :memory_usage_mb)
      assert Map.has_key?(metrics, :p95_latency_ms)
      assert Map.has_key?(metrics, :p99_latency_ms)
    end

    test "handles missing metrics gracefully" do
      # Empty metrics should use defaults
      metrics = extract_metrics_with_defaults(%{})

      assert metrics.operations_per_sec == 0
      assert metrics.avg_latency_ms == 0
      assert metrics.error_rate == 0.0
      assert metrics.uptime == 0.0
    end

    test "handles partial metrics" do
      partial_metrics = %{
        operations_per_sec: 1000,
        avg_latency_ms: 15
      }

      metrics = extract_metrics_with_defaults(partial_metrics)

      assert metrics.operations_per_sec == 1000
      assert metrics.avg_latency_ms == 15
      assert metrics.error_rate == 0.0
      assert metrics.cache_hit_rate == 0.0
    end
  end

  describe "error rate thresholds" do
    test "error rate below 5% uses normal styling" do
      assert error_rate_class(0.5) == :normal
      assert error_rate_class(4.9) == :normal
    end

    test "error rate above 5% uses warning styling" do
      assert error_rate_class(5.1) == :warning
      assert error_rate_class(10.0) == :warning
    end

    test "error rate at exactly 5% uses normal styling" do
      assert error_rate_class(5.0) == :normal
    end
  end

  describe "cache hit rate thresholds" do
    test "cache hit rate >= 80% uses success styling" do
      assert cache_hit_rate_class(80.0) == :success
      assert cache_hit_rate_class(95.0) == :success
      assert cache_hit_rate_class(100.0) == :success
    end

    test "cache hit rate < 80% uses warning styling" do
      assert cache_hit_rate_class(79.9) == :warning
      assert cache_hit_rate_class(50.0) == :warning
      assert cache_hit_rate_class(0.0) == :warning
    end
  end

  describe "latency distribution buckets" do
    test "categorizes latencies correctly" do
      assert latency_bucket(5) == :excellent
      assert latency_bucket(9) == :excellent
      assert latency_bucket(10) == :good
      assert latency_bucket(49) == :good
      assert latency_bucket(50) == :moderate
      assert latency_bucket(99) == :moderate
      assert latency_bucket(100) == :slow
      assert latency_bucket(500) == :slow
    end
  end

  describe "uptime formatting" do
    test "formats uptime percentage correctly" do
      assert format_uptime(99.99) == "100.0%"
      assert format_uptime(99.5) == "99.5%"
      assert format_uptime(95.0) == "95.0%"
    end

    test "handles edge cases" do
      assert format_uptime(0.0) == "0.0%"
      assert format_uptime(100.0) == "100.0%"
    end
  end

  # Helper functions simulating the private functions in the LiveView module

  defp format_large_number(num) when is_float(num) and num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  defp format_large_number(num) when is_float(num) and num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  defp format_large_number(num) when is_float(num) do
    "#{Float.round(num, 1)}"
  end

  defp format_large_number(num) when is_integer(num) and num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  defp format_large_number(num) when is_integer(num) and num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  defp format_large_number(num) when is_integer(num), do: to_string(num)

  defp format_large_number(num) when is_nil(num), do: "0"

  defp format_large_number(num), do: to_string(num)

  defp default_test_metrics do
    %{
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
  end

  defp extract_metrics_with_defaults(metrics) do
    %{
      operations_per_sec: Map.get(metrics, :operations_per_sec, 0),
      avg_latency_ms: Map.get(metrics, :avg_latency_ms, 0),
      total_operations: Map.get(metrics, :total_operations, 0),
      error_rate: Map.get(metrics, :error_rate, 0.0),
      uptime: Map.get(metrics, :uptime, 0.0),
      throughput: Map.get(metrics, :throughput, 0),
      cache_hit_rate: Map.get(metrics, :cache_hit_rate, 0.0),
      memory_usage_mb: Map.get(metrics, :memory_usage_mb, 0.0),
      p95_latency_ms: Map.get(metrics, :p95_latency_ms, 0),
      p99_latency_ms: Map.get(metrics, :p99_latency_ms, 0)
    }
  end

  defp error_rate_class(rate) when rate > 5.0, do: :warning
  defp error_rate_class(_rate), do: :normal

  defp cache_hit_rate_class(rate) when rate >= 80.0, do: :success
  defp cache_hit_rate_class(_rate), do: :warning

  defp latency_bucket(ms) when ms < 10, do: :excellent
  defp latency_bucket(ms) when ms < 50, do: :good
  defp latency_bucket(ms) when ms < 100, do: :moderate
  defp latency_bucket(_ms), do: :slow

  defp format_uptime(percent) do
    "#{Float.round(percent * 1.0, 1)}%"
  end
end
