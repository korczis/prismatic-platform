defmodule EpRun.MetricsTest do
  @moduledoc """
  Comprehensive test suite for Metrics.V1 module.

  Tests the metrics data structure for epistemic run performance tracking:
  - Smart constructor validation
  - Default/zero metrics creation
  - Time to truth calculation
  - Confidence drift calculation
  - Coverage percentage calculation
  - From run data composition
  - Threshold validation
  - Error handling
  """
  use ExUnit.Case, async: true
  doctest Metrics.V1

  alias EpEvent.V1, as: EpEvent
  alias Metrics.V1, as: Metrics

  # =============================================================================
  # Tests for new/1 - Smart constructor
  # =============================================================================

  describe "new/1 with valid inputs" do
    test "creates metrics with valid values" do
      attrs = %{
        time_to_truth_ms: 2500,
        confidence_drift: 0.15,
        coverage_pct: 0.92
      }

      assert {:ok, metrics} = Metrics.new(attrs)
      assert metrics.time_to_truth_ms == 2500
      assert metrics.confidence_drift == 0.15
      assert metrics.coverage_pct == 0.92
    end

    test "creates metrics with zero values" do
      attrs = %{
        time_to_truth_ms: 0,
        confidence_drift: 0.0,
        coverage_pct: 0.0
      }

      assert {:ok, metrics} = Metrics.new(attrs)
      assert metrics.time_to_truth_ms == 0
      assert metrics.confidence_drift == 0.0
      assert metrics.coverage_pct == 0.0
    end

    test "creates metrics with boundary values" do
      attrs = %{
        time_to_truth_ms: 0,
        confidence_drift: 1.0,
        coverage_pct: 1.0
      }

      assert {:ok, metrics} = Metrics.new(attrs)
      assert metrics.confidence_drift == 1.0
      assert metrics.coverage_pct == 1.0
    end

    test "creates metrics with large time value" do
      attrs = %{
        time_to_truth_ms: 999_999_999,
        confidence_drift: 0.5,
        coverage_pct: 0.5
      }

      assert {:ok, metrics} = Metrics.new(attrs)
      assert metrics.time_to_truth_ms == 999_999_999
    end
  end

  describe "new/1 with invalid time_to_truth_ms" do
    test "rejects negative time" do
      attrs = %{time_to_truth_ms: -1, confidence_drift: 0.1, coverage_pct: 0.9}
      assert {:error, {:invalid, :time_to_truth_ms, :negative}} = Metrics.new(attrs)
    end

    test "rejects float time" do
      attrs = %{time_to_truth_ms: 1000.5, confidence_drift: 0.1, coverage_pct: 0.9}
      assert {:error, {:invalid, :time_to_truth_ms, :not_integer}} = Metrics.new(attrs)
    end

    test "rejects string time" do
      attrs = %{time_to_truth_ms: "1000", confidence_drift: 0.1, coverage_pct: 0.9}
      assert {:error, {:invalid, :time_to_truth_ms, :not_integer}} = Metrics.new(attrs)
    end

    test "rejects nil time" do
      attrs = %{time_to_truth_ms: nil, confidence_drift: 0.1, coverage_pct: 0.9}
      assert {:error, {:invalid, :time_to_truth_ms, :not_integer}} = Metrics.new(attrs)
    end

    test "rejects missing time" do
      attrs = %{confidence_drift: 0.1, coverage_pct: 0.9}
      assert {:error, {:invalid, :time_to_truth_ms, :missing}} = Metrics.new(attrs)
    end
  end

  describe "new/1 with invalid confidence_drift" do
    test "rejects confidence drift above 1.0" do
      attrs = %{time_to_truth_ms: 1000, confidence_drift: 1.5, coverage_pct: 0.9}
      assert {:error, {:invalid, :confidence_drift, :range}} = Metrics.new(attrs)
    end

    test "rejects negative confidence drift" do
      attrs = %{time_to_truth_ms: 1000, confidence_drift: -0.1, coverage_pct: 0.9}
      assert {:error, {:invalid, :confidence_drift, :range}} = Metrics.new(attrs)
    end

    test "rejects integer confidence drift" do
      # is_ratio requires float, so integer should fail
      attrs = %{time_to_truth_ms: 1000, confidence_drift: 0, coverage_pct: 0.9}
      assert {:error, {:invalid, :confidence_drift, :range}} = Metrics.new(attrs)
    end

    test "rejects string confidence drift" do
      attrs = %{time_to_truth_ms: 1000, confidence_drift: "0.5", coverage_pct: 0.9}
      assert {:error, {:invalid, :confidence_drift, :not_number}} = Metrics.new(attrs)
    end

    test "rejects missing confidence drift" do
      attrs = %{time_to_truth_ms: 1000, coverage_pct: 0.9}
      assert {:error, {:invalid, :confidence_drift, :missing}} = Metrics.new(attrs)
    end
  end

  describe "new/1 with invalid coverage_pct" do
    test "rejects coverage above 1.0" do
      attrs = %{time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: 1.5}
      assert {:error, {:invalid, :coverage_pct, :range}} = Metrics.new(attrs)
    end

    test "rejects negative coverage" do
      attrs = %{time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: -0.1}
      assert {:error, {:invalid, :coverage_pct, :range}} = Metrics.new(attrs)
    end

    test "rejects integer coverage" do
      # is_ratio requires float, so integer should fail
      attrs = %{time_to_truth_ms: 1000, confidence_drift: 0.5, coverage_pct: 1}
      assert {:error, {:invalid, :coverage_pct, :range}} = Metrics.new(attrs)
    end

    test "rejects string coverage" do
      attrs = %{time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: "0.9"}
      assert {:error, {:invalid, :coverage_pct, :not_number}} = Metrics.new(attrs)
    end

    test "rejects missing coverage" do
      attrs = %{time_to_truth_ms: 1000, confidence_drift: 0.1}
      assert {:error, {:invalid, :coverage_pct, :missing}} = Metrics.new(attrs)
    end
  end

  describe "new/1 with non-map input" do
    test "rejects list input" do
      assert {:error, {:invalid, :attrs, :not_map}} =
               Metrics.new([time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: 0.9])
    end

    test "rejects nil input" do
      assert {:error, {:invalid, :attrs, :not_map}} = Metrics.new(nil)
    end

    test "rejects atom input" do
      assert {:error, {:invalid, :attrs, :not_map}} = Metrics.new(:metrics)
    end
  end

  # =============================================================================
  # Tests for zero/0 - Default metrics creation
  # =============================================================================

  describe "zero/0" do
    test "creates metrics with all zero values" do
      assert {:ok, metrics} = Metrics.zero()
      assert metrics.time_to_truth_ms == 0
      assert metrics.confidence_drift == 0.0
      assert metrics.coverage_pct == 0.0
    end

    test "returns a properly typed struct" do
      assert {:ok, %Metrics{}} = Metrics.zero()
    end
  end

  # =============================================================================
  # Tests for time_to_truth/2 - Duration calculation
  # =============================================================================

  describe "time_to_truth/2" do
    test "calculates positive duration" do
      {:ok, start_event} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, end_event} = EpEvent.new(%{ts_mono: 3500, stage: :finalized})

      assert Metrics.time_to_truth(start_event, end_event) == 2500
    end

    test "returns zero for same timestamp" do
      {:ok, start_event} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, end_event} = EpEvent.new(%{ts_mono: 1000, stage: :finalized})

      assert Metrics.time_to_truth(start_event, end_event) == 0
    end

    test "returns zero for negative duration (clamped)" do
      {:ok, start_event} = EpEvent.new(%{ts_mono: 2000, stage: :planned})
      {:ok, end_event} = EpEvent.new(%{ts_mono: 1000, stage: :finalized})

      assert Metrics.time_to_truth(start_event, end_event) == 0
    end

    test "handles large durations" do
      {:ok, start_event} = EpEvent.new(%{ts_mono: 0, stage: :planned})
      {:ok, end_event} = EpEvent.new(%{ts_mono: 1_000_000_000, stage: :finalized})

      assert Metrics.time_to_truth(start_event, end_event) == 1_000_000_000
    end
  end

  # =============================================================================
  # Tests for calculate_drift/2 - Confidence drift calculation
  # =============================================================================

  describe "calculate_drift/2" do
    test "calculates positive drift (confidence decreased)" do
      drift = Metrics.calculate_drift(0.8, 0.6)
      assert Float.round(drift, 10) == 0.2
    end

    test "calculates positive drift (confidence increased)" do
      drift = Metrics.calculate_drift(0.5, 0.7)
      assert Float.round(drift, 10) == 0.2
    end

    test "returns zero for no drift" do
      assert Metrics.calculate_drift(0.6, 0.6) == 0.0
    end

    test "handles boundary values" do
      # Full drift from 0 to 1
      assert Metrics.calculate_drift(0.0, 1.0) == 1.0
      assert Metrics.calculate_drift(1.0, 0.0) == 1.0
    end

    test "handles small drifts" do
      drift = Metrics.calculate_drift(0.5, 0.51)
      assert_in_delta(drift, 0.01, 0.0001)
    end
  end

  # =============================================================================
  # Tests for calculate_coverage/2 - Coverage percentage calculation
  # =============================================================================

  describe "calculate_coverage/2" do
    test "calculates normal coverage" do
      assert Metrics.calculate_coverage(18, 20) == 0.9
    end

    test "calculates zero coverage for zero scored" do
      assert Metrics.calculate_coverage(0, 10) == 0.0
    end

    test "calculates full coverage" do
      assert Metrics.calculate_coverage(10, 10) == 1.0
    end

    test "returns zero for zero total" do
      assert Metrics.calculate_coverage(5, 0) == 0.0
    end

    test "returns zero for zero scored and zero total" do
      assert Metrics.calculate_coverage(0, 0) == 0.0
    end

    test "handles large counts" do
      coverage = Metrics.calculate_coverage(999_000, 1_000_000)
      assert_in_delta(coverage, 0.999, 0.0001)
    end
  end

  # =============================================================================
  # Tests for from_run_data/5 - Complete metrics creation
  # =============================================================================

  describe "from_run_data/5 with valid inputs" do
    test "creates metrics from run data" do
      {:ok, start_event} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, end_event} = EpEvent.new(%{ts_mono: 4000, stage: :finalized})
      timeline = [start_event, end_event]

      assert {:ok, metrics} = Metrics.from_run_data(timeline, 18, 20, 0.8, 0.7)
      assert metrics.time_to_truth_ms == 3000
      assert_in_delta(metrics.confidence_drift, 0.1, 0.0001)
      assert metrics.coverage_pct == 0.9
    end

    test "handles unsorted timeline" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 4000, stage: :finalized})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e3} = EpEvent.new(%{ts_mono: 2500, stage: :executing})
      timeline = [e1, e2, e3]

      assert {:ok, metrics} = Metrics.from_run_data(timeline, 18, 20, 0.8, 0.7)
      # Should use sorted first (1000) and last (4000)
      assert metrics.time_to_truth_ms == 3000
    end

    test "handles multiple events in timeline" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, e3} = EpEvent.new(%{ts_mono: 3000, stage: :scored})
      {:ok, e4} = EpEvent.new(%{ts_mono: 4000, stage: :merged})
      {:ok, e5} = EpEvent.new(%{ts_mono: 5000, stage: :finalized})
      timeline = [e1, e2, e3, e4, e5]

      assert {:ok, metrics} = Metrics.from_run_data(timeline, 10, 10, 0.5, 0.5)
      assert metrics.time_to_truth_ms == 4000
    end
  end

  describe "from_run_data/5 with invalid inputs" do
    test "rejects empty timeline" do
      assert {:error, {:invalid, :timeline, :insufficient_events}} =
               Metrics.from_run_data([], 10, 20, 0.5, 0.6)
    end

    test "rejects single event timeline" do
      {:ok, event} = EpEvent.new(%{ts_mono: 1000, stage: :planned})

      assert {:error, {:invalid, :timeline, :insufficient_events}} =
               Metrics.from_run_data([event], 10, 20, 0.5, 0.6)
    end

    test "rejects non-list timeline" do
      assert {:error, {:invalid, :timeline, :not_list}} =
               Metrics.from_run_data("not a list", 10, 20, 0.5, 0.6)
    end

    test "rejects nil timeline" do
      assert {:error, {:invalid, :timeline, :not_list}} =
               Metrics.from_run_data(nil, 10, 20, 0.5, 0.6)
    end
  end

  # =============================================================================
  # Tests for meets_thresholds?/2 - Threshold validation
  # =============================================================================

  describe "meets_thresholds?/2" do
    test "returns true when all thresholds met" do
      {:ok, metrics} =
        Metrics.new(%{
          time_to_truth_ms: 2000,
          confidence_drift: 0.1,
          coverage_pct: 0.95
        })

      thresholds = %{max_time_ms: 5000, max_drift: 0.2, min_coverage: 0.9}
      assert Metrics.meets_thresholds?(metrics, thresholds)
    end

    test "returns false when time exceeds threshold" do
      {:ok, metrics} =
        Metrics.new(%{
          time_to_truth_ms: 6000,
          confidence_drift: 0.1,
          coverage_pct: 0.95
        })

      thresholds = %{max_time_ms: 5000, max_drift: 0.2, min_coverage: 0.9}
      refute Metrics.meets_thresholds?(metrics, thresholds)
    end

    test "returns false when drift exceeds threshold" do
      {:ok, metrics} =
        Metrics.new(%{
          time_to_truth_ms: 2000,
          confidence_drift: 0.3,
          coverage_pct: 0.95
        })

      thresholds = %{max_time_ms: 5000, max_drift: 0.2, min_coverage: 0.9}
      refute Metrics.meets_thresholds?(metrics, thresholds)
    end

    test "returns false when coverage below threshold" do
      {:ok, metrics} =
        Metrics.new(%{
          time_to_truth_ms: 2000,
          confidence_drift: 0.1,
          coverage_pct: 0.8
        })

      thresholds = %{max_time_ms: 5000, max_drift: 0.2, min_coverage: 0.9}
      refute Metrics.meets_thresholds?(metrics, thresholds)
    end

    test "handles partial thresholds (uses defaults)" do
      {:ok, metrics} =
        Metrics.new(%{
          time_to_truth_ms: 1_000_000,
          confidence_drift: 0.5,
          coverage_pct: 0.1
        })

      # With empty thresholds, defaults should be very permissive
      thresholds = %{}
      assert Metrics.meets_thresholds?(metrics, thresholds)
    end

    test "handles boundary values exactly at threshold" do
      {:ok, metrics} =
        Metrics.new(%{
          time_to_truth_ms: 5000,
          confidence_drift: 0.2,
          coverage_pct: 0.9
        })

      thresholds = %{max_time_ms: 5000, max_drift: 0.2, min_coverage: 0.9}
      # Equal values should pass (<=, <=, >=)
      assert Metrics.meets_thresholds?(metrics, thresholds)
    end

    test "returns false for non-struct first argument" do
      refute Metrics.meets_thresholds?(nil, %{})
      refute Metrics.meets_thresholds?(%{}, %{})
      refute Metrics.meets_thresholds?("metrics", %{})
    end

    test "returns false for non-map second argument" do
      {:ok, metrics} = Metrics.zero()
      refute Metrics.meets_thresholds?(metrics, nil)
      refute Metrics.meets_thresholds?(metrics, [])
    end
  end

  # =============================================================================
  # Integration tests
  # =============================================================================

  describe "integration tests" do
    test "complete metrics workflow" do
      # Create a realistic run timeline
      {:ok, e1} = EpEvent.new(%{ts_mono: 0, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 500, stage: :executing})
      {:ok, e3} = EpEvent.new(%{ts_mono: 1500, stage: :scored})
      {:ok, e4} = EpEvent.new(%{ts_mono: 2000, stage: :merged})
      {:ok, e5} = EpEvent.new(%{ts_mono: 2500, stage: :finalized})
      timeline = [e1, e2, e3, e4, e5]

      # Create metrics from run data
      {:ok, metrics} = Metrics.from_run_data(timeline, 95, 100, 0.85, 0.9)

      # Verify metrics values
      assert metrics.time_to_truth_ms == 2500
      assert_in_delta(metrics.confidence_drift, 0.05, 0.0001)
      assert metrics.coverage_pct == 0.95

      # Verify thresholds
      thresholds = %{max_time_ms: 5000, max_drift: 0.1, min_coverage: 0.9}
      assert Metrics.meets_thresholds?(metrics, thresholds)
    end

    test "failed run with low coverage" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 0, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :failed})
      timeline = [e1, e2]

      # Only 10 out of 100 nodes scored before failure
      {:ok, metrics} = Metrics.from_run_data(timeline, 10, 100, 0.9, 0.2)

      assert metrics.coverage_pct == 0.1
      assert_in_delta(metrics.confidence_drift, 0.7, 0.0001)

      # Should not meet quality thresholds
      thresholds = %{max_time_ms: 5000, max_drift: 0.2, min_coverage: 0.8}
      refute Metrics.meets_thresholds?(metrics, thresholds)
    end

    test "zero metrics pass permissive thresholds" do
      {:ok, metrics} = Metrics.zero()

      # Very permissive thresholds
      thresholds = %{max_time_ms: 0, max_drift: 0.0, min_coverage: 0.0}
      assert Metrics.meets_thresholds?(metrics, thresholds)
    end
  end

  # =============================================================================
  # Property tests
  # =============================================================================

  describe "property tests" do
    test "calculate_drift is always non-negative" do
      test_cases = [
        {0.0, 1.0},
        {1.0, 0.0},
        {0.5, 0.5},
        {0.3, 0.7},
        {0.99, 0.01}
      ]

      Enum.each(test_cases, fn {a, b} ->
        drift = Metrics.calculate_drift(a, b)
        assert drift >= 0.0, "Drift should be non-negative for inputs #{a}, #{b}"
      end)
    end

    test "calculate_drift is symmetric" do
      test_cases = [
        {0.2, 0.8},
        {0.1, 0.9},
        {0.4, 0.6}
      ]

      Enum.each(test_cases, fn {a, b} ->
        drift_ab = Metrics.calculate_drift(a, b)
        drift_ba = Metrics.calculate_drift(b, a)
        assert_in_delta(drift_ab, drift_ba, 0.0001)
      end)
    end

    test "calculate_coverage is always between 0 and 1" do
      test_cases = [
        {0, 100},
        {50, 100},
        {100, 100},
        {0, 0},
        {999, 1000}
      ]

      Enum.each(test_cases, fn {scored, total} ->
        coverage = Metrics.calculate_coverage(scored, total)
        assert coverage >= 0.0 and coverage <= 1.0
      end)
    end

    test "time_to_truth is always non-negative" do
      timestamps = [
        {1000, 2000},
        {1000, 1000},
        {2000, 1000},
        {0, 0}
      ]

      Enum.each(timestamps, fn {start_ts, end_ts} ->
        {:ok, start_event} = EpEvent.new(%{ts_mono: start_ts, stage: :planned})
        {:ok, end_event} = EpEvent.new(%{ts_mono: end_ts, stage: :finalized})
        time = Metrics.time_to_truth(start_event, end_event)
        assert time >= 0, "Time to truth should be non-negative"
      end)
    end
  end
end
