defmodule PrismaticInnovationPipeline.BreakthroughDetector.PatternMatcher do
  @moduledoc """
  Historical Breakthrough Pattern Recognition

  Identifies breakthrough patterns by matching current convergence
  analysis, paradigm shifts, and market disruptions against a library
  of historical breakthrough patterns to estimate breakthrough
  probability and applicable domains.

  ## Capabilities

  - Multi-source pattern extraction (convergence, paradigm, disruption)
  - Historical pattern library matching with confidence scoring
  - Cross-pattern correlation and reinforcement detection
  - Transcendence correlation assessment
  - Pattern combination breakthrough amplification
  """

  @type state :: map()
  @type config :: map()

  @doc """
  Initialize the pattern matcher with configuration.

  Sets up the historical pattern library, matching algorithms,
  and correlation tracking infrastructure.
  """
  @spec initialize(config()) :: {:ok, state()}
  def initialize(config) do
    state = %{
      config: config,
      status: :active,
      pattern_library: build_pattern_library(),
      match_count: 0,
      correlation_cache: %{},
      match_history: [],
      last_match: DateTime.utc_now()
    }

    {:ok, state}
  end

  @doc """
  Identify breakthrough patterns by analyzing convergence analysis,
  paradigm shifts, and market disruptions against the pattern library.

  Extracts patterns from each input, matches against historical patterns,
  detects cross-pattern correlations, and produces scored matches with
  applicable domains and transcendence correlation assessments.
  """
  @spec identify_breakthrough_patterns(state(), map(), map(), map()) :: {:ok, map()}
  def identify_breakthrough_patterns(state, convergence_analysis, paradigm_shifts, market_disruptions) do
    convergence_patterns = extract_convergence_patterns(convergence_analysis)
    paradigm_patterns = extract_paradigm_patterns(paradigm_shifts)
    disruption_patterns = extract_disruption_patterns(market_disruptions)

    all_extracted = convergence_patterns ++ paradigm_patterns ++ disruption_patterns

    library_matches = match_against_library(all_extracted, state.pattern_library)
    cross_correlations = detect_cross_pattern_correlations(all_extracted)
    amplified_matches = apply_cross_pattern_amplification(all_extracted, library_matches, cross_correlations)

    all_matches = amplified_matches
    |> Enum.sort_by(& &1.pattern_confidence, :desc)
    |> Enum.take(Map.get(state.config, :max_opportunities, 20))

    result = %{
      matches: all_matches,
      match_timestamp: DateTime.utc_now(),
      patterns_extracted: length(all_extracted),
      library_matches: length(library_matches),
      cross_correlations: cross_correlations,
      pattern_breakdown: %{
        convergence: length(convergence_patterns),
        paradigm: length(paradigm_patterns),
        disruption: length(disruption_patterns)
      }
    }

    {:ok, result}
  end

  # Private Functions

  defp build_pattern_library do
    [
      %{id: :technology_fusion, category: :convergence, signature: [:multi_domain, :high_synergy],
        historical_confidence: 0.85, transcendence_factor: 0.82, description: "Technology fusion breakthrough"},
      %{id: :capability_explosion, category: :paradigm, signature: [:assumption_collapse, :rapid_advancement],
        historical_confidence: 0.88, transcendence_factor: 0.90, description: "Capability explosion pattern"},
      %{id: :market_vacuum, category: :disruption, signature: [:incumbent_weakness, :demand_surge],
        historical_confidence: 0.80, transcendence_factor: 0.75, description: "Market vacuum opportunity"},
      %{id: :convergence_cascade, category: :convergence, signature: [:multi_domain, :cascade_effect],
        historical_confidence: 0.82, transcendence_factor: 0.88, description: "Convergence cascade acceleration"},
      %{id: :paradigm_inversion, category: :paradigm, signature: [:assumption_collapse, :opposite_truth],
        historical_confidence: 0.78, transcendence_factor: 0.92, description: "Paradigm inversion revelation"},
      %{id: :creative_destruction, category: :disruption, signature: [:incumbent_weakness, :technology_leap],
        historical_confidence: 0.83, transcendence_factor: 0.78, description: "Creative destruction cycle"},
      %{id: :synergistic_amplification, category: :convergence, signature: [:high_synergy, :cascade_effect],
        historical_confidence: 0.86, transcendence_factor: 0.85, description: "Synergistic amplification breakthrough"},
      %{id: :consciousness_emergence, category: :paradigm, signature: [:rapid_advancement, :consciousness_indicators],
        historical_confidence: 0.70, transcendence_factor: 0.98, description: "Consciousness emergence pattern"}
    ]
  end

  defp extract_convergence_patterns(convergence_analysis) do
    opportunities = Map.get(convergence_analysis, :opportunities, [])

    Enum.map(opportunities, fn opp ->
      signatures = build_convergence_signatures(opp)

      %{
        pattern_type: :convergence,
        pattern_confidence: opp.convergence_strength * 0.9,
        historical_transcendence_correlation: Map.get(opp, :transcendence_contribution, 0.7),
        applicable_domains: Map.get(opp, :converging_domains, []),
        signatures: signatures,
        source_strength: opp.convergence_strength,
        description: "Convergence pattern: #{Map.get(opp, :description, "multi-domain convergence")}"
      }
    end)
  end

  defp build_convergence_signatures(opp) do
    base = [:multi_domain]
    synergy = if Map.get(opp, :synergy_score, 0) > 0.7, do: [:high_synergy], else: []
    cascade = if length(Map.get(opp, :converging_domains, [])) > 2, do: [:cascade_effect], else: []
    base ++ synergy ++ cascade
  end

  defp extract_paradigm_patterns(paradigm_shifts) do
    disruptions = Map.get(paradigm_shifts, :disruptions, [])

    Enum.map(disruptions, fn disruption ->
      signatures = build_paradigm_signatures(disruption)

      %{
        pattern_type: :paradigm_shift,
        pattern_confidence: disruption.disruption_probability * 0.88,
        historical_transcendence_correlation: disruption.paradigm_transcendence_level,
        applicable_domains: disruption.affected_domains,
        signatures: signatures,
        source_strength: disruption.disruption_probability,
        description: "Paradigm pattern: #{Map.get(disruption, :description, "paradigm disruption")}"
      }
    end)
  end

  defp build_paradigm_signatures(disruption) do
    base = [:assumption_collapse]
    rapid = if disruption.disruption_probability > 0.8, do: [:rapid_advancement], else: []
    consciousness = if :ai_consciousness in disruption.affected_domains, do: [:consciousness_indicators], else: []
    opposite = if disruption.paradigm_transcendence_level > 0.85, do: [:opposite_truth], else: []
    base ++ rapid ++ consciousness ++ opposite
  end

  defp extract_disruption_patterns(market_disruptions) do
    opportunities = Map.get(market_disruptions, :opportunities, [])

    Enum.map(opportunities, fn opp ->
      signatures = build_disruption_signatures(opp)

      %{
        pattern_type: :market_disruption,
        pattern_confidence: opp.disruption_potential * 0.85,
        historical_transcendence_correlation: opp.market_transcendence_score,
        applicable_domains: opp.target_markets,
        signatures: signatures,
        source_strength: opp.disruption_potential,
        description: "Disruption pattern: #{Map.get(opp, :description, "market disruption")}"
      }
    end)
  end

  defp build_disruption_signatures(opp) do
    base = []
    weakness = if Map.get(opp, :market_vulnerability, %{}) |> Map.get(:incumbent_weakness, 0) > 0.5, do: [:incumbent_weakness], else: []
    demand = if opp.disruption_potential > 0.75, do: [:demand_surge], else: []
    tech = if opp.market_transcendence_score > 0.8, do: [:technology_leap], else: []
    base ++ weakness ++ demand ++ tech
  end

  defp match_against_library(extracted_patterns, library) do
    Enum.flat_map(extracted_patterns, fn pattern ->
      Enum.flat_map(library, fn lib_pattern ->
        overlap = signature_overlap(pattern.signatures, lib_pattern.signature)

        if overlap > 0.3 do
          match_confidence = overlap * lib_pattern.historical_confidence * pattern.source_strength
          transcendence_correlation = (lib_pattern.transcendence_factor + pattern.historical_transcendence_correlation) / 2

          [%{
            matched_library_pattern: lib_pattern.id,
            extracted_pattern_type: pattern.pattern_type,
            match_confidence: match_confidence,
            signature_overlap: overlap,
            transcendence_correlation: transcendence_correlation,
            applicable_domains: pattern.applicable_domains,
            description: "#{lib_pattern.description} matched with #{pattern.description}"
          }]
        else
          []
        end
      end)
    end)
  end

  defp signature_overlap(sigs_a, sigs_b) do
    set_a = MapSet.new(sigs_a)
    set_b = MapSet.new(sigs_b)

    intersection_size = MapSet.intersection(set_a, set_b) |> MapSet.size()
    union_size = MapSet.union(set_a, set_b) |> MapSet.size()

    if union_size == 0, do: 0.0, else: intersection_size / union_size
  end

  defp detect_cross_pattern_correlations(patterns) do
    pairs = for p1 <- patterns, p2 <- patterns, p1.pattern_type != p2.pattern_type, do: {p1, p2}
    unique_pairs = Enum.uniq_by(pairs, fn {a, b} -> Enum.sort([a.description, b.description]) end)

    correlations = Enum.flat_map(unique_pairs, fn {p1, p2} ->
      domain_overlap = domain_set_overlap(p1.applicable_domains, p2.applicable_domains)

      if domain_overlap > 0 do
        strength = (p1.source_strength + p2.source_strength) / 2 * domain_overlap
        [%{
          pattern_pair: {p1.pattern_type, p2.pattern_type},
          correlation_strength: strength,
          shared_domains: shared_domains(p1.applicable_domains, p2.applicable_domains),
          reinforcement_factor: 1.0 + strength * 0.2
        }]
      else
        []
      end
    end)

    %{
      correlations: correlations,
      total_pairs: length(unique_pairs),
      strong_correlations: Enum.count(correlations, &(&1.correlation_strength > 0.6))
    }
  end

  defp domain_set_overlap(domains_a, domains_b) do
    set_a = MapSet.new(domains_a)
    set_b = MapSet.new(domains_b)

    intersection = MapSet.intersection(set_a, set_b) |> MapSet.size()
    union = MapSet.union(set_a, set_b) |> MapSet.size()

    if union == 0, do: 0.0, else: intersection / union
  end

  defp shared_domains(domains_a, domains_b) do
    set_a = MapSet.new(domains_a)
    set_b = MapSet.new(domains_b)
    MapSet.intersection(set_a, set_b) |> MapSet.to_list()
  end

  defp apply_cross_pattern_amplification(extracted, library_matches, cross_correlations) do
    amplification_map = build_amplification_map(cross_correlations)

    base_matches = Enum.map(extracted, fn pattern ->
      library_boost = Enum.reduce(library_matches, 0.0, fn lm, acc ->
        if lm.extracted_pattern_type == pattern.pattern_type do
          acc + lm.match_confidence * 0.1
        else
          acc
        end
      end)

      domain_key = Enum.sort(pattern.applicable_domains) |> Enum.join(",")
      amplification = Map.get(amplification_map, domain_key, 1.0)

      %{
        pattern_type: pattern.pattern_type,
        pattern_confidence: min(pattern.pattern_confidence + library_boost, 1.0) * amplification,
        historical_transcendence_correlation: pattern.historical_transcendence_correlation,
        applicable_domains: pattern.applicable_domains,
        description: pattern.description,
        library_match_bonus: library_boost,
        cross_pattern_amplification: amplification
      }
    end)

    Enum.map(base_matches, fn match ->
      %{match | pattern_confidence: min(match.pattern_confidence, 0.99)}
    end)
  end

  defp build_amplification_map(cross_correlations) do
    Enum.reduce(cross_correlations.correlations, %{}, fn corr, acc ->
      key = Enum.sort(corr.shared_domains) |> Enum.join(",")
      current = Map.get(acc, key, 1.0)
      Map.put(acc, key, current * corr.reinforcement_factor)
    end)
  end
end
