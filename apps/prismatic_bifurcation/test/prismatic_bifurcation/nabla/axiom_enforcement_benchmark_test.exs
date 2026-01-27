defmodule PrismaticBifurcation.Nabla.AxiomEnforcementBenchmarkTest do
  @moduledoc """
  Benchmarks for NABLA 7 Axioms Enforcement performance.

  Validates that axiom enforcement operations maintain performance
  requirements for real-time bifurcation detection:

  - Single axiom check: < 1ms
  - Full enforcement (7 axioms): < 5ms
  - Bulk validation (100 detections): < 100ms
  - Time decay calculation: < 0.5ms

  Uses Benchee for comprehensive performance profiling.
  """

  use ExUnit.Case

  alias PrismaticBifurcation.Nabla.AxiomEnforcement

  @moduletag :benchmark
  @moduletag timeout: :infinity

  # ---------------------------------------------------------------------------
  # Benchmark Setup
  # ---------------------------------------------------------------------------

  defp valid_detection do
    %{
      signals: [
        %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a", value: 0.5},
        %{id: 2, timestamp: DateTime.utc_now(), source: "detector_b", value: 0.6}
      ],
      type: :hopf,
      confidence: 0.85,
      contradiction_resolution: :preserve,
      track_absence: true,
      force_conclusion: false,
      timestamp: DateTime.utc_now()
    }
  end

  defp generate_detections(count) do
    Enum.map(1..count, fn i ->
      %{
        signals: [
          %{
            id: i * 2 - 1,
            timestamp: DateTime.utc_now(),
            source: "detector_#{rem(i, 10)}_a",
            value: :rand.uniform()
          },
          %{
            id: i * 2,
            timestamp: DateTime.utc_now(),
            source: "detector_#{rem(i, 10)}_b",
            value: :rand.uniform()
          }
        ],
        type: Enum.random([:hopf, :saddle_node, :pitchfork, :crisis]),
        confidence: :rand.uniform(),
        contradiction_resolution: :preserve,
        track_absence: true,
        force_conclusion: false,
        timestamp: DateTime.utc_now()
      }
    end)
  end

  defp generate_aged_detection(age_hours) do
    old_time = DateTime.add(DateTime.utc_now(), -age_hours, :hour)

    %{
      signals: [
        %{id: 1, timestamp: old_time, source: "detector_a"},
        %{id: 2, timestamp: old_time, source: "detector_b"}
      ],
      confidence: 1.0,
      timestamp: old_time
    }
  end

  # ---------------------------------------------------------------------------
  # Individual Axiom Benchmarks
  # ---------------------------------------------------------------------------

  test "benchmark: individual axiom checks" do
    detection = valid_detection()

    results =
      Benchee.run(
        %{
          "axiom_1_signal_plurality" => fn ->
            AxiomEnforcement.check_axiom(:signal_plurality, detection)
          end,
          "axiom_2_contradiction_evidence" => fn ->
            AxiomEnforcement.check_axiom(:contradiction_evidence, detection)
          end,
          "axiom_3_absence_informative" => fn ->
            AxiomEnforcement.check_axiom(:absence_informative, detection)
          end,
          "axiom_4_time_decay" => fn ->
            AxiomEnforcement.check_axiom(:time_decay, detection)
          end,
          "axiom_5_unknown_valid" => fn ->
            AxiomEnforcement.check_axiom(:unknown_valid, detection)
          end,
          "axiom_6_source_independence" => fn ->
            AxiomEnforcement.check_axiom(:source_independence, detection)
          end,
          "axiom_7_provenance_mandatory" => fn ->
            AxiomEnforcement.check_axiom(:provenance_mandatory, detection)
          end
        },
        time: 2,
        memory_time: 1,
        warmup: 1,
        print: [fast_warning: false]
      )

    # Validate: Each axiom check should complete in < 1ms
    Enum.each(results.scenarios, fn scenario ->
      median_time = scenario.run_time_data.statistics.median
      assert median_time < 1_000_000, "#{scenario.name} too slow: #{median_time}ns"
    end)
  end

  # ---------------------------------------------------------------------------
  # Full Enforcement Benchmark
  # ---------------------------------------------------------------------------

  test "benchmark: full enforcement (all 7 axioms)" do
    detection = valid_detection()

    results =
      Benchee.run(
        %{
          "enforce_all" => fn ->
            AxiomEnforcement.enforce_all(detection)
          end,
          "full_compliance_report" => fn ->
            AxiomEnforcement.full_compliance_report(detection)
          end
        },
        time: 2,
        memory_time: 1,
        warmup: 1,
        print: [fast_warning: false]
      )

    # Validate: Full enforcement should complete in < 5ms
    Enum.each(results.scenarios, fn scenario ->
      median_time = scenario.run_time_data.statistics.median
      assert median_time < 5_000_000, "#{scenario.name} too slow: #{median_time}ns"
    end)
  end

  # ---------------------------------------------------------------------------
  # Bulk Validation Benchmark
  # ---------------------------------------------------------------------------

  test "benchmark: bulk validation (10, 100, 1000 detections)" do
    detections_10 = generate_detections(10)
    detections_100 = generate_detections(100)
    detections_1000 = generate_detections(1000)

    results =
      Benchee.run(
        %{
          "bulk_10_detections" => fn ->
            Enum.each(detections_10, &AxiomEnforcement.enforce_all/1)
          end,
          "bulk_100_detections" => fn ->
            Enum.each(detections_100, &AxiomEnforcement.enforce_all/1)
          end,
          "bulk_1000_detections" => fn ->
            Enum.each(detections_1000, &AxiomEnforcement.enforce_all/1)
          end
        },
        time: 3,
        memory_time: 1,
        warmup: 1,
        print: [fast_warning: false]
      )

    # Validate: Bulk processing should scale linearly
    scenarios = Enum.sort_by(results.scenarios, & &1.name)
    [bulk_10, bulk_100, bulk_1000] = scenarios

    median_10 = bulk_10.run_time_data.statistics.median
    median_100 = bulk_100.run_time_data.statistics.median
    median_1000 = bulk_1000.run_time_data.statistics.median

    # 100 detections should be ~10x slower than 10
    ratio_10_to_100 = median_100 / median_10
    assert ratio_10_to_100 >= 8 and ratio_10_to_100 <= 15,
           "Scaling 10→100: #{ratio_10_to_100}x (expected ~10x)"

    # 1000 detections should be ~10x slower than 100
    ratio_100_to_1000 = median_1000 / median_100
    assert ratio_100_to_1000 >= 8 and ratio_100_to_1000 <= 15,
           "Scaling 100→1000: #{ratio_100_to_1000}x (expected ~10x)"

    # 100 detections should complete in < 100ms
    assert median_100 < 100_000_000, "100 detections too slow: #{median_100}ns"
  end

  # ---------------------------------------------------------------------------
  # Time Decay Performance Benchmark
  # ---------------------------------------------------------------------------

  test "benchmark: time decay calculation" do
    fresh_detection = generate_aged_detection(0)
    day_old_detection = generate_aged_detection(24)
    week_old_detection = generate_aged_detection(168)

    results =
      Benchee.run(
        %{
          "time_decay_fresh" => fn ->
            AxiomEnforcement.apply_time_decay(fresh_detection)
          end,
          "time_decay_day_old" => fn ->
            AxiomEnforcement.apply_time_decay(day_old_detection)
          end,
          "time_decay_week_old" => fn ->
            AxiomEnforcement.apply_time_decay(week_old_detection)
          end
        },
        time: 2,
        memory_time: 1,
        warmup: 1,
        print: [fast_warning: false]
      )

    # Validate: Time decay should complete in < 0.5ms
    Enum.each(results.scenarios, fn scenario ->
      median_time = scenario.run_time_data.statistics.median
      assert median_time < 500_000, "#{scenario.name} too slow: #{median_time}ns"
    end)
  end

  # ---------------------------------------------------------------------------
  # Helper Function Benchmarks
  # ---------------------------------------------------------------------------

  test "benchmark: helper functions" do
    detection = valid_detection()
    detections_list = generate_detections(10)

    results =
      Benchee.run(
        %{
          "detection_to_axiom_context" => fn ->
            AxiomEnforcement.detection_to_axiom_context(detection)
          end,
          "mark_unknown_type" => fn ->
            AxiomEnforcement.mark_unknown_type(detection)
          end,
          "validate_source_independence" => fn ->
            AxiomEnforcement.validate_source_independence(detections_list)
          end,
          "all_axioms" => fn ->
            AxiomEnforcement.all_axioms()
          end
        },
        time: 2,
        memory_time: 1,
        warmup: 1,
        print: [fast_warning: false]
      )

    # Validate: Helper functions should be fast (< 1ms)
    Enum.each(results.scenarios, fn scenario ->
      median_time = scenario.run_time_data.statistics.median
      assert median_time < 1_000_000, "#{scenario.name} too slow: #{median_time}ns"
    end)
  end

  # ---------------------------------------------------------------------------
  # Comparison: Violation vs Compliance Paths
  # ---------------------------------------------------------------------------

  test "benchmark: violation detection overhead" do
    compliant = valid_detection()

    violation = %{
      signals: [%{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"}]
    }

    results =
      Benchee.run(
        %{
          "enforce_all_compliant" => fn ->
            AxiomEnforcement.enforce_all(compliant)
          end,
          "enforce_all_violation" => fn ->
            AxiomEnforcement.enforce_all(violation)
          end
        },
        time: 2,
        memory_time: 1,
        warmup: 1,
        print: [fast_warning: false]
      )

    # Violation path should be faster (early exit)
    [compliant_scenario, violation_scenario] = Enum.sort_by(results.scenarios, & &1.name)

    compliant_time = compliant_scenario.run_time_data.statistics.median
    violation_time = violation_scenario.run_time_data.statistics.median

    # Violation should exit early, so should be faster or similar
    assert violation_time <= compliant_time * 1.5,
           "Violation path unexpectedly slow: #{violation_time}ns vs #{compliant_time}ns"
  end

  # ---------------------------------------------------------------------------
  # Stress Test: High-Frequency Validation
  # ---------------------------------------------------------------------------

  test "benchmark: high-frequency validation (10k operations)" do
    detection = valid_detection()

    results =
      Benchee.run(
        %{
          "enforce_all_10k" => fn ->
            Enum.each(1..10_000, fn _ ->
              AxiomEnforcement.enforce_all(detection)
            end)
          end
        },
        time: 5,
        memory_time: 2,
        warmup: 2,
        print: [fast_warning: false]
      )

    [scenario] = results.scenarios
    median_time = scenario.run_time_data.statistics.median

    # 10k operations should complete in reasonable time (< 50ms total = < 5μs each)
    assert median_time < 50_000_000, "10k operations too slow: #{median_time}ns"

    # Calculate per-operation time
    per_op_time = median_time / 10_000
    assert per_op_time < 5_000, "Per-operation too slow: #{per_op_time}ns"
  end

  # ---------------------------------------------------------------------------
  # Memory Profiling
  # ---------------------------------------------------------------------------

  test "benchmark: memory allocation analysis" do
    detection = valid_detection()

    results =
      Benchee.run(
        %{
          "enforce_all_memory" => fn ->
            AxiomEnforcement.enforce_all(detection)
          end,
          "full_compliance_report_memory" => fn ->
            AxiomEnforcement.full_compliance_report(detection)
          end
        },
        time: 2,
        memory_time: 2,
        warmup: 1,
        print: [fast_warning: false]
      )

    # Validate: Memory usage should be reasonable (< 10KB per operation)
    Enum.each(results.scenarios, fn scenario ->
      if scenario.memory_usage_data do
        median_memory = scenario.memory_usage_data.statistics.median

        # Convert to KB for readability
        memory_kb = median_memory / 1024

        assert memory_kb < 10, "#{scenario.name} uses too much memory: #{memory_kb}KB"
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Comparison: Different Signal Counts
  # ---------------------------------------------------------------------------

  test "benchmark: enforcement with varying signal counts" do
    detection_2 = %{valid_detection() | signals: Enum.take(valid_detection().signals, 2)}

    detection_5 =
      %{
        valid_detection()
        | signals:
            Enum.map(1..5, fn i ->
              %{id: i, timestamp: DateTime.utc_now(), source: "detector_#{i}"}
            end)
      }

    detection_10 =
      %{
        valid_detection()
        | signals:
            Enum.map(1..10, fn i ->
              %{id: i, timestamp: DateTime.utc_now(), source: "detector_#{i}"}
            end)
      }

    results =
      Benchee.run(
        %{
          "enforce_2_signals" => fn ->
            AxiomEnforcement.enforce_all(detection_2)
          end,
          "enforce_5_signals" => fn ->
            AxiomEnforcement.enforce_all(detection_5)
          end,
          "enforce_10_signals" => fn ->
            AxiomEnforcement.enforce_all(detection_10)
          end
        },
        time: 2,
        memory_time: 1,
        warmup: 1,
        print: [fast_warning: false]
      )

    # Performance should scale reasonably with signal count
    scenarios = Enum.sort_by(results.scenarios, & &1.name)
    [sig_2, sig_10, sig_5] = scenarios

    time_2 = sig_2.run_time_data.statistics.median
    time_5 = sig_5.run_time_data.statistics.median
    time_10 = sig_10.run_time_data.statistics.median

    # Should scale sub-linearly (some fixed overhead)
    assert time_5 < time_2 * 3, "5 signals shouldn't be 3x slower than 2"
    assert time_10 < time_2 * 6, "10 signals shouldn't be 6x slower than 2"
  end
end
