defmodule PrismaticOsintEuInstitutions.Domain.RiskAssessor do
  @moduledoc """
  Assess regulatory risk for organizations based on EU institutional data.

  Calculates comprehensive risk scores considering legal proceedings,
  audit findings, compliance violations, and market reputation.
  """

  alias PrismaticOsintEuInstitutions.Domain

  @doc "Perform comprehensive risk assessment"
  @spec assess_comprehensive_risk(String.t()) :: {:ok, map()} | {:error, term()}
  def assess_comprehensive_risk(vat_number) do
    with {:ok, basic_risk} <- Domain.calculate_risk(vat_number),
         {:ok, profile} <- Domain.get_organization_profile(vat_number: vat_number) do
      enhanced_factors =
        (basic_risk.factors ++
           [
             assess_procurement_risk(profile),
             assess_lobbying_risk(profile),
             assess_market_risk(profile)
           ])
        |> Enum.reject(&is_nil/1)

      enhanced_score = calculate_enhanced_score(enhanced_factors)

      {:ok,
       %{
         score: enhanced_score,
         level: score_to_level(enhanced_score),
         factors: enhanced_factors,
         recommendations: generate_detailed_recommendations(enhanced_factors),
         confidence: 0.85,
         last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  @doc "Calculate risk trend over time"
  @spec calculate_risk_trend(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def calculate_risk_trend(_vat_number, opts \\ []) do
    months = Keyword.get(opts, :months, 12)

    # Mock implementation - would track historical risk scores
    trend =
      Enum.map(1..months, fn i ->
        %{
          month: Date.add(Date.utc_today(), -30 * (months - i)),
          risk_score: 0.3 + :rand.uniform() * 0.2,
          major_events: []
        }
      end)

    {:ok, trend}
  end

  defp assess_procurement_risk(profile) do
    contracts = Map.get(profile, :procurement, [])

    if length(contracts) > 10 do
      %{
        type: :high_procurement_activity,
        weight: 0.1,
        description: "Very high EU contract activity"
      }
    else
      nil
    end
  end

  defp assess_lobbying_risk(profile) do
    lobbying = Map.get(profile, :lobbying, [])

    if length(lobbying) > 0 do
      %{type: :transparency_concern, weight: 0.15, description: "Significant lobbying activity"}
    else
      nil
    end
  end

  defp assess_market_risk(_profile) do
    # Mock implementation - would analyze market position
    nil
  end

  defp calculate_enhanced_score(factors) do
    total = Enum.reduce(factors, 0.0, fn factor, acc -> acc + Map.get(factor, :weight, 0.0) end)
    min(total, 1.0)
  end

  defp score_to_level(score) when score < 0.2, do: :clean
  defp score_to_level(score) when score < 0.4, do: :minor
  defp score_to_level(score) when score < 0.6, do: :moderate
  defp score_to_level(score) when score < 0.8, do: :significant
  defp score_to_level(_), do: :critical

  defp generate_detailed_recommendations(factors) do
    base = ["Comprehensive EU regulatory review recommended"]

    factor_specific =
      Enum.flat_map(factors, fn
        %{type: :ecj_cases} -> ["Engage legal counsel for ECJ proceedings"]
        %{type: :audit_findings} -> ["Address Court of Auditors recommendations"]
        %{type: :data_protection} -> ["Implement enhanced GDPR compliance measures"]
        %{type: :high_procurement_activity} -> ["Review procurement compliance procedures"]
        %{type: :transparency_concern} -> ["Ensure full transparency register compliance"]
        _ -> []
      end)

    base ++ factor_specific
  end
end
