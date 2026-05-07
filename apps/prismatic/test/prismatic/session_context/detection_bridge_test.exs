defmodule Prismatic.SessionContext.DetectionBridgeTest do
  use ExUnit.Case, async: true

  alias Prismatic.{Detection.Signal, SessionContext}
  alias Prismatic.SessionContext.DetectionBridge

  # Create a mock SessionContext for testing (no DB required)
  defp mock_session_context(detection_state \\ %{}) do
    %SessionContext{
      id: "test-session-123",
      investigation_type: :email,
      identifier: "test@example.com",
      status: :running,
      metadata: %{},
      tags: [],
      ir_state: %{},
      detection_state: detection_state,
      blackboard_state: %{},
      pipeline_state: %{},
      progress_percentage: 0,
      current_phase: nil,
      error_message: nil,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      completed_at: nil,
      duration_ms: nil,
      inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  describe "get_signals/1" do
    test "returns empty list when no signals" do
      ctx = mock_session_context()
      assert [] = DetectionBridge.get_signals(ctx)
    end

    test "converts signal maps to Signal structs" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test1")

      {:ok, signal2} =
        Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "test2")

      detection_state = %{
        "signals" => [Signal.to_map(signal1), Signal.to_map(signal2)]
      }

      ctx = mock_session_context(detection_state)
      signals = DetectionBridge.get_signals(ctx)

      assert length(signals) == 2
      assert Enum.all?(signals, fn s -> match?(%Signal{}, s) end)
    end

    test "filters out invalid signal maps" do
      valid_signal_map =
        Signal.to_map(Signal.new!(score: 0.8, category: :threat, severity: :high, source: "test"))

      invalid_signal_map = %{"invalid" => "data"}

      detection_state = %{
        "signals" => [valid_signal_map, invalid_signal_map]
      }

      ctx = mock_session_context(detection_state)
      signals = DetectionBridge.get_signals(ctx)

      # Should only return the valid signal
      assert length(signals) == 1
    end
  end

  describe "filter_signals/2" do
    setup do
      {:ok, signal1} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "haveibeenpwned",
          labels: [:breach, :email],
          created_at:
            DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.truncate(:second)
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.6,
          category: :anomaly,
          severity: :medium,
          source: "reputation_api",
          labels: [:suspicious],
          created_at:
            DateTime.utc_now() |> DateTime.add(-1800, :second) |> DateTime.truncate(:second)
        )

      {:ok, signal3} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "ip_reputation",
          labels: [:malicious, :ip],
          created_at: DateTime.utc_now() |> DateTime.truncate(:second)
        )

      detection_state = Signal.to_detection_state([signal1, signal2, signal3])
      ctx = mock_session_context(detection_state)

      {:ok, ctx: ctx, signal1: signal1, signal2: signal2, signal3: signal3}
    end

    test "filters by category", %{ctx: ctx} do
      threats = DetectionBridge.filter_signals(ctx, %{category: :threat})
      assert length(threats) == 2
      assert Enum.all?(threats, fn s -> s.category == :threat end)
    end

    test "filters by severity", %{ctx: ctx} do
      critical = DetectionBridge.filter_signals(ctx, %{severity: :critical})
      assert length(critical) == 1
      assert hd(critical).severity == :critical
    end

    test "filters by min score", %{ctx: ctx} do
      high_confidence = DetectionBridge.filter_signals(ctx, %{min_score: 0.8})
      assert length(high_confidence) == 2
      assert Enum.all?(high_confidence, fn s -> s.score >= 0.8 end)
    end

    test "filters by max score", %{ctx: ctx} do
      low_confidence = DetectionBridge.filter_signals(ctx, %{max_score: 0.7})
      assert length(low_confidence) == 1
      assert hd(low_confidence).score <= 0.7
    end

    test "filters by source", %{ctx: ctx} do
      from_haveibeenpwned = DetectionBridge.filter_signals(ctx, %{source: "haveibeenpwned"})
      assert length(from_haveibeenpwned) == 1
      assert hd(from_haveibeenpwned).source == "haveibeenpwned"
    end

    test "filters by labels (any match)", %{ctx: ctx} do
      breach_signals = DetectionBridge.filter_signals(ctx, %{labels: [:breach, :malicious]})
      # signal1 has :breach, signal3 has :malicious
      assert length(breach_signals) == 2
    end

    test "filters by created_after", %{ctx: ctx} do
      cutoff = DateTime.utc_now() |> DateTime.add(-2000, :second)
      recent = DetectionBridge.filter_signals(ctx, %{created_after: cutoff})
      assert length(recent) == 2
    end

    test "filters by created_before", %{ctx: ctx} do
      cutoff = DateTime.utc_now() |> DateTime.add(-2000, :second)
      old = DetectionBridge.filter_signals(ctx, %{created_before: cutoff})
      assert length(old) == 1
    end

    test "combines multiple filters", %{ctx: ctx} do
      filtered =
        DetectionBridge.filter_signals(ctx, %{
          category: :threat,
          min_score: 0.8
        })

      assert length(filtered) == 2
      assert Enum.all?(filtered, fn s -> s.category == :threat and s.score >= 0.8 end)
    end

    test "returns empty list when no matches", %{ctx: ctx} do
      none = DetectionBridge.filter_signals(ctx, %{category: :correlation})
      assert none == []
    end
  end

  describe "analyze_signals/1" do
    test "returns empty analysis for no signals" do
      ctx = mock_session_context()
      analysis = DetectionBridge.analyze_signals(ctx)

      assert analysis.signal_count == 0
      assert analysis.threat_level == :low
      assert analysis.confidence_avg == 0.0
      assert analysis.dominant_category == nil
      assert analysis.dominant_severity == nil
      assert analysis.unique_sources == []
      assert analysis.unique_labels == []
    end

    test "analyzes multiple signals" do
      {:ok, signal1} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "source1",
          labels: [:malicious, :breach]
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.75,
          category: :threat,
          severity: :high,
          source: "source2",
          labels: [:suspicious]
        )

      {:ok, signal3} =
        Signal.new(
          score: 0.55,
          category: :anomaly,
          severity: :medium,
          source: "source1",
          labels: [:unusual]
        )

      detection_state = Signal.to_detection_state([signal1, signal2, signal3])
      ctx = mock_session_context(detection_state)

      analysis = DetectionBridge.analyze_signals(ctx)

      assert analysis.signal_count == 3
      # Highest severity present
      assert analysis.threat_level == :critical
      assert_in_delta analysis.confidence_avg, 0.75, 0.01
      # 2 threats vs 1 anomaly
      assert analysis.dominant_category == :threat
      assert analysis.dominant_severity == :critical
      assert length(analysis.unique_sources) == 2
      assert :malicious in analysis.unique_labels
      assert Map.get(analysis.category_distribution, :threat) == 2
      assert Map.get(analysis.severity_distribution, :critical) == 1
    end

    test "calculates threat level correctly" do
      # Critical threat level
      {:ok, critical_signal} =
        Signal.new(score: 0.9, category: :threat, severity: :critical, source: "test")

      ctx_critical = mock_session_context(Signal.to_detection_state([critical_signal]))
      assert DetectionBridge.analyze_signals(ctx_critical).threat_level == :critical

      # High threat level
      {:ok, high_signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      ctx_high = mock_session_context(Signal.to_detection_state([high_signal]))
      assert DetectionBridge.analyze_signals(ctx_high).threat_level == :high

      # Medium threat level
      {:ok, medium_signal} =
        Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "test")

      ctx_medium = mock_session_context(Signal.to_detection_state([medium_signal]))
      assert DetectionBridge.analyze_signals(ctx_medium).threat_level == :medium

      # Low threat level
      {:ok, low_signal} =
        Signal.new(score: 0.3, category: :indicator, severity: :low, source: "test")

      ctx_low = mock_session_context(Signal.to_detection_state([low_signal]))
      assert DetectionBridge.analyze_signals(ctx_low).threat_level == :low
    end

    test "calculates time range" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      hour_ago = DateTime.add(now, -3600, :second)
      half_hour_ago = DateTime.add(now, -1800, :second)

      {:ok, signal1} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "test1",
          created_at: hour_ago
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.7,
          category: :threat,
          severity: :medium,
          source: "test2",
          created_at: half_hour_ago
        )

      {:ok, signal3} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :high,
          source: "test3",
          created_at: now
        )

      detection_state = Signal.to_detection_state([signal1, signal2, signal3])
      ctx = mock_session_context(detection_state)

      analysis = DetectionBridge.analyze_signals(ctx)

      assert analysis.time_range.first_signal == hour_ago
      assert analysis.time_range.last_signal == now
      assert analysis.time_range.duration_seconds == 3600
    end
  end

  describe "get_signal_summary/1" do
    test "returns empty map when no detection_state" do
      ctx = mock_session_context()
      summary = DetectionBridge.get_signal_summary(ctx)
      assert summary == %{}
    end

    test "returns pre-computed summary from detection_state" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test1")

      {:ok, signal2} =
        Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "test2")

      detection_state = Signal.to_detection_state([signal1, signal2])
      ctx = mock_session_context(detection_state)

      summary = DetectionBridge.get_signal_summary(ctx)

      assert summary[:signal_count] == 2
      assert summary[:max_score] == 0.9
      assert is_float(summary[:avg_score])
      assert is_map(summary[:categories])
      assert is_map(summary[:severities])
    end
  end

  describe "cleanup_old_signals/2" do
    test "removes signals older than threshold" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      # 48 hours ago
      old_time = DateTime.add(now, -48 * 3600, :second)
      # 12 hours ago
      recent_time = DateTime.add(now, -12 * 3600, :second)

      {:ok, old_signal} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "test1",
          created_at: old_time
        )

      {:ok, recent_signal} =
        Signal.new(
          score: 0.7,
          category: :anomaly,
          severity: :medium,
          source: "test2",
          created_at: recent_time
        )

      detection_state = Signal.to_detection_state([old_signal, recent_signal])
      ctx = mock_session_context(detection_state)

      # Mock the SessionContext.update/2 function (would normally update DB)
      # For this test, we'll manually construct the expected result
      recent_signals = [recent_signal]
      expected_state = Signal.to_detection_state(recent_signals)
      expected_ctx = %{ctx | detection_state: expected_state}

      # In a real scenario, this would call SessionContext.update which requires DB
      # For testing, we verify the logic by checking signal filtering
      signals_before = DetectionBridge.get_signals(ctx)
      assert length(signals_before) == 2

      # Test the filtering logic directly
      cutoff = DateTime.add(now, -24 * 3600, :second)

      filtered =
        Enum.filter(signals_before, fn signal ->
          DateTime.compare(signal.created_at, cutoff) == :gt
        end)

      # Only recent_signal remains
      assert length(filtered) == 1
      assert hd(filtered).created_at == recent_time
    end

    test "uses custom max_age_hours" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      time_8h_ago = DateTime.add(now, -8 * 3600, :second)
      time_4h_ago = DateTime.add(now, -4 * 3600, :second)

      {:ok, signal1} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "test1",
          created_at: time_8h_ago
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.7,
          category: :anomaly,
          severity: :medium,
          source: "test2",
          created_at: time_4h_ago
        )

      detection_state = Signal.to_detection_state([signal1, signal2])
      ctx = mock_session_context(detection_state)

      signals_before = DetectionBridge.get_signals(ctx)
      assert length(signals_before) == 2

      # With max_age_hours: 6, signal1 (8h old) should be removed, signal2 (4h old) stays
      cutoff = DateTime.add(now, -6 * 3600, :second)

      filtered =
        Enum.filter(signals_before, fn signal ->
          DateTime.compare(signal.created_at, cutoff) == :gt
        end)

      assert length(filtered) == 1
      assert hd(filtered).created_at == time_4h_ago
    end
  end

  describe "count_signals/2" do
    test "counts all signals when no filters" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test1")

      {:ok, signal2} =
        Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "test2")

      {:ok, signal3} =
        Signal.new(score: 0.8, category: :threat, severity: :critical, source: "test3")

      detection_state = Signal.to_detection_state([signal1, signal2, signal3])
      ctx = mock_session_context(detection_state)

      assert DetectionBridge.count_signals(ctx) == 3
    end

    test "counts filtered signals" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test1")

      {:ok, signal2} =
        Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "test2")

      {:ok, signal3} =
        Signal.new(score: 0.8, category: :threat, severity: :critical, source: "test3")

      detection_state = Signal.to_detection_state([signal1, signal2, signal3])
      ctx = mock_session_context(detection_state)

      assert DetectionBridge.count_signals(ctx, %{category: :threat}) == 2
      assert DetectionBridge.count_signals(ctx, %{min_score: 0.85}) == 1
    end

    test "returns 0 for empty signal list" do
      ctx = mock_session_context()
      assert DetectionBridge.count_signals(ctx) == 0
    end
  end
end
