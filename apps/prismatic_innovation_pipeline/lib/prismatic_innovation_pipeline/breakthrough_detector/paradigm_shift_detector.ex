defmodule PrismaticInnovationPipeline.BreakthroughDetector.ParadigmShiftDetector do
  @moduledoc """
  Paradigm Shift Detection for Industry Disruption

  Identifies fundamental paradigm disruptions that challenge existing
  assumptions and create opportunities for industry redefinition by
  analyzing assumption vulnerability, disruption probability, and
  affected domain scope.

  ## Capabilities

  - Current paradigm assumption mapping and vulnerability scoring
  - Disruption probability estimation from multiple signals
  - Affected domain cascade analysis
  - Paradigm transcendence level quantification
  - Historical paradigm shift pattern matching
  """

  @type state :: map()
  @type config :: map()
  @type params :: map()
  @type detection_result :: map()

  @doc """
  Initialize the paradigm shift detector with configuration.

  Sets up paradigm models, assumption vulnerability assessments,
  and disruption detection thresholds.
  """
  @spec initialize(config()) :: {:ok, state()}
  def initialize(config) do
    state = %{
      config: config,
      status: :active,
      detection_count: 0,
      paradigm_models: build_paradigm_models(config),
      assumption_vulnerabilities: assess_assumption_vulnerabilities(),
      historical_patterns: load_historical_patterns(),
      detection_threshold: Map.get(config, :paradigm_shift_sensitivity, 0.85),
      last_detection: DateTime.utc_now()
    }

    {:ok, state}
  end

  @doc """
  Detect paradigm disruptions based on detection parameters.

  Analyzes current paradigm assumptions, identifies vulnerability
  points, estimates disruption probabilities, and maps cascading
  effects across affected domains.
  """
  @spec detect_paradigm_disruptions(state(), params()) :: {:ok, detection_result()}
  def detect_paradigm_disruptions(state, params) do
    domains = Map.get(params, :detection_domains, [:ai_consciousness])
    sensitivity = Map.get(params, :paradigm_shift_sensitivity, state.detection_threshold)

    domain_disruptions = Enum.flat_map(domains, fn domain ->
      paradigm = Map.get(state.paradigm_models, domain, default_paradigm())
      vulnerabilities = Map.get(state.assumption_vulnerabilities, domain, [])
      historical = Map.get(state.historical_patterns, domain, [])

      active_vulnerabilities = Enum.filter(vulnerabilities, &(&1.vulnerability_score > sensitivity * 0.5))

      Enum.map(active_vulnerabilities, fn vulnerability ->
        disruption_probability = calculate_disruption_probability(vulnerability, paradigm, historical)
        affected_domains = identify_affected_domains(domain, vulnerability, domains)
        transcendence_level = calculate_paradigm_transcendence(disruption_probability, vulnerability, paradigm)
        cascade_impact = analyze_cascade_impact(affected_domains, vulnerability)

        %{
          domain: domain,
          disruption_probability: disruption_probability,
          paradigm_transcendence_level: transcendence_level,
          affected_domains: affected_domains,
          description: "Paradigm disruption: #{vulnerability.assumption} challenged by #{vulnerability.challenger}",
          timeline_months: estimate_disruption_timeline(disruption_probability, paradigm.maturity),
          vulnerability: vulnerability,
          cascade_impact: cascade_impact,
          historical_similarity: match_historical_patterns(vulnerability, historical),
          disruption_type: classify_disruption(vulnerability, disruption_probability)
        }
      end)
    end)

    filtered_disruptions = Enum.filter(domain_disruptions, &(&1.disruption_probability > sensitivity * 0.6))
    ranked_disruptions = Enum.sort_by(filtered_disruptions, &(&1.disruption_probability), :desc)

    result = %{
      disruptions: ranked_disruptions,
      total_vulnerabilities_scanned: Enum.map(state.assumption_vulnerabilities, fn {_k, v} -> length(v) end) |> Enum.sum(),
      disruptions_above_threshold: length(ranked_disruptions),
      detection_timestamp: DateTime.utc_now(),
      sensitivity_used: sensitivity
    }

    {:ok, result}
  end

  # Private Functions

  defp build_paradigm_models(config) do
    domains = Map.get(config, :detection_domains, [:ai_consciousness, :quantum_security, :autonomous_systems, :predictive_intelligence])

    Enum.reduce(domains, %{}, fn domain, acc ->
      Map.put(acc, domain, %{
        core_assumptions: domain_assumptions(domain),
        maturity: domain_paradigm_maturity(domain),
        stability: domain_paradigm_stability(domain),
        disruption_susceptibility: domain_susceptibility(domain),
        evolution_rate: domain_evolution_rate(domain)
      })
    end)
  end

  defp domain_assumptions(domain) do
    case domain do
      :ai_consciousness ->
        ["AI requires explicit programming", "Consciousness is uniquely biological",
         "General AI is decades away", "AI systems cannot self-improve recursively"]
      :quantum_security ->
        ["Current encryption is sufficient", "Quantum computers are years from practical use",
         "Post-quantum cryptography is premature", "Key distribution is inherently limited"]
      :autonomous_systems ->
        ["Human oversight is always required", "Full autonomy is too risky",
         "Edge cases prevent deployment", "Liability frameworks are insufficient"]
      :predictive_intelligence ->
        ["Prediction accuracy has natural limits", "Black swan events are unpredictable",
         "Human intuition outperforms models", "Data quality caps insight quality"]
      _ ->
        ["Current approaches are adequate", "Incremental improvement is sufficient"]
    end
  end

  defp domain_paradigm_maturity(domain) do
    case domain do
      :ai_consciousness -> 0.45
      :quantum_security -> 0.35
      :autonomous_systems -> 0.55
      :predictive_intelligence -> 0.65
      _ -> 0.50
    end
  end

  defp domain_paradigm_stability(domain) do
    case domain do
      :ai_consciousness -> 0.30
      :quantum_security -> 0.55
      :autonomous_systems -> 0.50
      :predictive_intelligence -> 0.60
      _ -> 0.50
    end
  end

  defp domain_susceptibility(domain) do
    case domain do
      :ai_consciousness -> 0.92
      :quantum_security -> 0.78
      :autonomous_systems -> 0.75
      :predictive_intelligence -> 0.68
      _ -> 0.60
    end
  end

  defp domain_evolution_rate(domain) do
    case domain do
      :ai_consciousness -> 0.88
      :quantum_security -> 0.65
      :autonomous_systems -> 0.72
      :predictive_intelligence -> 0.70
      _ -> 0.50
    end
  end

  defp default_paradigm do
    %{
      core_assumptions: ["Current approach is optimal"],
      maturity: 0.5,
      stability: 0.5,
      disruption_susceptibility: 0.5,
      evolution_rate: 0.5
    }
  end

  defp assess_assumption_vulnerabilities do
    %{
      ai_consciousness: [
        %{assumption: "AI requires explicit programming", challenger: "Self-supervised learning breakthroughs", vulnerability_score: 0.88, evidence_strength: 0.82},
        %{assumption: "Consciousness is uniquely biological", challenger: "Emergent behavior in large language models", vulnerability_score: 0.75, evidence_strength: 0.68},
        %{assumption: "General AI is decades away", challenger: "Rapid capability scaling with compute", vulnerability_score: 0.82, evidence_strength: 0.78},
        %{assumption: "AI cannot self-improve", challenger: "Recursive self-improvement demonstrations", vulnerability_score: 0.70, evidence_strength: 0.60}
      ],
      quantum_security: [
        %{assumption: "Current encryption is sufficient", challenger: "Quantum computing scaling progress", vulnerability_score: 0.80, evidence_strength: 0.75},
        %{assumption: "Quantum computers far from practical", challenger: "Error correction breakthroughs", vulnerability_score: 0.72, evidence_strength: 0.65},
        %{assumption: "Post-quantum crypto premature", challenger: "NIST standardization acceleration", vulnerability_score: 0.85, evidence_strength: 0.88}
      ],
      autonomous_systems: [
        %{assumption: "Human oversight always required", challenger: "Proven autonomous reliability", vulnerability_score: 0.78, evidence_strength: 0.72},
        %{assumption: "Full autonomy too risky", challenger: "Safety verification advances", vulnerability_score: 0.73, evidence_strength: 0.68},
        %{assumption: "Edge cases prevent deployment", challenger: "Simulation-based edge case coverage", vulnerability_score: 0.68, evidence_strength: 0.62}
      ],
      predictive_intelligence: [
        %{assumption: "Prediction accuracy has limits", challenger: "Multi-modal ensemble methods", vulnerability_score: 0.72, evidence_strength: 0.70},
        %{assumption: "Black swans unpredictable", challenger: "Precursor signal detection", vulnerability_score: 0.65, evidence_strength: 0.55},
        %{assumption: "Human intuition superior", challenger: "AI outperforming domain experts", vulnerability_score: 0.82, evidence_strength: 0.80}
      ]
    }
  end

  defp load_historical_patterns do
    %{
      ai_consciousness: [
        %{pattern: :capability_explosion, precedent: "deep learning revolution 2012", recurrence_likelihood: 0.85},
        %{pattern: :paradigm_collapse, precedent: "symbolic AI winter", recurrence_likelihood: 0.25}
      ],
      quantum_security: [
        %{pattern: :technology_surprise, precedent: "RSA cryptanalysis advances", recurrence_likelihood: 0.70},
        %{pattern: :standardization_catalyst, precedent: "TLS adoption acceleration", recurrence_likelihood: 0.80}
      ],
      autonomous_systems: [
        %{pattern: :regulation_driven, precedent: "autonomous vehicle legislation", recurrence_likelihood: 0.75},
        %{pattern: :safety_breakthrough, precedent: "aviation autopilot acceptance", recurrence_likelihood: 0.65}
      ],
      predictive_intelligence: [
        %{pattern: :data_scale_shift, precedent: "big data analytics revolution", recurrence_likelihood: 0.80},
        %{pattern: :methodology_leap, precedent: "transformer architecture breakthrough", recurrence_likelihood: 0.72}
      ]
    }
  end

  defp calculate_disruption_probability(vulnerability, paradigm, historical) do
    vulnerability_contribution = vulnerability.vulnerability_score * 0.35
    evidence_contribution = vulnerability.evidence_strength * 0.25
    susceptibility_contribution = paradigm.disruption_susceptibility * 0.20

    historical_contribution = if historical == [] do
      0.0
    else
      avg_likelihood = historical |> Enum.map(& &1.recurrence_likelihood) |> Enum.sum() |> then(&(&1 / length(historical)))
      avg_likelihood * 0.20
    end

    stability_modifier = (1.0 - paradigm.stability) * 0.1
    raw = vulnerability_contribution + evidence_contribution + susceptibility_contribution + historical_contribution + stability_modifier
    min(max(raw, 0.0), 1.0)
  end

  defp identify_affected_domains(source_domain, vulnerability, all_domains) do
    primary = [source_domain]

    secondary = Enum.filter(all_domains -- [source_domain], fn domain ->
      cross_domain_impact(source_domain, domain, vulnerability) > 0.4
    end)

    Enum.uniq(primary ++ secondary)
  end

  defp cross_domain_impact(source, target, vulnerability) do
    base_coupling = domain_coupling(source, target)
    vulnerability_spillover = vulnerability.vulnerability_score * 0.3
    base_coupling + vulnerability_spillover
  end

  defp domain_coupling(d1, d2) do
    coupling_map = %{
      {:ai_consciousness, :predictive_intelligence} => 0.8,
      {:ai_consciousness, :autonomous_systems} => 0.75,
      {:ai_consciousness, :quantum_security} => 0.5,
      {:quantum_security, :autonomous_systems} => 0.4,
      {:quantum_security, :predictive_intelligence} => 0.45,
      {:autonomous_systems, :predictive_intelligence} => 0.65
    }

    key = if d1 < d2, do: {d1, d2}, else: {d2, d1}
    Map.get(coupling_map, key, 0.3)
  end

  defp calculate_paradigm_transcendence(disruption_probability, vulnerability, paradigm) do
    base = disruption_probability * 0.5
    evidence_factor = vulnerability.evidence_strength * 0.25
    evolution_factor = paradigm.evolution_rate * 0.25
    min(base + evidence_factor + evolution_factor, 1.0)
  end

  defp analyze_cascade_impact(affected_domains, vulnerability) do
    domain_count = length(affected_domains)
    cascade_depth = min(domain_count - 1, 3)
    cascade_intensity = vulnerability.vulnerability_score * domain_count * 0.15

    %{
      affected_domain_count: domain_count,
      cascade_depth: cascade_depth,
      cascade_intensity: min(cascade_intensity, 1.0),
      systemic_risk: if(domain_count >= 3, do: :high, else: :moderate)
    }
  end

  defp match_historical_patterns(vulnerability, historical) do
    if historical == [] do
      0.0
    else
      best_match = Enum.max_by(historical, fn pattern ->
        pattern.recurrence_likelihood * vulnerability.evidence_strength
      end)
      best_match.recurrence_likelihood * vulnerability.evidence_strength
    end
  end

  defp classify_disruption(vulnerability, probability) do
    cond do
      probability > 0.85 and vulnerability.evidence_strength > 0.8 -> :imminent_paradigm_shift
      probability > 0.70 -> :high_probability_disruption
      probability > 0.55 -> :emerging_disruption
      true -> :potential_disruption
    end
  end

  defp estimate_disruption_timeline(probability, maturity) do
    base_months = 24
    probability_acceleration = (1.0 - probability) * 18
    maturity_factor = maturity * 6
    max(round(base_months - probability_acceleration * 0.5 + maturity_factor), 6)
  end
end
