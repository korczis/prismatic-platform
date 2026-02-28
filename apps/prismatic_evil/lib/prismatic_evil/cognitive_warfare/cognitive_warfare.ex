defmodule PrismaticEvil.CognitiveWarfare do
  @moduledoc """
  Cognitive Warfare Analysis Engine

  Studies attacks on human cognition and decision-making processes.
  Integrates with PrismaticBifurcation for decision path analysis
  and PrismaticDeduction for reasoning pattern detection.

  ## Cognitive Attack Taxonomy

  ### 1. Cognitive Bias Exploitation
  Systematic exploitation of known cognitive biases:
  - Confirmation bias amplification
  - Anchoring manipulation
  - Availability cascade engineering
  - Affect heuristic hijacking

  ### 2. Attention Hijacking
  Techniques for capturing and directing attention:
  - Outrage manufacturing
  - Novelty flooding
  - Fear/threat signaling
  - Reward pathway activation

  ### 3. Decision Paralysis Induction
  Methods for disrupting decision-making:
  - Choice overload engineering
  - Uncertainty amplification
  - Contradictory information bombardment
  - Analysis paralysis triggers

  ### 4. Cognitive Overload Attacks
  Overwhelming cognitive processing capacity:
  - Information flooding
  - Complexity escalation
  - Context switching forcing
  - Working memory exhaustion

  ### 5. Metacognition Disruption
  Attacks on self-awareness and reflection:
  - Confidence manipulation
  - Self-doubt induction
  - Dunning-Kruger exploitation
  - Illusion of knowledge creation

  ## Psychological Foundations

  Based on research in:
  - Kahneman & Tversky's cognitive bias research
  - Cialdini's influence principles
  - Military cognitive warfare doctrine
  - Attention economy research

  ## Integration Points

  - `PrismaticBifurcation` - Decision tree corruption analysis
  - `PrismaticDeduction` - Reasoning pattern detection
  - `PrismaticLogic` - Logical fallacy identification
  - `PrismaticManipulation` - Influence technique correlation
  """

  alias PrismaticEvil.CognitiveWarfare.{
    BiasExploitation,
    AttentionHijacking,
    DecisionParalysis,
    CognitiveOverload,
    MetacognitionDisruption
  }

  @attack_types [
    :bias_exploitation,
    :attention_hijacking,
    :decision_paralysis,
    :cognitive_overload,
    :metacognition_disruption
  ]

  @type cognitive_attack :: %{
          type: attack_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          mechanism: mechanism_description(),
          target_function: cognitive_function(),
          indicators: [indicator()],
          bifurcation_impact: map()
        }

  @type attack_type ::
          :bias_exploitation
          | :attention_hijacking
          | :decision_paralysis
          | :cognitive_overload
          | :metacognition_disruption

  @type severity_level :: :low | :medium | :high | :critical

  @type mechanism_description :: %{
          technique: String.t(),
          psychological_basis: String.t(),
          exploitation_vector: String.t()
        }

  @type cognitive_function ::
          :attention
          | :memory
          | :reasoning
          | :decision_making
          | :metacognition
          | :emotional_regulation

  @type indicator :: %{
          signal: String.t(),
          weight: float(),
          context: map()
        }

  @doc """
  Analyzes content for cognitive warfare techniques.

  ## Parameters
  - `content` - Preprocessed content map
  - `opts` - Analysis options:
    - `:depth` - Analysis depth (:surface, :standard, :deep)
    - `:attack_types` - Specific attack types to detect
    - `:target_profile` - Optional cognitive profile of target

  ## Returns
  Analysis result with detected attacks and severity assessment.
  """
  @spec analyze(content :: map(), opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(content, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)
    types = Keyword.get(opts, :attack_types, @attack_types)

    attacks =
      types
      |> Task.async_stream(&detect_attack_type(&1, content, depth), timeout: 10_000)
      |> Enum.flat_map(fn
        {:ok, {:ok, %{patterns: patterns}}} when is_list(patterns) -> patterns
        {:ok, {:ok, patterns}} when is_list(patterns) -> patterns
        _ -> []
      end)

    cognitive_impact = assess_cognitive_impact(attacks)

    {:ok,
     %{
       patterns: attacks,
       attack_types_detected: extract_types(attacks),
       severity: assess_overall_severity(attacks),
       confidence: calculate_confidence(attacks, depth),
       cognitive_impact: cognitive_impact,
       decision_corruption_risk: assess_decision_risk(attacks),
       recommended_defenses: generate_defense_recommendations(attacks)
     }}
  end

  @doc """
  Quick scan for cognitive warfare indicators.
  """
  @spec quick_scan(content :: map()) :: {:ok, [map()]} | {:error, term()}
  def quick_scan(content) do
    indicators =
      [
        scan_bias_triggers(content),
        scan_attention_hooks(content),
        scan_paralysis_patterns(content),
        scan_overload_signals(content)
      ]
      |> List.flatten()

    {:ok, indicators}
  end

  @doc """
  Detects cognitive warfare techniques in a message stream.

  Particularly useful for analyzing conversation patterns
  that may be employing coordinated cognitive attacks.
  """
  @spec detect(messages :: [map()]) :: {:ok, [cognitive_attack()]} | {:error, term()}
  def detect(messages) do
    # Analyze temporal patterns in message stream
    temporal_patterns = analyze_temporal_patterns(messages)

    # Detect coordinated attacks across messages
    coordinated_attacks = detect_coordinated_attacks(messages, temporal_patterns)

    # Analyze escalation patterns
    escalation = analyze_escalation(messages)

    attacks =
      coordinated_attacks ++
        (if escalation.detected, do: [create_escalation_attack(escalation)], else: [])

    {:ok, attacks}
  end

  @doc """
  Simulates cognitive warfare campaign for research.

  Models how cognitive attacks affect decision-making over time.
  Integrates with PrismaticBifurcation for decision tree analysis.
  """
  @spec simulate_campaign(
          target_profile :: map(),
          attack_strategy :: atom(),
          opts :: keyword()
        ) :: {:ok, map()}
  def simulate_campaign(target_profile, attack_strategy, opts \\ []) do
    duration = Keyword.get(opts, :duration, 10)
    intensity = Keyword.get(opts, :intensity, :moderate)

    simulation = %{
      target_profile: anonymize_profile(target_profile),
      strategy: attack_strategy,
      duration: duration,
      intensity: intensity,
      attack_sequence: generate_attack_sequence(attack_strategy, target_profile, duration),
      predicted_cognitive_degradation: model_degradation(target_profile, attack_strategy, duration),
      decision_quality_trajectory: model_decision_quality(target_profile, attack_strategy, duration),
      resistance_factors: identify_resistance_factors(target_profile),
      vulnerability_exploitation: map_vulnerability_exploitation(target_profile, attack_strategy)
    }

    {:ok, simulation}
  end

  @doc """
  Analyzes cognitive load from content.

  Measures the cognitive demands placed on the reader/receiver.
  """
  @spec analyze_cognitive_load(content :: term()) :: {:ok, map()}
  def analyze_cognitive_load(content) do
    text = extract_text(content)

    load_analysis = %{
      information_density: calculate_information_density(text),
      complexity_score: calculate_complexity_score(text),
      contradiction_density: detect_contradictions(text),
      context_switching_demands: analyze_context_switches(text),
      working_memory_load: estimate_working_memory_load(text),
      overall_cognitive_load: :medium,
      overload_risk: false
    }

    # Calculate overall load
    load_score =
      (load_analysis.information_density +
         load_analysis.complexity_score +
         load_analysis.context_switching_demands) / 3

    load_analysis =
      load_analysis
      |> Map.put(:overall_cognitive_load, load_to_level(load_score))
      |> Map.put(:overload_risk, load_score > 0.8)

    {:ok, load_analysis}
  end

  # Detection Functions

  defp detect_attack_type(:bias_exploitation, content, depth) do
    BiasExploitation.detect(content, depth)
  end

  defp detect_attack_type(:attention_hijacking, content, depth) do
    AttentionHijacking.detect(content, depth)
  end

  defp detect_attack_type(:decision_paralysis, content, depth) do
    DecisionParalysis.detect(content, depth)
  end

  defp detect_attack_type(:cognitive_overload, content, depth) do
    CognitiveOverload.detect(content, depth)
  end

  defp detect_attack_type(:metacognition_disruption, content, depth) do
    MetacognitionDisruption.detect(content, depth)
  end

  # Quick Scan Functions

  defp scan_bias_triggers(content) do
    text = extract_text(content)

    triggers = []

    # Confirmation bias triggers
    triggers =
      if text =~ ~r/\b(as you already know|you've always|confirms what)\b/i do
        [
          %{
            type: :cognitive_warfare,
            subtype: :confirmation_bias_trigger,
            indicator: "Confirmation bias activation language",
            confidence: 0.6,
            severity: :medium,
            domain: :cognitive_warfare
          }
          | triggers
        ]
      else
        triggers
      end

    # Anchoring triggers
    triggers =
      if text =~ ~r/\b(first|initially|to start|before anything)\b/i and text =~ ~r/\b\d+\b/ do
        [
          %{
            type: :cognitive_warfare,
            subtype: :anchoring_setup,
            indicator: "Potential anchoring setup",
            confidence: 0.5,
            severity: :low,
            domain: :cognitive_warfare
          }
          | triggers
        ]
      else
        triggers
      end

    triggers
  end

  defp scan_attention_hooks(content) do
    text = extract_text(content)

    hooks = []

    # Outrage hooks
    hooks =
      if text =~ ~r/\b(outrageous|unbelievable|shocking|scandal|exposed)\b/i do
        [
          %{
            type: :cognitive_warfare,
            subtype: :outrage_hook,
            indicator: "Outrage-triggering language",
            confidence: 0.7,
            severity: :medium,
            domain: :cognitive_warfare
          }
          | hooks
        ]
      else
        hooks
      end

    # Fear hooks
    hooks =
      if text =~ ~r/\b(dangerous|threat|risk|warning|urgent|immediately)\b/i do
        [
          %{
            type: :cognitive_warfare,
            subtype: :fear_hook,
            indicator: "Fear-triggering language",
            confidence: 0.6,
            severity: :medium,
            domain: :cognitive_warfare
          }
          | hooks
        ]
      else
        hooks
      end

    hooks
  end

  defp scan_paralysis_patterns(content) do
    text = extract_text(content)

    patterns = []

    # Choice overload
    patterns =
      if count_options(text) > 5 do
        [
          %{
            type: :cognitive_warfare,
            subtype: :choice_overload,
            indicator: "Excessive options presented",
            confidence: 0.5,
            severity: :low,
            domain: :cognitive_warfare
          }
          | patterns
        ]
      else
        patterns
      end

    # Uncertainty amplification
    patterns =
      if text =~ ~r/\b(unclear|uncertain|unknown|unpredictable|impossible to know)\b/i do
        [
          %{
            type: :cognitive_warfare,
            subtype: :uncertainty_amplification,
            indicator: "Uncertainty-emphasizing language",
            confidence: 0.5,
            severity: :low,
            domain: :cognitive_warfare
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp scan_overload_signals(content) do
    text = extract_text(content)

    signals = []

    # Information density check
    word_count = length(String.split(text))
    unique_concepts = estimate_unique_concepts(text)

    signals =
      if unique_concepts > word_count * 0.3 do
        [
          %{
            type: :cognitive_warfare,
            subtype: :information_flood,
            indicator: "High information density",
            confidence: 0.4,
            severity: :low,
            domain: :cognitive_warfare
          }
          | signals
        ]
      else
        signals
      end

    signals
  end

  # Stream Analysis Functions

  defp analyze_temporal_patterns(messages) do
    timestamps =
      messages
      |> Enum.map(&Map.get(&1, :timestamp))
      |> Enum.filter(& &1)

    %{
      message_count: length(messages),
      time_span: calculate_time_span(timestamps),
      burst_patterns: detect_burst_patterns(timestamps),
      escalation_detected: detect_temporal_escalation(messages)
    }
  end

  defp detect_coordinated_attacks(messages, temporal_patterns) do
    attacks = []

    # Detect coordinated bias exploitation
    attacks =
      if has_coordinated_bias_attacks?(messages) do
        [
          %{
            type: :bias_exploitation,
            subtype: :coordinated_confirmation,
            confidence: 0.7,
            severity: :high,
            mechanism: %{
              technique: "Coordinated confirmation bias activation",
              psychological_basis: "Multiple sources reinforce same bias pattern",
              exploitation_vector: "Social proof + confirmation bias"
            },
            target_function: :reasoning,
            indicators: extract_coordination_indicators(messages),
            bifurcation_impact: %{
              affected_decisions: [:belief_formation, :source_evaluation],
              corruption_probability: 0.6
            }
          }
          | attacks
        ]
      else
        attacks
      end

    # Detect attention saturation attacks
    attacks =
      if temporal_patterns.burst_patterns != [] do
        [
          %{
            type: :attention_hijacking,
            subtype: :attention_saturation,
            confidence: 0.6,
            severity: :medium,
            mechanism: %{
              technique: "Rapid message bursts to overwhelm attention",
              psychological_basis: "Attention as limited resource",
              exploitation_vector: "Temporal flooding"
            },
            target_function: :attention,
            indicators: [%{signal: "Message bursts detected", weight: 0.6, context: temporal_patterns}],
            bifurcation_impact: %{
              affected_decisions: [:information_filtering, :priority_assessment],
              corruption_probability: 0.5
            }
          }
          | attacks
        ]
      else
        attacks
      end

    attacks
  end

  defp analyze_escalation(messages) do
    # Analyze emotional/intensity escalation across messages
    intensities =
      messages
      |> Enum.map(&calculate_message_intensity/1)

    trend = calculate_trend(intensities)

    %{
      detected: trend > 0.3,
      trend: trend,
      peak_intensity: Enum.max(intensities, fn -> 0 end),
      escalation_rate: trend
    }
  end

  defp create_escalation_attack(escalation) do
    %{
      type: :metacognition_disruption,
      subtype: :emotional_escalation,
      confidence: min(0.9, 0.5 + escalation.trend),
      severity: if(escalation.peak_intensity > 0.8, do: :high, else: :medium),
      mechanism: %{
        technique: "Gradual emotional escalation",
        psychological_basis: "Emotional arousal impairs metacognitive monitoring",
        exploitation_vector: "Incremental intensity increase"
      },
      target_function: :emotional_regulation,
      indicators: [
        %{signal: "Escalation trend: #{escalation.trend}", weight: 0.7, context: %{}}
      ],
      bifurcation_impact: %{
        affected_decisions: [:emotional_response, :rational_evaluation],
        corruption_probability: escalation.trend
      }
    }
  end

  # Cognitive Impact Assessment

  defp assess_cognitive_impact(attacks) do
    if Enum.empty?(attacks) do
      %{
        overall_impact: :minimal,
        affected_functions: [],
        degradation_risk: :low
      }
    else
      affected_functions =
        attacks
        |> Enum.map(&Map.get(&1, :target_function, Map.get(&1, :subtype, :unknown)))
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()

      severity_score =
        attacks
        |> Enum.map(&severity_to_score/1)
        |> Enum.sum()

      %{
        overall_impact: score_to_impact(severity_score),
        affected_functions: affected_functions,
        degradation_risk: assess_degradation_risk(attacks, affected_functions),
        primary_target: most_targeted_function(attacks)
      }
    end
  end

  defp assess_decision_risk(attacks) do
    decision_affecting =
      attacks
      |> Enum.filter(&affects_decision_making?/1)

    if Enum.empty?(decision_affecting) do
      %{risk_level: :low, affected_decision_types: []}
    else
      affected_types =
        decision_affecting
        |> Enum.flat_map(&get_affected_decisions/1)
        |> Enum.uniq()

      %{
        risk_level: length_to_risk(length(decision_affecting)),
        affected_decision_types: affected_types,
        corruption_probability: calculate_corruption_probability(decision_affecting)
      }
    end
  end

  defp generate_defense_recommendations(attacks) do
    attacks
    |> Enum.flat_map(&defense_for_attack/1)
    |> Enum.uniq_by(& &1.type)
  end

  defp defense_for_attack(%{type: :bias_exploitation}) do
    [
      %{
        type: :debiasing,
        recommendation: "Apply structured debiasing techniques before decisions",
        effectiveness: 0.7
      },
      %{
        type: :devils_advocate,
        recommendation: "Actively seek contradicting information",
        effectiveness: 0.65
      }
    ]
  end

  defp defense_for_attack(%{type: :attention_hijacking}) do
    [
      %{
        type: :attention_management,
        recommendation: "Implement attention breaks and controlled information intake",
        effectiveness: 0.6
      }
    ]
  end

  defp defense_for_attack(%{type: :decision_paralysis}) do
    [
      %{
        type: :decision_framework,
        recommendation: "Use predefined decision frameworks to limit option overload",
        effectiveness: 0.75
      }
    ]
  end

  defp defense_for_attack(%{type: :cognitive_overload}) do
    [
      %{
        type: :information_triage,
        recommendation: "Implement strict information triage and processing limits",
        effectiveness: 0.7
      }
    ]
  end

  defp defense_for_attack(%{type: :metacognition_disruption}) do
    [
      %{
        type: :metacognitive_training,
        recommendation: "Practice metacognitive awareness and emotional regulation",
        effectiveness: 0.6
      }
    ]
  end

  defp defense_for_attack(_), do: []

  # Helper Functions

  defp extract_text(%{raw: text}) when is_binary(text), do: text
  defp extract_text(%{tokens: tokens}) when is_list(tokens), do: Enum.join(tokens, " ")
  defp extract_text(_), do: ""

  defp extract_types(attacks) do
    attacks |> Enum.map(& &1.type) |> Enum.uniq()
  end

  defp assess_overall_severity(attacks) do
    if Enum.empty?(attacks) do
      :low
    else
      attacks
      |> Enum.map(& &1.severity)
      |> Enum.max_by(&severity_to_score/1)
    end
  end

  defp calculate_confidence(attacks, depth) do
    base = case depth do
      :deep -> 0.85
      :standard -> 0.7
      :surface -> 0.5
    end

    if Enum.empty?(attacks) do
      base * 0.8
    else
      avg_confidence = Enum.sum(Enum.map(attacks, & &1.confidence)) / length(attacks)
      (base + avg_confidence) / 2
    end
  end

  defp severity_to_score(%{severity: :critical}), do: 4
  defp severity_to_score(%{severity: :high}), do: 3
  defp severity_to_score(%{severity: :medium}), do: 2
  defp severity_to_score(%{severity: :low}), do: 1
  defp severity_to_score(_), do: 0

  defp score_to_impact(score) when score >= 8, do: :critical
  defp score_to_impact(score) when score >= 5, do: :significant
  defp score_to_impact(score) when score >= 2, do: :moderate
  defp score_to_impact(_), do: :minimal

  defp assess_degradation_risk(attacks, affected_functions) do
    attack_count = length(attacks)
    function_count = length(affected_functions)

    cond do
      attack_count >= 4 or function_count >= 3 -> :critical
      attack_count >= 2 or function_count >= 2 -> :high
      attack_count >= 1 -> :moderate
      true -> :low
    end
  end

  defp most_targeted_function(attacks) do
    attacks
    |> Enum.group_by(&Map.get(&1, :target_function, Map.get(&1, :subtype, :unknown)))
    |> Enum.max_by(fn {_k, v} -> length(v) end, fn -> {:unknown, []} end)
    |> elem(0)
  end

  defp affects_decision_making?(%{target_function: func}) do
    func in [:decision_making, :reasoning, :metacognition]
  end

  defp affects_decision_making?(%{bifurcation_impact: %{affected_decisions: decisions}})
       when is_list(decisions) and length(decisions) > 0,
       do: true

  defp affects_decision_making?(_), do: false

  defp get_affected_decisions(%{bifurcation_impact: %{affected_decisions: decisions}}), do: decisions
  defp get_affected_decisions(_), do: []

  defp length_to_risk(count) when count >= 3, do: :critical
  defp length_to_risk(count) when count >= 2, do: :high
  defp length_to_risk(count) when count >= 1, do: :medium
  defp length_to_risk(_), do: :low

  defp calculate_corruption_probability(attacks) do
    if Enum.empty?(attacks) do
      0.0
    else
      probs =
        attacks
        |> Enum.map(&get_in(&1, [:bifurcation_impact, :corruption_probability]))
        |> Enum.filter(& &1)

      if Enum.empty?(probs), do: 0.3, else: Enum.max(probs)
    end
  end

  defp count_options(text) do
    # Count potential options/choices in text
    option_markers = ~r/\b(option|choice|alternative|or|either)\b/i
    length(Regex.scan(option_markers, text))
  end

  defp estimate_unique_concepts(text) do
    # Estimate number of unique concepts (simplified)
    text
    |> String.downcase()
    |> String.split(~r/\s+/)
    |> Enum.filter(&(String.length(&1) > 5))
    |> Enum.uniq()
    |> length()
  end

  defp calculate_time_span([]), do: 0
  defp calculate_time_span([_]), do: 0
  defp calculate_time_span(timestamps) do
    sorted = Enum.sort(timestamps)
    DateTime.diff(List.last(sorted), List.first(sorted), :second)
  end

  defp detect_burst_patterns(timestamps) when length(timestamps) < 3, do: []
  defp detect_burst_patterns(timestamps) do
    # Detect rapid message sequences
    timestamps
    |> Enum.sort()
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [t1, t2] -> DateTime.diff(t2, t1, :second) < 5 end)
    |> length()
    |> then(fn burst_count -> if burst_count > 2, do: [:rapid_fire], else: [] end)
  end

  defp detect_temporal_escalation(messages) do
    intensities = Enum.map(messages, &calculate_message_intensity/1)
    calculate_trend(intensities) > 0.3
  end

  defp has_coordinated_bias_attacks?(messages) do
    # Check if multiple messages reinforce same bias pattern
    bias_markers = Enum.map(messages, &detect_bias_markers/1)

    common_markers =
      bias_markers
      |> List.flatten()
      |> Enum.frequencies()
      |> Enum.filter(fn {_k, v} -> v >= 2 end)

    length(common_markers) > 0
  end

  defp detect_bias_markers(%{content: text}) when is_binary(text) do
    detect_bias_markers(text)
  end

  defp detect_bias_markers(text) when is_binary(text) do
    markers = []

    markers =
      if text =~ ~r/\b(confirms|proves|shows that)\b/i do
        [:confirmation | markers]
      else
        markers
      end

    markers =
      if text =~ ~r/\b(everyone|all|nobody|always|never)\b/i do
        [:absolutism | markers]
      else
        markers
      end

    markers
  end

  defp detect_bias_markers(_), do: []

  defp extract_coordination_indicators(messages) do
    [%{signal: "Multiple messages with aligned bias triggers", weight: 0.7, context: %{count: length(messages)}}]
  end

  defp calculate_message_intensity(%{content: text}) when is_binary(text) do
    calculate_message_intensity(text)
  end

  defp calculate_message_intensity(text) when is_binary(text) do
    emotional_words = ~w(outrageous shocking terrible amazing incredible urgent critical)
    punctuation_intensity = (length(String.split(text, "!")) - 1) * 0.1
    caps_ratio = count_caps(text) / max(String.length(text), 1)

    word_intensity =
      emotional_words
      |> Enum.count(&String.contains?(String.downcase(text), &1))
      |> Kernel.*(0.15)

    min(1.0, punctuation_intensity + caps_ratio + word_intensity)
  end

  defp calculate_message_intensity(_), do: 0.0

  defp count_caps(text) do
    text
    |> String.graphemes()
    |> Enum.count(&(&1 == String.upcase(&1) and &1 =~ ~r/[A-Z]/))
  end

  defp calculate_trend([]), do: 0.0
  defp calculate_trend([_]), do: 0.0
  defp calculate_trend(values) do
    # Simple linear trend calculation
    n = length(values)
    indexed = Enum.with_index(values)

    sum_x = n * (n - 1) / 2
    sum_y = Enum.sum(values)
    sum_xy = Enum.sum(Enum.map(indexed, fn {v, i} -> v * i end))
    sum_x2 = Enum.sum(Enum.map(0..(n - 1), &(&1 * &1)))

    denominator = n * sum_x2 - sum_x * sum_x

    if denominator == 0 do
      0.0
    else
      (n * sum_xy - sum_x * sum_y) / denominator
    end
  end

  # Cognitive Load Analysis

  defp calculate_information_density(text) do
    words = String.split(text)
    unique = Enum.uniq(words)

    if length(words) == 0 do
      0.0
    else
      length(unique) / length(words)
    end
  end

  defp calculate_complexity_score(text) do
    words = String.split(text)

    if Enum.empty?(words) do
      0.0
    else
      avg_length = Enum.sum(Enum.map(words, &String.length/1)) / length(words)
      min(1.0, avg_length / 12)
    end
  end

  defp detect_contradictions(text) do
    # Simplified contradiction detection
    contradiction_patterns = [
      {~r/\bbut\b/i, 0.2},
      {~r/\bhowever\b/i, 0.2},
      {~r/\bon the other hand\b/i, 0.3},
      {~r/\bcontrary to\b/i, 0.4}
    ]

    contradiction_patterns
    |> Enum.filter(fn {pattern, _} -> text =~ pattern end)
    |> Enum.map(fn {_, score} -> score end)
    |> Enum.sum()
    |> min(1.0)
  end

  defp analyze_context_switches(text) do
    # Count topic transitions
    transition_markers = ~r/\b(also|additionally|furthermore|meanwhile|separately)\b/i
    switches = length(Regex.scan(transition_markers, text))
    min(1.0, switches * 0.2)
  end

  defp estimate_working_memory_load(text) do
    # Estimate based on sentence complexity and reference tracking
    sentences = String.split(text, ~r/[.!?]/)
    avg_sentence_length = Enum.sum(Enum.map(sentences, &length(String.split(&1)))) / max(1, length(sentences))

    # Pronouns require working memory to track referents
    pronoun_count = length(Regex.scan(~r/\b(he|she|it|they|this|that|these|those)\b/i, text))

    min(1.0, avg_sentence_length / 30 + pronoun_count * 0.05)
  end

  defp load_to_level(score) when score >= 0.8, do: :overwhelming
  defp load_to_level(score) when score >= 0.6, do: :high
  defp load_to_level(score) when score >= 0.4, do: :medium
  defp load_to_level(_), do: :low

  # Simulation Functions

  defp anonymize_profile(profile) do
    profile
    |> Map.drop([:name, :email, :id, :personal_data])
    |> Map.put(:anonymized, true)
  end

  defp generate_attack_sequence(strategy, _target, duration) do
    1..duration
    |> Enum.map(fn step ->
      %{
        step: step,
        attack_type: select_attack_for_strategy(strategy, step),
        intensity: calculate_intensity_for_step(strategy, step, duration)
      }
    end)
  end

  defp select_attack_for_strategy(:gradual_erosion, step) do
    types = [:bias_exploitation, :attention_hijacking, :metacognition_disruption]
    Enum.at(types, rem(step - 1, length(types)))
  end

  defp select_attack_for_strategy(:blitz, _step), do: :cognitive_overload
  defp select_attack_for_strategy(:precision, _step), do: :bias_exploitation
  defp select_attack_for_strategy(_, _step), do: :attention_hijacking

  defp calculate_intensity_for_step(:gradual_erosion, step, duration) do
    step / duration
  end

  defp calculate_intensity_for_step(:blitz, _step, _duration), do: 0.9
  defp calculate_intensity_for_step(_, step, duration), do: 0.5 + (step / duration) * 0.3

  defp model_degradation(_target, _strategy, duration) do
    1..duration
    |> Enum.map(fn step ->
      %{step: step, cognitive_capacity: max(0.3, 1.0 - step * 0.05)}
    end)
  end

  defp model_decision_quality(_target, _strategy, duration) do
    1..duration
    |> Enum.map(fn step ->
      %{step: step, decision_quality: max(0.4, 1.0 - step * 0.04)}
    end)
  end

  defp identify_resistance_factors(profile) do
    factors = []

    factors =
      if Map.get(profile, :critical_thinking_training, false) do
        [%{factor: :critical_thinking, strength: 0.7} | factors]
      else
        factors
      end

    factors =
      if Map.get(profile, :media_literacy, 0) > 0.5 do
        [%{factor: :media_literacy, strength: Map.get(profile, :media_literacy)} | factors]
      else
        factors
      end

    factors =
      if Map.get(profile, :emotional_stability, 0) > 0.6 do
        [%{factor: :emotional_stability, strength: Map.get(profile, :emotional_stability)} | factors]
      else
        factors
      end

    factors
  end

  defp map_vulnerability_exploitation(profile, _strategy) do
    vulnerabilities = Map.get(profile, :vulnerabilities, [])

    Enum.map(vulnerabilities, fn vuln ->
      %{
        vulnerability: vuln,
        exploitation_technique: technique_for_vulnerability(vuln),
        expected_effectiveness: 0.5 + :rand.uniform() * 0.3
      }
    end)
  end

  defp technique_for_vulnerability(:confirmation_bias), do: :bias_exploitation
  defp technique_for_vulnerability(:attention_deficit), do: :attention_hijacking
  defp technique_for_vulnerability(:decision_anxiety), do: :decision_paralysis
  defp technique_for_vulnerability(_), do: :cognitive_overload
end
