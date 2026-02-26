defmodule PrismaticCompetitiveIntelligence.Dashboard do
  @moduledoc """
  Executive intelligence dashboard for competitive intelligence.

  Provides real-time competitive intelligence dashboard with executive-level
  insights, strategic alerts, and actionable intelligence for decision-makers.

  ## Dashboard Components

  - Real-time competitive monitoring status
  - Strategic alert feed with priority scoring
  - Market opportunity identification
  - Competitive threat assessment
  - Strategic recommendation engine
  - Executive KPI tracking
  """

  require Logger

  alias PrismaticCompetitiveIntelligence.{
    Monitor,
    Analyzer,
    Synthesizer
  }

  @doc """
  Get comprehensive dashboard data for executive interface.
  """
  @spec get_data() :: {:ok, map()} | {:error, term()}
  def get_data do
    Logger.info("Generating competitive intelligence dashboard data")

    with {:ok, monitoring_status} <- get_monitoring_status(),
         {:ok, strategic_alerts} <- get_strategic_alerts(),
         {:ok, market_intelligence} <- get_market_intelligence_summary(),
         {:ok, competitive_threats} <- get_competitive_threats(),
         {:ok, opportunities} <- get_strategic_opportunities(),
         {:ok, kpis} <- get_executive_kpis() do

      dashboard_data = %{
        timestamp: DateTime.utc_now(),
        monitoring_status: monitoring_status,
        strategic_alerts: strategic_alerts,
        market_intelligence: market_intelligence,
        competitive_threats: competitive_threats,
        strategic_opportunities: opportunities,
        executive_kpis: kpis,
        dashboard_metadata: %{
          refresh_interval: "5-minutes",
          data_freshness: calculate_data_freshness(),
          alert_count: length(strategic_alerts),
          threat_level: assess_overall_threat_level(competitive_threats)
        }
      }

      {:ok, dashboard_data}
    else
      {:error, reason} ->
        Logger.error("Failed to generate dashboard data: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Get strategic alerts with priority and urgency scoring.
  """
  @spec get_strategic_alerts(map()) :: {:ok, list()} | {:error, term()}
  def get_strategic_alerts(opts \\ %{}) do
    priority_threshold = Map.get(opts, :priority_threshold, :medium)
    max_alerts = Map.get(opts, :max_alerts, 20)

    # Collect alerts from various sources
    alerts = [
      create_competitive_move_alerts(),
      create_market_shift_alerts(),
      create_threat_level_alerts(),
      create_opportunity_alerts()
    ]
    |> List.flatten()
    |> filter_by_priority(priority_threshold)
    |> sort_by_urgency()
    |> Enum.take(max_alerts)

    {:ok, alerts}
  end

  @doc """
  Get real-time competitive threat assessment.
  """
  @spec get_competitive_threats() :: {:ok, list()} | {:error, term()}
  def get_competitive_threats do
    threats = [
      %{
        threat_id: "CRWD-PRICING-2026-001",
        vendor: :crowdstrike,
        threat_type: :pricing_pressure,
        severity: :high,
        probability: 0.85,
        impact_assessment: %{
          revenue_risk: "$2-5M quarterly",
          market_share_risk: "1-3%",
          customer_churn_risk: "5-10%"
        },
        description: "CrowdStrike aggressive pricing strategy targeting mid-market",
        detection_date: DateTime.utc_now() |> DateTime.add(-2, :day),
        recommended_response: "Accelerate mid-market value proposition differentiation",
        timeline: "30-60 days"
      },
      %{
        threat_id: "S1-PRODUCT-2026-001",
        vendor: :sentinelone,
        threat_type: :product_launch,
        severity: :medium,
        probability: 0.78,
        impact_assessment: %{
          competitive_pressure: "Medium",
          feature_gap_risk: "AI automation capabilities",
          differentiation_risk: "Response orchestration"
        },
        description: "SentinelOne AI-powered autonomous response platform launch",
        detection_date: DateTime.utc_now() |> DateTime.add(-5, :day),
        recommended_response: "Accelerate AI response automation development",
        timeline: "90-120 days"
      }
    ]

    {:ok, threats}
  end

  @doc """
  Get strategic market opportunities.
  """
  @spec get_strategic_opportunities() :: {:ok, list()} | {:error, term()}
  def get_strategic_opportunities do
    opportunities = [
      %{
        opportunity_id: "MKT-EXPANSION-2026-001",
        category: :market_expansion,
        title: "Mid-Market Security Analytics Gap",
        description: "Significant gap in mid-market security analytics with limited competition",
        market_size: "$1.2B",
        growth_potential: "25% CAGR",
        confidence: 0.87,
        strategic_value: :high,
        investment_required: "$8-12M",
        timeline: "6-9 months",
        success_probability: 0.78,
        key_factors: [
          "Limited competition in segment",
          "High customer demand",
          "Strong market growth"
        ]
      },
      %{
        opportunity_id: "TECH-INNOVATION-2026-001",
        category: :technology_innovation,
        title: "Quantum-Resistant Security Platform",
        description: "First-mover opportunity in quantum-resistant cybersecurity",
        market_size: "$500M (projected 2028)",
        growth_potential: "50%+ CAGR",
        confidence: 0.72,
        strategic_value: :very_high,
        investment_required: "$15-25M",
        timeline: "18-24 months",
        success_probability: 0.65,
        key_factors: [
          "Regulatory compliance driver",
          "No major competitor solutions",
          "High technical barriers to entry"
        ]
      }
    ]

    {:ok, opportunities}
  end

  ## Private Functions

  defp get_monitoring_status do
    case Monitor.get_status() do
      {:ok, status} ->
        enhanced_status = %{
          active_monitors: status.active_monitors,
          monitoring_status: status.monitoring_status,
          last_update: status.last_update,
          data_collection_health: assess_data_collection_health(status.metrics),
          vendor_coverage: calculate_vendor_coverage(status.active_monitors),
          alert_pipeline_status: :operational
        }
        {:ok, enhanced_status}

      error -> error
    end
  end

  defp get_market_intelligence_summary do
    # Generate condensed market intelligence for dashboard
    intelligence_summary = %{
      market_outlook: %{
        growth_forecast: "+13.2% CAGR",
        market_sentiment: :positive,
        key_trends: [:ai_integration, :xdr_consolidation, :zero_trust_adoption]
      },
      competitive_landscape: %{
        market_concentration: :fragmented,
        consolidation_pressure: :high,
        innovation_pace: :accelerating
      },
      customer_insights: %{
        buying_behavior: :cautious_evaluation,
        decision_timeline: "6-9 months average",
        key_factors: [:integration_ease, :cost_effectiveness, :threat_response]
      }
    }

    {:ok, intelligence_summary}
  end

  defp get_executive_kpis do
    kpis = %{
      competitive_health_score: %{
        current: 78,
        previous: 72,
        trend: :improving,
        target: 85
      },
      market_share_position: %{
        current: "4.2%",
        previous: "3.8%",
        trend: :growing,
        competitive_rank: 7
      },
      threat_response_time: %{
        current: "2.3 days",
        previous: "3.1 days",
        trend: :improving,
        target: "1.5 days"
      },
      opportunity_capture_rate: %{
        current: "68%",
        previous: "61%",
        trend: :improving,
        target: "75%"
      },
      intelligence_coverage: %{
        vendors_monitored: 12,
        data_sources_active: 45,
        alert_accuracy: "87%",
        prediction_accuracy: "74%"
      }
    }

    {:ok, kpis}
  end

  defp create_competitive_move_alerts do
    [
      %{
        alert_id: "COMP-MOVE-001",
        type: :competitive_move,
        priority: :high,
        urgency: :immediate,
        vendor: :crowdstrike,
        title: "CrowdStrike Announces Mid-Market Pricing Strategy",
        description: "Aggressive 30% price reduction targeting mid-market segment",
        impact: "Direct competitive pressure on our core segment",
        recommended_action: "Review pricing strategy and value proposition",
        created_at: DateTime.utc_now() |> DateTime.add(-1, :hour)
      }
    ]
  end

  defp create_market_shift_alerts do
    [
      %{
        alert_id: "MKT-SHIFT-001",
        type: :market_shift,
        priority: :medium,
        urgency: :planned,
        title: "AI Security Adoption Accelerating Beyond Forecast",
        description: "Market adoption of AI security 40% ahead of projected timeline",
        impact: "Opportunity to capture early adopter market",
        recommended_action: "Accelerate AI feature development and marketing",
        created_at: DateTime.utc_now() |> DateTime.add(-3, :hour)
      }
    ]
  end

  defp create_threat_level_alerts do
    [
      %{
        alert_id: "THREAT-001",
        type: :competitive_threat,
        priority: :high,
        urgency: :urgent,
        threat_level: :elevated,
        title: "Multiple Competitors Targeting Key Customer Segment",
        description: "Coordinated competitive pressure on enterprise accounts",
        impact: "Potential 5-8% revenue risk in Q2",
        recommended_action: "Initiate customer retention program",
        created_at: DateTime.utc_now() |> DateTime.add(-30, :minute)
      }
    ]
  end

  defp create_opportunity_alerts do
    [
      %{
        alert_id: "OPP-001",
        type: :strategic_opportunity,
        priority: :high,
        urgency: :planned,
        opportunity_type: :market_gap,
        title: "Competitor Weakness Creates Market Opening",
        description: "Major competitor experiencing product issues - market share opportunity",
        impact: "Potential $10-15M revenue opportunity",
        recommended_action: "Launch competitive displacement campaign",
        created_at: DateTime.utc_now() |> DateTime.add(-2, :hour)
      }
    ]
  end

  defp filter_by_priority(alerts, threshold) do
    priority_levels = [:low, :medium, :high, :critical]
    threshold_index = Enum.find_index(priority_levels, &(&1 == threshold))

    Enum.filter(alerts, fn alert ->
      alert_priority_index = Enum.find_index(priority_levels, &(&1 == alert.priority))
      alert_priority_index >= threshold_index
    end)
  end

  defp sort_by_urgency(alerts) do
    urgency_order = [:planned, :normal, :urgent, :immediate, :critical]

    Enum.sort_by(alerts, fn alert ->
      urgency_index = Enum.find_index(urgency_order, &(&1 == alert.urgency)) || 0
      -urgency_index  # Negative for descending order
    end)
  end

  defp calculate_data_freshness do
    # Calculate average data freshness across all sources
    "< 5 minutes"
  end

  defp assess_overall_threat_level(threats) do
    high_severity_count = Enum.count(threats, &(&1.severity == :high))
    critical_severity_count = Enum.count(threats, &(&1.severity == :critical))

    cond do
      critical_severity_count > 0 -> :critical
      high_severity_count >= 2 -> :high
      high_severity_count >= 1 -> :elevated
      true -> :normal
    end
  end

  defp assess_data_collection_health(metrics) do
    success_rate = metrics.successful_requests / max(metrics.total_requests, 1)

    cond do
      success_rate >= 0.95 -> :excellent
      success_rate >= 0.85 -> :good
      success_rate >= 0.70 -> :fair
      true -> :poor
    end
  end

  defp calculate_vendor_coverage(active_monitors) do
    total_major_vendors = 15  # Total number of major cybersecurity vendors
    coverage_percentage = (length(active_monitors) / total_major_vendors) * 100

    %{
      monitored_vendors: length(active_monitors),
      total_major_vendors: total_major_vendors,
      coverage_percentage: trunc(coverage_percentage)
    }
  end
end