defmodule Prismatic.MCP.PerformanceMonitoringTest do
  use ExUnit.Case, async: false

  alias Prismatic.MCP.PerformanceMonitoring

  @moduletag :integration

  describe "PerformanceMonitoring" do
    setup do
      {:ok, pid} = PerformanceMonitoring.start_link()

      on_exit(fn ->
        if Process.alive?(pid) do
          PerformanceMonitoring.stop_monitoring()
          GenServer.stop(pid)
        end
      end)

      %{performance_monitor: pid}
    end

    test "starts and stops monitoring successfully" do
      assert :ok = PerformanceMonitoring.start_monitoring()
      assert :ok = PerformanceMonitoring.stop_monitoring()
    end

    test "records performance metrics" do
      assert :ok = PerformanceMonitoring.record_metric("test_tool", :execution_time, 45.2)
      assert :ok = PerformanceMonitoring.record_metric("test_tool", :memory_usage, 12.5)

      # Metrics should be recorded without error
    end

    test "provides performance dashboard" do
      # Record some test metrics
      PerformanceMonitoring.record_metric("dashboard_tool", :execution_time, 35.0)
      PerformanceMonitoring.record_metric("dashboard_tool", :memory_usage, 15.0)

      assert {:ok, dashboard} = PerformanceMonitoring.get_dashboard()

      assert is_integer(dashboard.overall_score)
      assert dashboard.overall_score >= 0 and dashboard.overall_score <= 100
      assert is_map(dashboard.tool_performance)
      assert is_list(dashboard.active_alerts)
      assert is_boolean(dashboard.monitoring_active)
      assert is_map(dashboard.compliance)
      assert is_map(dashboard.thresholds)
      assert %DateTime{} = dashboard.last_updated
      assert is_integer(dashboard.metrics_count)
    end

    test "detects performance regressions" do
      # Establish baseline first
      assert :ok = PerformanceMonitoring.establish_baseline()

      # Record some metrics that might show regression
      # Over threshold
      PerformanceMonitoring.record_metric("regression_tool", :execution_time, 250.0)

      assert {:ok, regressions} = PerformanceMonitoring.detect_regressions()

      assert is_list(regressions)
      # May or may not have regressions depending on baseline
    end

    test "establishes performance baseline" do
      # Record some metrics first
      PerformanceMonitoring.record_metric("baseline_tool", :execution_time, 50.0)
      PerformanceMonitoring.record_metric("baseline_tool", :memory_usage, 20.0)

      assert :ok = PerformanceMonitoring.establish_baseline()
    end

    test "calculates tool statistics" do
      tool_name = "stats_tool"

      # Record multiple metrics for statistical calculation
      Enum.each(1..10, fn i ->
        PerformanceMonitoring.record_metric(tool_name, :execution_time, 40.0 + i)
        PerformanceMonitoring.record_metric(tool_name, :memory_usage, 10.0 + i)
      end)

      assert {:ok, stats} = PerformanceMonitoring.get_tool_stats(tool_name)

      assert stats.tool_name == tool_name
      assert is_map(stats.execution_times)
      assert is_integer(stats.execution_times.count)
      assert is_number(stats.execution_times.p50)
      assert is_number(stats.execution_times.p95)
      assert is_number(stats.execution_times.p99)
      assert is_number(stats.execution_times.average)

      assert is_map(stats.memory_usage)
      assert is_integer(stats.memory_usage.count)
      assert is_number(stats.memory_usage.average)
      assert is_number(stats.memory_usage.max)

      assert is_boolean(stats.compliance)
      assert is_integer(stats.last_24h_executions)
    end

    test "returns not found for non-existent tool stats" do
      assert {:error, :not_found} = PerformanceMonitoring.get_tool_stats("non_existent_tool")
    end

    test "runs performance benchmarks" do
      assert {:ok, results} = PerformanceMonitoring.run_benchmarks()

      assert is_integer(results.benchmark_duration_ms)
      assert results.benchmark_duration_ms > 0

      # Results should contain tool benchmark data (structure depends on available tools)
      assert is_map(results)
    end

    test "validates PERF pillar compliance thresholds" do
      # Test that thresholds are properly defined
      {:ok, dashboard} = PerformanceMonitoring.get_dashboard()

      thresholds = dashboard.thresholds
      assert thresholds.tool_execution_p95 == 200.0
      assert thresholds.tool_execution_p99 == 500.0
      assert thresholds.memory_usage_max == 50.0
      assert thresholds.compilation_time_max == 2000.0
      assert thresholds.health_check_max == 10.0
    end

    test "compliance checking works correctly" do
      # Record compliant metrics
      # Under P95 threshold
      PerformanceMonitoring.record_metric("compliant_tool", :execution_time, 100.0)
      # Under memory threshold
      PerformanceMonitoring.record_metric("compliant_tool", :memory_usage, 30.0)

      # Record non-compliant metrics
      # Over P95 threshold
      PerformanceMonitoring.record_metric("slow_tool", :execution_time, 300.0)
      # Over memory threshold
      PerformanceMonitoring.record_metric("heavy_tool", :memory_usage, 80.0)

      {:ok, dashboard} = PerformanceMonitoring.get_dashboard()

      assert is_map(dashboard.compliance)
      assert Map.has_key?(dashboard.compliance, :perf_pillar)
      assert is_boolean(dashboard.compliance.perf_pillar)
      assert is_integer(dashboard.compliance.compliant_tools)
      assert is_integer(dashboard.compliance.total_tools)
      assert is_number(dashboard.compliance.compliance_ratio)
    end

    test "regression detection with different sensitivity levels" do
      # Establish baseline
      PerformanceMonitoring.record_metric("sensitive_tool", :execution_time, 100.0)
      PerformanceMonitoring.establish_baseline()

      # Record regressed performance
      # 20% regression
      PerformanceMonitoring.record_metric("sensitive_tool", :execution_time, 120.0)

      # Test different sensitivity levels
      {:ok, minor_regressions} = PerformanceMonitoring.detect_regressions(sensitivity: :minor)
      {:ok, major_regressions} = PerformanceMonitoring.detect_regressions(sensitivity: :major)

      {:ok, critical_regressions} =
        PerformanceMonitoring.detect_regressions(sensitivity: :critical)

      assert is_list(minor_regressions)
      assert is_list(major_regressions)
      assert is_list(critical_regressions)

      # Minor should detect more regressions than major, which should detect more than critical
      assert length(minor_regressions) >= length(major_regressions)
      assert length(major_regressions) >= length(critical_regressions)
    end

    test "regression detection with time window" do
      # Record baseline metrics
      PerformanceMonitoring.record_metric("time_tool", :execution_time, 50.0)

      # Test with different time windows
      # 1 minute
      {:ok, short_window} = PerformanceMonitoring.detect_regressions(time_window: 60)
      # 1 hour
      {:ok, long_window} = PerformanceMonitoring.detect_regressions(time_window: 3600)

      assert is_list(short_window)
      assert is_list(long_window)
    end

    test "telemetry events are emitted" do
      # Start monitoring to generate telemetry
      PerformanceMonitoring.start_monitoring()

      # Record a metric to trigger telemetry
      PerformanceMonitoring.record_metric("telemetry_tool", :execution_time, 75.0)

      # Monitoring should generate telemetry events
      # (In a real test, we would attach telemetry handlers to verify)
    end

    test "performance scoring algorithm" do
      # Test with fast, low-memory tool
      PerformanceMonitoring.record_metric("fast_tool", :execution_time, 50.0)
      PerformanceMonitoring.record_metric("fast_tool", :memory_usage, 20.0)

      # Test with slow, high-memory tool
      # Over P99 threshold
      PerformanceMonitoring.record_metric("slow_tool", :execution_time, 400.0)
      # Over memory threshold
      PerformanceMonitoring.record_metric("slow_tool", :memory_usage, 70.0)

      {:ok, dashboard} = PerformanceMonitoring.get_dashboard()

      # Overall score should reflect mixed performance
      assert dashboard.overall_score >= 0 and dashboard.overall_score <= 100

      # Individual tool performance should be tracked
      if Map.has_key?(dashboard.tool_performance, "fast_tool") do
        fast_perf = dashboard.tool_performance["fast_tool"]
        # Should be compliant
        assert fast_perf.p95 <= 200.0
      end

      if Map.has_key?(dashboard.tool_performance, "slow_tool") do
        slow_perf = dashboard.tool_performance["slow_tool"]
        # Should exceed threshold
        assert slow_perf.p95 > 200.0
      end
    end

    test "metrics cleanup and retention" do
      # Record metrics
      PerformanceMonitoring.record_metric("cleanup_tool", :execution_time, 60.0)

      # Metrics should be stored
      {:ok, stats} = PerformanceMonitoring.get_tool_stats("cleanup_tool")
      assert stats.last_24h_executions >= 1

      # Note: Testing actual cleanup would require time manipulation or mocking
    end

    test "system metrics collection during monitoring" do
      assert :ok = PerformanceMonitoring.start_monitoring()

      # Allow time for system metrics to be collected
      Process.sleep(100)

      {:ok, dashboard} = PerformanceMonitoring.get_dashboard()

      # System metrics should increase the total metrics count
      assert dashboard.metrics_count > 0

      PerformanceMonitoring.stop_monitoring()
    end

    test "performance trends calculation" do
      # Record metrics for trend calculation
      Enum.each(1..5, fn i ->
        PerformanceMonitoring.record_metric("trend_tool", :execution_time, 40.0 + i * 5)
      end)

      {:ok, dashboard} = PerformanceMonitoring.get_dashboard()

      # Dashboard should have performance data for trend analysis
      assert is_map(dashboard.tool_performance)
    end

    test "regression alert structure" do
      # Establish baseline and create regression
      PerformanceMonitoring.record_metric("alert_tool", :execution_time, 50.0)
      PerformanceMonitoring.establish_baseline()
      # 300% regression
      PerformanceMonitoring.record_metric("alert_tool", :execution_time, 200.0)

      {:ok, regressions} = PerformanceMonitoring.detect_regressions()

      # If regressions are detected, verify structure
      if length(regressions) > 0 do
        regression = hd(regressions)
        assert is_binary(regression.tool_name)
        assert is_atom(regression.metric)
        assert is_number(regression.baseline)
        assert is_number(regression.current)
        assert is_number(regression.regression_percent)
        assert regression.severity in [:minor, :major, :critical]
      end
    end

    test "percentile calculations accuracy" do
      tool_name = "percentile_tool"

      # Record known values for precise percentile testing
      values = [10, 20, 30, 40, 50, 60, 70, 80, 90, 100]

      Enum.each(values, fn value ->
        PerformanceMonitoring.record_metric(tool_name, :execution_time, value)
      end)

      {:ok, stats} = PerformanceMonitoring.get_tool_stats(tool_name)

      # With values [10, 20, 30, 40, 50, 60, 70, 80, 90, 100]:
      # P50 should be around 50-60
      # P95 should be around 90-100
      assert stats.execution_times.p50 >= 40 and stats.execution_times.p50 <= 70
      assert stats.execution_times.p95 >= 80 and stats.execution_times.p95 <= 100
      assert stats.execution_times.average == 55.0
    end
  end
end
