defmodule PrismaticPresales.MA.RiskEngine do
  @moduledoc """
  M&A Risk Assessment Engine.

  Provides comprehensive risk analysis across multiple dimensions for M&A transactions.
  """

  @type risk_category ::
          :financial | :operational | :market | :technology | :regulatory | :integration

  @type severity :: :low | :medium | :high | :critical

  @risk_categories [:financial, :operational, :market, :technology, :regulatory, :integration]

  @doc """
  Calculates comprehensive risk score for a deal.
  """
  @spec calculate_deal_risk(map()) :: {:ok, map()} | {:error, String.t()}
  def calculate_deal_risk(deal_data) do
    category_scores =
      @risk_categories
      |> Enum.map(fn category ->
        {category, assess_risk_category(deal_data, category)}
      end)
      |> Enum.into(%{})

    overall_score = calculate_overall_score(category_scores)
    risk_level = determine_risk_level(overall_score)

    {:ok,
     %{
       overall_risk_score: overall_score,
       risk_level: risk_level,
       category_scores: category_scores,
       top_risks: identify_top_risks(category_scores),
       mitigation_recommendations: generate_mitigation_recommendations(category_scores),
       assessment_date: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Assesses risk for a specific category.
  """
  @spec assess_risk_category(map(), risk_category()) :: map()
  def assess_risk_category(deal_data, :financial) do
    factors = %{
      revenue_concentration: assess_revenue_concentration(deal_data),
      customer_concentration: assess_customer_concentration(deal_data),
      working_capital: assess_working_capital_risk(deal_data),
      debt_capacity: assess_debt_capacity(deal_data),
      earnings_quality: assess_earnings_quality(deal_data)
    }

    weights = %{
      revenue_concentration: 0.25,
      customer_concentration: 0.20,
      working_capital: 0.20,
      debt_capacity: 0.20,
      earnings_quality: 0.15
    }

    %{
      factors: factors,
      weighted_score: calculate_weighted_score(factors, weights),
      key_concerns: identify_concerns(factors, :financial)
    }
  end

  def assess_risk_category(deal_data, :operational) do
    factors = %{
      key_person_dependency: assess_key_person_risk(deal_data),
      scalability: assess_scalability_risk(deal_data),
      supply_chain: assess_supply_chain_risk(deal_data),
      business_continuity: assess_continuity_risk(deal_data)
    }

    weights = %{
      key_person_dependency: 0.30,
      scalability: 0.25,
      supply_chain: 0.25,
      business_continuity: 0.20
    }

    %{
      factors: factors,
      weighted_score: calculate_weighted_score(factors, weights),
      key_concerns: identify_concerns(factors, :operational)
    }
  end

  def assess_risk_category(deal_data, :market) do
    factors = %{
      competitive_intensity: assess_competitive_risk(deal_data),
      market_growth: assess_market_growth_risk(deal_data),
      customer_demand: assess_demand_risk(deal_data),
      pricing_pressure: assess_pricing_risk(deal_data)
    }

    weights = %{
      competitive_intensity: 0.30,
      market_growth: 0.25,
      customer_demand: 0.25,
      pricing_pressure: 0.20
    }

    %{
      factors: factors,
      weighted_score: calculate_weighted_score(factors, weights),
      key_concerns: identify_concerns(factors, :market)
    }
  end

  def assess_risk_category(deal_data, :technology) do
    factors = %{
      tech_obsolescence: assess_tech_obsolescence(deal_data),
      cybersecurity: assess_cybersecurity_risk(deal_data),
      technical_debt: assess_technical_debt(deal_data),
      scalability: assess_tech_scalability(deal_data)
    }

    weights = %{
      tech_obsolescence: 0.30,
      cybersecurity: 0.25,
      technical_debt: 0.25,
      scalability: 0.20
    }

    %{
      factors: factors,
      weighted_score: calculate_weighted_score(factors, weights),
      key_concerns: identify_concerns(factors, :technology)
    }
  end

  def assess_risk_category(deal_data, :regulatory) do
    factors = %{
      compliance: assess_compliance_risk(deal_data),
      antitrust: assess_antitrust_risk(deal_data),
      industry_regulation: assess_industry_regulation(deal_data),
      cross_border: assess_cross_border_risk(deal_data)
    }

    weights = %{
      compliance: 0.30,
      antitrust: 0.25,
      industry_regulation: 0.25,
      cross_border: 0.20
    }

    %{
      factors: factors,
      weighted_score: calculate_weighted_score(factors, weights),
      key_concerns: identify_concerns(factors, :regulatory)
    }
  end

  def assess_risk_category(deal_data, :integration) do
    factors = %{
      cultural_fit: assess_cultural_risk(deal_data),
      system_integration: assess_system_integration_risk(deal_data),
      talent_retention: assess_talent_risk(deal_data),
      customer_retention: assess_customer_retention_risk(deal_data)
    }

    weights = %{
      cultural_fit: 0.25,
      system_integration: 0.25,
      talent_retention: 0.25,
      customer_retention: 0.25
    }

    %{
      factors: factors,
      weighted_score: calculate_weighted_score(factors, weights),
      key_concerns: identify_concerns(factors, :integration)
    }
  end

  @doc """
  Returns all risk categories.
  """
  @spec categories() :: [risk_category()]
  def categories, do: @risk_categories

  # Private assessment functions

  defp assess_revenue_concentration(data) do
    concentration = Map.get(data, :revenue_concentration, 0.3)
    score_from_concentration(concentration)
  end

  defp assess_customer_concentration(data) do
    top_customer_pct = Map.get(data, :top_customer_percentage, 0.15)
    score_from_concentration(top_customer_pct * 2)
  end

  defp assess_working_capital_risk(data) do
    wc_ratio = Map.get(data, :working_capital_ratio, 1.5)

    cond do
      wc_ratio >= 2.0 -> 1.5
      wc_ratio >= 1.5 -> 2.5
      wc_ratio >= 1.0 -> 3.5
      true -> 4.5
    end
  end

  defp assess_debt_capacity(data) do
    leverage_ratio = Map.get(data, :debt_to_ebitda, 2.0)

    cond do
      leverage_ratio <= 2.0 -> 2.0
      leverage_ratio <= 3.5 -> 3.0
      leverage_ratio <= 5.0 -> 4.0
      true -> 4.8
    end
  end

  defp assess_earnings_quality(data) do
    Map.get(data, :earnings_quality_score, 3.0)
  end

  defp assess_key_person_risk(data) do
    has_succession = Map.get(data, :has_succession_plan, false)
    key_person_count = Map.get(data, :critical_key_persons, 3)

    base_score = min(key_person_count * 0.8, 4.0)
    if has_succession, do: base_score * 0.7, else: base_score
  end

  defp assess_scalability_risk(data), do: Map.get(data, :scalability_score, 3.0)
  defp assess_supply_chain_risk(data), do: Map.get(data, :supply_chain_score, 2.5)
  defp assess_continuity_risk(data), do: Map.get(data, :continuity_score, 2.8)
  defp assess_competitive_risk(data), do: Map.get(data, :competitive_intensity, 3.5)
  defp assess_market_growth_risk(data), do: Map.get(data, :market_growth_risk, 2.8)
  defp assess_demand_risk(data), do: Map.get(data, :demand_risk, 2.5)
  defp assess_pricing_risk(data), do: Map.get(data, :pricing_risk, 3.0)
  defp assess_tech_obsolescence(data), do: Map.get(data, :tech_obsolescence_risk, 3.2)
  defp assess_cybersecurity_risk(data), do: Map.get(data, :cybersecurity_risk, 3.5)
  defp assess_technical_debt(data), do: Map.get(data, :technical_debt_score, 3.0)
  defp assess_tech_scalability(data), do: Map.get(data, :tech_scalability_risk, 2.8)
  defp assess_compliance_risk(data), do: Map.get(data, :compliance_risk, 2.5)
  defp assess_antitrust_risk(data), do: Map.get(data, :antitrust_risk, 2.0)
  defp assess_industry_regulation(data), do: Map.get(data, :industry_regulation_risk, 2.8)
  defp assess_cross_border_risk(data), do: Map.get(data, :cross_border_risk, 2.2)
  defp assess_cultural_risk(data), do: Map.get(data, :cultural_fit_risk, 3.5)
  defp assess_system_integration_risk(data), do: Map.get(data, :system_integration_risk, 3.8)
  defp assess_talent_risk(data), do: Map.get(data, :talent_retention_risk, 3.6)
  defp assess_customer_retention_risk(data), do: Map.get(data, :customer_retention_risk, 3.2)

  defp score_from_concentration(concentration) do
    cond do
      concentration <= 0.2 -> 2.0
      concentration <= 0.4 -> 3.0
      concentration <= 0.6 -> 4.0
      true -> 4.8
    end
  end

  defp calculate_weighted_score(factors, weights) do
    factors
    |> Enum.map(fn {key, score} -> score * Map.get(weights, key, 0) end)
    |> Enum.sum()
    |> Float.round(2)
  end

  defp calculate_overall_score(category_scores) do
    category_weights = %{
      financial: 0.25,
      operational: 0.20,
      market: 0.20,
      technology: 0.15,
      regulatory: 0.10,
      integration: 0.10
    }

    category_scores
    |> Enum.map(fn {category, assessment} ->
      assessment.weighted_score * Map.get(category_weights, category, 0)
    end)
    |> Enum.sum()
    |> Float.round(2)
  end

  defp determine_risk_level(score) do
    cond do
      score <= 2.0 -> :low
      score <= 3.0 -> :medium
      score <= 4.0 -> :high
      true -> :critical
    end
  end

  defp identify_top_risks(category_scores) do
    category_scores
    |> Enum.sort_by(fn {_category, assessment} -> assessment.weighted_score end, :desc)
    |> Enum.take(3)
    |> Enum.map(fn {category, assessment} ->
      %{
        category: category,
        score: assessment.weighted_score,
        key_concerns: assessment.key_concerns
      }
    end)
  end

  defp identify_concerns(factors, category) do
    high_risk_factors =
      factors
      |> Enum.filter(fn {_name, score} -> score >= 3.5 end)
      |> Enum.map(fn {name, score} -> {name, score} end)

    Enum.map(high_risk_factors, fn {factor, score} ->
      %{
        factor: factor,
        score: score,
        concern: concern_text(category, factor)
      }
    end)
  end

  defp concern_text(:financial, :revenue_concentration), do: "High revenue concentration increases volatility risk"
  defp concern_text(:financial, :customer_concentration), do: "Customer concentration poses revenue stability risk"
  defp concern_text(:operational, :key_person_dependency), do: "Critical dependency on key personnel"
  defp concern_text(:technology, :cybersecurity), do: "Cybersecurity posture needs improvement"
  defp concern_text(:integration, :cultural_fit), do: "Cultural integration may face challenges"
  defp concern_text(:integration, :system_integration), do: "System integration complexity is high"
  defp concern_text(_category, factor), do: "#{factor} presents elevated risk"

  defp generate_mitigation_recommendations(category_scores) do
    high_risk_categories =
      category_scores
      |> Enum.filter(fn {_category, assessment} -> assessment.weighted_score >= 3.5 end)

    Enum.map(high_risk_categories, fn {category, _assessment} ->
      %{
        category: category,
        recommendations: recommendations_for_category(category),
        priority: :high,
        timeline: timeline_for_category(category)
      }
    end)
  end

  defp recommendations_for_category(:financial) do
    [
      "Implement robust financial monitoring and controls",
      "Diversify revenue streams where possible",
      "Establish appropriate debt covenants",
      "Enhance earnings quality through standardized accounting"
    ]
  end

  defp recommendations_for_category(:operational) do
    [
      "Develop succession plans for key personnel",
      "Document critical processes and procedures",
      "Establish business continuity plans",
      "Implement vendor risk management"
    ]
  end

  defp recommendations_for_category(:technology) do
    [
      "Conduct comprehensive security audit",
      "Develop technical debt remediation roadmap",
      "Implement scalability improvements",
      "Enhance disaster recovery capabilities"
    ]
  end

  defp recommendations_for_category(:integration) do
    [
      "Develop detailed integration playbook",
      "Create retention programs for key talent",
      "Establish customer communication strategy",
      "Plan cultural integration initiatives"
    ]
  end

  defp recommendations_for_category(_category) do
    ["Conduct detailed risk assessment", "Develop mitigation strategy"]
  end

  defp timeline_for_category(:financial), do: "3-6 months"
  defp timeline_for_category(:operational), do: "6-12 months"
  defp timeline_for_category(:technology), do: "6-9 months"
  defp timeline_for_category(:integration), do: "12-18 months"
  defp timeline_for_category(_), do: "6-12 months"
end
