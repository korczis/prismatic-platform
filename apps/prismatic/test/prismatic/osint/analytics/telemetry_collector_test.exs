defmodule Prismatic.OSINT.Analytics.TelemetryCollectorTest do
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.Analytics.TelemetryCollector
  alias Prismatic.OSINT.Analytics.MetricsStore

  setup do
    # Initialize metrics store
    MetricsStore.init()

    # Start telemetry collector
    start_supervised!(TelemetryCollector)

    :ok
  end

  describe "telemetry collection" do
    test "collects investigation metrics" do
      # Emit investigation completed telemetry
      :telemetry.execute(
        [:prismatic, :osint, :core, :investigation, :completed],
        %{duration_ms: 5000, signal_count: 10},
        %{session_id: "test-session-1", investigation_type: :email}
      )

      # Give it a moment to process
      Process.sleep(50)

      # Verify stats are collected
      stats = TelemetryCollector.get_investigation_stats()
      assert stats.total_completed >= 1
    end

    test "collects signal processing metrics" do
      # Emit signal processing telemetry
      :telemetry.execute(
        [:prismatic, :osint, :signal_processor, :signal_processing, :completed],
        %{duration_ms: 100, signal_count: 5},
        %{session_id: "test-session-2"}
      )

      Process.sleep(50)

      # Verify stats are collected
      stats = TelemetryCollector.get_signal_processing_stats()
      assert stats.total_signals_processed >= 5
    end

    test "collects detection metrics" do
      # Emit detection telemetry
      :telemetry.execute(
        [:prismatic, :osint, :core, :detection, :completed],
        %{duration_ms: 200, signal_count: 3},
        %{session_id: "test-session-3"}
      )

      Process.sleep(50)

      # Verify stats are collected
      stats = TelemetryCollector.get_detection_stats()
      assert stats.total_detections >= 3
    end

    test "tracks recent investigations" do
      # Emit multiple investigation events
      for i <- 1..3 do
        :telemetry.execute(
          [:prismatic, :osint, :core, :investigation, :initialized],
          %{duration_ms: 10},
          %{session_id: "session-#{i}", investigation_type: :email}
        )

        :telemetry.execute(
          [:prismatic, :osint, :core, :investigation, :completed],
          %{duration_ms: 5000, signal_count: 10},
          %{session_id: "session-#{i}", investigation_type: :email}
        )
      end

      Process.sleep(100)

      # Verify recent investigations are tracked
      recent = TelemetryCollector.get_recent_investigations(limit: 5)
      assert length(recent) >= 3
    end
  end

  describe "statistics queries" do
    test "returns investigation statistics with correct structure" do
      stats = TelemetryCollector.get_investigation_stats()

      assert Map.has_key?(stats, :active_count)
      assert Map.has_key?(stats, :avg_duration_ms)
      assert Map.has_key?(stats, :success_rate)
      assert Map.has_key?(stats, :total_completed)
      assert Map.has_key?(stats, :investigations_per_hour)
    end

    test "returns signal processing statistics with correct structure" do
      stats = TelemetryCollector.get_signal_processing_stats()

      assert Map.has_key?(stats, :signals_per_minute)
      assert Map.has_key?(stats, :avg_latency_ms)
      assert Map.has_key?(stats, :batch_success_rate)
      assert Map.has_key?(stats, :total_signals_processed)
    end

    test "returns detection statistics with correct structure" do
      stats = TelemetryCollector.get_detection_stats()

      assert Map.has_key?(stats, :detections_per_hour)
      assert Map.has_key?(stats, :high_confidence_count)
      assert Map.has_key?(stats, :avg_confidence)
      assert Map.has_key?(stats, :total_detections)
    end

    test "returns coordination statistics with correct structure" do
      stats = TelemetryCollector.get_coordination_stats()

      assert Map.has_key?(stats, :signals_propagated)
      assert Map.has_key?(stats, :active_coordination_sessions)
      assert Map.has_key?(stats, :propagations_per_hour)
    end
  end

  describe "error handling" do
    test "handles invalid telemetry events gracefully" do
      # Emit telemetry with missing fields
      :telemetry.execute(
        [:prismatic, :osint, :core, :investigation, :completed],
        %{},
        %{session_id: "test-session"}
      )

      Process.sleep(50)

      # Should not crash - verify collector is still running
      assert Process.whereis(TelemetryCollector) != nil
      stats = TelemetryCollector.get_investigation_stats()
      assert is_map(stats)
    end
  end
end
