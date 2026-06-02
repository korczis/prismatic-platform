defmodule PrismaticOsintCore.Testing.PerformanceMonitorTest do
  @moduledoc """
  Tests for the OSINT Performance Monitor module.

  This test suite validates the performance monitoring functionality,
  including metrics collection, SLA validation, and reporting.
  """

  use ExUnit.Case, async: false
  alias PrismaticOsintCore.Testing.{PerformanceMonitor, PerformanceMetrics}

  setup do
    # Start a fresh, unnamed performance monitor under the ExUnit supervisor.
    # WHY: start_supervised! guarantees the process is stopped before the next
    # test's setup runs, and `name: nil` keeps it unregistered so back-to-back
    # cases can never collide on the module name ({:error, {:already_started, _}}).
    monitor = start_supervised!({PerformanceMonitor, [name: nil]})
    %{monitor: monitor}
  end

  describe "basic functionality" do
    test "tracks function execution", %{monitor: monitor} do
      # Track a simple function
      {result, actual_result, metrics} =
        PerformanceMonitor.track_execution(
          monitor,
          "test-tool",
          fn -> "test result" end
        )

      assert result == :ok
      assert actual_result == "test result"
      assert %PerformanceMetrics{} = metrics
      assert metrics.tool_slug == "test-tool"
      assert metrics.status == :success
      assert is_integer(metrics.latency_ms)
      assert metrics.latency_ms >= 0
    end

    test "tracks function execution with error", %{monitor: monitor} do
      # Track a function that raises an error
      {result, exception, metrics} =
        PerformanceMonitor.track_execution(
          monitor,
          "test-tool-error",
          fn -> raise "test error" end
        )

      assert result == :error
      assert %RuntimeError{} = exception
      assert %PerformanceMetrics{} = metrics
      assert metrics.tool_slug == "test-tool-error"
      assert metrics.status == :error
      assert metrics.error == "test error"
    end

    test "gets performance metrics", %{monitor: monitor} do
      # Execute some test operations
      PerformanceMonitor.track_execution(monitor, "tool1", fn -> :ok end)
      PerformanceMonitor.track_execution(monitor, "tool2", fn -> :ok end)

      # Get metrics
      metrics = PerformanceMonitor.get_metrics(monitor)

      assert is_map(metrics)
      assert metrics.total_executions == 2
      assert metrics.successful_executions == 2
      assert metrics.failed_executions == 0
      assert metrics.success_rate == 1.0
      assert is_map(metrics.latency_stats)
    end

    test "validates SLA compliance", %{monitor: monitor} do
      # Execute fast operation (should pass SLA)
      PerformanceMonitor.track_execution(monitor, "fast-tool", fn ->
        # 10ms - under SLA
        Process.sleep(10)
        :ok
      end)

      # Validate SLA
      compliance = PerformanceMonitor.validate_sla_compliance(monitor)

      assert is_map(compliance)
      assert compliance.p99_latency_compliant == true
      assert compliance.success_rate_compliant == true
      assert compliance.overall_compliant == true
    end

    test "detects SLA violations", %{monitor: monitor} do
      # Execute slow operation (should violate SLA)
      PerformanceMonitor.track_execution(monitor, "slow-tool", fn ->
        # 600ms - over 500ms SLA
        Process.sleep(600)
        :ok
      end)

      # Validate SLA
      compliance = PerformanceMonitor.validate_sla_compliance(monitor)

      assert compliance.p99_latency_compliant == false
      assert compliance.violation_count > 0
    end

    test "gets tool-specific statistics", %{monitor: monitor} do
      # Execute operations for specific tool
      PerformanceMonitor.track_execution(monitor, "specific-tool", fn -> :ok end)
      PerformanceMonitor.track_execution(monitor, "specific-tool", fn -> :ok end)
      PerformanceMonitor.track_execution(monitor, "other-tool", fn -> :ok end)

      # Get tool-specific stats
      stats = PerformanceMonitor.get_tool_stats(monitor, "specific-tool")

      assert stats.tool_slug == "specific-tool"
      assert stats.executions == 2
      assert stats.successful == 2
      assert stats.success_rate == 1.0
      assert is_map(stats.latency_stats)
    end

    test "generates comprehensive report", %{monitor: monitor} do
      # Execute various operations
      PerformanceMonitor.track_execution(monitor, "tool1", fn ->
        Process.sleep(50)
        :ok
      end)

      PerformanceMonitor.track_execution(monitor, "tool2", fn ->
        Process.sleep(100)
        :ok
      end)

      PerformanceMonitor.track_execution(monitor, "tool3", fn ->
        raise "test error"
      end)

      # Generate report
      report = PerformanceMonitor.generate_report(monitor)

      assert is_map(report)
      assert %DateTime{} = report.generated_at
      assert is_map(report.overall_metrics)
      assert is_map(report.sla_compliance)
      assert is_map(report.tool_performance)
      assert is_list(report.recommendations)
    end

    test "resets performance data", %{monitor: monitor} do
      # Execute some operations
      PerformanceMonitor.track_execution(monitor, "tool1", fn -> :ok end)
      PerformanceMonitor.track_execution(monitor, "tool2", fn -> :ok end)

      # Verify data exists
      metrics_before = PerformanceMonitor.get_metrics(monitor)
      assert metrics_before.total_executions == 2

      # Reset
      PerformanceMonitor.reset(monitor)

      # Verify data is cleared
      metrics_after = PerformanceMonitor.get_metrics(monitor)
      assert metrics_after.total_executions == 0
    end
  end

  describe "SLA thresholds" do
    test "returns correct SLA thresholds" do
      thresholds = PerformanceMonitor.sla_thresholds()

      assert thresholds.p99_latency_ms == 500
      assert thresholds.p95_latency_ms == 250
      assert thresholds.p50_latency_ms == 100
      assert thresholds.min_success_rate == 0.95
      assert thresholds.max_timeout_ms == 30_000
    end
  end

  describe "concurrent operations" do
    test "handles concurrent executions", %{monitor: monitor} do
      # Start multiple concurrent operations
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            PerformanceMonitor.track_execution(monitor, "concurrent-tool-#{i}", fn ->
              Process.sleep(Enum.random(10..50))
              i
            end)
          end)
        end

      # Wait for all to complete
      results = Task.await_many(tasks, 5000)

      # Verify all operations completed
      assert length(results) == 10

      for {status, _result, _metrics} <- results do
        assert status == :ok
      end

      # Check final metrics
      metrics = PerformanceMonitor.get_metrics(monitor)
      assert metrics.total_executions == 10
      assert metrics.successful_executions == 10
    end
  end
end
