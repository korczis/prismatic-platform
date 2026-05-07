defmodule PrismaticDd.Decision.RecommendationEngine do
  @moduledoc """
  Deterministic recommendation engine.

  Takes a ScoreCard and evaluated hypotheses, produces a Recommendation
  with verdict, confidence, explanation drivers, and actionable insights.

  ## Verdict Derivation

  Based on overall score and confidence:
  - score <= 35 AND confidence >= 0.4 → proceed
  - score <= 55 AND confidence >= 0.3 → proceed_with_conditions
  - score <= 70 → caution
  - score > 70 → halt
  - confidence < 0.3 → caution (insufficient evidence override)

  ## Risk Level

  - score <= 30 → low
  - score <= 50 → medium
  - score <= 70 → high
  - score > 70 → critical
  """

  alias PrismaticDd.Schemas.{HypothesisRecord, Recommendation, ScoreCard}

  @proceed_threshold 35
  @conditional_threshold 55
  @caution_threshold 70
  @min_confidence_for_proceed 0.4
  @min_confidence_for_conditional 0.3

  @doc """
  Generates a recommendation from a scorecard and hypotheses.

  Returns a map of Recommendation attributes ready for insertion.
  """
  @spec generate(ScoreCard.t(), [HypothesisRecord.t()], [map()]) :: map()
  def generate(%ScoreCard{} = scorecard, hypotheses, evidence_items) do
    verdict = derive_verdict(scorecard.overall_score, scorecard.confidence)
    risk_level = derive_risk_level(scorecard.overall_score)

    # Select the most relevant hypothesis
    ranked = rank_hypotheses(hypotheses)
    selected = List.first(ranked)

    summary = build_summary(scorecard, verdict, ranked, evidence_items)
    counter = build_counter_evidence(hypotheses, evidence_items)
    what_would_change = build_what_would_change(scorecard, verdict)
    missing = scorecard.missing_evidence || []

    %{
      decision_case_id: scorecard.decision_case_id,
      score_card_id: scorecard.id,
      verdict: verdict,
      confidence: scorecard.confidence,
      risk_level: risk_level,
      summary: summary,
      top_drivers: scorecard.top_drivers || [],
      counter_evidence: counter,
      what_would_change: what_would_change,
      missing_critical: missing,
      selected_hypothesis_id: selected && Map.get(selected, "hypothesis_id"),
      hypothesis_ranking: ranked
    }
  end

  # --- Verdict ---

  @doc false
  @spec derive_verdict(integer(), float()) :: String.t()
  def derive_verdict(score, confidence) do
    cond do
      confidence < @min_confidence_for_conditional ->
        "caution"

      score <= @proceed_threshold and confidence >= @min_confidence_for_proceed ->
        "proceed"

      score <= @conditional_threshold and confidence >= @min_confidence_for_conditional ->
        "proceed_with_conditions"

      score <= @caution_threshold ->
        "caution"

      true ->
        "halt"
    end
  end

  @doc false
  @spec derive_risk_level(integer()) :: String.t()
  def derive_risk_level(score) do
    cond do
      score <= 30 -> "low"
      score <= 50 -> "medium"
      score <= 70 -> "high"
      true -> "critical"
    end
  end

  # --- Summary ---

  defp build_summary(scorecard, verdict, ranked_hypotheses, _evidence_items) do
    verdict_text = Recommendation.verdict_label(verdict)
    top_hypothesis = List.first(ranked_hypotheses)

    hypothesis_text =
      if top_hypothesis do
        "The primary assessment is: \"#{Map.get(top_hypothesis, "label")}\" " <>
          "(confidence: #{format_pct(Map.get(top_hypothesis, "confidence", 0))}). "
      else
        ""
      end

    dimensions_text =
      "Risk breakdown: Legal/Compliance #{scorecard.legal_compliance_score}/100, " <>
        "Financial/Operational #{scorecard.financial_operational_score}/100, " <>
        "Integrity/Transparency #{scorecard.integrity_transparency_score}/100, " <>
        "Evidence Completeness #{scorecard.evidence_completeness_score}/100."

    contradiction_text =
      if scorecard.contradiction_index > 0.2 do
        " Warning: significant contradictions detected (index: #{format_pct(scorecard.contradiction_index)})."
      else
        ""
      end

    coverage_text =
      if scorecard.evidence_coverage < 0.5 do
        " Note: evidence coverage is limited (#{format_pct(scorecard.evidence_coverage)}), " <>
          "which reduces confidence in this assessment."
      else
        ""
      end

    "Recommendation: #{verdict_text}. " <>
      "Overall risk score: #{scorecard.overall_score}/100 " <>
      "(confidence: #{format_pct(scorecard.confidence)}). " <>
      hypothesis_text <>
      dimensions_text <>
      contradiction_text <>
      coverage_text
  end

  # --- Counter Evidence ---

  defp build_counter_evidence(hypotheses, evidence_items) do
    # Find evidence that contradicts the top hypothesis
    hypotheses
    |> Enum.filter(&(&1.status == "evaluated"))
    |> Enum.flat_map(fn h ->
      h.contradicting_evidence_ids
      |> Enum.take(3)
      |> Enum.map(fn eid ->
        item = Enum.find(evidence_items, &(Map.get(&1, :id) == eid))

        if item do
          %{
            "title" => Map.get(item, :title, "Unknown"),
            "category" => Map.get(item, :category, "general"),
            "against_hypothesis" => h.label
          }
        end
      end)
      |> Enum.reject(&is_nil/1)
    end)
    |> Enum.take(5)
  end

  # --- What Would Change ---

  defp build_what_would_change(scorecard, verdict) do
    changes = []

    changes =
      if scorecard.evidence_coverage < 0.5 do
        ["Obtaining evidence in missing categories (#{Enum.join(scorecard.missing_evidence || [], ", ")}) could significantly change the assessment" | changes]
      else
        changes
      end

    changes =
      if scorecard.contradiction_index > 0.2 do
        ["Resolving contradictory evidence would increase confidence" | changes]
      else
        changes
      end

    changes =
      case verdict do
        "halt" ->
          ["Positive legal/compliance findings could lower the risk score below halt threshold" | changes]

        "caution" ->
          ["Additional supporting evidence could move recommendation to proceed_with_conditions" | changes]

        "proceed_with_conditions" ->
          ["Addressing the top risk drivers could upgrade to a clean proceed" | changes]

        _ ->
          changes
      end

    changes =
      if scorecard.confidence < 0.5 do
        ["Increasing evidence quantity and diversity would improve confidence" | changes]
      else
        changes
      end

    Enum.reverse(changes)
  end

  # --- Helpers ---

  defp rank_hypotheses(hypotheses) do
    PrismaticDd.Decision.HypothesisEngine.rank(hypotheses)
  end

  defp format_pct(value) when is_float(value) do
    "#{round(value * 100)}%"
  end

  defp format_pct(_), do: "N/A"
end
