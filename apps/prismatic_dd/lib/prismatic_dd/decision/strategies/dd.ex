defmodule PrismaticDd.Decision.Strategies.DD do
  @moduledoc """
  Due Diligence domain strategy for the Decision Pipeline.

  Implements the Strategy behaviour with DD-specific scoring weights,
  verdict thresholds, and expected outcome defaults. This is the
  canonical first strategy, extracted from the existing ScoringEngine
  and RecommendationEngine logic.

  ## Scoring Dimensions

  - **legal_compliance** (0.30) - Legal and regulatory risk
  - **financial_operational** (0.25) - Financial health and operations
  - **integrity_transparency** (0.25) - Integrity and reputation
  - **evidence_completeness** (0.20) - Coverage quality

  ## Verdict Logic

  Score is risk-oriented (higher = more risk):
  - score <= 35 AND confidence >= 0.4 → :approve
  - score <= 55 AND confidence >= 0.3 → :risk (proceed with conditions)
  - score <= 70 → :monitor (caution)
  - score > 70 → :reject (halt)
  - confidence < 0.3 → :insufficient_evidence
  """

  @behaviour PrismaticDd.Decision.Strategy

  @impl true
  def domain, do: "dd"

  @impl true
  def scoring_weights do
    %{
      legal_compliance: 0.30,
      financial_operational: 0.25,
      integrity_transparency: 0.25,
      evidence_completeness: 0.20
    }
  end

  @impl true
  def verdict_thresholds do
    %{
      approve_max_score: 35,
      reject_min_score: 70,
      escalate_min_contradiction: 0.5,
      min_confidence: 0.3,
      min_evidence_count: 3
    }
  end

  @impl true
  def extract_factors(evidence_items) do
    legal = filter_by_categories(evidence_items, ~w(legal))
    financial = filter_by_categories(evidence_items, ~w(financial))
    integrity = filter_by_categories(evidence_items, ~w(integrity reputation))

    %{
      legal_compliance: dimension_risk_score(legal),
      financial_operational: dimension_risk_score(financial),
      integrity_transparency: dimension_risk_score(integrity),
      evidence_completeness: evidence_coverage_score(evidence_items)
    }
  end

  @impl true
  def uncertainty_modifiers(evidence_items) do
    # DD-specific: extra penalty for missing financial evidence
    has_financial = Enum.any?(evidence_items, &(Map.get(&1, :category) == "financial"))
    has_legal = Enum.any?(evidence_items, &(Map.get(&1, :category) == "legal"))

    modifiers = %{}

    modifiers =
      if not has_financial do
        Map.put(modifiers, :missing_financial_penalty, 0.15)
      else
        modifiers
      end

    if not has_legal do
      Map.put(modifiers, :missing_legal_penalty, 0.10)
    else
      modifiers
    end
  end

  @impl true
  def default_expected_outcome(verdict, score, confidence) do
    {label, direction} =
      case verdict do
        :approve -> {"positive_investment_outcome", :positive}
        :risk -> {"conditional_positive_outcome", :mixed}
        :monitor -> {"uncertain_outcome_requires_monitoring", :mixed}
        :reject -> {"avoided_negative_outcome", :negative}
        :escalate -> {"requires_senior_review", :mixed}
        :insufficient_evidence -> {"outcome_unknown_insufficient_data", :unknown}
      end

    window_days =
      case verdict do
        :approve -> 180
        :risk -> 90
        :monitor -> 60
        :reject -> 30
        _ -> 90
      end

    %{
      expected_label: label,
      expected_window_days: window_days,
      expected_metric: "risk_materialization",
      expected_direction: direction,
      decision_score: score,
      decision_confidence: confidence,
      notes: nil
    }
  end

  @impl true
  def scoring_version, do: "dd-v1.1.0"

  @impl true
  def determine_verdict(score, confidence, _uncertainty, thresholds) do
    cond do
      confidence < thresholds.min_confidence ->
        :insufficient_evidence

      score <= thresholds.approve_max_score and confidence >= 0.4 ->
        :approve

      score <= 55 and confidence >= 0.3 ->
        :risk

      score <= thresholds.reject_min_score ->
        :monitor

      score > thresholds.reject_min_score ->
        :reject

      true ->
        :monitor
    end
  end

  # -- Private helpers --

  defp filter_by_categories(items, categories) do
    Enum.filter(items, &(Map.get(&1, :category) in categories))
  end

  defp dimension_risk_score([]), do: 50.0

  defp dimension_risk_score(items) do
    base = 50.0

    score =
      Enum.reduce(items, base, fn item, acc ->
        reliability = Map.get(item, :reliability, 0.5) |> max(0.3) |> min(1.0)

        delta =
          case Map.get(item, :direction) do
            "negative" -> 15.0 * reliability
            "positive" -> -10.0 * reliability
            "contradictory" -> 5.0 * reliability
            _ -> 2.0 * reliability
          end

        acc + delta
      end)

    score |> max(0.0) |> min(100.0) |> Float.round(2)
  end

  defp evidence_coverage_score(items) do
    expected = ~w(legal financial integrity reputation technical relationships general)
    covered = items |> Enum.map(&Map.get(&1, :category)) |> Enum.uniq()
    covered_count = Enum.count(expected, &(&1 in covered))
    coverage = covered_count / length(expected)
    # Invert: high coverage = low risk score
    Float.round((1.0 - coverage) * 100.0, 2)
  end
end
