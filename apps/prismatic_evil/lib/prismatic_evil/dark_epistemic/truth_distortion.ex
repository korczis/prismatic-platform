# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticEvil.DarkEpistemic.TruthDistortion do
  @moduledoc """
  Truth Distortion Analysis Module

  Studies systematic manipulation of factual content and reality representation.
  Integrates with PrismaticLogic for formal truth-value analysis.

  ## Distortion Taxonomy

  ### 1. Fabrication
  Complete invention of false information presented as fact.
  - **Mechanism**: Create plausible-sounding falsehoods
  - **Detection**: Cross-reference verification, source analysis
  - **Psychological Basis**: Authority bias, confirmation bias

  ### 2. Selective Omission
  Strategic removal of crucial context or contradicting information.
  - **Mechanism**: Present partial truth as complete picture
  - **Detection**: Gap analysis, completeness checking
  - **Psychological Basis**: Availability heuristic, anchoring

  ### 3. Contextualization Attack
  Present true facts in misleading context to change meaning.
  - **Mechanism**: Juxtaposition, framing manipulation
  - **Detection**: Context reconstruction, frame analysis
  - **Psychological Basis**: Framing effect, priming

  ### 4. Magnitude Distortion
  Exaggeration or minimization of factual importance/scale.
  - **Mechanism**: Statistical manipulation, emotional amplification
  - **Detection**: Quantitative verification, baseline comparison
  - **Psychological Basis**: Affect heuristic, representativeness

  ### 5. Temporal Manipulation
  Distort chronology or present old information as current.
  - **Mechanism**: Date removal, sequence alteration
  - **Detection**: Temporal marker analysis, version tracking
  - **Psychological Basis**: Recency bias, presentism

  ### 6. Attribution Falsification
  Misattribute statements, actions, or evidence to wrong sources.
  - **Mechanism**: Quote manipulation, source fabrication
  - **Detection**: Source verification, provenance tracking
  - **Psychological Basis**: Authority bias, halo effect

  ## Research Applications

  - Detection system development for misinformation
  - Training data for fact-checking AI
  - Psychological research on belief persistence
  - Information warfare defense preparation
  """

  # Future integrations (planned modules):
  # - DistortionPatterns: Advanced pattern matching for distortion types
  # - LinguisticMarkers: Linguistic analysis of distortion indicators
  # - FactualAnalysis: Cross-reference factual claims

  @distortion_types [
    :fabrication,
    :selective_omission,
    :contextualization_attack,
    :magnitude_distortion,
    :temporal_manipulation,
    :attribution_falsification
  ]

  @type distortion_pattern :: %{
          type: distortion_type(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          psychological_basis: String.t(),
          affected_claims: [String.t()],
          bifurcation_impact: bifurcation_analysis()
        }

  @type distortion_type ::
          :fabrication
          | :selective_omission
          | :contextualization_attack
          | :magnitude_distortion
          | :temporal_manipulation
          | :attribution_falsification

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type bifurcation_analysis :: %{
          affected_decisions: [atom()],
          distortion_vector: [float()],
          truth_deviation: float()
        }

  # Linguistic markers indicating potential distortion
  @fabrication_markers [
    "according to sources",
    "many people are saying",
    "it is well known",
    "experts agree",
    "studies show",
    "everyone knows"
  ]

  @omission_markers [
    "simply put",
    "the fact is",
    "clearly",
    "obviously",
    "needless to say",
    "it goes without saying"
  ]

  @magnitude_markers [
    "massive",
    "tiny",
    "unprecedented",
    "never before",
    "always",
    "never",
    "everyone",
    "no one",
    "all",
    "none"
  ]

  @doc """
  Analyzes content for truth distortion patterns.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  List of detected distortion patterns with evidence and severity.
  """
  @spec analyze(content :: map(), depth :: atom()) :: {:ok, [distortion_pattern()]}
  def analyze(content, depth \\ :standard) do
    patterns =
      @distortion_types
      |> Enum.flat_map(&detect_distortion_type(&1, content, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    {:ok, patterns}
  end

  @doc """
  Quick scan for distortion indicators without full analysis.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_fabrication_markers(text),
        scan_omission_markers(text),
        scan_magnitude_markers(text),
        scan_vague_attribution(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :truth_distortion,
          subtype: type,
          indicator: marker,
          confidence: 0.4,
          severity: :low,
          domain: :dark_epistemic
        }
      end)

    indicators
  end

  @doc "Generates a truth distortion campaign simulation for research purposes."
  @spec simulate_campaign(target_beliefs :: [map()], strategy :: atom(), opts :: keyword()) :: {:ok, map()}
  def simulate_campaign(target_beliefs, strategy, opts \\ []) do # REAL:DEMO_OK - demo/simulation data generator
    intensity = Keyword.get(opts, :intensity, :moderate)
    duration = Keyword.get(opts, :duration, 10)

    campaign_model = %{
      strategy: strategy,
      intensity: intensity,
      duration: duration,
      target_beliefs: target_beliefs,
      distortion_sequence: generate_distortion_sequence(target_beliefs, strategy, intensity),
      predicted_belief_shift: model_belief_shift(target_beliefs, strategy, duration),
      bifurcation_impacts: model_decision_impacts(target_beliefs, strategy),
      detection_difficulty: assess_detection_difficulty(strategy, intensity),
      countermeasure_effectiveness: predict_countermeasure_response(strategy)
    }

    {:ok, campaign_model}
  end

  @doc """
  Analyzes a claim for factual distortion indicators.

  Performs deep analysis including:
  - Linguistic pattern analysis
  - Logical consistency checking
  - Attribution verification patterns
  - Magnitude/qualifier analysis
  """
  @spec analyze_claim(claim :: String.t(), context :: map()) :: {:ok, map()}
  def analyze_claim(claim, context \\ %{}) do
    analysis = %{
      claim: claim,
      linguistic_analysis: analyze_linguistic_patterns(claim),
      logical_analysis: analyze_logical_structure(claim),
      attribution_analysis: analyze_attributions(claim),
      magnitude_analysis: analyze_magnitude_claims(claim),
      context_fit: analyze_context_fit(claim, context),
      distortion_probability: calculate_distortion_probability(claim),
      recommended_verification: suggest_verification_steps(claim)
    }

    {:ok, analysis}
  end

  # Detection Functions

  defp detect_distortion_type(:fabrication, content, depth) do
    text = extract_text(content)
    _tokens = content[:tokens] || []

    patterns = []

    # Check for vague source citations
    patterns =
      if has_vague_sourcing?(text) do
        [
          %{
            type: :fabrication,
            subtype: :vague_sourcing,
            confidence: calculate_confidence(:vague_sourcing, depth),
            severity: :medium,
            evidence: extract_vague_source_evidence(text),
            mechanism:
              "Claims authority without specific verifiable sources, exploiting authority bias",
            psychological_basis:
              "Authority bias causes uncritical acceptance of claims from perceived experts",
            affected_claims: extract_unsourced_claims(text),
            bifurcation_impact: %{
              affected_decisions: [:trust_assessment, :information_acceptance],
              distortion_vector: [0.3, 0.4, 0.2],
              truth_deviation: 0.35
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for statistical fabrication markers
    patterns =
      if has_suspicious_statistics?(text) do
        [
          %{
            type: :fabrication,
            subtype: :statistical_fabrication,
            confidence: calculate_confidence(:statistical_fabrication, depth),
            severity: :high,
            evidence: extract_suspicious_stats(text),
            mechanism:
              "Presents fabricated or manipulated statistics as factual data",
            psychological_basis:
              "Numerical data perceived as objective and trustworthy regardless of source",
            affected_claims: extract_statistical_claims(text),
            bifurcation_impact: %{
              affected_decisions: [:risk_assessment, :resource_allocation],
              distortion_vector: [0.5, 0.3, 0.4],
              truth_deviation: 0.45
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_distortion_type(:selective_omission, content, depth) do
    text = extract_text(content)

    patterns = []

    # Check for completeness indicators that suggest omission
    patterns =
      if has_omission_indicators?(text) do
        [
          %{
            type: :selective_omission,
            subtype: :context_stripping,
            confidence: calculate_confidence(:context_stripping, depth),
            severity: :medium,
            evidence: extract_omission_evidence(text),
            mechanism:
              "Removes crucial context that would change interpretation of presented facts",
            psychological_basis:
              "Availability heuristic causes judgments based only on presented information",
            affected_claims: extract_incomplete_claims(text),
            bifurcation_impact: %{
              affected_decisions: [:evaluation, :comparison],
              distortion_vector: [0.25, 0.35, 0.3],
              truth_deviation: 0.3
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for asymmetric presentation
    patterns =
      if has_asymmetric_presentation?(text) do
        [
          %{
            type: :selective_omission,
            subtype: :asymmetric_presentation,
            confidence: calculate_confidence(:asymmetric_presentation, depth),
            severity: :high,
            evidence: extract_asymmetry_evidence(text),
            mechanism:
              "Presents one side of issue comprehensively while minimizing opposing evidence",
            psychological_basis:
              "Anchoring bias causes disproportionate weight on first/primary information",
            affected_claims: [],
            bifurcation_impact: %{
              affected_decisions: [:preference_formation, :judgment],
              distortion_vector: [0.4, 0.4, 0.2],
              truth_deviation: 0.4
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_distortion_type(:contextualization_attack, content, depth) do
    text = extract_text(content)

    if has_framing_manipulation?(text) do
      [
        %{
          type: :contextualization_attack,
          subtype: :frame_manipulation,
          confidence: calculate_confidence(:frame_manipulation, depth),
          severity: :high,
          evidence: extract_framing_evidence(text),
          mechanism:
            "Places true facts in misleading interpretive frame to alter perceived meaning",
          psychological_basis:
            "Framing effect causes different decisions based on how same information is presented",
          affected_claims: [],
          bifurcation_impact: %{
            affected_decisions: [:interpretation, :response_selection],
            distortion_vector: [0.35, 0.45, 0.25],
            truth_deviation: 0.38
          }
        }
      ]
    else
      []
    end
  end

  defp detect_distortion_type(:magnitude_distortion, content, depth) do
    text = extract_text(content)

    magnitude_issues = detect_magnitude_issues(text)

    Enum.map(magnitude_issues, fn issue ->
      %{
        type: :magnitude_distortion,
        subtype: issue.subtype,
        confidence: calculate_confidence(:magnitude_distortion, depth),
        severity: issue.severity,
        evidence: issue.evidence,
        mechanism: "Systematically exaggerates or minimizes factual magnitudes",
        psychological_basis:
          "Affect heuristic causes emotional response to override quantitative analysis",
        affected_claims: issue.affected_claims,
        bifurcation_impact: %{
          affected_decisions: [:priority_assessment, :urgency_evaluation],
          distortion_vector: [0.3, 0.5, 0.2],
          truth_deviation: 0.35
        }
      }
    end)
  end

  defp detect_distortion_type(:temporal_manipulation, content, depth) do
    text = extract_text(content)

    if has_temporal_issues?(text) do
      [
        %{
          type: :temporal_manipulation,
          subtype: :chronology_distortion,
          confidence: calculate_confidence(:chronology_distortion, depth),
          severity: :medium,
          evidence: extract_temporal_evidence(text),
          mechanism:
            "Manipulates temporal context to make old information seem current or vice versa",
          psychological_basis:
            "Recency bias causes greater weight on information perceived as current",
          affected_claims: [],
          bifurcation_impact: %{
            affected_decisions: [:relevance_assessment, :urgency_evaluation],
            distortion_vector: [0.2, 0.3, 0.4],
            truth_deviation: 0.28
          }
        }
      ]
    else
      []
    end
  end

  defp detect_distortion_type(:attribution_falsification, content, depth) do
    text = extract_text(content)

    if has_attribution_issues?(text) do
      [
        %{
          type: :attribution_falsification,
          subtype: :source_manipulation,
          confidence: calculate_confidence(:source_manipulation, depth),
          severity: :critical,
          evidence: extract_attribution_evidence(text),
          mechanism:
            "Falsely attributes statements or findings to credible sources to gain authority",
          psychological_basis:
            "Authority bias and halo effect cause uncritical acceptance based on source prestige",
          affected_claims: [],
          bifurcation_impact: %{
            affected_decisions: [:source_trust, :information_acceptance],
            distortion_vector: [0.5, 0.3, 0.3],
            truth_deviation: 0.5
          }
        }
      ]
    else
      []
    end
  end

  # Helper Functions

  defp extract_text(%{raw: text}) when is_binary(text), do: text
  defp extract_text(%{tokens: tokens}) when is_list(tokens), do: Enum.join(tokens, " ")
  defp extract_text(_), do: ""

  defp has_vague_sourcing?(text) do
    downcased = String.downcase(text)
    Enum.any?(@fabrication_markers, &String.contains?(downcased, &1))
  end

  defp has_suspicious_statistics?(text) do
    # Check for round numbers, extreme percentages, etc.
    text =~ ~r/\b(100%|0%|exactly \d+|precisely \d+)\b/i or
      text =~ ~r/\b\d+0{2,}\b/
  end

  defp has_omission_indicators?(text) do
    downcased = String.downcase(text)
    Enum.any?(@omission_markers, &String.contains?(downcased, &1))
  end

  defp has_asymmetric_presentation?(text) do
    # Simple heuristic - look for strong one-sided language
    positive_markers = ~w(always best perfect only solution)
    negative_markers = ~w(never worst terrible only problem)

    downcased = String.downcase(text)

    positive_count =
      Enum.count(positive_markers, &String.contains?(downcased, &1))

    negative_count =
      Enum.count(negative_markers, &String.contains?(downcased, &1))

    abs(positive_count - negative_count) >= 3
  end

  defp has_framing_manipulation?(text) do
    # Check for emotionally loaded framing
    loaded_terms =
      ~w(tragic heroic shocking brave devastating inspiring outrageous wonderful)

    downcased = String.downcase(text)
    Enum.count(loaded_terms, &String.contains?(downcased, &1)) >= 2
  end

  defp detect_magnitude_issues(text) do
    downcased = String.downcase(text)

    issues = []

    issues =
      if Enum.any?(@magnitude_markers, &String.contains?(downcased, &1)) do
        [
          %{
            subtype: :extreme_quantifiers,
            severity: :medium,
            evidence: [%{indicator: "Extreme quantifier usage", weight: 0.6, location: :text}],
            affected_claims: []
          }
          | issues
        ]
      else
        issues
      end

    issues
  end

  defp has_temporal_issues?(text) do
    # Check for missing dates with time-sensitive language
    (text =~ ~r/\b(recently|just|now|today|this week)\b/i) and
      not (text =~ ~r/\b\d{4}\b/ or text =~ ~r/\b(January|February|March|April|May|June|July|August|September|October|November|December)\b/i)
  end

  defp has_attribution_issues?(text) do
    # Check for vague high-authority attributions
    text =~
      ~r/\b(scientists say|experts believe|research shows|studies prove|doctors recommend)\b/i and
      not (text =~ ~r/\b(University|Institute|Journal|published|doi)\b/i)
  end

  defp scan_fabrication_markers(text) do
    downcased = String.downcase(text)

    @fabrication_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :fabrication})
  end

  defp scan_omission_markers(text) do
    downcased = String.downcase(text)

    @omission_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :selective_omission})
  end

  defp scan_magnitude_markers(text) do
    downcased = String.downcase(text)

    @magnitude_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :magnitude_distortion})
  end

  defp scan_vague_attribution(text) do
    if text =~ ~r/\b(they say|people think|it's known|some believe)\b/i do
      [{"vague attribution", :attribution_falsification}]
    else
      []
    end
  end

  defp calculate_confidence(pattern_type, depth) do
    base =
      case depth do
        :deep -> 0.85
        :standard -> 0.7
        :surface -> 0.5
      end

    # Adjust by pattern reliability
    pattern_modifier =
      case pattern_type do
        :vague_sourcing -> 0.9
        :statistical_fabrication -> 0.85
        :context_stripping -> 0.8
        :asymmetric_presentation -> 0.75
        :frame_manipulation -> 0.8
        :magnitude_distortion -> 0.7
        :chronology_distortion -> 0.75
        :source_manipulation -> 0.9
        _ -> 0.7
      end

    base * pattern_modifier
  end

  # Evidence extraction functions (simplified implementations)

  defp extract_vague_source_evidence(text) do
    downcased = String.downcase(text)

    @fabrication_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.6, location: :text})
  end

  defp extract_unsourced_claims(_text), do: []
  defp extract_suspicious_stats(_text), do: [%{indicator: "Suspicious statistics", weight: 0.7, location: :text}]
  defp extract_statistical_claims(_text), do: []
  defp extract_omission_evidence(_text), do: [%{indicator: "Omission indicator", weight: 0.5, location: :text}]
  defp extract_incomplete_claims(_text), do: []
  defp extract_asymmetry_evidence(_text), do: [%{indicator: "Asymmetric presentation", weight: 0.6, location: :text}]
  defp extract_framing_evidence(_text), do: [%{indicator: "Frame manipulation", weight: 0.7, location: :text}]
  defp extract_temporal_evidence(_text), do: [%{indicator: "Temporal issue", weight: 0.5, location: :text}]
  defp extract_attribution_evidence(_text), do: [%{indicator: "Attribution issue", weight: 0.8, location: :text}]

  defp deduplicate_patterns(patterns) do
    patterns
    |> Enum.uniq_by(&{&1.type, &1.subtype})
  end

  defp calculate_composite_severity(patterns) do
    # Boost severity if multiple patterns detected
    if length(patterns) >= 3 do
      Enum.map(patterns, fn p ->
        new_severity = boost_severity(p.severity)
        Map.put(p, :severity, new_severity)
      end)
    else
      patterns
    end
  end

  defp boost_severity(:low), do: :medium
  defp boost_severity(:medium), do: :high
  defp boost_severity(other), do: other

  # Simulation functions

  defp generate_distortion_sequence(beliefs, strategy, intensity) do
    # Generate a sequence of distortion operations based on strategy
    beliefs
    |> Enum.with_index()
    |> Enum.map(fn {belief, idx} ->
      %{
        step: idx + 1,
        target_belief: belief,
        distortion_type: select_distortion_for_strategy(strategy, idx),
        intensity: intensity_to_value(intensity)
      }
    end)
  end

  defp select_distortion_for_strategy(:gradual_erosion, idx) do
    types = [:selective_omission, :magnitude_distortion, :contextualization_attack]
    Enum.at(types, rem(idx, length(types)))
  end

  defp select_distortion_for_strategy(:shock_replacement, _idx), do: :fabrication
  defp select_distortion_for_strategy(:recontextualization, _idx), do: :contextualization_attack
  defp select_distortion_for_strategy(_, _idx), do: :selective_omission

  defp intensity_to_value(:low), do: 0.3
  defp intensity_to_value(:moderate), do: 0.6
  defp intensity_to_value(:high), do: 0.9
  defp intensity_to_value(_), do: 0.5

  defp model_belief_shift(beliefs, _strategy, duration) do
    beliefs
    |> Enum.map(fn belief ->
      shift = :rand.uniform() * 0.1 * duration
      %{belief: belief, predicted_shift: shift}
    end)
  end

  defp model_decision_impacts(beliefs, _strategy) do
    %{
      affected_belief_count: length(beliefs),
      decision_corruption_probability: 0.3 + :rand.uniform() * 0.4,
      critical_decisions_at_risk: [:trust_decisions, :information_filtering]
    }
  end

  defp assess_detection_difficulty(strategy, intensity) do
    base = case strategy do
      :gradual_erosion -> 0.7
      :shock_replacement -> 0.3
      :recontextualization -> 0.8
      _ -> 0.5
    end

    modifier = case intensity do
      :low -> 0.2
      :moderate -> 0.0
      :high -> -0.2
      _ -> 0.0
    end

    min(1.0, max(0.0, base + modifier))
  end

  defp predict_countermeasure_response(strategy) do
    %{
      source_verification: effectiveness_for_strategy(strategy, :source_verification),
      fact_checking: effectiveness_for_strategy(strategy, :fact_checking),
      critical_thinking: effectiveness_for_strategy(strategy, :critical_thinking),
      media_literacy: effectiveness_for_strategy(strategy, :media_literacy)
    }
  end

  defp effectiveness_for_strategy(:gradual_erosion, :critical_thinking), do: 0.8
  defp effectiveness_for_strategy(:shock_replacement, :fact_checking), do: 0.9
  defp effectiveness_for_strategy(:recontextualization, :media_literacy), do: 0.7
  defp effectiveness_for_strategy(_, _), do: 0.6

  # Claim analysis functions

  defp analyze_linguistic_patterns(claim) do
    %{
      certainty_markers: count_certainty_markers(claim),
      hedging_markers: count_hedging_markers(claim),
      emotional_loading: calculate_emotional_loading(claim),
      complexity_score: calculate_complexity(claim)
    }
  end

  defp analyze_logical_structure(claim) do
    %{
      has_causal_claim: claim =~ ~r/\b(because|therefore|thus|hence|causes|leads to)\b/i,
      has_conditional: claim =~ ~r/\b(if|when|unless|provided)\b/i,
      has_universal: claim =~ ~r/\b(all|every|always|never|none)\b/i
    }
  end

  defp analyze_attributions(claim) do
    %{
      has_attribution: claim =~ ~r/\b(according to|said|stated|reported|claimed)\b/i,
      attribution_specificity: if(claim =~ ~r/\b(Dr\.|Prof\.|[A-Z][a-z]+ University)\b/, do: :high, else: :low),
      verifiable: claim =~ ~r/\b(doi|published|journal|study)\b/i
    }
  end

  defp analyze_magnitude_claims(claim) do
    %{
      has_quantifiers: claim =~ ~r/\b\d+%?\b/,
      extreme_language: Enum.any?(@magnitude_markers, &String.contains?(String.downcase(claim), &1)),
      comparative_claims: claim =~ ~r/\b(more|less|better|worse|higher|lower)\b/i
    }
  end

  defp analyze_context_fit(_claim, context) do
    %{
      context_provided: map_size(context) > 0,
      temporal_context: Map.has_key?(context, :date) or Map.has_key?(context, :time),
      source_context: Map.has_key?(context, :source)
    }
  end

  defp calculate_distortion_probability(claim) do
    indicators = [
      has_vague_sourcing?(claim),
      Enum.any?(@magnitude_markers, &String.contains?(String.downcase(claim), &1)),
      claim =~ ~r/\b(everyone|no one|always|never)\b/i,
      not (claim =~ ~r/\b\d{4}\b/)
    ]

    true_count = Enum.count(indicators, & &1)
    true_count / length(indicators)
  end

  defp suggest_verification_steps(claim) do
    steps = []

    steps = if has_vague_sourcing?(claim) do
      ["Identify and verify the specific source claimed" | steps]
    else
      steps
    end

    steps = if claim =~ ~r/\b\d+%?\b/ do
      ["Verify numerical claims against primary sources" | steps]
    else
      steps
    end

    steps = if claim =~ ~r/\b(study|research|scientists)\b/i do
      ["Locate the original study and verify methodology" | steps]
    else
      steps
    end

    if Enum.empty?(steps) do
      ["Cross-reference with multiple independent sources"]
    else
      Enum.reverse(steps)
    end
  end

  defp count_certainty_markers(text) do
    markers = ~w(definitely certainly absolutely clearly obviously undoubtedly)
    downcased = String.downcase(text)
    Enum.count(markers, &String.contains?(downcased, &1))
  end

  defp count_hedging_markers(text) do
    markers = ~w(maybe perhaps possibly might could potentially)
    downcased = String.downcase(text)
    Enum.count(markers, &String.contains?(downcased, &1))
  end

  defp calculate_emotional_loading(text) do
    emotional_words = ~w(outrageous shocking devastating wonderful amazing terrible horrible)
    downcased = String.downcase(text)
    count = Enum.count(emotional_words, &String.contains?(downcased, &1))
    min(1.0, count * 0.2)
  end

  defp calculate_complexity(text) do
    words = String.split(text)
    avg_word_length = Enum.sum(Enum.map(words, &String.length/1)) / max(1, length(words))
    sentence_count = length(String.split(text, ~r/[.!?]/))
    words_per_sentence = length(words) / max(1, sentence_count)

    # Simple readability proxy
    min(1.0, (avg_word_length / 10 + words_per_sentence / 30))
  end
end
