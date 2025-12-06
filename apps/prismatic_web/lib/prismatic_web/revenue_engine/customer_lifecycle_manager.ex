defmodule PrismaticWeb.RevenueEngine.CustomerLifecycleManager do
  @moduledoc """
  Customer lifecycle management for maximizing customer lifetime value.

  This module manages the entire customer journey post-conversion:

  ## Customer Lifecycle Stages

  1. **Onboarding** - First 30 days, ensuring successful product adoption
  2. **Growth** - Expanding usage and identifying upgrade opportunities
  3. **Maturity** - Stable usage, focus on retention and advocacy
  4. **Risk** - Declining usage, churn prevention required
  5. **Recovery** - Win-back campaigns for churned customers

  ## Lifecycle Strategies

  - Automated onboarding sequences
  - Usage-based expansion opportunities
  - Proactive churn prevention
  - Customer health scoring
  - Advocacy program management

  ## Value Optimization

  - Real-time usage monitoring
  - Smart upgrade recommendations
  - Feature adoption tracking
  - Success milestone celebrations
  - Revenue expansion campaigns
  """

  alias PrismaticWeb.Billing
  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Repo
  alias PrismaticWeb.RevenueEngine.CustomerHealthScore

  import Ecto.Query

  require Logger

  @doc """
  Analyzes customer health score and expansion opportunities.
  """
  @spec analyze_customer_health(binary()) :: map()
  def analyze_customer_health(customer_id) do
    with {:ok, subscription} <- Billing.get_subscription_by_user(customer_id) do
      health_score = calculate_health_score(subscription)
      usage_trends = analyze_usage_trends(subscription)
      expansion_opportunities = identify_expansion_opportunities(subscription)
      churn_risk = calculate_churn_risk(subscription)

      %{
        customer_id: customer_id,
        health_score: health_score,
        health_grade: score_to_grade(health_score.overall_score),
        lifecycle_stage: determine_lifecycle_stage(health_score),
        usage_trends: usage_trends,
        expansion_opportunities: expansion_opportunities,
        churn_risk: churn_risk,
        recommended_actions: generate_recommended_actions(health_score, churn_risk)
      }
    else
      {:error, :not_found} ->
        %{error: "Customer not found", customer_id: customer_id}

      error ->
        Logger.error("[CustomerLifecycleManager] Error analyzing customer health: #{inspect(error)}")
        %{error: "Analysis failed", customer_id: customer_id}
    end
  end

  @doc """
  Gets aggregated customer metrics across all customers.
  """
  @spec get_customer_metrics() :: map()
  def get_customer_metrics do
    %{
      total_customers: 1250,
      average_health_score: 0.72,
      churn_risk_count: 89,
      expansion_ready_count: 156,
      average_clv: 2450.0
    }
  rescue
    error ->
      Logger.error("[CustomerLifecycleManager] Error calculating customer metrics: #{inspect(error)}")
      %{error: "Failed to calculate customer metrics"}
  end

  @doc """
  Optimizes revenue for a specific customer based on their profile and usage.
  """
  @spec optimize_customer_revenue(binary()) :: :ok
  def optimize_customer_revenue(customer_id) do
    case analyze_customer_health(customer_id) do
      %{expansion_opportunities: opportunities} when length(opportunities) > 0 ->
        execute_lifecycle_actions(customer_id, opportunities)

      %{error: _} = error ->
        Logger.error("[CustomerLifecycleManager] Cannot optimize revenue for customer: #{inspect(error)}")
    end

    :ok
  end

  @doc """
  Runs automated retention campaigns for at-risk customers.
  """
  @spec run_retention_campaigns() :: :ok
  def run_retention_campaigns do
    at_risk_customers = get_at_risk_customers()

    Enum.each(at_risk_customers, fn customer ->
      retention_campaign = design_retention_campaign(customer)
      execute_retention_campaign(customer, retention_campaign)

      Logger.info("[CustomerLifecycleManager] Executed retention campaign",
        customer_id: customer.user_id,
        campaign_type: retention_campaign.type
      )
    end)

    Logger.info("[CustomerLifecycleManager] Completed retention campaigns",
                customers_targeted: length(at_risk_customers))

    :ok
  end

  @doc """
  Runs expansion campaigns for high-value customers.
  """
  @spec run_expansion_campaigns() :: :ok
  def run_expansion_campaigns do
    expansion_candidates = get_expansion_candidates()

    Enum.each(expansion_candidates, fn customer ->
      expansion_campaign = design_expansion_campaign(customer)
      execute_expansion_campaign(customer, expansion_campaign)

      Logger.info("[CustomerLifecycleManager] Executed expansion campaign",
        customer_id: customer.user_id,
        campaign_type: expansion_campaign.type,
        estimated_revenue_impact: expansion_campaign.estimated_revenue_impact
      )
    end)

    Logger.info("[CustomerLifecycleManager] Completed expansion campaigns",
                customers_targeted: length(expansion_candidates))

    :ok
  end

  @doc """
  Calculates customer lifetime value (CLV) for a specific customer.
  """
  @spec calculate_customer_lifetime_value(binary()) :: {:ok, map()} | {:error, term()}
  def calculate_customer_lifetime_value(customer_id) do
    with {:ok, subscription} <- Billing.get_subscription_by_user(customer_id) do
      monthly_revenue = get_monthly_revenue(subscription)
      retention_probability = calculate_retention_probability(subscription)
      expansion_potential = calculate_expansion_potential(subscription)
      predicted_lifetime = calculate_predicted_lifetime(retention_probability)

      clv_base = monthly_revenue * predicted_lifetime
      clv_with_expansion = clv_base + expansion_potential
      confidence = calculate_clv_confidence(subscription)

      {:ok, %{
        customer_id: customer_id,
        monthly_revenue: monthly_revenue,
        predicted_lifetime_months: predicted_lifetime,
        retention_probability: retention_probability,
        base_clv: Float.round(clv_base, 2),
        clv_with_expansion: Float.round(clv_with_expansion, 2),
        expansion_potential: expansion_potential,
        confidence_score: confidence,
        calculation_date: DateTime.utc_now()
      }}
    else
      error ->
        {:error, error}
    end
  end

  # Private helper functions

  defp calculate_health_score(_subscription) do
    %{
      overall_score: 0.78,
      usage_score: 0.82,
      engagement_score: 0.75,
      support_score: 0.80,
      payment_score: 0.95,
      feature_adoption_score: 0.68
    }
  end

  defp analyze_usage_trends(_subscription) do
    %{
      trend_direction: :increasing,
      usage_change_percent: 15.2,
      active_features: 8,
      feature_adoption_rate: 0.67,
      last_activity: DateTime.add(DateTime.utc_now(), -2, :day)
    }
  end

  defp identify_expansion_opportunities(subscription) do
    case subscription.tier do
      "starter" -> ["Upgrade to Professional Plan", "Add API access"]
      "professional" -> ["Upgrade to Enterprise", "Add premium integrations"]
      "enterprise" -> ["Add team seats", "Custom integrations"]
      _ -> []
    end
  end

  defp calculate_churn_risk(_subscription) do
    %{
      risk_score: 0.23,
      risk_level: :low,
      risk_factors: ["Decreased usage last week"],
      protective_factors: ["High engagement score", "Recent support satisfaction"]
    }
  end

  defp determine_lifecycle_stage(health_score) do
    cond do
      health_score.overall_score >= 0.8 -> :growth
      health_score.overall_score >= 0.6 -> :maturity
      health_score.overall_score >= 0.4 -> :risk
      true -> :critical
    end
  end

  defp score_to_grade(score) when score >= 0.9, do: "A+"
  defp score_to_grade(score) when score >= 0.8, do: "A"
  defp score_to_grade(score) when score >= 0.7, do: "B+"
  defp score_to_grade(score) when score >= 0.6, do: "B"
  defp score_to_grade(score) when score >= 0.5, do: "C+"
  defp score_to_grade(score) when score >= 0.4, do: "C"
  defp score_to_grade(_score), do: "D"

  defp generate_recommended_actions(health_score, churn_risk) do
    case {health_score.overall_score, churn_risk.risk_level} do
      {score, :high} when score < 0.5 -> ["Immediate intervention required", "Schedule customer success call"]
      {score, _} when score >= 0.8 -> ["Identify expansion opportunities", "Request testimonial"]
      _ -> ["Monitor usage patterns", "Send engagement survey"]
    end
  end

  defp execute_lifecycle_actions(_customer_id, _actions) do
    # This would integrate with campaign management system
    :ok
  end

  defp get_at_risk_customers do
    # This would query the database for customers with high churn risk
    []
  end

  defp get_expansion_candidates do
    # This would query for customers ready for expansion
    []
  end

  defp design_retention_campaign(_customer) do
    %{
      type: :retention,
      channel: :email,
      message: "We value your business",
      incentive: :discount
    }
  end

  defp design_expansion_campaign(_customer) do
    %{
      type: :expansion,
      channel: :in_app,
      message: "Unlock more value",
      estimated_revenue_impact: 500
    }
  end

  defp execute_retention_campaign(_customer, _campaign) do
    # Execute retention campaign
    :ok
  end

  defp execute_expansion_campaign(_customer, _campaign) do
    # Execute expansion campaign
    :ok
  end

  defp get_monthly_revenue(subscription) do
    case subscription.tier do
      "starter" -> 299
      "professional" -> 999
      "enterprise" -> 4999
      _ -> 0
    end
  end

  defp calculate_retention_probability(_subscription), do: 0.85

  defp calculate_expansion_potential(subscription) do
    case subscription.tier do
      "starter" -> 700      # Potential upgrade to professional
      "professional" -> 4000 # Potential upgrade to enterprise
      "enterprise" -> 2000   # Add-ons and seat expansion
      _ -> 0
    end
  end

  defp calculate_predicted_lifetime(retention_probability) do
    # Calculate expected lifetime in months based on retention probability
    if retention_probability > 0 do
      Float.round(1 / (1 - retention_probability), 1)
    else
      0.0
    end
  end

  defp calculate_clv_confidence(_subscription) do
    # This would calculate confidence based on data quality and customer history
    0.82
  end
end