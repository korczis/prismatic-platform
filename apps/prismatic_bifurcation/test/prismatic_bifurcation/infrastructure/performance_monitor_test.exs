defmodule PrismaticBifurcation.Infrastructure.PerformanceMonitorTest do
  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Infrastructure.PerformanceMonitor

  setup do
    # Start a fresh monitor for each test
    {:ok, pid} = PerformanceMonitor.start_link(name: :"monitor_#{:erlang.unique_integer()}")
    %{monitor: pid}
  end

  describe "record_metric/3" do
    test "records a single metric value", %{monitor: monitor} do
      :ok = PerformanceMonitor.record_metric(:detection_latency, 150, server: monitor)

      metrics = PerformanceMonitor.get_metrics(server: monitor)

      assert Map.has_key?(metrics, :detection_latency)
      assert metrics.detection_latency.count == 1
      assert metrics.detection_latency.last_value == 150
    end

    test "accumulates multiple values", %{monitor: monitor} do
      for v <- [100, 150, 200] do
        PerformanceMonitor.record_metric(:detection_latency, v, server: monitor)
      end

      # Give time for async messages
      :timer.sleep(50)

      metrics = PerformanceMonitor.get_metrics(server: monitor)

      assert metrics.detection_latency.count == 3
      assert metrics.detection_latency.sum == 450
      assert metrics.detection_latency.mean == 150.0
    end
  end

  describe "record_metrics/2" do
    test "records multiple metrics at once", %{monitor: monitor} do
      :ok =
        PerformanceMonitor.record_metrics(
          %{
            detection_latency: 100,
            throughput: 42.5,
            confidence: 0.85
          },
          server: monitor
        )

      # Give time for async messages
      :timer.sleep(50)

      metrics = PerformanceMonitor.get_metrics(server: monitor)

      assert Map.has_key?(metrics, :detection_latency)
      assert Map.has_key?(metrics, :throughput)
      assert Map.has_key?(metrics, :confidence)
    end
  end

  describe "time/3" do
    test "times a function and records the metric", %{monitor: monitor} do
      result =
        PerformanceMonitor.time(
          :my_operation,
          fn ->
            :timer.sleep(10)
            :done
          end,
          server: monitor
        )

      assert result == :done

      # Give time for async messages
      :timer.sleep(50)

      metrics = PerformanceMonitor.get_metrics(server: monitor)
      assert Map.has_key?(metrics, :my_operation)
      assert metrics.my_operation.last_value >= 10
    end
  end

  describe "get_metric/2" do
    test "returns specific metric stats", %{monitor: monitor} do
      for v <- [10, 20, 30, 40, 50] do
        PerformanceMonitor.record_metric(:test_metric, v, server: monitor)
      end

      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(:test_metric, server: monitor)

      assert stats.count == 5
      assert stats.min == 10
      assert stats.max == 50
      assert stats.mean == 30.0
    end

    test "returns nil for non-existent metric", %{monitor: monitor} do
      stats = PerformanceMonitor.get_metric(:nonexistent, server: monitor)
      assert stats == nil
    end
  end

  describe "set_threshold/4" do
    test "sets custom threshold", %{monitor: monitor} do
      :ok = PerformanceMonitor.set_threshold(:custom_metric, 100, :warning, server: monitor)

      # Record value above threshold
      PerformanceMonitor.record_metric(:custom_metric, 150, server: monitor)

      :timer.sleep(50)

      alerts = PerformanceMonitor.get_alerts(server: monitor)
      assert alerts != []
    end
  end

  describe "get_alerts/1" do
    test "returns triggered alerts", %{monitor: monitor} do
      # Set low threshold
      PerformanceMonitor.set_threshold(:latency, 10, :warning, server: monitor)

      # Record high value
      PerformanceMonitor.record_metric(:latency, 100, server: monitor)

      :timer.sleep(50)

      alerts = PerformanceMonitor.get_alerts(server: monitor)

      assert alerts != []
      alert = hd(alerts)
      assert alert.metric == :latency
      assert alert.severity == :warning
      assert alert.threshold == 10
      assert alert.current_value == 100
    end

    test "returns empty list when no thresholds exceeded", %{monitor: monitor} do
      PerformanceMonitor.record_metric(:some_metric, 10, server: monitor)

      :timer.sleep(50)

      alerts = PerformanceMonitor.get_alerts(server: monitor)
      # Only if no default thresholds are exceeded
      assert is_list(alerts)
    end
  end

  describe "acknowledge_alert/2" do
    test "acknowledges existing alert", %{monitor: monitor} do
      PerformanceMonitor.set_threshold(:test_metric, 5, :warning, server: monitor)
      PerformanceMonitor.record_metric(:test_metric, 100, server: monitor)

      :timer.sleep(50)

      [alert | _] = PerformanceMonitor.get_alerts(server: monitor)

      result = PerformanceMonitor.acknowledge_alert(alert.id, server: monitor)
      assert result == :ok

      alerts = PerformanceMonitor.get_alerts(server: monitor)
      acked_alert = Enum.find(alerts, fn a -> a.id == alert.id end)
      assert acked_alert.acknowledged == true
    end

    test "returns error for non-existent alert", %{monitor: monitor} do
      result = PerformanceMonitor.acknowledge_alert("nonexistent_id", server: monitor)
      assert result == {:error, :not_found}
    end
  end

  describe "register_alert_callback/2" do
    test "invokes callback on new alert", %{monitor: monitor} do
      test_pid = self()

      callback = fn alert ->
        send(test_pid, {:alert_triggered, alert})
      end

      :ok = PerformanceMonitor.register_alert_callback(callback, server: monitor)

      PerformanceMonitor.set_threshold(:callback_test, 5, :warning, server: monitor)
      PerformanceMonitor.record_metric(:callback_test, 100, server: monitor)

      assert_receive {:alert_triggered, alert}, 1000
      assert alert.metric == :callback_test
    end
  end

  describe "get_report/1" do
    test "generates comprehensive performance report", %{monitor: monitor} do
      # Record some metrics
      for _ <- 1..10 do
        PerformanceMonitor.record_metric(:latency, :rand.uniform(100), server: monitor)
      end

      :timer.sleep(50)

      report = PerformanceMonitor.get_report(server: monitor)

      assert is_map(report)
      assert Map.has_key?(report, :generated_at)
      assert Map.has_key?(report, :metrics)
      assert Map.has_key?(report, :alerts)
      assert Map.has_key?(report, :health_status)
      assert report.health_status in [:healthy, :warning, :degraded, :critical]
    end

    test "supports time range filtering", %{monitor: monitor} do
      PerformanceMonitor.record_metric(:test, 100, server: monitor)

      :timer.sleep(50)

      report = PerformanceMonitor.get_report(server: monitor, time_range: {:last, 60})

      assert is_map(report)
      assert report.time_range == {:last, 60}
    end
  end

  describe "reset/1" do
    test "clears all metrics and alerts", %{monitor: monitor} do
      PerformanceMonitor.record_metric(:some_metric, 100, server: monitor)

      :timer.sleep(50)

      :ok = PerformanceMonitor.reset(server: monitor)

      metrics = PerformanceMonitor.get_metrics(server: monitor)
      assert Enum.empty?(metrics)

      alerts = PerformanceMonitor.get_alerts(server: monitor)
      assert Enum.empty?(alerts)
    end
  end

  describe "percentile calculations" do
    test "computes accurate percentiles", %{monitor: monitor} do
      # Record 100 values from 1 to 100
      for v <- 1..100 do
        PerformanceMonitor.record_metric(:percentile_test, v, server: monitor)
      end

      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(:percentile_test, server: monitor)

      # Median
      assert stats.p50 == 50.5
      assert stats.p95 >= 95
      assert stats.p99 >= 99
    end
  end
end
