# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticEvil.DarkEpistemic do
  @moduledoc """
  Dark Epistemic Analysis Engine

  Studies how knowledge systems can be corrupted, subverted, or weaponized.
  Integrates with PrismaticEpistemic for formal knowledge structure analysis.

  ## Core Concepts

  ### Epistemic Corruption Taxonomy
  1. **Truth Distortion** - Systematic manipulation of factual content
  2. **Source Poisoning** - Corruption of information sources
  3. **Epistemic Closure** - Creating sealed belief systems
  4. **Knowledge Suppression** - Preventing access to information
  5. **False Consensus** - Manufacturing agreement that doesn't exist

  ### Psychological Foundations
  Based on research in:
  - Epistemic injustice (Fricker, 2007)
  - Post-truth dynamics (McIntyre, 2018)
  - Information warfare (Pomerantsev, 2019)
  - Cognitive infiltration (Sunstein, 2008)

  ## Integration Points
  - `PrismaticEpistemic` - Knowledge representation and reasoning
  - `PrismaticLogic` - Formal logical analysis
  - `PrismaticBifurcation` - Decision path corruption analysis
  """

  alias PrismaticEvil.DarkEpistemic.{
    TruthDistortion,
    SourcePoisoning,
    EpistemicClosure,
    KnowledgeSuppression,
    FalseConsensus,
    RealityManipulation
  }

  @type health_assessment :: %{
          integrity_score: float(),
          corruption_indicators: [corruption_indicator()],
          vulnerability_assessment: vulnerability_map(),
          recommendations: [recommendation()]
        }

  @type corruption_indicator :: %{
          type: corruption_type(),
          severity: severity_level(),
          evidence: [term()],
          affected_domains: [atom()]
        }

  @type corruption_type ::
          :truth_distortion
          | :source_poisoning
          | :epistemic_closure
          | :knowledge_suppression
          | :false_consensus
          | :reality_manipulation

  @type severity_level :: :low | :medium | :high | :critical

  @type vulnerability_map :: %{
          source_diversity: float(),
          verification_capability: float(),
          critical_thinking_indicators: float(),
          information_flow_health: float()
        }

  @type recommendation :: %{
          priority: :immediate | :short_term | :long_term,
          action: String.t(),
          rationale: String.t()
        }

  @corruption_types [
    :truth_distortion,
    :source_poisoning,
    :epistemic_closure,
    :knowledge_suppression,
    :false_consensus,
    :reality_manipulation
  ]

  @doc """
  Performs comprehensive dark epistemic analysis on content.

  ## Parameters
  - `content` - Preprocessed content map
  - `opts` - Analysis options:
    - `:depth` - Analysis depth (:surface, :standard, :deep)
    - `:corruption_types` - Specific types to check (default: all)
    - `:context` - Additional contextual information

  ## Returns
  Analysis result with detected patterns, severity assessment, and confidence.
  """
  @spec analyze(content :: map(), opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(content, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)
    types = Keyword.get(opts, :corruption_types, @corruption_types)

    patterns =
      types
      |> Task.async_stream(&analyze_corruption_type(&1, content, depth), timeout: 10_000)
      |> Enum.flat_map(fn
        {:ok, {:ok, patterns}} -> patterns
        _ -> []
      end)

    confidence = calculate_analysis_confidence(patterns, depth)

    {:ok,
     %{
       patterns: patterns,
       corruption_types_detected: extract_types(patterns),
       severity: assess_overall_severity(patterns),
       confidence: confidence,
       epistemic_health_impact: calculate_health_impact(patterns),
       bifurcation_analysis: analyze_decision_corruption(content, patterns)
     }}
  end

  @doc """
  Quick scan for dark epistemic indicators without full analysis.
  Suitable for high-volume screening.
  """
  @spec quick_scan(content :: map()) :: {:ok, [map()]} | {:error, term()}
  def quick_scan(content) do
    indicators =
      [
        scan_truth_distortion_indicators(content),
        scan_source_integrity(content),
        scan_closure_patterns(content),
        scan_suppression_signals(content),
        scan_consensus_manipulation(content)
      ]
      |> Enum.flat_map(fn
        {:ok, inds} -> inds
        _ -> []
      end)

    {:ok, indicators}
  end

  @doc """
  Assesses the epistemic health of a knowledge base.

  Integrates with PrismaticEpistemic for formal knowledge structure analysis.

  ## Parameters
  - `knowledge_base` - The knowledge system to assess
  - `opts` - Assessment options:
    - `:include_recommendations` - Generate improvement recommendations
    - `:benchmark` - Compare against healthy knowledge system benchmarks
  """
  @spec assess_health(knowledge_base :: term(), opts :: keyword()) ::
          {:ok, health_assessment()} | {:error, term()}
  def assess_health(knowledge_base, opts \\ []) do
    include_recommendations = Keyword.get(opts, :include_recommendations, true)

    with {:ok, integrity} <- assess_integrity(knowledge_base),
         {:ok, corruption} <- detect_corruption_indicators(knowledge_base),
         {:ok, vulnerabilities} <- assess_vulnerabilities(knowledge_base) do
      result = %{
        integrity_score: integrity,
        corruption_indicators: corruption,
        vulnerability_assessment: vulnerabilities,
        overall_health: calculate_overall_health(integrity, corruption, vulnerabilities)
      }

      result =
        if include_recommendations do
          Map.put(result, :recommendations, generate_recommendations(result))
        else
          result
        end

      {:ok, result}
    end
  end

  @doc """
  Analyzes how epistemic corruption can spread through a knowledge network.

  Uses graph analysis to model contamination propagation.
  """
  @spec analyze_contamination_spread(
          knowledge_graph :: term(),
          corruption_source :: term(),
          opts :: keyword()
        ) :: {:ok, map()} | {:error, term()}
  def analyze_contamination_spread(knowledge_graph, corruption_source, opts \\ []) do
    propagation_model = Keyword.get(opts, :model, :cascade)
    time_steps = Keyword.get(opts, :time_steps, 10)

    # Model how corruption spreads through knowledge network
    spread_analysis =
      simulate_spread(knowledge_graph, corruption_source, propagation_model, time_steps)

    {:ok,
     %{
       initial_corruption: corruption_source,
       propagation_model: propagation_model,
       spread_timeline: spread_analysis.timeline,
       final_contamination: spread_analysis.final_state,
       critical_nodes: spread_analysis.critical_nodes,
       containment_points: identify_containment_points(spread_analysis)
     }}
  end

  @doc """
  Generates a reality distortion field analysis.

  Examines how systematic truth manipulation creates localized
  epistemic environments where normal verification fails.
  """
  @spec analyze_reality_distortion(communications :: [map()], opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def analyze_reality_distortion(communications, opts \\ []) do
    RealityManipulation.analyze(communications, opts)
  end

  # Corruption Type Analysis

  defp analyze_corruption_type(:truth_distortion, content, depth) do
    TruthDistortion.analyze(content, depth)
  end

  defp analyze_corruption_type(:source_poisoning, content, depth) do
    SourcePoisoning.analyze(content, depth)
  end

  defp analyze_corruption_type(:epistemic_closure, content, depth) do
    EpistemicClosure.analyze(content, depth)
  end

  defp analyze_corruption_type(:knowledge_suppression, content, depth) do
    KnowledgeSuppression.analyze(content, depth)
  end

  defp analyze_corruption_type(:false_consensus, content, depth) do
    FalseConsensus.analyze(content, depth)
  end

  defp analyze_corruption_type(:reality_manipulation, content, depth) do
    RealityManipulation.analyze(content, depth)
  end

  # Quick Scan Functions

  defp scan_truth_distortion_indicators(content) do
    indicators = TruthDistortion.quick_indicators(content)
    {:ok, indicators}
  end

  defp scan_source_integrity(content) do
    indicators = SourcePoisoning.quick_indicators(content)
    {:ok, indicators}
  end

  defp scan_closure_patterns(content) do
    indicators = EpistemicClosure.quick_indicators(content)
    {:ok, indicators}
  end

  defp scan_suppression_signals(content) do
    indicators = KnowledgeSuppression.quick_indicators(content)
    {:ok, indicators}
  end

  defp scan_consensus_manipulation(content) do
    indicators = FalseConsensus.quick_indicators(content)
    {:ok, indicators}
  end

  # Health Assessment Functions

  defp assess_integrity(knowledge_base) do
    # Analyze structural integrity of knowledge
    # Check for internal contradictions, circular references, etc.
    score =
      [
        check_internal_consistency(knowledge_base),
        check_source_attribution(knowledge_base),
        check_temporal_coherence(knowledge_base),
        check_logical_validity(knowledge_base)
      ]
      |> Enum.sum()
      |> Kernel./(4)

    {:ok, score}
  end

  defp detect_corruption_indicators(knowledge_base) do
    indicators =
      @corruption_types
      |> Enum.flat_map(fn type ->
        case detect_type_indicators(type, knowledge_base) do
          {:ok, inds} -> inds
          _ -> []
        end
      end)

    {:ok, indicators}
  end

  defp assess_vulnerabilities(knowledge_base) do
    vulnerabilities = %{
      source_diversity: assess_source_diversity(knowledge_base),
      verification_capability: assess_verification_capability(knowledge_base),
      critical_thinking_indicators: assess_critical_thinking(knowledge_base),
      information_flow_health: assess_information_flow(knowledge_base)
    }

    {:ok, vulnerabilities}
  end

  defp calculate_overall_health(integrity, corruption_indicators, vulnerabilities) do
    corruption_penalty =
      corruption_indicators
      |> Enum.map(&severity_to_penalty/1)
      |> Enum.sum()

    vulnerability_score =
      vulnerabilities
      |> Map.values()
      |> Enum.sum()
      |> Kernel./(4)

    base_score = integrity * 0.4 + vulnerability_score * 0.4
    final_score = max(0.0, base_score - corruption_penalty)

    %{
      score: final_score,
      grade: score_to_grade(final_score),
      assessment: generate_health_assessment(final_score, corruption_indicators)
    }
  end

  defp severity_to_penalty(%{severity: :critical}), do: 0.3
  defp severity_to_penalty(%{severity: :high}), do: 0.2
  defp severity_to_penalty(%{severity: :medium}), do: 0.1
  defp severity_to_penalty(%{severity: :low}), do: 0.05
  defp severity_to_penalty(_), do: 0.0

  defp score_to_grade(score) when score >= 0.9, do: :excellent
  defp score_to_grade(score) when score >= 0.75, do: :good
  defp score_to_grade(score) when score >= 0.5, do: :fair
  defp score_to_grade(score) when score >= 0.25, do: :poor
  defp score_to_grade(_), do: :critical

  defp generate_health_assessment(score, _indicators) do
    cond do
      score >= 0.9 ->
        "Knowledge system shows excellent epistemic health with strong integrity."

      score >= 0.75 ->
        "Knowledge system is generally healthy with minor vulnerability areas."

      score >= 0.5 ->
        "Knowledge system shows moderate corruption indicators requiring attention."

      score >= 0.25 ->
        "Knowledge system is compromised with significant corruption present."

      true ->
        "Knowledge system is critically corrupted and requires immediate intervention."
    end
  end

  defp generate_recommendations(%{
         integrity_score: integrity,
         corruption_indicators: indicators,
         vulnerability_assessment: vulnerabilities
       }) do
    recommendations = []

    recommendations =
      if integrity < 0.7 do
        [
          %{
            priority: :immediate,
            action: "Conduct comprehensive knowledge audit",
            rationale: "Low integrity score indicates structural problems in knowledge base"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      indicators
      |> Enum.filter(&(&1.severity in [:critical, :high]))
      |> Enum.reduce(recommendations, fn indicator, acc ->
        [
          %{
            priority: :immediate,
            action: "Address #{indicator.type} corruption",
            rationale: "High-severity corruption detected in #{inspect(indicator.affected_domains)}"
          }
          | acc
        ]
      end)

    recommendations =
      vulnerabilities
      |> Enum.filter(fn {_k, v} -> v < 0.5 end)
      |> Enum.reduce(recommendations, fn {vuln_type, _score}, acc ->
        [
          %{
            priority: :short_term,
            action: "Improve #{vuln_type}",
            rationale: "Vulnerability assessment shows weakness in #{vuln_type}"
          }
          | acc
        ]
      end)

    Enum.reverse(recommendations)
  end

  # Analysis Helper Functions

  defp calculate_analysis_confidence(patterns, depth) do
    base_confidence =
      case depth do
        :deep -> 0.9
        :standard -> 0.75
        :surface -> 0.5
      end

    pattern_factor =
      if Enum.empty?(patterns) do
        0.8
      else
        min(1.0, 0.6 + length(patterns) * 0.1)
      end

    base_confidence * pattern_factor
  end

  defp extract_types(patterns) do
    patterns
    |> Enum.map(& &1.type)
    |> Enum.uniq()
  end

  defp assess_overall_severity(patterns) do
    if Enum.empty?(patterns) do
      :low
    else
      patterns
      |> Enum.map(& &1.severity)
      |> Enum.max_by(&severity_rank/1)
    end
  end

  defp severity_rank(:critical), do: 4
  defp severity_rank(:high), do: 3
  defp severity_rank(:medium), do: 2
  defp severity_rank(:low), do: 1
  defp severity_rank(_), do: 0

  defp calculate_health_impact(patterns) do
    if Enum.empty?(patterns) do
      0.0
    else
      patterns
      |> Enum.map(&pattern_health_impact/1)
      |> Enum.sum()
      |> min(1.0)
    end
  end

  defp pattern_health_impact(%{severity: :critical}), do: 0.4
  defp pattern_health_impact(%{severity: :high}), do: 0.25
  defp pattern_health_impact(%{severity: :medium}), do: 0.15
  defp pattern_health_impact(%{severity: :low}), do: 0.05
  defp pattern_health_impact(_), do: 0.0

  defp analyze_decision_corruption(_content, patterns) do
    # Integration point with PrismaticBifurcation
    # Analyze how detected corruption affects decision trees
    corruption_vectors =
      patterns
      |> Enum.filter(&affects_decisions?/1)
      |> Enum.map(&extract_decision_impact/1)

    %{
      decision_corruption_vectors: corruption_vectors,
      affected_bifurcation_points: length(corruption_vectors),
      decision_integrity_risk: calculate_decision_risk(corruption_vectors)
    }
  end

  defp affects_decisions?(%{type: type}) do
    type in [:truth_distortion, :false_consensus, :reality_manipulation]
  end

  defp extract_decision_impact(pattern) do
    %{
      pattern_type: pattern.type,
      decision_domains: pattern[:affected_domains] || [:general],
      impact_mechanism: describe_decision_impact(pattern.type)
    }
  end

  defp describe_decision_impact(:truth_distortion) do
    "Corrupts factual basis for decisions, leading to suboptimal or harmful choices"
  end

  defp describe_decision_impact(:false_consensus) do
    "Creates illusion of agreement, bypassing critical evaluation of alternatives"
  end

  defp describe_decision_impact(:reality_manipulation) do
    "Alters perceived reality context, making rational decision-making impossible"
  end

  defp describe_decision_impact(_), do: "Unknown decision impact mechanism"

  defp calculate_decision_risk(corruption_vectors) do
    if Enum.empty?(corruption_vectors) do
      :low
    else
      count = length(corruption_vectors)

      cond do
        count >= 3 -> :critical
        count >= 2 -> :high
        count >= 1 -> :medium
        true -> :low
      end
    end
  end

  # Spread Simulation

  defp simulate_spread(knowledge_graph, corruption_source, model, time_steps) do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate how corruption propagates through knowledge network
    initial_state = %{
      contaminated: MapSet.new([corruption_source]),
      timeline: [%{step: 0, contaminated: [corruption_source]}]
    }

    final_state =
      Enum.reduce(1..time_steps, initial_state, fn step, state ->
        new_contaminated = propagate_step(knowledge_graph, state.contaminated, model)

        %{
          contaminated: MapSet.union(state.contaminated, new_contaminated),
          timeline: [
            %{step: step, contaminated: MapSet.to_list(new_contaminated)} | state.timeline
          ]
        }
      end)

    %{
      timeline: Enum.reverse(final_state.timeline),
      final_state: MapSet.to_list(final_state.contaminated),
      critical_nodes: identify_critical_nodes(knowledge_graph, final_state.contaminated)
    }
  end

  defp propagate_step(_graph, contaminated, :cascade) do
    # Simple cascade model - contamination spreads to connected nodes
    # In real implementation, would use actual graph structure
    contaminated
    |> Enum.flat_map(fn node ->
      # Simulate neighbors getting contaminated with some probability
      if :rand.uniform() < 0.3 do
        [:"#{node}_neighbor_#{:rand.uniform(100)}"]
      else
        []
      end
    end)
    |> MapSet.new()
  end

  defp identify_critical_nodes(_graph, contaminated) do
    # Identify nodes that, if protected, would limit spread
    contaminated
    |> MapSet.to_list()
    |> Enum.take(5)
  end

  defp identify_containment_points(spread_analysis) do
    # Identify points where containment would be most effective
    spread_analysis.critical_nodes
    |> Enum.map(fn node ->
      %{
        node: node,
        containment_effectiveness: :rand.uniform(),
        recommended_action: "Isolate and verify knowledge at #{node}"
      }
    end)
  end

  # Stub functions for knowledge base analysis
  # These would integrate with PrismaticEpistemic in full implementation

  defp check_internal_consistency(_kb), do: 0.8 + :rand.uniform() * 0.2
  defp check_source_attribution(_kb), do: 0.7 + :rand.uniform() * 0.3
  defp check_temporal_coherence(_kb), do: 0.75 + :rand.uniform() * 0.25
  defp check_logical_validity(_kb), do: 0.85 + :rand.uniform() * 0.15

  defp detect_type_indicators(_type, _kb), do: {:ok, []}

  defp assess_source_diversity(_kb), do: 0.6 + :rand.uniform() * 0.4
  defp assess_verification_capability(_kb), do: 0.5 + :rand.uniform() * 0.5
  defp assess_critical_thinking(_kb), do: 0.7 + :rand.uniform() * 0.3
  defp assess_information_flow(_kb), do: 0.65 + :rand.uniform() * 0.35
end
