defmodule PrismaticInnovationPipeline.BreakthroughDetector.ConvergenceAnalyzer do
  @moduledoc """
  Multi-Technology Convergence Analysis

  Detects convergence opportunities across multiple technology domains
  by analyzing capability overlaps, shared advancement trajectories,
  and synergy potential between emerging technologies.

  ## Capabilities

  - Pairwise domain convergence scoring
  - Multi-domain fusion opportunity identification
  - Convergence timeline estimation
  - Synergy strength quantification
  - Transcendence contribution assessment
  """

  @type state :: map()
  @type config :: map()
  @type params :: map()
  @type convergence_result :: map()

  @doc """
  Initialize the convergence analyzer with configuration.

  Sets up convergence detection models, domain interaction matrices,
  and synergy assessment parameters.
  """
  @spec initialize(config()) :: {:ok, state()}
  def initialize(config) do
    state = %{
      config: config,
      status: :active,
      analysis_count: 0,
      domain_interaction_matrix: build_interaction_matrix(config),
      synergy_profiles: build_synergy_profiles(),
      convergence_history: [],
      last_analysis: DateTime.utc_now()
    }

    {:ok, state}
  end

  @doc """
  Analyze convergence opportunities across technology domains.

  Evaluates pairwise and multi-domain convergence potential,
  estimates synergy strength, and identifies breakthrough
  fusion opportunities with transcendence contribution scores.
  """
  @spec analyze_convergence_opportunities(state(), params()) :: {:ok, convergence_result()}
  def analyze_convergence_opportunities(state, params) do
    domains = Map.get(params, :detection_domains, [:ai_consciousness, :quantum_security, :autonomous_systems, :predictive_intelligence])

    pairwise_opportunities = generate_pairwise_opportunities(domains, state.domain_interaction_matrix, state.synergy_profiles)
    multi_domain_opportunities = detect_multi_domain_convergence(pairwise_opportunities, domains)
    all_opportunities = pairwise_opportunities ++ multi_domain_opportunities

    timeline_assessment = assess_convergence_timelines(all_opportunities)
    transcendence_contribution = calculate_transcendence_contributions(all_opportunities)

    enriched_opportunities = Enum.map(all_opportunities, fn opp ->
      timeline = Map.get(timeline_assessment, opportunity_key(opp), %{months: 18, confidence: 0.75})
      trans_contrib = Map.get(transcendence_contribution, opportunity_key(opp), 0.7)

      Map.merge(opp, %{
        convergence_timeline: timeline,
        transcendence_contribution: trans_contrib,
        maturity_level: assess_maturity(opp)
      })
    end)

    overall_strength = calculate_convergence_strength(enriched_opportunities)

    result = %{
      opportunities: enriched_opportunities,
      convergence_strength: overall_strength,
      pairwise_count: length(pairwise_opportunities),
      multi_domain_count: length(multi_domain_opportunities),
      timeline_summary: summarize_timelines(timeline_assessment),
      transcendence_potential: calculate_overall_transcendence(transcendence_contribution),
      analysis_timestamp: DateTime.utc_now()
    }

    {:ok, result}
  end

  # Private Functions

  defp build_interaction_matrix(config) do
    domains = Map.get(config, :detection_domains, [:ai_consciousness, :quantum_security, :autonomous_systems, :predictive_intelligence])

    interaction_strengths = %{
      {:ai_consciousness, :quantum_security} => 0.78,
      {:ai_consciousness, :autonomous_systems} => 0.92,
      {:ai_consciousness, :predictive_intelligence} => 0.95,
      {:quantum_security, :autonomous_systems} => 0.65,
      {:quantum_security, :predictive_intelligence} => 0.72,
      {:autonomous_systems, :predictive_intelligence} => 0.88
    }

    Enum.reduce(domains, %{}, fn domain, acc ->
      other_domains = domains -- [domain]
      domain_interactions = Enum.reduce(other_domains, %{}, fn other, inner_acc ->
        key = if domain < other, do: {domain, other}, else: {other, domain}
        strength = Map.get(interaction_strengths, key, 0.5 + :rand.uniform() * 0.3)
        Map.put(inner_acc, other, strength)
      end)
      Map.put(acc, domain, domain_interactions)
    end)
  end

  defp build_synergy_profiles do
    %{
      ai_consciousness: %{
        capability_breadth: 0.95,
        integration_flexibility: 0.88,
        acceleration_potential: 0.92,
        research_maturity: 0.70
      },
      quantum_security: %{
        capability_breadth: 0.65,
        integration_flexibility: 0.55,
        acceleration_potential: 0.85,
        research_maturity: 0.45
      },
      autonomous_systems: %{
        capability_breadth: 0.80,
        integration_flexibility: 0.75,
        acceleration_potential: 0.82,
        research_maturity: 0.65
      },
      predictive_intelligence: %{
        capability_breadth: 0.85,
        integration_flexibility: 0.82,
        acceleration_potential: 0.78,
        research_maturity: 0.75
      }
    }
  end

  defp generate_pairwise_opportunities(domains, interaction_matrix, synergy_profiles) do
    pairs = for d1 <- domains, d2 <- domains, d1 < d2, do: {d1, d2}

    Enum.map(pairs, fn {d1, d2} ->
      interaction_strength = get_interaction_strength(interaction_matrix, d1, d2)
      profile_1 = Map.get(synergy_profiles, d1, default_profile())
      profile_2 = Map.get(synergy_profiles, d2, default_profile())

      synergy_score = calculate_synergy(profile_1, profile_2, interaction_strength)
      convergence_strength = interaction_strength * 0.6 + synergy_score * 0.4

      %{
        converging_domains: [d1, d2],
        convergence_strength: convergence_strength,
        interaction_strength: interaction_strength,
        synergy_score: synergy_score,
        capability_overlap: calculate_capability_overlap(profile_1, profile_2),
        description: "Convergence between #{d1} and #{d2}: synergy #{Float.round(synergy_score, 2)}"
      }
    end)
  end

  defp get_interaction_strength(matrix, d1, d2) do
    case Map.get(matrix, d1) do
      nil -> 0.5
      domain_map -> Map.get(domain_map, d2, 0.5)
    end
  end

  defp default_profile do
    %{capability_breadth: 0.5, integration_flexibility: 0.5, acceleration_potential: 0.5, research_maturity: 0.5}
  end

  defp calculate_synergy(profile_1, profile_2, interaction) do
    breadth_synergy = (profile_1.capability_breadth + profile_2.capability_breadth) / 2
    flex_synergy = min(profile_1.integration_flexibility, profile_2.integration_flexibility)
    accel_synergy = max(profile_1.acceleration_potential, profile_2.acceleration_potential)
    maturity_factor = (profile_1.research_maturity + profile_2.research_maturity) / 2

    raw = breadth_synergy * 0.25 + flex_synergy * 0.25 + accel_synergy * 0.25 + maturity_factor * 0.25
    raw * interaction
  end

  defp calculate_capability_overlap(profile_1, profile_2) do
    breadth_overlap = min(profile_1.capability_breadth, profile_2.capability_breadth)
    flex_overlap = min(profile_1.integration_flexibility, profile_2.integration_flexibility)
    (breadth_overlap + flex_overlap) / 2
  end

  defp detect_multi_domain_convergence(pairwise, domains) do
    if length(domains) < 3 do
      []
    else
      triplets = for d1 <- domains, d2 <- domains, d3 <- domains, d1 < d2 and d2 < d3, do: [d1, d2, d3]

      Enum.flat_map(triplets, fn triplet ->
        relevant_pairs = Enum.filter(pairwise, fn opp ->
          Enum.all?(opp.converging_domains, &(&1 in triplet))
        end)

        if length(relevant_pairs) >= 2 do
          avg_strength = relevant_pairs |> Enum.map(& &1.convergence_strength) |> Enum.sum() |> then(&(&1 / length(relevant_pairs)))
          fusion_bonus = length(relevant_pairs) * 0.05

          [%{
            converging_domains: triplet,
            convergence_strength: min(avg_strength + fusion_bonus, 1.0),
            interaction_strength: avg_strength,
            synergy_score: avg_strength * 1.15,
            capability_overlap: avg_strength * 0.8,
            description: "Multi-domain convergence across #{Enum.join(triplet, ", ")}"
          }]
        else
          []
        end
      end)
    end
  end

  defp assess_convergence_timelines(opportunities) do
    Enum.reduce(opportunities, %{}, fn opp, acc ->
      complexity_factor = length(opp.converging_domains)
      base_months = 12 + (complexity_factor - 2) * 6
      strength_adjustment = (1.0 - opp.convergence_strength) * 12
      months = round(base_months + strength_adjustment)
      confidence = opp.convergence_strength * 0.8

      Map.put(acc, opportunity_key(opp), %{months: months, confidence: confidence})
    end)
  end

  defp calculate_transcendence_contributions(opportunities) do
    Enum.reduce(opportunities, %{}, fn opp, acc ->
      has_consciousness = :ai_consciousness in opp.converging_domains
      base_contribution = opp.convergence_strength * 0.7
      consciousness_bonus = if has_consciousness, do: 0.2, else: 0.0
      multi_domain_bonus = if length(opp.converging_domains) > 2, do: 0.1, else: 0.0

      Map.put(acc, opportunity_key(opp), min(base_contribution + consciousness_bonus + multi_domain_bonus, 1.0))
    end)
  end

  defp assess_maturity(opportunity) do
    cond do
      opportunity.convergence_strength > 0.85 -> :advanced
      opportunity.convergence_strength > 0.65 -> :developing
      opportunity.convergence_strength > 0.45 -> :emerging
      true -> :nascent
    end
  end

  defp opportunity_key(opp) do
    Enum.sort(opp.converging_domains) |> Enum.join("_")
  end

  defp calculate_convergence_strength([]), do: 0.0
  defp calculate_convergence_strength(opportunities) do
    total = Enum.reduce(opportunities, 0.0, &(&1.convergence_strength + &2))
    total / length(opportunities)
  end

  defp summarize_timelines(timeline_assessment) do
    timelines = Map.values(timeline_assessment)
    if timelines == [] do
      %{min_months: 0, max_months: 0, avg_months: 0}
    else
      months_list = Enum.map(timelines, & &1.months)
      %{
        min_months: Enum.min(months_list),
        max_months: Enum.max(months_list),
        avg_months: round(Enum.sum(months_list) / length(months_list))
      }
    end
  end

  defp calculate_overall_transcendence(contributions) do
    values = Map.values(contributions)
    if values == [], do: 0.0, else: Enum.sum(values) / length(values)
  end
end
