defmodule PrismaticBifurcation.Infrastructure.PerformanceMonitorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBifurcation.Infrastructure.PerformanceMonitor.

  ARCHER SUPREME HOTEL SQUAD - Property Test Suite

  Uses StreamData with domain-specific generators for:
  - Metrics collection properties
  - Threshold alerting properties
  - Statistical computation properties
  - GenServer state consistency properties
  - Timing and concurrency properties

  NO StreamData.term() usage - all domain-specific generators as mandated.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Infrastructure.PerformanceMonitor

  # ============================================================================
  # Domain-Specific Generators
  # ============================================================================

  @doc """
  Generate a valid metric name atom.
  """
  defp metric_name_gen do
    StreamData.member_of([
      :detection_latency,
      :throughput,
      :memory_mb,
      :cpu_percent,
      :queue_depth,
      :error_rate,
      :validation_success,
      :confidence_score,
      :processing_time,
      :bifurcation_count
    ])
  end

  @doc """
  Generate a positive numeric metric value.
  """
  defp positive_metric_value_gen do
    StreamData.one_of([
      StreamData.integer(1..10_000),
      StreamData.float(min: 0.001, max: 10_000.0)
    ])
  end

  @doc """
  Generate a metric value that can be zero or positive.
  """
  defp non_negative_metric_value_gen do
    StreamData.one_of([
      StreamData.integer(0..10_000),
      StreamData.float(min: 0.0, max: 10_000.0)
    ])
  end

  @doc """
  Generate a list of metric values for statistical testing.
  """
  defp metric_values_list_gen(min_length \\ 1, max_length \\ 100) do
    StreamData.list_of(positive_metric_value_gen(), min_length: min_length, max_length: max_length)
  end

  @doc """
  Generate a threshold value.
  """
  defp threshold_value_gen do
    StreamData.one_of([
      StreamData.integer(1..1000),
      StreamData.float(min: 0.01, max: 1.0)
    ])
  end

  @doc """
  Generate an alert severity.
  """
  defp severity_gen do
    StreamData.member_of([:info, :warning, :critical, :emergency])
  end

  @doc """
  Generate a map of metrics with values.
  """
  defp metrics_map_gen do
    StreamData.map_of(
      metric_name_gen(),
      positive_metric_value_gen(),
      min_length: 1,
      max_length: 5
    )
  end

  @doc """
  Generate a list of sorted positive values for percentile testing.
  """
  defp sorted_values_gen(min_length \\ 10, max_length \\ 100) do
    StreamData.map(
      metric_values_list_gen(min_length, max_length),
      &Enum.sort/1
    )
  end

  @doc """
  Generate a percentile value between 0 and 1.
  """
  defp percentile_gen do
    StreamData.float(min: 0.0, max: 1.0)
  end

  @doc """
  Generate a time range for report filtering.
  """
  defp time_range_gen do
    StreamData.one_of([
      StreamData.constant(:all),
      StreamData.map(
        StreamData.integer(1..3600),
        fn seconds -> {:last, seconds} end
      )
    ])
  end

  # ============================================================================
  # Setup and Teardown
  # ============================================================================

  setup do
    name = :"property_monitor_#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = PerformanceMonitor.start_link(name: name)
    on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
    %{monitor: pid}
  end

  # ============================================================================
  # Metrics Collection Properties (Properties 1-5)
  # ============================================================================

  @tag :property
  property "P1: record_metric always returns :ok for valid inputs", %{monitor: monitor} do
    check all(
            metric <- metric_name_gen(),
            value <- positive_metric_value_gen()
          ) do
      result = PerformanceMonitor.record_metric(metric, value, server: monitor)
      assert result == :ok
    end
  end

  @tag :property
  property "P2: metric count increases monotonically with recordings", %{monitor: monitor} do
    check all(values <- metric_values_list_gen(1, 20)) do
      # Reset state
      PerformanceMonitor.reset(server: monitor)

      metric = :count_test

      # Record all values
      for v <- values do
        PerformanceMonitor.record_metric(metric, v, server: monitor)
      end

      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)
      assert stats.count == length(values)
    end
  end

  @tag :property
  property "P3: sum of recorded values equals sum in stats", %{monitor: monitor} do
    check all(values <- metric_values_list_gen(1, 20)) do
      PerformanceMonitor.reset(server: monitor)
      metric = :sum_test

      for v <- values do
        PerformanceMonitor.record_metric(metric, v, server: monitor)
      end

      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)
      expected_sum = Enum.sum(values)

      # Allow small floating point tolerance
      assert_in_delta(stats.sum, expected_sum, 0.0001)
    end
  end

  @tag :property
  property "P4: min/max bounds are correctly tracked", %{monitor: monitor} do
    check all(values <- metric_values_list_gen(1, 20)) do
      PerformanceMonitor.reset(server: monitor)
      metric = :bounds_test

      for v <- values do
        PerformanceMonitor.record_metric(metric, v, server: monitor)
      end

      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)
      expected_min = Enum.min(values)
      expected_max = Enum.max(values)

      assert_in_delta(stats.min, expected_min, 0.0001)
      assert_in_delta(stats.max, expected_max, 0.0001)
    end
  end

  @tag :property
  property "P5: mean calculation is correct", %{monitor: monitor} do
    check all(values <- metric_values_list_gen(1, 20)) do
      PerformanceMonitor.reset(server: monitor)
      metric = :mean_test

      for v <- values do
        PerformanceMonitor.record_metric(metric, v, server: monitor)
      end

      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)
      expected_mean = Enum.sum(values) / length(values)

      assert_in_delta(stats.mean, expected_mean, 0.0001)
    end
  end

  # ============================================================================
  # Batch Recording Properties (Properties 6-8)
  # ============================================================================

  @tag :property
  property "P6: record_metrics creates entries for all provided metrics", %{monitor: monitor} do
    check all(metrics_map <- metrics_map_gen()) do
      PerformanceMonitor.reset(server: monitor)

      :ok = PerformanceMonitor.record_metrics(metrics_map, server: monitor)
      :timer.sleep(50)

      result = PerformanceMonitor.get_metrics(server: monitor)

      for {metric_name, _value} <- metrics_map do
        assert Map.has_key?(result, metric_name),
               "Expected metric #{inspect(metric_name)} to exist in results"
      end
    end
  end

  @tag :property
  property "P7: batch recording values match individual values", %{monitor: monitor} do
    check all(metrics_map <- metrics_map_gen()) do
      PerformanceMonitor.reset(server: monitor)

      :ok = PerformanceMonitor.record_metrics(metrics_map, server: monitor)
      :timer.sleep(50)

      result = PerformanceMonitor.get_metrics(server: monitor)

      for {metric_name, expected_value} <- metrics_map do
        stats = Map.get(result, metric_name)
        assert_in_delta(stats.last_value, expected_value, 0.0001)
      end
    end
  end

  @tag :property
  property "P8: batch metrics share same timestamp (consistency)", %{monitor: monitor} do
    # Use a generator that always produces at least 2 entries to avoid filter narrowing
    check all(
            metrics_map <-
              StreamData.map_of(
                metric_name_gen(),
                positive_metric_value_gen(),
                min_length: 2,
                max_length: 5
              )
          ) do
      PerformanceMonitor.reset(server: monitor)

      :ok = PerformanceMonitor.record_metrics(metrics_map, server: monitor)
      :timer.sleep(50)

      result = PerformanceMonitor.get_metrics(server: monitor, include_raw: true)

      timestamps =
        for {metric_name, _} <- metrics_map do
          stats = Map.get(result, metric_name)
          hd(stats.raw_data).timestamp
        end

      # All timestamps should be identical
      first_ts = hd(timestamps)

      for ts <- timestamps do
        assert DateTime.compare(ts, first_ts) == :eq,
               "Expected all batch metrics to have same timestamp"
      end
    end
  end

  # ============================================================================
  # Threshold and Alerting Properties (Properties 9-14)
  # ============================================================================

  @tag :property
  property "P9: set_threshold always returns :ok for valid inputs", %{monitor: monitor} do
    check all(
            metric <- metric_name_gen(),
            threshold <- threshold_value_gen(),
            severity <- severity_gen()
          ) do
      result = PerformanceMonitor.set_threshold(metric, threshold, severity, server: monitor)
      assert result == :ok
    end
  end

  @tag :property
  property "P10: exceeding threshold triggers alert with correct severity", %{monitor: monitor} do
    check all(
            metric <- metric_name_gen(),
            threshold <- StreamData.integer(10..100),
            severity <- severity_gen()
          ) do
      PerformanceMonitor.reset(server: monitor)

      :ok = PerformanceMonitor.set_threshold(metric, threshold, severity, server: monitor)

      # Record value above threshold
      above_threshold = threshold + 50
      PerformanceMonitor.record_metric(metric, above_threshold, server: monitor)
      :timer.sleep(50)

      alerts = PerformanceMonitor.get_alerts(server: monitor)
      matching = Enum.filter(alerts, fn a -> a.metric == metric end)

      assert matching != [], "Expected alert for metric #{inspect(metric)}"
      alert = hd(matching)
      assert alert.severity == severity
      assert alert.threshold == threshold
    end
  end

  @tag :property
  property "P11: values below threshold do not trigger alerts", %{monitor: monitor} do
    check all(
            metric <- metric_name_gen(),
            threshold <- StreamData.integer(100..1000)
          ) do
      PerformanceMonitor.reset(server: monitor)

      :ok = PerformanceMonitor.set_threshold(metric, threshold, :warning, server: monitor)

      # Record value below threshold
      below_threshold = div(threshold, 2)
      PerformanceMonitor.record_metric(metric, below_threshold, server: monitor)
      :timer.sleep(50)

      alerts = PerformanceMonitor.get_alerts(server: monitor)
      matching = Enum.filter(alerts, fn a -> a.metric == metric end)

      assert Enum.empty?(matching), "Expected no alerts for value below threshold"
    end
  end

  @tag :property
  property "P12: alerts contain all required fields", %{monitor: monitor} do
    check all(
            metric <- metric_name_gen(),
            threshold <- StreamData.integer(10..100),
            severity <- severity_gen()
          ) do
      PerformanceMonitor.reset(server: monitor)

      :ok = PerformanceMonitor.set_threshold(metric, threshold, severity, server: monitor)
      PerformanceMonitor.record_metric(metric, threshold + 100, server: monitor)
      :timer.sleep(50)

      alerts = PerformanceMonitor.get_alerts(server: monitor)

      for alert <- Enum.filter(alerts, fn a -> a.metric == metric end) do
        assert is_binary(alert.id), "Alert must have string id"
        assert is_atom(alert.metric), "Alert must have atom metric"
        assert alert.severity in [:info, :warning, :critical, :emergency]
        assert is_number(alert.threshold)
        assert is_number(alert.current_value)
        assert is_binary(alert.message)
        assert %DateTime{} = alert.timestamp
        assert is_boolean(alert.acknowledged)
      end
    end
  end

  @tag :property
  property "P13: acknowledged alerts remain in list with acknowledged: true", %{monitor: monitor} do
    check all(
            metric <- metric_name_gen(),
            threshold <- StreamData.integer(10..100)
          ) do
      PerformanceMonitor.reset(server: monitor)

      :ok = PerformanceMonitor.set_threshold(metric, threshold, :warning, server: monitor)
      PerformanceMonitor.record_metric(metric, threshold + 100, server: monitor)
      :timer.sleep(50)

      alerts = PerformanceMonitor.get_alerts(server: monitor)
      matching = Enum.filter(alerts, fn a -> a.metric == metric end)

      if matching != [] do
        alert = hd(matching)
        assert alert.acknowledged == false

        :ok = PerformanceMonitor.acknowledge_alert(alert.id, server: monitor)

        updated_alerts = PerformanceMonitor.get_alerts(server: monitor)
        updated_alert = Enum.find(updated_alerts, fn a -> a.id == alert.id end)

        assert updated_alert != nil, "Alert should still exist after acknowledgment"
        assert updated_alert.acknowledged == true
      end
    end
  end

  @tag :property
  property "P14: acknowledge_alert returns error for invalid IDs" do
    {:ok, monitor} =
      PerformanceMonitor.start_link(name: :"prop_ack_#{:erlang.unique_integer([:positive])}")

    check all(fake_id <- StreamData.string(:alphanumeric, min_length: 10, max_length: 30)) do
      result = PerformanceMonitor.acknowledge_alert(fake_id, server: monitor)
      assert result == {:error, :not_found}
    end

    GenServer.stop(monitor)
  end

  # ============================================================================
  # Statistical Computation Properties (Properties 15-19)
  # ============================================================================

  @tag :property
  property "P15: percentiles are ordered (p50 <= p95 <= p99)", %{monitor: monitor} do
    check all(values <- metric_values_list_gen(10, 50)) do
      PerformanceMonitor.reset(server: monitor)
      metric = :percentile_order_test

      for v <- values do
        PerformanceMonitor.record_metric(metric, v, server: monitor)
      end

      :timer.sleep(100)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)

      assert stats.p50 <= stats.p95, "p50 (#{stats.p50}) should be <= p95 (#{stats.p95})"
      assert stats.p95 <= stats.p99, "p95 (#{stats.p95}) should be <= p99 (#{stats.p99})"
    end
  end

  @tag :property
  property "P16: percentiles are within min/max bounds", %{monitor: monitor} do
    check all(values <- metric_values_list_gen(10, 50)) do
      PerformanceMonitor.reset(server: monitor)
      metric = :percentile_bounds_test

      for v <- values do
        PerformanceMonitor.record_metric(metric, v, server: monitor)
      end

      :timer.sleep(100)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)

      assert stats.p50 >= stats.min, "p50 should be >= min"
      assert stats.p50 <= stats.max, "p50 should be <= max"
      assert stats.p95 >= stats.min, "p95 should be >= min"
      assert stats.p95 <= stats.max, "p95 should be <= max"
      assert stats.p99 >= stats.min, "p99 should be >= min"
      assert stats.p99 <= stats.max, "p99 should be <= max"
    end
  end

  @tag :property
  property "P17: mean is within min/max bounds", %{monitor: monitor} do
    check all(values <- metric_values_list_gen(1, 50)) do
      PerformanceMonitor.reset(server: monitor)
      metric = :mean_bounds_test

      for v <- values do
        PerformanceMonitor.record_metric(metric, v, server: monitor)
      end

      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)

      assert stats.mean >= stats.min, "mean should be >= min"
      assert stats.mean <= stats.max, "mean should be <= max"
    end
  end

  @tag :property
  property "P18: single value metric has equal min/max/mean", %{monitor: monitor} do
    check all(value <- positive_metric_value_gen()) do
      PerformanceMonitor.reset(server: monitor)
      metric = :single_value_test

      PerformanceMonitor.record_metric(metric, value, server: monitor)
      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)

      assert_in_delta(stats.min, value, 0.0001)
      assert_in_delta(stats.max, value, 0.0001)
      assert_in_delta(stats.mean, value, 0.0001)
    end
  end

  @tag :property
  property "P19: last_value is always the most recently recorded", %{monitor: monitor} do
    check all(values <- metric_values_list_gen(2, 20)) do
      PerformanceMonitor.reset(server: monitor)
      metric = :last_value_test

      for v <- values do
        PerformanceMonitor.record_metric(metric, v, server: monitor)
      end

      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)
      expected_last = List.last(values)

      assert_in_delta(stats.last_value, expected_last, 0.0001)
    end
  end

  # ============================================================================
  # GenServer State Consistency Properties (Properties 20-23)
  # ============================================================================

  @tag :property
  property "P20: reset clears all metrics completely", %{monitor: monitor} do
    check all(metrics_map <- metrics_map_gen()) do
      # Add some metrics
      :ok = PerformanceMonitor.record_metrics(metrics_map, server: monitor)
      :timer.sleep(50)

      before_reset = PerformanceMonitor.get_metrics(server: monitor)
      assert map_size(before_reset) > 0

      # Reset
      :ok = PerformanceMonitor.reset(server: monitor)

      after_reset = PerformanceMonitor.get_metrics(server: monitor)
      assert map_size(after_reset) == 0
    end
  end

  @tag :property
  property "P21: reset clears all alerts", %{monitor: monitor} do
    check all(
            metric <- metric_name_gen(),
            threshold <- StreamData.integer(10..100)
          ) do
      PerformanceMonitor.reset(server: monitor)

      :ok = PerformanceMonitor.set_threshold(metric, threshold, :warning, server: monitor)
      PerformanceMonitor.record_metric(metric, threshold + 100, server: monitor)
      :timer.sleep(50)

      alerts_before = PerformanceMonitor.get_alerts(server: monitor)

      if alerts_before != [] do
        :ok = PerformanceMonitor.reset(server: monitor)
        alerts_after = PerformanceMonitor.get_alerts(server: monitor)
        assert Enum.empty?(alerts_after), "Reset should clear all alerts"
      end
    end
  end

  @tag :property
  property "P22: get_metrics with filter returns subset", %{monitor: monitor} do
    check all(
            metrics_map <-
              StreamData.map_of(
                metric_name_gen(),
                positive_metric_value_gen(),
                min_length: 3,
                max_length: 5
              )
          ) do
      PerformanceMonitor.reset(server: monitor)

      :ok = PerformanceMonitor.record_metrics(metrics_map, server: monitor)
      :timer.sleep(50)

      all_metrics = Map.keys(metrics_map)
      subset = Enum.take(all_metrics, 1)

      filtered = PerformanceMonitor.get_metrics(server: monitor, metrics: subset)

      assert Map.keys(filtered) == subset
    end
  end

  @tag :property
  property "P23: report contains required fields", %{monitor: monitor} do
    check all(time_range <- time_range_gen()) do
      PerformanceMonitor.reset(server: monitor)
      PerformanceMonitor.record_metric(:test, 100, server: monitor)
      :timer.sleep(30)

      report = PerformanceMonitor.get_report(server: monitor, time_range: time_range)

      assert is_map(report)
      assert Map.has_key?(report, :generated_at)
      assert Map.has_key?(report, :time_range)
      assert Map.has_key?(report, :uptime_seconds)
      assert Map.has_key?(report, :metrics)
      assert Map.has_key?(report, :alerts)
      assert Map.has_key?(report, :thresholds)
      assert Map.has_key?(report, :health_status)

      assert report.time_range == time_range
      assert report.health_status in [:healthy, :warning, :degraded, :critical]
    end
  end

  # ============================================================================
  # Timing and Concurrency Properties (Properties 24-27)
  # ============================================================================

  @tag :property
  property "P24: time/3 returns function result unchanged", %{monitor: monitor} do
    check all(input <- StreamData.integer(1..1000)) do
      result =
        PerformanceMonitor.time(
          :timing_test,
          fn ->
            {:computed, input * 2}
          end,
          server: monitor
        )

      assert result == {:computed, input * 2}
    end
  end

  @tag :property
  property "P25: time/3 records positive duration", %{monitor: monitor} do
    check all(_ <- StreamData.constant(:ok)) do
      PerformanceMonitor.reset(server: monitor)
      metric = :duration_test

      PerformanceMonitor.time(
        metric,
        fn ->
          :timer.sleep(1)
          :done
        end,
        server: monitor
      )

      :timer.sleep(50)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)
      assert stats.last_value >= 0.0, "Duration should be non-negative"
    end
  end

  @tag :property
  property "P26: concurrent recordings maintain data integrity", %{monitor: monitor} do
    check all(
            num_tasks <- StreamData.integer(2..10),
            values_per_task <- StreamData.integer(1..5)
          ) do
      PerformanceMonitor.reset(server: monitor)
      metric = :concurrent_test

      # Launch concurrent tasks
      tasks =
        for _ <- 1..num_tasks do
          Task.async(fn ->
            for _ <- 1..values_per_task do
              PerformanceMonitor.record_metric(metric, 1, server: monitor)
            end
          end)
        end

      # Wait for all tasks
      Enum.each(tasks, &Task.await/1)
      :timer.sleep(100)

      stats = PerformanceMonitor.get_metric(metric, server: monitor)
      expected_count = num_tasks * values_per_task

      assert stats.count == expected_count,
             "Expected #{expected_count} recordings, got #{stats.count}"
    end
  end

  @tag :property
  property "P27: callback registration returns :ok", %{monitor: monitor} do
    check all(_ <- StreamData.constant(:ok)) do
      callback = fn _alert -> :processed end
      result = PerformanceMonitor.register_alert_callback(callback, server: monitor)
      assert result == :ok
    end
  end
end
