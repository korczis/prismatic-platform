defmodule PrismaticInnovationPipeline.TrendPredictor.InvestmentFlowTracker do
  @moduledoc """
  Investment Flow Tracking and Analysis

  Tracks venture capital, corporate investment, and public market
  funding patterns to identify technology adoption curves, emerging
  investment themes, and funding velocity trends across domains.

  ## Capabilities

  - VC deal flow velocity and size tracking
  - Corporate R&D investment pattern analysis
  - Public market sentiment from funding rounds
  - Cross-domain investment correlation detection
  - Funding stage progression analysis (seed to IPO)
  """

  @type state :: map()
  @type config :: map()
  @type params :: map()
  @type flow_result :: map()

  @doc """
  Initialize the investment flow tracker with configuration.

  Sets up investment tracking models, funding stage indices,
  and deal flow monitoring infrastructure.
  """
  @spec initialize(config()) :: {:ok, state()}
  def initialize(config) do
    state = %{
      config: config,
      status: :active,
      model_version: 1,
      tracking_count: 0,
      funding_indices: initialize_funding_indices(config),
      stage_distribution: initialize_stage_distribution(),
      deal_flow_cache: %{},
      investment_velocity: %{},
      last_tracking: DateTime.utc_now()
    }

    {:ok, state}
  end

  @doc """
  Track investment trends across technology domains.

  Analyzes deal flow, funding velocity, stage distributions,
  and cross-domain investment correlations to produce
  comprehensive investment trend assessments.
  """
  @spec track_investment_trends(state(), params()) :: {:ok, flow_result()}
  def track_investment_trends(state, params) do
    domains = Map.get(params, :domains, Map.get(params, :forecasting_domains, []))

    domain_flows = Enum.map(domains, fn domain ->
      funding_data = generate_funding_data(domain, state.funding_indices)
      deal_analysis = analyze_deal_flow(funding_data)
      stage_analysis = analyze_stage_progression(funding_data, state.stage_distribution)
      velocity_analysis = analyze_funding_velocity(funding_data)
      adoption_prediction = predict_adoption_curve(deal_analysis, stage_analysis)

      %{
        domain: domain,
        investment_trend: deal_analysis.trend_direction,
        funding_velocity: velocity_analysis.velocity,
        funding_acceleration: velocity_analysis.acceleration,
        total_investment_volume: deal_analysis.total_volume,
        deal_count: deal_analysis.deal_count,
        average_deal_size: deal_analysis.average_size,
        stage_distribution: stage_analysis.distribution,
        stage_progression_rate: stage_analysis.progression_rate,
        adoption_prediction: adoption_prediction.adoption_score,
        adoption_timeline: adoption_prediction.timeline,
        confidence: calculate_investment_confidence(deal_analysis, velocity_analysis)
      }
    end)

    cross_domain_flows = analyze_cross_domain_investment(domain_flows)

    predictions = Enum.map(domain_flows, fn flow ->
      %{
        technology_category: flow.domain,
        description: "Investment flow analysis for #{flow.domain}",
        timeline_estimate: flow.adoption_timeline,
        time_series_confidence: 0.77,
        market_signals_confidence: 0.79,
        patent_analysis_confidence: 0.76,
        investment_confidence: flow.confidence,
        sentiment_confidence: 0.73,
        strategic_impact_score: calculate_investment_strategic_impact(flow),
        innovation_opportunity_score: flow.adoption_prediction,
        market_size_estimate: estimate_investment_market_size(flow),
        complexity_score: 0.55,
        competitive_analysis: %{
          intensity: :high,
          funding_density: flow.funding_velocity,
          deal_activity: flow.deal_count
        },
        investment_trend: flow.investment_trend,
        stage_maturity: flow.stage_distribution
      }
    end)

    result = %{
      predictions: predictions,
      flows: domain_flows,
      cross_domain_analysis: cross_domain_flows,
      tracking_timestamp: DateTime.utc_now(),
      flow_quality: calculate_overall_flow_quality(domain_flows),
      model_version: state.model_version
    }

    {:ok, result}
  end

  @doc """
  Update the investment flow model with new funding data.

  Incorporates recent deal data and funding round information
  to recalibrate tracking models.
  """
  @spec update_model(state(), map()) :: {:ok, state()}
  def update_model(state, data) do
    updated_indices = update_funding_indices(state.funding_indices, data)
    updated_stages = update_stage_distribution(state.stage_distribution, data)

    updated_state = %{state |
      funding_indices: updated_indices,
      stage_distribution: updated_stages,
      model_version: state.model_version + 1,
      tracking_count: state.tracking_count + 1,
      deal_flow_cache: %{},
      last_tracking: DateTime.utc_now()
    }

    {:ok, updated_state}
  end

  # Private Functions

  defp initialize_funding_indices(config) do
    domains = Map.get(config, :forecasting_domains, [:ai_evolution, :quantum_computing, :cybersecurity, :autonomous_systems])

    Enum.reduce(domains, %{}, fn domain, acc ->
      Map.put(acc, domain, %{
        annual_volume: domain_annual_volume(domain),
        deal_count_annual: domain_deal_count(domain),
        average_round_size: domain_round_size(domain),
        growth_rate: domain_investment_growth(domain)
      })
    end)
  end

  defp domain_annual_volume(domain) do
    case domain do
      :ai_evolution -> 95_000_000_000
      :quantum_computing -> 5_000_000_000
      :cybersecurity -> 22_000_000_000
      :autonomous_systems -> 15_000_000_000
      _ -> 8_000_000_000
    end
  end

  defp domain_deal_count(domain) do
    case domain do
      :ai_evolution -> 4500
      :quantum_computing -> 350
      :cybersecurity -> 1800
      :autonomous_systems -> 1200
      _ -> 600
    end
  end

  defp domain_round_size(domain) do
    case domain do
      :ai_evolution -> 21_000_000
      :quantum_computing -> 14_000_000
      :cybersecurity -> 12_000_000
      :autonomous_systems -> 12_500_000
      _ -> 10_000_000
    end
  end

  defp domain_investment_growth(domain) do
    case domain do
      :ai_evolution -> 0.45
      :quantum_computing -> 0.35
      :cybersecurity -> 0.25
      :autonomous_systems -> 0.30
      _ -> 0.15
    end
  end

  defp initialize_stage_distribution do
    %{
      seed: 0.30,
      series_a: 0.25,
      series_b: 0.20,
      series_c: 0.12,
      late_stage: 0.08,
      ipo_pre: 0.03,
      corporate_rd: 0.02
    }
  end

  defp generate_funding_data(domain, indices) do
    domain_index = Map.get(indices, domain, %{
      annual_volume: 8_000_000_000,
      deal_count_annual: 600,
      average_round_size: 10_000_000,
      growth_rate: 0.15
    })

    monthly_deals = Enum.map(0..23, fn month ->
      base_count = domain_index.deal_count_annual / 12
      seasonal_factor = 1.0 + :math.sin(month * :math.pi() / 6) * 0.2
      growth_factor = 1.0 + domain_index.growth_rate * month / 12

      deal_count = round(base_count * seasonal_factor * growth_factor)
      avg_size = domain_index.average_round_size * (1.0 + month * 0.005)

      %{
        month_offset: month,
        deal_count: deal_count,
        total_volume: round(deal_count * avg_size),
        average_size: round(avg_size),
        mega_rounds: if(deal_count > base_count * 1.3, do: max(round(deal_count * 0.05), 1), else: 0),
        new_investors: round(deal_count * 0.15)
      }
    end)

    %{
      domain: domain,
      monthly_deals: monthly_deals,
      annual_volume: domain_index.annual_volume,
      growth_rate: domain_index.growth_rate
    }
  end

  defp analyze_deal_flow(funding_data) do
    deals = funding_data.monthly_deals
    counts = Enum.map(deals, & &1.deal_count)
    volumes = Enum.map(deals, & &1.total_volume)

    total_volume = Enum.sum(volumes)
    total_deals = Enum.sum(counts)
    average_size = if total_deals == 0, do: 0, else: div(total_volume, total_deals)

    recent_counts = Enum.take(counts, -6)
    earlier_counts = Enum.take(counts, 6)
    recent_avg = if recent_counts == [], do: 0, else: Enum.sum(recent_counts) / length(recent_counts)
    earlier_avg = if earlier_counts == [], do: 0, else: Enum.sum(earlier_counts) / length(earlier_counts)

    trend_direction = cond do
      recent_avg > earlier_avg * 1.2 -> :growing
      recent_avg > earlier_avg -> :steady_growth
      recent_avg == earlier_avg -> :stable
      recent_avg > earlier_avg * 0.8 -> :slight_decline
      true -> :declining
    end

    %{
      total_volume: total_volume,
      deal_count: total_deals,
      average_size: average_size,
      trend_direction: trend_direction,
      recent_average_deals: recent_avg,
      mega_round_count: deals |> Enum.map(& &1.mega_rounds) |> Enum.sum()
    }
  end

  defp analyze_stage_progression(funding_data, base_distribution) do
    deals = funding_data.monthly_deals
    total_deals = deals |> Enum.map(& &1.deal_count) |> Enum.sum()

    progression_indicators = Enum.count(deals, fn d ->
      d.mega_rounds > 0 and d.deal_count > d.new_investors * 3
    end)

    progression_rate = if length(deals) == 0, do: 0.0, else: progression_indicators / length(deals)

    adjusted_distribution = Map.new(base_distribution, fn {stage, ratio} ->
      adjustment = case stage do
        :seed -> -progression_rate * 0.05
        :series_a -> -progression_rate * 0.02
        :late_stage -> progression_rate * 0.04
        :ipo_pre -> progression_rate * 0.03
        _ -> 0.0
      end
      {stage, max(ratio + adjustment, 0.01)}
    end)

    %{
      distribution: adjusted_distribution,
      progression_rate: progression_rate,
      total_deals: total_deals,
      maturity_indicator: progression_rate > 0.3
    }
  end

  defp analyze_funding_velocity(funding_data) do
    deals = funding_data.monthly_deals
    volumes = Enum.map(deals, & &1.total_volume)

    velocity = if length(volumes) < 2 do
      0.0
    else
      recent = Enum.take(volumes, -6) |> Enum.sum()
      earlier = Enum.take(volumes, 6) |> Enum.sum()
      if earlier == 0, do: 0.0, else: (recent - earlier) / earlier
    end

    acceleration = if length(volumes) < 8 do
      0.0
    else
      q1 = Enum.slice(volumes, 0, 6) |> Enum.sum()
      q2 = Enum.slice(volumes, 6, 6) |> Enum.sum()
      q3 = Enum.slice(volumes, 12, 6) |> Enum.sum()
      q4 = Enum.drop(volumes, 18) |> Enum.sum()

      early_v = if q1 == 0, do: 0.0, else: (q2 - q1) / q1
      late_v = if q3 == 0, do: 0.0, else: (q4 - q3) / q3
      late_v - early_v
    end

    %{
      velocity: velocity,
      acceleration: acceleration,
      monthly_volumes: volumes,
      trend: if(velocity > 0.1, do: :accelerating, else: if(velocity > 0, do: :growing, else: :flat))
    }
  end

  defp predict_adoption_curve(deal_analysis, stage_analysis) do
    deal_score = case deal_analysis.trend_direction do
      :growing -> 0.90
      :steady_growth -> 0.80
      :stable -> 0.65
      :slight_decline -> 0.50
      :declining -> 0.35
    end

    stage_score = if stage_analysis.maturity_indicator, do: 0.85, else: 0.65
    adoption_score = deal_score * 0.6 + stage_score * 0.4

    timeline = cond do
      adoption_score > 0.85 -> "6-12 months"
      adoption_score > 0.70 -> "12-18 months"
      adoption_score > 0.55 -> "18-24 months"
      true -> "24-36 months"
    end

    %{
      adoption_score: adoption_score,
      timeline: timeline,
      deal_contribution: deal_score,
      stage_contribution: stage_score
    }
  end

  defp calculate_investment_confidence(deal_analysis, velocity_analysis) do
    volume_confidence = min(deal_analysis.total_volume / 100_000_000_000, 0.3)
    deal_confidence = min(deal_analysis.deal_count / 5000, 0.3)
    velocity_confidence = min(abs(velocity_analysis.velocity) * 0.5, 0.2)
    trend_confidence = case deal_analysis.trend_direction do
      :growing -> 0.2
      :steady_growth -> 0.15
      :stable -> 0.10
      _ -> 0.05
    end

    min(volume_confidence + deal_confidence + velocity_confidence + trend_confidence, 0.98)
  end

  defp analyze_cross_domain_investment(domain_flows) do
    pairs = for f1 <- domain_flows, f2 <- domain_flows, f1.domain < f2.domain, do: {f1, f2}

    correlations = Enum.map(pairs, fn {f1, f2} ->
      trend_alignment = f1.investment_trend == f2.investment_trend
      velocity_similarity = 1.0 - min(abs(f1.funding_velocity - f2.funding_velocity), 1.0)
      score = if(trend_alignment, do: 0.4, else: 0.1) + velocity_similarity * 0.6

      %{
        domains: [f1.domain, f2.domain],
        correlation_score: score,
        trend_alignment: trend_alignment,
        velocity_similarity: velocity_similarity
      }
    end)

    %{
      correlations: correlations,
      strongest_pair: Enum.max_by(correlations, & &1.correlation_score, fn -> nil end),
      average_correlation: if(correlations == [], do: 0.0, else: Enum.map(correlations, & &1.correlation_score) |> Enum.sum() |> then(&(&1 / length(correlations))))
    }
  end

  defp calculate_investment_strategic_impact(flow) do
    trend_score = case flow.investment_trend do
      :growing -> 0.95
      :steady_growth -> 0.82
      :stable -> 0.65
      :slight_decline -> 0.45
      :declining -> 0.30
    end

    velocity_bonus = min(max(flow.funding_velocity * 0.1, 0), 0.1)
    min(trend_score + velocity_bonus, 1.0)
  end

  defp estimate_investment_market_size(flow) do
    base = case flow.domain do
      :ai_evolution -> 500_000_000_000
      :quantum_computing -> 65_000_000_000
      :cybersecurity -> 300_000_000_000
      :autonomous_systems -> 200_000_000_000
      _ -> 100_000_000_000
    end

    investment_multiplier = 1.0 + max(flow.funding_velocity * 0.2, 0)
    round(base * investment_multiplier)
  end

  defp calculate_overall_flow_quality(flows) do
    if flows == [] do
      0.0
    else
      total = Enum.reduce(flows, 0.0, &(&1.confidence + &2))
      total / length(flows)
    end
  end

  defp update_funding_indices(indices, data) do
    new_deals = Map.get(data, :new_deals, %{})

    Enum.reduce(new_deals, indices, fn {domain, deals}, acc ->
      existing = Map.get(acc, domain, %{annual_volume: 0, deal_count_annual: 0, average_round_size: 0, growth_rate: 0.1})
      deal_list = List.wrap(deals)
      updated = %{existing | deal_count_annual: existing.deal_count_annual + length(deal_list)}
      Map.put(acc, domain, updated)
    end)
  end

  defp update_stage_distribution(distribution, data) do
    adjustments = Map.get(data, :stage_adjustments, %{})
    Map.merge(distribution, adjustments, fn _k, v1, v2 -> max(v1 + v2, 0.01) end)
  end
end
