defmodule PrismaticDd.Decision.StrategyTest do
  @moduledoc """
  Tests for the Strategy behaviour and DD strategy implementation.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.Strategies.DD

  defp make_evidence(category, direction, reliability \\ 0.7) do
    %{
      category: category,
      direction: direction,
      reliability: reliability,
      source_type: "manual"
    }
  end

  describe "DD strategy basics" do
    test "returns dd domain" do
      assert DD.domain() == "dd"
    end

    test "scoring weights sum to 1.0" do
      weights = DD.scoring_weights()
      total = weights |> Map.values() |> Enum.sum()
      assert_in_delta total, 1.0, 0.01
    end

    test "verdict thresholds are consistent" do
      t = DD.verdict_thresholds()
      assert t.approve_max_score < t.reject_min_score
      assert t.min_confidence > 0.0
      assert t.min_confidence < 1.0
      assert t.min_evidence_count > 0
    end

    test "scoring version is a non-empty string" do
      v = DD.scoring_version()
      assert is_binary(v)
      assert String.length(v) > 0
    end
  end

  describe "extract_factors/1" do
    test "returns all four dimensions" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative"),
        make_evidence("integrity", "neutral"),
        make_evidence("technical", "positive")
      ]

      factors = DD.extract_factors(items)
      assert Map.has_key?(factors, :legal_compliance)
      assert Map.has_key?(factors, :financial_operational)
      assert Map.has_key?(factors, :integrity_transparency)
      assert Map.has_key?(factors, :evidence_completeness)
    end

    test "negative evidence increases risk score" do
      positive = [make_evidence("legal", "positive")]
      negative = [make_evidence("legal", "negative")]

      pos_factors = DD.extract_factors(positive)
      neg_factors = DD.extract_factors(negative)

      assert neg_factors.legal_compliance > pos_factors.legal_compliance
    end

    test "empty evidence produces baseline scores" do
      factors = DD.extract_factors([])
      assert factors.legal_compliance == 50.0
      assert factors.financial_operational == 50.0
    end
  end

  describe "uncertainty_modifiers/1" do
    test "returns empty for complete evidence" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative")
      ]

      modifiers = DD.uncertainty_modifiers(items)
      assert modifiers == %{}
    end

    test "penalizes missing financial evidence" do
      items = [make_evidence("legal", "positive")]
      modifiers = DD.uncertainty_modifiers(items)
      assert Map.has_key?(modifiers, :missing_financial_penalty)
    end

    test "penalizes missing legal evidence" do
      items = [make_evidence("financial", "positive")]
      modifiers = DD.uncertainty_modifiers(items)
      assert Map.has_key?(modifiers, :missing_legal_penalty)
    end
  end

  describe "default_expected_outcome/3" do
    test "approve produces positive expected outcome" do
      outcome = DD.default_expected_outcome(:approve, 25.0, 0.8)
      assert outcome.expected_direction == :positive
      assert outcome.expected_window_days == 180
    end

    test "reject produces negative expected outcome" do
      outcome = DD.default_expected_outcome(:reject, 85.0, 0.7)
      assert outcome.expected_direction == :negative
      assert outcome.expected_window_days == 30
    end

    test "insufficient evidence produces unknown direction" do
      outcome = DD.default_expected_outcome(:insufficient_evidence, 50.0, 0.2)
      assert outcome.expected_direction == :unknown
    end

    test "all verdicts produce valid outcomes" do
      for verdict <- [:approve, :risk, :monitor, :reject, :escalate, :insufficient_evidence] do
        outcome = DD.default_expected_outcome(verdict, 50.0, 0.5)
        assert is_binary(outcome.expected_label)
        assert is_integer(outcome.expected_window_days)
        assert outcome.expected_window_days > 0
      end
    end
  end

  describe "determine_verdict/4" do
    setup do
      %{thresholds: DD.verdict_thresholds()}
    end

    test "low score + high confidence → approve", %{thresholds: t} do
      assert DD.determine_verdict(20.0, 0.8, 0.1, t) == :approve
    end

    test "high score → reject", %{thresholds: t} do
      assert DD.determine_verdict(85.0, 0.8, 0.1, t) == :reject
    end

    test "very low confidence → insufficient_evidence", %{thresholds: t} do
      assert DD.determine_verdict(30.0, 0.15, 0.5, t) == :insufficient_evidence
    end

    test "medium score + adequate confidence → risk", %{thresholds: t} do
      assert DD.determine_verdict(45.0, 0.5, 0.2, t) == :risk
    end

    test "moderately high score → monitor", %{thresholds: t} do
      assert DD.determine_verdict(65.0, 0.6, 0.2, t) == :monitor
    end

    test "threshold boundary: exactly at approve_max_score", %{thresholds: t} do
      verdict = DD.determine_verdict(35.0, 0.5, 0.1, t)
      assert verdict in [:approve, :risk]
    end

    test "threshold boundary: exactly at reject_min_score", %{thresholds: t} do
      verdict = DD.determine_verdict(70.0, 0.5, 0.1, t)
      assert verdict in [:monitor, :reject]
    end

    test "verdict thresholds are monotonic - higher score never produces weaker verdict" do
      t = DD.verdict_thresholds()
      verdicts_for_scores =
        [10, 20, 30, 40, 50, 60, 70, 80, 90]
        |> Enum.map(&DD.determine_verdict(&1 * 1.0, 0.6, 0.1, t))

      severity_order = %{
        approve: 0,
        risk: 1,
        insufficient_evidence: 1,
        monitor: 2,
        escalate: 3,
        reject: 4
      }

      severity_values = Enum.map(verdicts_for_scores, &Map.get(severity_order, &1, 2))
      # Verify non-decreasing severity
      pairs = Enum.zip(severity_values, tl(severity_values))
      assert Enum.all?(pairs, fn {a, b} -> b >= a end)
    end
  end
end
