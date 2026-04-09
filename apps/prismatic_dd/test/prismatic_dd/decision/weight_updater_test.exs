defmodule PrismaticDd.Decision.WeightUpdaterTest do
  @moduledoc """
  Tests for `PrismaticDd.Decision.WeightUpdater` — the module that
  closes the DD decision feedback loop by translating reconciliation
  improvement signals into updated scoring dimension weights.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDd.Decision.WeightUpdater

  @defaults %{legal: 0.30, financial: 0.25, integrity: 0.25, evidence: 0.20}

  describe "apply_signals/3 — no-op cases" do
    test "empty signal list returns identical weights" do
      result = WeightUpdater.apply_signals(@defaults, [], 0.1)
      assert result.weights == @defaults
      assert result.changes == []
      assert result.unmapped_signals == []
    end

    test "learning_rate 0.0 is a no-op even with signals" do
      signals = [
        %{
          category: :evidence,
          direction: :add_coverage,
          target: "financial",
          magnitude: 0.5,
          reason: "missed"
        }
      ]

      result = WeightUpdater.apply_signals(@defaults, signals, 0.0)

      # After renormalization the weights must still equal the defaults
      # (the only change is float rounding).
      for {dim, expected} <- @defaults do
        assert_in_delta result.weights[dim], expected, 1.0e-6
      end
    end

    test "confidence signals are ignored (they target the confidence layer, not weights)" do
      signals = [
        %{
          category: :confidence,
          direction: :decrease_weight,
          target: "confidence_baseline",
          magnitude: 0.1
        }
      ]

      result = WeightUpdater.apply_signals(@defaults, signals, 0.1)

      assert result.weights == @defaults
      assert result.changes == []
      # Confidence signals are ignored-by-category, not unmapped.
      assert result.unmapped_signals == []
    end

    test "hypothesis signals are ignored" do
      signals = [
        %{
          category: :hypothesis,
          direction: :recalibrate,
          target: "hypothesis_prior_confidence",
          magnitude: 0.2
        }
      ]

      result = WeightUpdater.apply_signals(@defaults, signals, 0.1)
      assert result.weights == @defaults
      assert result.changes == []
      assert result.unmapped_signals == []
    end
  end

  describe "apply_signals/3 — evidence add_coverage" do
    test "bumps the targeted dimension upward" do
      signals = [
        %{
          category: :evidence,
          direction: :add_coverage,
          target: "financial",
          magnitude: 0.5,
          reason: "missed financial"
        }
      ]

      result = WeightUpdater.apply_signals(@defaults, signals, 0.1)

      assert result.weights.financial > @defaults.financial
      assert Enum.any?(result.changes, &(&1.dimension == :financial))
    end

    test "multiple category bumps accumulate" do
      signals = [
        %{category: :evidence, direction: :add_coverage, target: "legal", magnitude: 0.4, reason: "a"},
        %{category: :evidence, direction: :add_coverage, target: "financial", magnitude: 0.4, reason: "b"}
      ]

      result = WeightUpdater.apply_signals(@defaults, signals, 0.2)

      # Both dimensions grew (relative to their pre-renormalization ratios)
      assert length(result.changes) == 2

      # Both changes recorded in application order
      [first, second] = result.changes
      assert first.dimension == :legal
      assert second.dimension == :financial
      assert first.delta > 0.0
      assert second.delta > 0.0
    end

    test "unknown target becomes an unmapped signal" do
      signals = [
        %{
          category: :evidence,
          direction: :add_coverage,
          target: "exotic_category_that_does_not_exist",
          magnitude: 0.5
        }
      ]

      result = WeightUpdater.apply_signals(@defaults, signals, 0.1)

      assert length(result.unmapped_signals) == 1
      assert result.changes == []
      # Weights unchanged (modulo float rounding)
      for {dim, expected} <- @defaults do
        assert_in_delta result.weights[dim], expected, 1.0e-6
      end
    end

    test "target synonyms map to canonical dimensions" do
      # "finance" → :financial, "reputation" → :integrity
      signals = [
        %{category: :evidence, direction: :add_coverage, target: "finance", magnitude: 0.3, reason: "x"},
        %{category: :evidence, direction: :add_coverage, target: "reputation", magnitude: 0.3, reason: "y"}
      ]

      result = WeightUpdater.apply_signals(@defaults, signals, 0.1)

      dimensions_touched = Enum.map(result.changes, & &1.dimension)
      assert :financial in dimensions_touched
      assert :integrity in dimensions_touched
      assert result.unmapped_signals == []
    end
  end

  describe "apply_signals/3 — scoring recalibrate pulls toward uniform" do
    test "pulls a skewed profile toward uniform" do
      skewed = %{legal: 0.60, financial: 0.15, integrity: 0.15, evidence: 0.10}

      signals = [
        %{
          category: :scoring,
          direction: :recalibrate,
          target: "overall_scoring_weights",
          magnitude: 0.5,
          reason: "misaligned verdict"
        }
      ]

      result = WeightUpdater.apply_signals(skewed, signals, 0.5)

      # legal was 0.60, should move toward 0.25
      assert result.weights.legal < skewed.legal
      # evidence was 0.10, should move toward 0.25
      assert result.weights.evidence > skewed.evidence
      # Every dimension gets a change record
      assert length(result.changes) == 4
    end

    test "recalibrate with zero magnitude is a no-op" do
      skewed = %{legal: 0.60, financial: 0.15, integrity: 0.15, evidence: 0.10}

      signals = [
        %{
          category: :scoring,
          direction: :recalibrate,
          target: "overall_scoring_weights",
          magnitude: 0.0
        }
      ]

      result = WeightUpdater.apply_signals(skewed, signals, 0.5)

      for {dim, expected} <- skewed do
        assert_in_delta result.weights[dim], expected, 1.0e-6
      end
    end
  end

  describe "invariants" do
    test "output weights always sum to 1.0" do
      signals = [
        %{category: :evidence, direction: :add_coverage, target: "financial", magnitude: 0.8},
        %{category: :evidence, direction: :add_coverage, target: "legal", magnitude: 0.5},
        %{category: :scoring, direction: :recalibrate, target: "overall_scoring_weights", magnitude: 0.3}
      ]

      result = WeightUpdater.apply_signals(@defaults, signals, 0.3)
      total = result.weights |> Map.values() |> Enum.sum()
      assert_in_delta total, 1.0, 1.0e-5
    end

    test "output weights are always in [0.05, 0.70]" do
      # Stack a large bump to try to push financial above 0.70
      signals =
        for _ <- 1..20 do
          %{category: :evidence, direction: :add_coverage, target: "financial", magnitude: 1.0, reason: "x"}
        end

      result = WeightUpdater.apply_signals(@defaults, signals, 0.5)

      for {_dim, w} <- result.weights do
        assert w >= 0.05
        assert w <= 0.70
      end
    end

    test "output always contains exactly the four known dimensions" do
      result = WeightUpdater.apply_signals(%{legal: 1.0}, [], 0.1)
      assert Map.keys(result.weights) |> Enum.sort() == [:evidence, :financial, :integrity, :legal]
    end

    test "degenerate input (all zero) falls back to uniform" do
      degenerate = %{legal: 0.0, financial: 0.0, integrity: 0.0, evidence: 0.0}
      result = WeightUpdater.apply_signals(degenerate, [], 0.1)

      for {_dim, w} <- result.weights do
        assert_in_delta w, 0.25, 1.0e-6
      end
    end

    property "any signal list preserves the sum-to-1.0 invariant" do
      check all(
              signals <- list_of(signal_generator(), max_length: 10),
              learning_rate <- float(min: 0.0, max: 0.5)
            ) do
        result = WeightUpdater.apply_signals(@defaults, signals, learning_rate)
        total = result.weights |> Map.values() |> Enum.sum()
        assert_in_delta total, 1.0, 1.0e-4
      end
    end

    property "any signal list preserves the weight bounds invariant" do
      check all(
              signals <- list_of(signal_generator(), max_length: 10),
              learning_rate <- float(min: 0.0, max: 0.5)
            ) do
        result = WeightUpdater.apply_signals(@defaults, signals, learning_rate)

        for {_dim, w} <- result.weights do
          assert w >= 0.05
          assert w <= 0.70
        end
      end
    end

    property "idempotent over empty signals" do
      check all(weights <- weights_generator()) do
        r1 = WeightUpdater.apply_signals(weights, [], 0.1)
        r2 = WeightUpdater.apply_signals(r1.weights, [], 0.1)

        for dim <- [:legal, :financial, :integrity, :evidence] do
          assert_in_delta r1.weights[dim], r2.weights[dim], 1.0e-5
        end
      end
    end
  end

  describe "to_scoring_opts/1" do
    test "produces the exact keyword list ScoringEngine expects" do
      opts = WeightUpdater.to_scoring_opts(@defaults)

      assert Keyword.get(opts, :legal_weight) == 0.30
      assert Keyword.get(opts, :financial_weight) == 0.25
      assert Keyword.get(opts, :integrity_weight) == 0.25
      assert Keyword.get(opts, :evidence_weight) == 0.20
    end

    test "round-trips through apply_signals + scoring opts" do
      updated =
        WeightUpdater.apply_signals(
          @defaults,
          [
            %{
              category: :evidence,
              direction: :add_coverage,
              target: "legal",
              magnitude: 0.4,
              reason: "test"
            }
          ],
          0.2
        )

      opts = WeightUpdater.to_scoring_opts(updated.weights)

      # All four keys present, all numeric, sum ≈ 1.0
      keys = Keyword.keys(opts) |> Enum.sort()
      assert keys == [:evidence_weight, :financial_weight, :integrity_weight, :legal_weight]

      total = opts |> Keyword.values() |> Enum.sum()
      assert_in_delta total, 1.0, 1.0e-4
    end
  end

  describe "default_weights/0" do
    test "matches the ScoringEngine hardcoded defaults" do
      assert WeightUpdater.default_weights() == @defaults
    end
  end

  # ---------------------------------------------------------------------------
  # Generators
  # ---------------------------------------------------------------------------

  defp signal_generator do
    gen all(
          category <- member_of([:scoring, :evidence, :confidence, :hypothesis, :unknown]),
          direction <-
            member_of([:recalibrate, :add_coverage, :increase_weight, :decrease_weight]),
          target <-
            member_of([
              "legal",
              "financial",
              "integrity",
              "evidence",
              "overall_scoring_weights",
              "exotic_unknown"
            ]),
          magnitude <- float(min: 0.0, max: 1.0)
        ) do
      %{category: category, direction: direction, target: target, magnitude: magnitude, reason: "gen"}
    end
  end

  defp weights_generator do
    gen all(
          l <- float(min: 0.1, max: 0.5),
          f <- float(min: 0.1, max: 0.5),
          i <- float(min: 0.1, max: 0.5),
          e <- float(min: 0.1, max: 0.5)
        ) do
      total = l + f + i + e

      %{
        legal: l / total,
        financial: f / total,
        integrity: i / total,
        evidence: e / total
      }
    end
  end
end
