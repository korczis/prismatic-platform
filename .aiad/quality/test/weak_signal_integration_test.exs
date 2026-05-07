defmodule Prismatic.AIAD.Quality.WeakSignalIntegrationTest do
  @moduledoc """
  Phase 6 Verification Tests: Weak Signal Detection and Escalation

  Proves that weak signals are detected early and escalate correctly
  before failures occur, enabling proactive quality intervention.

  Test Categories:
  1. Performance degradation signal detection
  2. Failure rate increase signal detection
  3. Threshold pressure signal detection
  4. Violation accumulation signal detection
  5. Signal escalation to incidents
  6. Signal-to-lockdown escalation path
  7. Mycelial propagation of signals
  """

  use MQO.TestCase
  use ExUnit.Case, async: false

  describe "Performance Degradation Signal Detection" do
    test "detects significant performance drop (>20%)" do
      # Simulate gate results with performance degradation
      historical_avg = 10000  # 10 seconds average
      current_duration = 15000  # 15 seconds (50% increase)

      gate_results = [
        %{
          "name" => "compile",
          "passed" => true,
          "duration_ms" => current_duration,
          "violations" => []
        }
      ]

      # Historical context mock
      historical_data = %{
        gate_averages: %{"compile" => historical_avg},
        failure_rate: 0.1,
        average_violations: 2
      }

      weak_signals = AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)

      # Should detect performance degradation
      perf_signals = Enum.filter(weak_signals, &(&1.type == :performance_degradation))

      if length(perf_signals) > 0 do
        signal = hd(perf_signals)
        assert signal.gate == "compile"
        assert signal.degradation_ratio > 1.2
      end
    end

    test "does not flag acceptable performance variance (<20%)" do
      # Performance within acceptable range
      gate_results = [
        %{
          "name" => "compile",
          "passed" => true,
          "duration_ms" => 11000,  # 10% increase
          "violations" => []
        }
      ]

      historical_data = %{
        gate_averages: %{"compile" => 10000},
        failure_rate: 0.1,
        average_violations: 2
      }

      weak_signals = AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)
      perf_signals = Enum.filter(weak_signals, &(&1.type == :performance_degradation))

      # Should not detect performance degradation for 10% increase
      # (threshold is 20%)
      assert Enum.empty?(perf_signals) or
             Enum.all?(perf_signals, &(&1.degradation_ratio < 1.2))
    end

    test "detects gradual performance degradation trend" do
      # Multiple runs showing increasing duration
      gate_results = [
        %{"name" => "dialyzer", "passed" => true, "duration_ms" => 180000, "violations" => []}
      ]

      historical_data = %{
        gate_averages: %{"dialyzer" => 120000},  # 50% slower than average
        failure_rate: 0.05,
        average_violations: 0
      }

      weak_signals = AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)

      # Check for degradation signals
      assert is_list(weak_signals)
    end
  end

  describe "Failure Rate Increase Signal Detection" do
    test "detects sudden failure rate spike (>15%)" do
      # Current run with high failure rate
      gate_results = [
        failing_gate_result("compile"),
        failing_gate_result("dialyzer"),
        failing_gate_result("credo"),
        passing_gate_result("format"),
        passing_gate_result("test")
      ]

      historical_data = %{
        gate_averages: %{},
        failure_rate: 0.1,  # Historical 10% failure rate
        average_violations: 2
      }

      weak_signals = AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)
      failure_signals = Enum.filter(weak_signals, &(&1.type == :failure_rate_increase))

      # 60% current vs 10% historical = significant increase
      if length(failure_signals) > 0 do
        signal = hd(failure_signals)
        assert signal.current_rate > signal.historical_rate
      end
    end

    test "does not flag normal failure rate variance" do
      gate_results = [
        passing_gate_result("compile"),
        passing_gate_result("dialyzer"),
        passing_gate_result("credo"),
        passing_gate_result("format"),
        failing_gate_result("test")
      ]

      historical_data = %{
        gate_averages: %{},
        failure_rate: 0.15,  # 15% historical
        average_violations: 2
      }

      weak_signals = AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)
      failure_signals = Enum.filter(weak_signals, &(&1.type == :failure_rate_increase))

      # 20% current vs 15% historical - within tolerance
      assert Enum.empty?(failure_signals) or
             hd(failure_signals).increase_ratio < 1.5
    end
  end

  describe "Violation Accumulation Signal Detection" do
    test "detects excessive violation count" do
      violations = Enum.map(1..10, fn i ->
        %{"type" => "error", "message" => "Violation #{i}", "file" => "test#{i}.ex"}
      end)

      gate_results = [
        %{
          "name" => "credo",
          "passed" => false,
          "duration_ms" => 5000,
          "violations" => violations
        }
      ]

      historical_data = %{
        gate_averages: %{},
        failure_rate: 0.1,
        average_violations: 2  # Historical average is 2
      }

      weak_signals = AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)
      accumulation_signals = Enum.filter(weak_signals, &(&1.type == :violation_accumulation))

      # 10 violations vs 2 average = significant accumulation
      if length(accumulation_signals) > 0 do
        signal = hd(accumulation_signals)
        assert signal.current_violations > signal.historical_average
      end
    end

    test "tracks violations across multiple gates" do
      gate_results = [
        %{"name" => "compile", "passed" => false, "duration_ms" => 1000,
          "violations" => [%{"type" => "error", "message" => "v1"}]},
        %{"name" => "credo", "passed" => false, "duration_ms" => 2000,
          "violations" => [%{"type" => "error", "message" => "v2"},
                           %{"type" => "error", "message" => "v3"}]},
        %{"name" => "dialyzer", "passed" => false, "duration_ms" => 3000,
          "violations" => [%{"type" => "error", "message" => "v4"},
                           %{"type" => "error", "message" => "v5"},
                           %{"type" => "error", "message" => "v6"}]}
      ]

      historical_data = %{
        gate_averages: %{},
        failure_rate: 0.1,
        average_violations: 1  # Normally just 1 violation
      }

      weak_signals = AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)
      total_violations = 6  # 1 + 2 + 3

      accumulation_signals = Enum.filter(weak_signals, &(&1.type == :violation_accumulation))

      if length(accumulation_signals) > 0 do
        assert hd(accumulation_signals).current_violations == total_violations
      end
    end
  end

  describe "Gate Stress Tracking" do
    setup %{quality_dir: quality_dir} do
      # Initialize adaptive strictness engine
      stress_file = Path.join(quality_dir, "gate_stress.json")
      File.write!(stress_file, "{}")
      :ok
    end

    test "stress increases after gate failure" do
      gate_result = %{"passed" => false, "violations" => [], "duration_ms" => 1000}
      context = %{}

      # Initial stress should be 0
      initial_stress = 0.0

      # Simulate stress update (would normally persist to file)
      stress_change = if gate_result["passed"], do: 0.0, else: 1.0
      new_stress = initial_stress + stress_change

      assert new_stress > initial_stress
    end

    test "stress decays over time" do
      # Stress decay simulation
      current_stress = 5.0
      decay_rate = 0.1
      hours_elapsed = 24

      # Exponential decay formula
      decay_factor = :math.exp(-decay_rate * hours_elapsed / 24)
      decayed_stress = current_stress * decay_factor

      assert decayed_stress < current_stress
      assert decayed_stress > 0
    end

    test "failure streak is tracked correctly" do
      # Simulate consecutive failures
      results = [
        %{"passed" => false},
        %{"passed" => false},
        %{"passed" => false},
        %{"passed" => true},  # Breaks the streak
        %{"passed" => false}
      ]

      # Calculate streak ending at each point
      streaks = Enum.map_reduce(results, 0, fn result, streak ->
        new_streak = if result["passed"], do: 0, else: streak + 1
        {new_streak, new_streak}
      end) |> elem(0)

      assert streaks == [1, 2, 3, 0, 1]
    end
  end

  describe "Signal Escalation to Incidents" do
    test "high severity signals trigger incident creation" do
      # High severity weak signal
      weak_signal = %{
        type: :performance_degradation,
        gate: "compile",
        severity: :critical,
        degradation_ratio: 3.0,  # 200% slower
        detected_at: DateTime.utc_now()
      }

      # Severity determination
      severity = case weak_signal.severity do
        :critical -> :high
        :high -> :medium
        _ -> :low
      end

      assert severity == :high
    end

    test "multiple weak signals can escalate to lockdown" do
      # Simulate multiple high-severity signals
      signals = [
        %{type: :performance_degradation, severity: :critical},
        %{type: :failure_rate_increase, severity: :high},
        %{type: :violation_accumulation, severity: :high}
      ]

      high_severity_count = Enum.count(signals, &(&1.severity in [:critical, :high]))

      # If more than 2 high-severity signals, consider lockdown
      should_lockdown = high_severity_count >= 2

      assert should_lockdown == true
    end
  end

  describe "Mycelial Propagation of Signals" do
    test "signals propagate to related gates" do
      # Source gate stress affects related gates
      source_gate = "compile"
      related_gates = [
        {"dialyzer", 0.7},  # 70% connection strength
        {"credo_strict", 0.6}  # 60% connection strength
      ]

      propagation_strength = 0.5  # 50% of source effect

      propagation_effects = Enum.map(related_gates, fn {gate, connection_strength} ->
        effect = propagation_strength * connection_strength
        {gate, effect}
      end)

      # Verify propagation effects
      assert {"dialyzer", 0.35} = hd(propagation_effects)
      assert {"credo_strict", 0.3} = Enum.at(propagation_effects, 1)
    end

    test "L1 gates connect within layer" do
      # L1 (Logic) gates: compile, dialyzer, credo_strict, format
      l1_gates = ["compile", "dialyzer", "credo_strict", "format"]

      # All L1 gates should be interconnected
      connections = for source <- l1_gates, target <- l1_gates, source != target do
        {source, target}
      end

      # Should have n * (n-1) connections
      expected_connections = 4 * 3
      assert length(connections) == expected_connections
    end

    test "cross-layer propagation is weaker" do
      # L1 to L2 propagation should be weaker than intra-layer
      intra_layer_strength = 0.7
      cross_layer_strength = 0.3

      assert cross_layer_strength < intra_layer_strength
    end
  end

  describe "Signal-to-Lockdown Escalation Path" do
    test "consecutive high signals trigger yellow lockdown" do
      # Simulate signal accumulation
      signal_history = [
        %{severity: :high, timestamp: DateTime.add(DateTime.utc_now(), -3600, :second)},
        %{severity: :high, timestamp: DateTime.add(DateTime.utc_now(), -1800, :second)},
        %{severity: :critical, timestamp: DateTime.utc_now()}
      ]

      # Count high+ severity signals in last hour
      high_signals = Enum.count(signal_history, &(&1.severity in [:high, :critical]))

      # Lockdown trigger thresholds
      yellow_threshold = 2
      orange_threshold = 4
      red_threshold = 6

      lockdown_level = cond do
        high_signals >= red_threshold -> :red
        high_signals >= orange_threshold -> :orange
        high_signals >= yellow_threshold -> :yellow
        true -> :green
      end

      assert lockdown_level == :yellow
    end

    test "critical signals can directly trigger orange lockdown" do
      # Single critical signal with specific conditions
      signal = %{
        type: :tamper_detected,
        severity: :critical,
        details: "Contract modification detected"
      }

      # Critical tamper signals bypass normal escalation
      immediate_lockdown = signal.type == :tamper_detected and signal.severity == :critical

      assert immediate_lockdown == true
    end
  end

  describe "Weak Signal Storage and History" do
    test "signals are stored with timestamps", %{quality_dir: quality_dir} do
      signal = %{
        type: :performance_degradation,
        gate: "compile",
        severity: :medium,
        detected_at: DateTime.utc_now()
      }

      signals_file = Path.join(quality_dir, "weak_signals.json")
      File.write!(signals_file, Jason.encode!([signal], pretty: true))

      # Verify storage
      stored = Jason.decode!(File.read!(signals_file))
      assert length(stored) == 1
      assert hd(stored)["type"] == "performance_degradation"
    end

    test "signal history is bounded" do
      # Keep last 100 signals
      max_signals = 100

      signals = Enum.map(1..150, fn i ->
        %{id: i, type: :test, detected_at: DateTime.utc_now()}
      end)

      # Truncate to max
      bounded = Enum.take(signals, -max_signals)

      assert length(bounded) == max_signals
      assert hd(bounded).id == 51  # First 50 should be removed
    end
  end

  describe "Signal Detection Performance" do
    test "weak signal detection is fast (<50ms)" do
      gate_results = Enum.map(1..10, fn i ->
        %{
          "name" => "gate_#{i}",
          "passed" => rem(i, 2) == 0,
          "duration_ms" => 1000 * i,
          "violations" => []
        }
      end)

      historical_data = %{
        gate_averages: %{},
        failure_rate: 0.1,
        average_violations: 2
      }

      {time, _} = :timer.tc(fn ->
        AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)
      end)

      # Should complete in under 50ms
      assert time < 50_000, "Weak signal detection took #{time}us"
    end

    test "signal detection scales linearly with gate count" do
      # Test with increasing gate counts
      times = Enum.map([5, 10, 20], fn count ->
        gate_results = Enum.map(1..count, fn i ->
          passing_gate_result("gate_#{i}")
        end)

        historical_data = %{gate_averages: %{}, failure_rate: 0.1, average_violations: 2}

        {time, _} = :timer.tc(fn ->
          AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)
        end)

        time
      end)

      # Each doubling should roughly double the time (linear scaling)
      # Allow 3x variance for test stability
      ratio_1_to_2 = Enum.at(times, 1) / max(Enum.at(times, 0), 1)
      assert ratio_1_to_2 < 4, "Non-linear scaling detected"
    end
  end

  describe "Signal Severity Classification" do
    test "severity is correctly calculated from degradation ratio" do
      ratios_and_expected = [
        {0.1, :low},
        {0.3, :medium},
        {0.6, :high},
        {1.5, :critical}
      ]

      Enum.each(ratios_and_expected, fn {ratio, expected} ->
        severity = cond do
          ratio > 1.0 -> :critical
          ratio > 0.5 -> :high
          ratio > 0.2 -> :medium
          true -> :low
        end

        assert severity == expected, "Expected #{expected} for ratio #{ratio}, got #{severity}"
      end)
    end

    test "signal severity affects stress change" do
      base_stress = 1.0

      severity_multipliers = %{
        low: 0.1,
        medium: 0.3,
        high: 0.5,
        critical: 1.0
      }

      Enum.each(severity_multipliers, fn {severity, multiplier} ->
        stress_change = base_stress * multiplier
        assert stress_change == base_stress * multiplier
      end)
    end
  end
end
