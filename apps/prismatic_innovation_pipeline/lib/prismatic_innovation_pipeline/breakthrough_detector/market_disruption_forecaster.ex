defmodule PrismaticInnovationPipeline.BreakthroughDetector.MarketDisruptionForecaster do
  @moduledoc """
  Market Disruption Forecasting

  Predicts disruptive innovation potential and forecasts market
  disruption timelines, impact magnitude, and target market
  vulnerability across technology domains.

  ## Capabilities

  - Market vulnerability assessment for disruption susceptibility
  - Disruption potential scoring from technology readiness signals
  - Disruption timeline forecasting with confidence intervals
  - Target market impact quantification
  - Market transcendence opportunity identification
  """

  @type state :: map()
  @type config :: map()
  @type params :: map()
  @type forecast_result :: map()

  @doc """
  Initialize the market disruption forecaster with configuration.

  Sets up market vulnerability models, disruption indicators,
  and forecasting parameters.
  """
  @spec initialize(config()) :: {:ok, state()}
  def initialize(config) do
    state = %{
      config: config,
      status: :active,
      forecast_count: 0,
      market_models: build_market_models(config),
      disruption_indicators: initialize_disruption_indicators(),
      vulnerability_assessments: %{},
      forecast_accuracy_history: [],
      last_forecast: DateTime.utc_now()
    }

    {:ok, state}
  end

  @doc """
  Forecast disruption opportunities based on detection parameters.

  Assesses market vulnerability, evaluates disruption potential
  from technology readiness indicators, and forecasts timeline
  and impact for each identified disruption opportunity.
  """
  @spec forecast_disruption_opportunities(state(), params()) :: {:ok, forecast_result()}
  def forecast_disruption_opportunities(state, params) do
    domains = Map.get(params, :detection_domains, [:ai_consciousness])
    sensitivity = Map.get(params, :market_disruption_sensitivity, 0.75)

    domain_opportunities = Enum.flat_map(domains, fn domain ->
      market = Map.get(state.market_models, domain, default_market())
      indicators = Map.get(state.disruption_indicators, domain, [])

      vulnerability = assess_market_vulnerability(market)
      active_indicators = Enum.filter(indicators, &(&1.signal_strength > sensitivity * 0.5))

      Enum.map(active_indicators, fn indicator ->
        disruption_potential = calculate_disruption_potential(indicator, vulnerability, market)
        transcendence_score = calculate_market_transcendence(disruption_potential, market)
        timeline = forecast_disruption_timeline(indicator, vulnerability)
        impact = estimate_market_impact(indicator, market, disruption_potential)

        %{
          target_markets: identify_target_markets(domain, indicator),
          disruption_potential: disruption_potential,
          market_transcendence_score: transcendence_score,
          timeline_months: timeline.months,
          timeline_confidence: timeline.confidence,
          description: "Market disruption: #{indicator.disruption_vector} in #{domain}",
          market_vulnerability: vulnerability,
          impact_assessment: impact,
          indicator_detail: indicator,
          entry_strategy: recommend_entry_strategy(disruption_potential, vulnerability)
        }
      end)
    end)

    filtered = Enum.filter(domain_opportunities, &(&1.disruption_potential > sensitivity * 0.6))
    ranked = Enum.sort_by(filtered, &(&1.disruption_potential * &1.market_transcendence_score), :desc)

    result = %{
      opportunities: ranked,
      total_indicators_evaluated: Enum.map(state.disruption_indicators, fn {_k, v} -> length(v) end) |> Enum.sum(),
      opportunities_above_threshold: length(ranked),
      forecast_timestamp: DateTime.utc_now(),
      sensitivity_used: sensitivity
    }

    {:ok, result}
  end

  # Private Functions

  defp build_market_models(config) do
    domains = Map.get(config, :detection_domains, [:ai_consciousness, :quantum_security, :autonomous_systems, :predictive_intelligence])

    Enum.reduce(domains, %{}, fn domain, acc ->
      Map.put(acc, domain, %{
        market_size: domain_market_size(domain),
        growth_rate: domain_growth_rate(domain),
        concentration: domain_concentration(domain),
        incumbent_strength: domain_incumbent_strength(domain),
        regulatory_barriers: domain_regulatory_barriers(domain),
        technology_readiness: domain_tech_readiness(domain),
        adoption_friction: domain_adoption_friction(domain)
      })
    end)
  end

  defp domain_market_size(domain) do
    case domain do
      :ai_consciousness -> 200_000_000_000
      :quantum_security -> 15_000_000_000
      :autonomous_systems -> 150_000_000_000
      :predictive_intelligence -> 80_000_000_000
      _ -> 50_000_000_000
    end
  end

  defp domain_growth_rate(domain) do
    case domain do
      :ai_consciousness -> 0.35
      :quantum_security -> 0.28
      :autonomous_systems -> 0.25
      :predictive_intelligence -> 0.22
      _ -> 0.15
    end
  end

  defp domain_concentration(domain) do
    case domain do
      :ai_consciousness -> 0.45
      :quantum_security -> 0.35
      :autonomous_systems -> 0.50
      :predictive_intelligence -> 0.40
      _ -> 0.50
    end
  end

  defp domain_incumbent_strength(domain) do
    case domain do
      :ai_consciousness -> 0.60
      :quantum_security -> 0.40
      :autonomous_systems -> 0.70
      :predictive_intelligence -> 0.55
      _ -> 0.50
    end
  end

  defp domain_regulatory_barriers(domain) do
    case domain do
      :ai_consciousness -> 0.55
      :quantum_security -> 0.30
      :autonomous_systems -> 0.75
      :predictive_intelligence -> 0.35
      _ -> 0.40
    end
  end

  defp domain_tech_readiness(domain) do
    case domain do
      :ai_consciousness -> 0.72
      :quantum_security -> 0.48
      :autonomous_systems -> 0.65
      :predictive_intelligence -> 0.78
      _ -> 0.55
    end
  end

  defp domain_adoption_friction(domain) do
    case domain do
      :ai_consciousness -> 0.65
      :quantum_security -> 0.55
      :autonomous_systems -> 0.70
      :predictive_intelligence -> 0.40
      _ -> 0.50
    end
  end

  defp default_market do
    %{market_size: 50_000_000_000, growth_rate: 0.15, concentration: 0.5, incumbent_strength: 0.5, regulatory_barriers: 0.4, technology_readiness: 0.5, adoption_friction: 0.5}
  end

  defp initialize_disruption_indicators do
    %{
      ai_consciousness: [
        %{disruption_vector: "Autonomous AI agents replacing knowledge workers", signal_strength: 0.88, technology_maturity: 0.72, market_demand: 0.90},
        %{disruption_vector: "Self-improving AI systems surpassing human researchers", signal_strength: 0.75, technology_maturity: 0.55, market_demand: 0.82},
        %{disruption_vector: "Consciousness-aware AI creating new interaction paradigms", signal_strength: 0.65, technology_maturity: 0.40, market_demand: 0.70}
      ],
      quantum_security: [
        %{disruption_vector: "Quantum computing breaking current encryption", signal_strength: 0.82, technology_maturity: 0.45, market_demand: 0.95},
        %{disruption_vector: "Quantum key distribution enabling unhackable communication", signal_strength: 0.70, technology_maturity: 0.38, market_demand: 0.85}
      ],
      autonomous_systems: [
        %{disruption_vector: "Fully autonomous vehicles disrupting transportation", signal_strength: 0.78, technology_maturity: 0.60, market_demand: 0.88},
        %{disruption_vector: "Autonomous industrial systems replacing manufacturing workforce", signal_strength: 0.82, technology_maturity: 0.55, market_demand: 0.80},
        %{disruption_vector: "Self-coordinating autonomous swarms for complex tasks", signal_strength: 0.68, technology_maturity: 0.42, market_demand: 0.72}
      ],
      predictive_intelligence: [
        %{disruption_vector: "Pre-emptive decision systems replacing reactive management", signal_strength: 0.85, technology_maturity: 0.70, market_demand: 0.92},
        %{disruption_vector: "Predictive healthcare transforming diagnosis and treatment", signal_strength: 0.80, technology_maturity: 0.65, market_demand: 0.90}
      ]
    }
  end

  defp assess_market_vulnerability(market) do
    disruption_openness = (1.0 - market.incumbent_strength) * 0.3 +
                          (1.0 - market.regulatory_barriers) * 0.2 +
                          market.growth_rate * 0.2 +
                          (1.0 - market.concentration) * 0.15 +
                          (1.0 - market.adoption_friction) * 0.15

    %{
      overall_vulnerability: disruption_openness,
      incumbent_weakness: 1.0 - market.incumbent_strength,
      regulatory_openness: 1.0 - market.regulatory_barriers,
      growth_opportunity: market.growth_rate,
      fragmentation_opportunity: 1.0 - market.concentration,
      adoption_readiness: 1.0 - market.adoption_friction
    }
  end

  defp calculate_disruption_potential(indicator, vulnerability, market) do
    signal_contribution = indicator.signal_strength * 0.30
    tech_contribution = indicator.technology_maturity * 0.25
    demand_contribution = indicator.market_demand * 0.20
    vulnerability_contribution = vulnerability.overall_vulnerability * 0.15
    readiness_contribution = market.technology_readiness * 0.10

    min(signal_contribution + tech_contribution + demand_contribution + vulnerability_contribution + readiness_contribution, 1.0)
  end

  defp calculate_market_transcendence(disruption_potential, market) do
    base = disruption_potential * 0.6
    growth_factor = market.growth_rate * 0.2
    readiness_factor = market.technology_readiness * 0.2
    min(base + growth_factor + readiness_factor, 1.0)
  end

  defp forecast_disruption_timeline(indicator, vulnerability) do
    base_months = 24
    tech_acceleration = indicator.technology_maturity * 12
    vulnerability_acceleration = vulnerability.overall_vulnerability * 6
    demand_acceleration = indicator.market_demand * 4

    months = max(round(base_months - tech_acceleration - vulnerability_acceleration - demand_acceleration + 12), 6)
    confidence = (indicator.signal_strength + indicator.technology_maturity + vulnerability.overall_vulnerability) / 3.0

    %{months: months, confidence: confidence}
  end

  defp estimate_market_impact(indicator, market, disruption_potential) do
    addressable_market = market.market_size * indicator.market_demand
    captured_value = addressable_market * disruption_potential * 0.3

    %{
      total_addressable_market: addressable_market,
      estimated_captured_value: round(captured_value),
      disruption_severity: classify_severity(disruption_potential),
      market_share_at_risk: disruption_potential * (1.0 - market.incumbent_strength) * 0.5
    }
  end

  defp classify_severity(potential) do
    cond do
      potential > 0.85 -> :transformative
      potential > 0.70 -> :major
      potential > 0.55 -> :significant
      true -> :moderate
    end
  end

  defp identify_target_markets(domain, _indicator) do
    case domain do
      :ai_consciousness -> [:enterprise_software, :research_services, :creative_industries, domain]
      :quantum_security -> [:financial_services, :government, :healthcare, domain]
      :autonomous_systems -> [:transportation, :manufacturing, :logistics, domain]
      :predictive_intelligence -> [:finance, :healthcare, :supply_chain, domain]
      _ -> [domain]
    end
  end

  defp recommend_entry_strategy(disruption_potential, vulnerability) do
    cond do
      disruption_potential > 0.8 and vulnerability.overall_vulnerability > 0.7 ->
        :blitzkrieg_market_entry
      disruption_potential > 0.7 ->
        :strategic_positioning
      vulnerability.overall_vulnerability > 0.6 ->
        :niche_disruption
      true ->
        :gradual_infiltration
    end
  end
end
