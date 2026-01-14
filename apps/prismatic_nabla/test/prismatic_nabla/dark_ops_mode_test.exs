defmodule PrismaticNabla.DarkOpsModeTest do
  use ExUnit.Case, async: true

  alias PrismaticNabla.DarkOpsMode

  describe "start/1" do
    test "initializes in inactive mode" do
      {:ok, state} = DarkOpsMode.start()

      assert state.mode == :inactive
      assert state.attractor_class == :unknown
      assert state.activation_time == nil
      assert state.analysis_history == []
    end

    test "accepts custom configuration" do
      {:ok, state} =
        DarkOpsMode.start(
          auto_activate: false,
          monitoring_interval: 30_000
        )

      assert state.config.auto_activate == false
      assert state.config.monitoring_interval == 30_000
    end
  end

  describe "current_mode/1" do
    test "returns the current mode" do
      {:ok, state} = DarkOpsMode.start()
      assert DarkOpsMode.current_mode(state) == :inactive
    end
  end

  describe "active?/1" do
    test "returns false for inactive mode" do
      {:ok, state} = DarkOpsMode.start()
      refute DarkOpsMode.active?(state)
    end

    test "returns true for active mode" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, active_state} = DarkOpsMode.activate(state)
      assert DarkOpsMode.active?(active_state)
    end

    test "returns true for intervention mode" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, active_state} = DarkOpsMode.activate(state)
      {:ok, intervention_state} = DarkOpsMode.begin_intervention(active_state)
      assert DarkOpsMode.active?(intervention_state)
    end
  end

  describe "nabla_infinity?/1" do
    test "returns true for chaotic attractor" do
      state = %{attractor_class: :chaotic}
      assert DarkOpsMode.nabla_infinity?(state)
    end

    test "returns true for critical attractor" do
      state = %{attractor_class: :critical}
      assert DarkOpsMode.nabla_infinity?(state)
    end

    test "returns false for stable attractor" do
      state = %{attractor_class: :stable}
      refute DarkOpsMode.nabla_infinity?(state)
    end

    test "returns false for unknown attractor" do
      state = %{attractor_class: :unknown}
      refute DarkOpsMode.nabla_infinity?(state)
    end
  end

  describe "activate/2" do
    test "transitions to active mode" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, active_state} = DarkOpsMode.activate(state)

      assert active_state.mode == :active
      assert active_state.attractor_class == :critical
      assert active_state.activation_time != nil
    end

    test "accepts custom attractor class" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, active_state} = DarkOpsMode.activate(state, :chaotic)

      assert active_state.attractor_class == :chaotic
    end
  end

  describe "begin_intervention/1" do
    test "transitions from active to intervention" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, active_state} = DarkOpsMode.activate(state)
      {:ok, intervention_state} = DarkOpsMode.begin_intervention(active_state)

      assert intervention_state.mode == :intervention
      assert intervention_state.intervention_count == 1
    end

    test "increments intervention count" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, s1} = DarkOpsMode.activate(state)
      {:ok, s2} = DarkOpsMode.begin_intervention(s1)
      {:ok, s3} = DarkOpsMode.begin_recovery(s2)
      {:ok, s4} = DarkOpsMode.deactivate(s3)
      {:ok, s5} = DarkOpsMode.activate(s4)
      {:ok, s6} = DarkOpsMode.begin_intervention(s5)

      assert s6.intervention_count == 2
    end

    test "does not transition if not in active mode" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, same_state} = DarkOpsMode.begin_intervention(state)

      assert same_state.mode == :inactive
    end
  end

  describe "begin_recovery/1" do
    test "transitions from intervention to recovery" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, active_state} = DarkOpsMode.activate(state)
      {:ok, intervention_state} = DarkOpsMode.begin_intervention(active_state)
      {:ok, recovery_state} = DarkOpsMode.begin_recovery(intervention_state)

      assert recovery_state.mode == :recovery
      assert recovery_state.recovery_progress == 0.0
    end
  end

  describe "update_recovery/2" do
    test "updates recovery progress" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, s1} = DarkOpsMode.activate(state)
      {:ok, s2} = DarkOpsMode.begin_intervention(s1)
      {:ok, s3} = DarkOpsMode.begin_recovery(s2)
      {:ok, s4} = DarkOpsMode.update_recovery(s3, 0.5)

      assert s4.recovery_progress == 0.5
      assert s4.mode == :recovery
    end

    test "transitions to inactive when threshold reached" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, s1} = DarkOpsMode.activate(state)
      {:ok, s2} = DarkOpsMode.begin_intervention(s1)
      {:ok, s3} = DarkOpsMode.begin_recovery(s2)
      {:ok, s4} = DarkOpsMode.update_recovery(s3, 0.90)

      assert s4.mode == :inactive
      assert s4.activation_time == nil
    end
  end

  describe "deactivate/1" do
    test "returns to inactive mode" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, active_state} = DarkOpsMode.activate(state)
      {:ok, inactive_state} = DarkOpsMode.deactivate(active_state)

      assert inactive_state.mode == :inactive
      assert inactive_state.activation_time == nil
    end
  end

  describe "latest_analysis/1" do
    test "returns nil when no history" do
      {:ok, state} = DarkOpsMode.start()
      assert DarkOpsMode.latest_analysis(state) == nil
    end

    test "returns most recent analysis" do
      snapshot = %{
        timestamp: DateTime.utc_now(),
        attractor_class: :stable,
        nabla_infinity: false,
        confidence: 0.9,
        indicators: %{}
      }

      state = %{analysis_history: [snapshot]}
      assert DarkOpsMode.latest_analysis(state) == snapshot
    end
  end

  describe "trend_analysis/1" do
    test "returns insufficient_data for small history" do
      {:ok, state} = DarkOpsMode.start()
      result = DarkOpsMode.trend_analysis(state)

      assert result.trend == :insufficient_data
    end

    test "calculates trend from history" do
      snapshots =
        Enum.map(1..10, fn _ ->
          %{
            timestamp: DateTime.utc_now(),
            attractor_class: :stable,
            nabla_infinity: false,
            confidence: 0.9,
            indicators: %{}
          }
        end)

      state = %{analysis_history: snapshots}
      result = DarkOpsMode.trend_analysis(state)

      assert result.trend == :stable
      assert result.samples == 10
      assert result.nabla_infinity_ratio == 0.0
    end

    test "detects deteriorating trend" do
      snapshots =
        Enum.map(1..10, fn _ ->
          %{
            timestamp: DateTime.utc_now(),
            attractor_class: :chaotic,
            nabla_infinity: true,
            confidence: 0.7,
            indicators: %{}
          }
        end)

      state = %{analysis_history: snapshots}
      result = DarkOpsMode.trend_analysis(state)

      assert result.trend == :deteriorating
      assert result.nabla_infinity_ratio == 1.0
    end
  end

  describe "mode_duration/1" do
    test "returns nil when not activated" do
      {:ok, state} = DarkOpsMode.start()
      assert DarkOpsMode.mode_duration(state) == nil
    end

    test "returns duration in seconds when activated" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, active_state} = DarkOpsMode.activate(state)

      # Wait a tiny bit
      Process.sleep(10)

      duration = DarkOpsMode.mode_duration(active_state)
      assert is_integer(duration)
      assert duration >= 0
    end
  end

  describe "status_report/1" do
    test "generates complete status report" do
      {:ok, state} = DarkOpsMode.start()
      {:ok, active_state} = DarkOpsMode.activate(state, :critical)

      report = DarkOpsMode.status_report(active_state)

      assert report.mode == :active
      assert report.active == true
      assert report.attractor_class == :critical
      assert report.nabla_infinity == true
      assert is_integer(report.mode_duration_seconds)
      assert report.intervention_count == 0
      assert is_map(report.trend)
    end
  end
end
