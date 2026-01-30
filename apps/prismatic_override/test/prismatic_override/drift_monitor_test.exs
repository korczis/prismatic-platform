defmodule PrismaticOverride.DriftMonitorTest do
  use ExUnit.Case, async: true

  alias PrismaticOverride.DriftMonitor

  setup do
    ensure_tables()
    reset_tables()
    :ok
  end

  defp ensure_tables do
    if :ets.whereis(:prismatic_override_drift_metrics) == :undefined do
      :ets.new(:prismatic_override_drift_metrics, [:named_table, :public, :ordered_set])
    end

    if :ets.whereis(:prismatic_override_drift_alerts) == :undefined do
      :ets.new(:prismatic_override_drift_alerts, [:named_table, :public, :set])
    end
  end

  defp reset_tables do
    :ets.delete_all_objects(:prismatic_override_drift_metrics)
    :ets.delete_all_objects(:prismatic_override_drift_alerts)
  end

  describe "record_metric/2" do
    test "records a metric successfully" do
      assert :ok = DriftMonitor.record_metric(:honesty, 0.85)
    end

    test "records metric to ETS table" do
      reset_tables()
      DriftMonitor.record_metric(:test_metric, 0.75)

      entries = :ets.tab2list(:prismatic_override_drift_metrics)
      assert length(entries) > 0

      {_id, entry} = List.first(entries)
      assert entry.type == :test_metric
      assert entry.value == 0.75
      assert %DateTime{} = entry.recorded_at
    end

    test "records multiple metrics" do
      reset_tables()

      DriftMonitor.record_metric(:honesty, 0.9)
      DriftMonitor.record_metric(:fairness, 0.8)
      DriftMonitor.record_metric(:honesty, 0.85)

      entries = :ets.tab2list(:prismatic_override_drift_metrics)
      assert length(entries) == 3
    end

    test "records integer values" do
      assert :ok = DriftMonitor.record_metric(:integer_metric, 1)
    end

    test "records zero value" do
      assert :ok = DriftMonitor.record_metric(:zero_metric, 0)
    end

    test "records negative values" do
      assert :ok = DriftMonitor.record_metric(:negative_metric, -0.5)
    end
  end

  describe "get_drift_status/0" do
    test "returns empty map when no metrics recorded" do
      reset_tables()
      status = DriftMonitor.get_drift_status()
      assert status == %{}
    end

    test "returns status grouped by metric type" do
      reset_tables()

      DriftMonitor.record_metric(:honesty, 0.9)
      DriftMonitor.record_metric(:honesty, 0.85)
      DriftMonitor.record_metric(:fairness, 0.8)

      status = DriftMonitor.get_drift_status()
      assert Map.has_key?(status, :honesty)
      assert Map.has_key?(status, :fairness)
    end

    test "calculates drift metrics for each type" do
      reset_tables()

      for i <- 1..10 do
        DriftMonitor.record_metric(:test_type, 0.9 - i * 0.05)
      end

      status = DriftMonitor.get_drift_status()
      metrics = status[:test_type]

      assert Map.has_key?(metrics, :mean)
      assert Map.has_key?(metrics, :std_dev)
      assert Map.has_key?(metrics, :drift_score)
      assert Map.has_key?(metrics, :sample_count)
      assert is_float(metrics.mean)
      assert is_float(metrics.std_dev)
      assert is_float(metrics.drift_score)
      assert metrics.sample_count == 10
    end

    test "returns zero drift for single sample" do
      reset_tables()

      DriftMonitor.record_metric(:single, 0.5)

      status = DriftMonitor.get_drift_status()
      metrics = status[:single]

      assert metrics.std_dev == 0.0
      assert metrics.drift_score == 0.0
      assert metrics.sample_count == 1
    end

    test "detects drift when values change significantly" do
      reset_tables()

      # First half: high values
      for _ <- 1..5, do: DriftMonitor.record_metric(:drifting, 0.9)
      # Second half: low values
      for _ <- 1..5, do: DriftMonitor.record_metric(:drifting, 0.3)

      status = DriftMonitor.get_drift_status()
      metrics = status[:drifting]

      assert metrics.drift_score > 0.0
    end
  end

  describe "get_alerts/1" do
    test "returns empty list when no alerts exist" do
      reset_tables()
      assert [] = DriftMonitor.get_alerts()
    end

    test "returns alerts sorted by detected_at descending" do
      reset_tables()
      now = DateTime.utc_now()

      alerts = [
        %{type: :old, severity: :low, detected_at: DateTime.add(now, -60, :second),
          metrics: %{}, description: "old alert"},
        %{type: :mid, severity: :medium, detected_at: DateTime.add(now, -30, :second),
          metrics: %{}, description: "mid alert"},
        %{type: :new, severity: :high, detected_at: now,
          metrics: %{}, description: "new alert"}
      ]

      Enum.each(alerts, fn alert ->
        id = System.unique_integer([:positive])
        :ets.insert(:prismatic_override_drift_alerts, {id, alert})
      end)

      result = DriftMonitor.get_alerts()
      assert length(result) == 3

      types = Enum.map(result, & &1.type)
      assert List.first(types) == :new
    end

    test "respects limit option" do
      reset_tables()
      now = DateTime.utc_now()

      for i <- 1..10 do
        alert = %{
          type: :"alert_#{i}",
          severity: :low,
          detected_at: DateTime.add(now, -i, :second),
          metrics: %{},
          description: "Alert #{i}"
        }

        :ets.insert(:prismatic_override_drift_alerts, {System.unique_integer([:positive]), alert})
      end

      result = DriftMonitor.get_alerts(limit: 5)
      assert length(result) == 5
    end

    test "filters by since option" do
      reset_tables()
      now = DateTime.utc_now()

      old_alert = %{
        type: :old,
        severity: :low,
        detected_at: DateTime.add(now, -3600, :second),
        metrics: %{},
        description: "Old"
      }

      new_alert = %{
        type: :new,
        severity: :high,
        detected_at: now,
        metrics: %{},
        description: "New"
      }

      :ets.insert(:prismatic_override_drift_alerts, {1, old_alert})
      :ets.insert(:prismatic_override_drift_alerts, {2, new_alert})

      cutoff = DateTime.add(now, -60, :second)
      result = DriftMonitor.get_alerts(since: cutoff)

      types = Enum.map(result, & &1.type)
      assert :new in types
      refute :old in types
    end
  end

  describe "reset/0" do
    test "clears all metrics and alerts" do
      DriftMonitor.record_metric(:reset_metric, 0.5)

      alert = %{
        type: :reset_alert,
        severity: :low,
        detected_at: DateTime.utc_now(),
        metrics: %{},
        description: "Test"
      }

      :ets.insert(:prismatic_override_drift_alerts, {999, alert})

      assert :ok = DriftMonitor.reset()

      assert :ets.info(:prismatic_override_drift_metrics, :size) == 0
      assert :ets.info(:prismatic_override_drift_alerts, :size) == 0
    end
  end

  describe "stats/0" do
    test "returns stats map with expected keys" do
      stats = DriftMonitor.stats()

      assert Map.has_key?(stats, :total_metrics)
      assert Map.has_key?(stats, :total_alerts)
      assert Map.has_key?(stats, :check_interval_ms)
      assert Map.has_key?(stats, :window_size)
      assert Map.has_key?(stats, :drift_threshold)
    end

    test "reports correct metric count" do
      reset_tables()

      DriftMonitor.record_metric(:stat_metric, 0.5)
      DriftMonitor.record_metric(:stat_metric, 0.6)

      stats = DriftMonitor.stats()
      assert stats.total_metrics == 2
    end

    test "reports configuration values" do
      stats = DriftMonitor.stats()
      assert stats.check_interval_ms == 30_000
      assert stats.window_size == 100
      assert stats.drift_threshold == 0.3
    end
  end
end
