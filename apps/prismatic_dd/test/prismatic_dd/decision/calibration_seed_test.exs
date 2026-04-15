defmodule PrismaticDd.Decision.CalibrationSeedTest do
  @moduledoc """
  Tests for `PrismaticDd.Decision.CalibrationSeed`.

  Covers:

    * Deterministic generation (same seed → same output).
    * Generated outcomes have every key the downstream
      `OutcomeProcessor` + dashboard helpers require.
    * `summary/1` computes brier, ECE, accuracy, overconfidence,
      drift and total_outcomes in the expected ranges.
    * `reliability_points/1` is ordered, non-empty, and carries the
      expected stats shape.
    * `brier_history/1` is ordered oldest-first, has a rolling window,
      and starts with smaller sample sizes that grow to the window.
    * `generate_recent_cases/1` mirrors the first N outcomes.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.CalibrationSeed

  describe "generate_outcomes/1" do
    test "is deterministic for the same seed when :now is pinned" do
      now = ~U[2026-04-15 12:00:00Z]
      a = CalibrationSeed.generate_outcomes(count: 20, seed: 7, now: now)
      b = CalibrationSeed.generate_outcomes(count: 20, seed: 7, now: now)
      assert a == b
    end

    test "omitting :now still produces stable non-timestamp fields for the same seed" do
      a = CalibrationSeed.generate_outcomes(count: 20, seed: 7)
      b = CalibrationSeed.generate_outcomes(count: 20, seed: 7)

      strip = fn list ->
        Enum.map(list, &Map.delete(&1, :recorded_at))
      end

      assert strip.(a) == strip.(b)
    end

    test "respects :count" do
      assert length(CalibrationSeed.generate_outcomes(count: 5)) == 5
      assert length(CalibrationSeed.generate_outcomes(count: 33)) == 33
    end

    test "each outcome has the full key set expected by OutcomeProcessor" do
      outcomes = CalibrationSeed.generate_outcomes(count: 10, seed: 1)

      expected_keys = ~w(
        case_id
        recommended_confidence
        recommended_verdict
        correctness
        actual_outcome
        recorded_at
      )a

      for outcome <- outcomes do
        for key <- expected_keys do
          assert Map.has_key?(outcome, key), "missing key #{key} in outcome #{inspect(outcome)}"
        end

        assert outcome.recommended_confidence >= 0.0
        assert outcome.recommended_confidence <= 1.0
        assert outcome.correctness in ~w(correct partially_correct incorrect)
        assert outcome.actual_outcome in ~w(positive mixed negative)
      end
    end

    test "different seeds produce different outputs" do
      a = CalibrationSeed.generate_outcomes(count: 20, seed: 1)
      b = CalibrationSeed.generate_outcomes(count: 20, seed: 9999)
      refute a == b
    end
  end

  describe "summary/1" do
    test "returns the expected shape with 48-seed default" do
      outcomes = CalibrationSeed.generate_outcomes(count: 48, seed: 42)
      summary = CalibrationSeed.summary(outcomes)

      assert is_float(summary.brier_score)
      assert summary.brier_score >= 0.0
      assert summary.brier_score <= 1.0

      assert is_float(summary.ece)
      assert summary.ece >= 0.0
      assert summary.ece <= 1.0

      assert summary.overall_accuracy >= 0.0
      assert summary.overall_accuracy <= 1.0

      assert is_boolean(summary.overconfidence)
      assert summary.drift_magnitude >= 0.0
      assert summary.total_outcomes == 48
    end

    test "empty outcomes return a zeroed summary" do
      summary = CalibrationSeed.summary([])
      assert summary.brier_score == 0.0
      assert summary.ece == 0.0
      assert summary.overall_accuracy == 0.0
      assert summary.overconfidence == false
      assert summary.drift_magnitude == 0.0
      assert summary.total_outcomes == 0
    end
  end

  describe "reliability_points/1" do
    test "returns a list of bucket maps sorted by bucket name" do
      outcomes = CalibrationSeed.generate_outcomes(count: 48, seed: 42)
      points = CalibrationSeed.reliability_points(outcomes)

      assert is_list(points)
      assert not Enum.empty?(points)

      for point <- points do
        assert Map.has_key?(point, :bucket)
        assert Map.has_key?(point, :predicted)
        assert Map.has_key?(point, :observed)
        assert Map.has_key?(point, :count)
        assert Map.has_key?(point, :delta)
      end

      buckets = Enum.map(points, & &1.bucket)
      assert buckets == Enum.sort(buckets)
    end
  end

  describe "brier_history/1" do
    test "returns points ordered oldest-first" do
      outcomes = CalibrationSeed.generate_outcomes(count: 20, seed: 42)
      history = CalibrationSeed.brier_history(outcomes, window: 5)

      assert length(history) == 20

      timestamps = Enum.map(history, & &1.timestamp)
      sorted_ts = Enum.sort(timestamps, {:asc, DateTime})
      assert timestamps == sorted_ts
    end

    test "sample_size grows to the window size and then plateaus" do
      outcomes = CalibrationSeed.generate_outcomes(count: 10, seed: 42)
      history = CalibrationSeed.brier_history(outcomes, window: 5)

      sizes = Enum.map(history, & &1.sample_size)
      # First 5 should be 1..5, then the rest should plateau at 5
      assert Enum.take(sizes, 5) == [1, 2, 3, 4, 5]
      assert Enum.drop(sizes, 5) |> Enum.all?(&(&1 == 5))
    end

    test "every brier point is in [0.0, 1.0]" do
      outcomes = CalibrationSeed.generate_outcomes(count: 30, seed: 42)
      history = CalibrationSeed.brier_history(outcomes)

      for point <- history do
        assert point.brier_score >= 0.0
        assert point.brier_score <= 1.0
      end
    end

    test "empty outcomes return an empty history" do
      assert CalibrationSeed.brier_history([]) == []
    end
  end

  describe "generate_recent_cases/1" do
    test "returns at most 10 rows and mirrors outcome fields" do
      outcomes = CalibrationSeed.generate_outcomes(count: 48, seed: 42)
      rows = CalibrationSeed.generate_recent_cases(outcomes)

      assert length(rows) == 10

      for row <- rows do
        assert Map.has_key?(row, :id)
        assert Map.has_key?(row, :title)
        assert Map.has_key?(row, :subject_name)
        assert Map.has_key?(row, :verdict)
        assert Map.has_key?(row, :confidence)
        assert Map.has_key?(row, :correctness)
        assert Map.has_key?(row, :decided_at)
      end
    end

    test "uses outcome case ids as row ids" do
      outcomes = CalibrationSeed.generate_outcomes(count: 5, seed: 42)
      rows = CalibrationSeed.generate_recent_cases(outcomes)
      assert Enum.map(rows, & &1.id) == Enum.map(outcomes, & &1.case_id)
    end
  end
end
