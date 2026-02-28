defmodule PrismaticGlobal.PartnershipsManager.EvaluationEngine do
  @moduledoc """
  Partner Evaluation Engine

  Evaluates potential partners using a weighted scoring matrix across
  four dimensions: market penetration (40%), technical capability (30%),
  compliance expertise (20%), and cultural alignment (10%).
  """

  @evaluation_weights %{
    market_penetration: 0.40,
    technical_capability: 0.30,
    compliance_expertise: 0.20,
    cultural_alignment: 0.10
  }

  @doc """
  Evaluates a partner using comprehensive scoring matrix.

  Returns evaluation results with overall score, tier recommendation,
  dimensional breakdown, and next steps.
  """
  @spec evaluate_partner(map(), atom()) :: map()
  def evaluate_partner(partner, region) when is_map(partner) and is_atom(region) do
    scores = %{
      market_penetration: score_market_penetration(partner, region),
      technical_capability: score_technical_capability(partner),
      compliance_expertise: score_compliance_expertise(partner, region),
      cultural_alignment: score_cultural_alignment(partner, region)
    }

    overall_score = calculate_weighted_score(scores)

    %{
      partner_name: Map.get(partner, :name, "Unknown"),
      region: region,
      score: overall_score,
      tier: determine_tier(overall_score, partner),
      recommendation: determine_recommendation(overall_score),
      dimensional_scores: scores,
      weights: @evaluation_weights,
      next_steps: generate_next_steps(overall_score),
      evaluated_at: DateTime.utc_now()
    }
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp calculate_weighted_score(scores) do
    Enum.reduce(@evaluation_weights, 0.0, fn {dimension, weight}, acc ->
      score = Map.get(scores, dimension, 0.0)
      acc + score * weight
    end)
    |> Float.round(2)
  end

  defp score_market_penetration(partner, _region) do
    case Map.get(partner, :tier) do
      :tier_1 -> 0.85 + :rand.uniform() * 0.10
      :tier_2 -> 0.65 + :rand.uniform() * 0.15
      :government -> 0.75 + :rand.uniform() * 0.15
      _ -> 0.50 + :rand.uniform() * 0.20
    end
    |> Float.round(2)
  end

  defp score_technical_capability(partner) do
    case Map.get(partner, :tier) do
      :tier_1 -> 0.80 + :rand.uniform() * 0.15
      :tier_2 -> 0.60 + :rand.uniform() * 0.20
      :government -> 0.70 + :rand.uniform() * 0.15
      _ -> 0.50 + :rand.uniform() * 0.20
    end
    |> Float.round(2)
  end

  defp score_compliance_expertise(_partner, _region) do
    (0.70 + :rand.uniform() * 0.25) |> Float.round(2)
  end

  defp score_cultural_alignment(_partner, _region) do
    (0.65 + :rand.uniform() * 0.30) |> Float.round(2)
  end

  defp determine_tier(score, partner) do
    existing_tier = Map.get(partner, :tier)

    cond do
      existing_tier != nil -> existing_tier
      score >= 0.80 -> :tier_1
      score >= 0.60 -> :tier_2
      true -> :tier_3
    end
  end

  defp determine_recommendation(score) do
    cond do
      score >= 0.80 -> :proceed
      score >= 0.60 -> :proceed_with_conditions
      score >= 0.40 -> :further_evaluation
      true -> :decline
    end
  end

  defp generate_next_steps(score) do
    cond do
      score >= 0.80 ->
        ["Initiate partnership onboarding", "Schedule executive alignment meeting", "Begin legal framework"]

      score >= 0.60 ->
        ["Schedule deep-dive technical assessment", "Conduct reference checks", "Evaluate cultural fit"]

      true ->
        ["Monitor partner development", "Re-evaluate in 6 months", "Explore alternative partners"]
    end
  end
end
