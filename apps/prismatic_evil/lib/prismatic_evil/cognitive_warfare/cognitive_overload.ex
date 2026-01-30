defmodule PrismaticEvil.CognitiveWarfare.CognitiveOverload do
  @moduledoc """
  Cognitive Overload Detection Module

  Detects and analyzes attacks that overwhelm cognitive processing capacity.
  Identifies information flooding, complexity escalation, and working memory exhaustion.

  ## Detection Focus

  This module performs DEFENSIVE detection and analysis:
  - Identifies cognitive overload tactics in content
  - Measures cognitive load indicators across multiple dimensions
  - Detects fatigue induction and capacity exhaustion patterns
  - Recommends cognitive protection strategies

  ## Overload Mechanism Detection

  ### 1. Information Flooding Detection
  Detection of excessive information designed to overwhelm processing.
  - **Markers**: Dense fact bombardment, rapid claim sequences, data dumping
  - **Detection**: Information density metrics, claim frequency analysis

  ### 2. Complexity Escalation Detection
  Detection of unnecessary complexity designed to exhaust analytical capacity.
  - **Markers**: Nested conditionals, technical jargon overload, abstraction stacking
  - **Detection**: Complexity markers, comprehension barrier patterns

  ### 3. Context Switching Forcing Detection
  Detection of rapid topic changes to fragment working memory.
  - **Markers**: Abrupt transitions, unrelated insertions, attention fragmentation
  - **Detection**: Topic coherence analysis, transition frequency metrics

  ### 4. Working Memory Exhaustion Detection
  Detection of content designed to exceed working memory limits.
  - **Markers**: Long dependency chains, deferred references, memory load stacking
  - **Detection**: Reference tracking, memory load estimation

  ### 5. Cognitive Resource Depletion Detection
  Detection of sustained cognitive demands designed to fatigue.
  - **Markers**: Extended processing requirements, no cognitive breaks, relentless pace
  - **Detection**: Sustained load metrics, recovery opportunity analysis

  ## Research Applications

  - Cognitive load management systems
  - Information filtering and prioritization tools
  - Cognitive capacity protection frameworks
  - Sustainable information consumption design
  """

  @overload_types [
    :information_flooding,
    :complexity_escalation,
    :context_switching,
    :working_memory_exhaustion,
    :cognitive_depletion
  ]

  @type overload_pattern :: %{
          type: overload_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          detection_basis: String.t(),
          cognitive_impact: cognitive_impact()
        }

  @type overload_type ::
          :information_flooding
          | :complexity_escalation
          | :context_switching
          | :working_memory_exhaustion
          | :cognitive_depletion

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type cognitive_impact :: %{
          affected_capacities: [atom()],
          overload_score: float(),
          recovery_time: float()
        }

  # Information flooding markers
  @flooding_markers [
    "furthermore",
    "additionally",
    "moreover",
    "also note",
    "not to mention",
    "on top of that",
    "besides",
    "in addition",
    "coupled with",
    "along with",
    "as well as",
    "together with"
  ]

  # Complexity escalation markers
  @complexity_markers [
    "specifically",
    "technically",
    "in particular",
    "to be precise",
    "more specifically",
    "nuanced",
    "intricate",
    "multifaceted",
    "interconnected",
    "underlying",
    "sophisticated",
    "comprehensive"
  ]

  # Context switching markers
  @switching_markers [
    "by the way",
    "speaking of",
    "on another note",
    "incidentally",
    "while we're at it",
    "tangentially",
    "separately",
    "unrelated but",
    "side note",
    "quick aside",
    "before I forget",
    "oh and"
  ]

  # Working memory exhaustion markers
  @memory_markers [
    "as mentioned earlier",
    "recall that",
    "remember",
    "as we discussed",
    "going back to",
    "referring to",
    "as noted above",
    "previously stated",
    "keep in mind",
    "don't forget",
    "bearing in mind",
    "considering what we said"
  ]

  # Cognitive depletion markers
  @depletion_markers [
    "now consider",
    "also evaluate",
    "additionally assess",
    "further analyze",
    "then examine",
    "next review",
    "also weigh",
    "furthermore consider",
    "subsequently",
    "continuing",
    "proceeding",
    "moving forward"
  ]

  @doc """
  Detects cognitive overload patterns in content.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  `{:ok, %{patterns: [...], confidence: float}}` with detected patterns and overall confidence.
  """
  @spec detect(content :: map(), depth :: atom()) :: {:ok, %{patterns: [overload_pattern()], confidence: float()}}
  def detect(content, depth \\ :standard) do
    text = extract_text(content)

    patterns =
      @overload_types
      |> Enum.flat_map(&detect_overload_type(&1, text, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    confidence = calculate_overall_confidence(patterns)

    {:ok, %{patterns: patterns, confidence: confidence}}
  end

  @doc """
  Quick scan for cognitive overload indicators.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_flooding_markers(text),
        scan_complexity_markers(text),
        scan_switching_markers(text),
        scan_memory_markers(text),
        scan_depletion_markers(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :cognitive_overload,
          subtype: type,
          indicator: marker,
          confidence: 0.4,
          severity: :low,
          domain: :cognitive_warfare
        }
      end)

    indicators
  end

  @doc """
  Analyzes cognitive load intensity in content.
  """
  @spec analyze_cognitive_load(content :: map(), opts :: keyword()) :: {:ok, map()}
  def analyze_cognitive_load(content, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)
    text = extract_text(content)

    analysis = %{
      information_density: calculate_information_density(text),
      complexity_level: calculate_complexity_level(text),
      context_switching_frequency: calculate_switching_frequency(text),
      working_memory_demand: calculate_memory_demand(text),
      depletion_pressure: calculate_depletion_pressure(text),
      overall_cognitive_load: calculate_overall_cognitive_load(text),
      load_indicators: identify_load_indicators(text),
      recommendations: generate_load_recommendations(text)
    }

    {:ok, analysis}
  end

  @doc """
  Measures cognitive load metrics for content stream.
  """
  @spec measure_stream_load(messages :: [map()], opts :: keyword()) :: {:ok, map()}
  def measure_stream_load(messages, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      cumulative_load: calculate_cumulative_load(messages),
      load_progression: calculate_load_progression(messages),
      recovery_gaps: identify_recovery_gaps(messages),
      fatigue_risk: calculate_fatigue_risk(messages),
      sustainable_consumption: assess_sustainability(messages),
      recommended_pacing: generate_pacing_recommendations(messages)
    }

    {:ok, analysis}
  end

  @doc """
  Identifies fatigue induction patterns in content.
  """
  @spec detect_fatigue_patterns(content :: map(), opts :: keyword()) :: {:ok, map()}
  def detect_fatigue_patterns(content, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)
    text = extract_text(content)

    analysis = %{
      sustained_load: calculate_sustained_load(text),
      recovery_opportunities: count_recovery_opportunities(text),
      fatigue_indicators: identify_fatigue_indicators(text),
      fatigue_risk_level: calculate_fatigue_risk_level(text),
      recommendations: generate_fatigue_recommendations(text)
    }

    {:ok, analysis}
  end

  # Detection Functions

  defp detect_overload_type(:information_flooding, text, depth) do
    downcased = String.downcase(text)

    if has_information_flooding?(downcased) do
      [
        %{
          type: :information_flooding,
          subtype: :fact_bombardment,
          confidence: calculate_confidence(:information_flooding, depth),
          severity: :high,
          evidence: extract_flooding_evidence(text),
          mechanism: "Overwhelms processing capacity through rapid, dense information delivery",
          detection_basis: "High density of additive information markers and claim stacking",
          cognitive_impact: %{
            affected_capacities: [:information_processing, :comprehension, :retention],
            overload_score: 0.8,
            recovery_time: 0.7
          }
        }
      ]
    else
      []
    end
  end

  defp detect_overload_type(:complexity_escalation, text, depth) do
    downcased = String.downcase(text)

    if has_complexity_escalation?(downcased) do
      [
        %{
          type: :complexity_escalation,
          subtype: :analytical_exhaustion,
          confidence: calculate_confidence(:complexity_escalation, depth),
          severity: :high,
          evidence: extract_complexity_evidence(text),
          mechanism: "Escalates complexity to exhaust analytical processing capacity",
          detection_basis: "Excessive precision markers and complexity layering patterns",
          cognitive_impact: %{
            affected_capacities: [:analytical_processing, :abstraction, :synthesis],
            overload_score: 0.75,
            recovery_time: 0.8
          }
        }
      ]
    else
      []
    end
  end

  defp detect_overload_type(:context_switching, text, depth) do
    downcased = String.downcase(text)

    if has_context_switching?(downcased) do
      [
        %{
          type: :context_switching,
          subtype: :attention_fragmentation,
          confidence: calculate_confidence(:context_switching, depth),
          severity: :medium,
          evidence: extract_switching_evidence(text),
          mechanism: "Forces rapid context switches to fragment working memory and attention",
          detection_basis: "High frequency of topic transitions and tangential insertions",
          cognitive_impact: %{
            affected_capacities: [:focus_maintenance, :context_integration, :coherent_understanding],
            overload_score: 0.65,
            recovery_time: 0.5
          }
        }
      ]
    else
      []
    end
  end

  defp detect_overload_type(:working_memory_exhaustion, text, depth) do
    downcased = String.downcase(text)

    if has_memory_exhaustion?(downcased) do
      [
        %{
          type: :working_memory_exhaustion,
          subtype: :reference_overload,
          confidence: calculate_confidence(:working_memory_exhaustion, depth),
          severity: :high,
          evidence: extract_memory_evidence(text),
          mechanism: "Creates dependency chains that exceed working memory capacity",
          detection_basis: "Excessive backward references and memory load stacking",
          cognitive_impact: %{
            affected_capacities: [:working_memory, :reference_tracking, :coherence_maintenance],
            overload_score: 0.8,
            recovery_time: 0.6
          }
        }
      ]
    else
      []
    end
  end

  defp detect_overload_type(:cognitive_depletion, text, depth) do
    downcased = String.downcase(text)

    if has_cognitive_depletion?(downcased) do
      [
        %{
          type: :cognitive_depletion,
          subtype: :resource_exhaustion,
          confidence: calculate_confidence(:cognitive_depletion, depth),
          severity: :high,
          evidence: extract_depletion_evidence(text),
          mechanism: "Sustains cognitive demands without recovery to deplete mental resources",
          detection_basis: "Continuous processing demands and sequential task requirements",
          cognitive_impact: %{
            affected_capacities: [:cognitive_stamina, :decision_quality, :sustained_attention],
            overload_score: 0.7,
            recovery_time: 0.9
          }
        }
      ]
    else
      []
    end
  end

  # Helper Functions

  defp extract_text(%{raw: text}) when is_binary(text), do: text
  defp extract_text(%{text: text}) when is_binary(text), do: text
  defp extract_text(%{content: text}) when is_binary(text), do: text
  defp extract_text(%{tokens: tokens}) when is_list(tokens), do: Enum.join(tokens, " ")
  defp extract_text(text) when is_binary(text), do: text
  defp extract_text(_), do: ""

  defp has_information_flooding?(text) do
    count = Enum.count(@flooding_markers, &String.contains?(text, &1))
    count >= 3
  end

  defp has_complexity_escalation?(text) do
    count = Enum.count(@complexity_markers, &String.contains?(text, &1))
    count >= 3
  end

  defp has_context_switching?(text) do
    count = Enum.count(@switching_markers, &String.contains?(text, &1))
    count >= 2
  end

  defp has_memory_exhaustion?(text) do
    count = Enum.count(@memory_markers, &String.contains?(text, &1))
    count >= 3
  end

  defp has_cognitive_depletion?(text) do
    count = Enum.count(@depletion_markers, &String.contains?(text, &1))
    count >= 3
  end

  # Marker scanning functions

  defp scan_flooding_markers(text) do
    downcased = String.downcase(text)

    @flooding_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :information_flooding})
  end

  defp scan_complexity_markers(text) do
    downcased = String.downcase(text)

    @complexity_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :complexity_escalation})
  end

  defp scan_switching_markers(text) do
    downcased = String.downcase(text)

    @switching_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :context_switching})
  end

  defp scan_memory_markers(text) do
    downcased = String.downcase(text)

    @memory_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :working_memory_exhaustion})
  end

  defp scan_depletion_markers(text) do
    downcased = String.downcase(text)

    @depletion_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :cognitive_depletion})
  end

  # Confidence calculation

  defp calculate_confidence(overload_type, depth) do
    base =
      case depth do
        :deep -> 0.85
        :standard -> 0.7
        :surface -> 0.5
      end

    modifier =
      case overload_type do
        :information_flooding -> 0.8
        :complexity_escalation -> 0.85
        :context_switching -> 0.7
        :working_memory_exhaustion -> 0.85
        :cognitive_depletion -> 0.75
        _ -> 0.7
      end

    base * modifier
  end

  defp calculate_overall_confidence(patterns) do
    if Enum.empty?(patterns) do
      0.0
    else
      patterns
      |> Enum.map(& &1.confidence)
      |> Enum.sum()
      |> Kernel./(length(patterns))
    end
  end

  # Evidence extraction functions

  defp extract_flooding_evidence(text) do
    downcased = String.downcase(text)

    @flooding_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.75, location: :text})
  end

  defp extract_complexity_evidence(text) do
    downcased = String.downcase(text)

    @complexity_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
  end

  defp extract_switching_evidence(text) do
    downcased = String.downcase(text)

    @switching_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
  end

  defp extract_memory_evidence(text) do
    downcased = String.downcase(text)

    @memory_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
  end

  defp extract_depletion_evidence(text) do
    downcased = String.downcase(text)

    @depletion_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.75, location: :text})
  end

  defp deduplicate_patterns(patterns) do
    patterns
    |> Enum.uniq_by(&{&1.type, &1.subtype})
  end

  defp calculate_composite_severity(patterns) do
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

  # Analysis helper functions

  defp calculate_information_density(text) do
    downcased = String.downcase(text)
    count = Enum.count(@flooding_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_complexity_level(text) do
    downcased = String.downcase(text)
    count = Enum.count(@complexity_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_switching_frequency(text) do
    downcased = String.downcase(text)
    count = Enum.count(@switching_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.15)
  end

  defp calculate_memory_demand(text) do
    downcased = String.downcase(text)
    count = Enum.count(@memory_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_depletion_pressure(text) do
    downcased = String.downcase(text)
    count = Enum.count(@depletion_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_overall_cognitive_load(text) do
    density = calculate_information_density(text)
    complexity = calculate_complexity_level(text)
    switching = calculate_switching_frequency(text)
    memory = calculate_memory_demand(text)
    depletion = calculate_depletion_pressure(text)

    density * 0.2 + complexity * 0.25 + switching * 0.15 + memory * 0.25 + depletion * 0.15
  end

  defp identify_load_indicators(text) do
    indicators = []

    indicators =
      if calculate_information_density(text) > 0.3 do
        ["High information density requiring sustained processing" | indicators]
      else
        indicators
      end

    indicators =
      if calculate_complexity_level(text) > 0.3 do
        ["Elevated complexity demanding analytical resources" | indicators]
      else
        indicators
      end

    indicators =
      if calculate_switching_frequency(text) > 0.3 do
        ["Frequent context switches fragmenting attention" | indicators]
      else
        indicators
      end

    indicators =
      if calculate_memory_demand(text) > 0.3 do
        ["High working memory demand from reference tracking" | indicators]
      else
        indicators
      end

    indicators =
      if calculate_depletion_pressure(text) > 0.3 do
        ["Sustained cognitive demands without recovery breaks" | indicators]
      else
        indicators
      end

    if Enum.empty?(indicators) do
      ["Cognitive load within normal sustainable range"]
    else
      Enum.reverse(indicators)
    end
  end

  defp generate_load_recommendations(text) do
    load = calculate_overall_cognitive_load(text)

    recommendations = []

    recommendations =
      if calculate_information_density(text) > 0.3 do
        ["Process information in smaller chunks with pauses for integration" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_complexity_level(text) > 0.3 do
        ["Request simplification or break down complex elements sequentially" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_switching_frequency(text) > 0.3 do
        ["Request focused discussion on one topic at a time" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_memory_demand(text) > 0.3 do
        ["Take notes to offload working memory and track references" | recommendations]
      else
        recommendations
      end

    recommendations =
      if load > 0.5 do
        ["Schedule cognitive breaks to prevent fatigue and maintain processing quality" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Content cognitive load is manageable for sustained engagement"]
    else
      Enum.reverse(recommendations)
    end
  end

  # Stream analysis helpers

  defp calculate_cumulative_load(messages) do
    loads =
      messages
      |> Enum.map(&extract_text/1)
      |> Enum.map(&calculate_overall_cognitive_load/1)

    total = Enum.sum(loads)

    %{
      total_load: Float.round(total, 2),
      average_load: if(length(loads) > 0, do: Float.round(total / length(loads), 2), else: 0.0),
      peak_load: if(Enum.empty?(loads), do: 0.0, else: Float.round(Enum.max(loads), 2))
    }
  end

  defp calculate_load_progression(messages) do
    if length(messages) < 2 do
      %{trend: :stable, progression: []}
    else
      loads =
        messages
        |> Enum.map(&extract_text/1)
        |> Enum.map(&calculate_overall_cognitive_load/1)

      first_half = Enum.take(loads, div(length(loads), 2))
      second_half = Enum.drop(loads, div(length(loads), 2))

      first_avg = if Enum.empty?(first_half), do: 0.0, else: Enum.sum(first_half) / length(first_half)
      second_avg = if Enum.empty?(second_half), do: 0.0, else: Enum.sum(second_half) / length(second_half)

      trend =
        cond do
          second_avg > first_avg * 1.2 -> :escalating
          second_avg < first_avg * 0.8 -> :decreasing
          true -> :stable
        end

      %{
        trend: trend,
        first_half_avg: Float.round(first_avg, 2),
        second_half_avg: Float.round(second_avg, 2),
        progression: Enum.map(loads, &Float.round(&1, 2))
      }
    end
  end

  defp identify_recovery_gaps(messages) do
    if length(messages) < 2 do
      %{gaps_found: 0, gap_ratio: 1.0, sufficient_recovery: true}
    else
      loads =
        messages
        |> Enum.map(&extract_text/1)
        |> Enum.map(&calculate_overall_cognitive_load/1)

      low_load_count = Enum.count(loads, &(&1 < 0.3))
      gap_ratio = low_load_count / length(loads)

      %{
        gaps_found: low_load_count,
        gap_ratio: Float.round(gap_ratio, 2),
        sufficient_recovery: gap_ratio >= 0.2
      }
    end
  end

  defp calculate_fatigue_risk(messages) do
    cumulative = calculate_cumulative_load(messages)
    progression = calculate_load_progression(messages)
    recovery = identify_recovery_gaps(messages)

    base_risk = cumulative.average_load * 0.4

    escalation_modifier =
      case progression.trend do
        :escalating -> 1.3
        :stable -> 1.0
        :decreasing -> 0.8
      end

    recovery_modifier = if recovery.sufficient_recovery, do: 0.8, else: 1.2

    risk_score = min(1.0, base_risk * escalation_modifier * recovery_modifier)

    cond do
      risk_score > 0.7 -> %{level: :high, score: Float.round(risk_score, 2), recommendation: "Reduce consumption rate immediately"}
      risk_score > 0.4 -> %{level: :moderate, score: Float.round(risk_score, 2), recommendation: "Schedule breaks and monitor fatigue signs"}
      true -> %{level: :low, score: Float.round(risk_score, 2), recommendation: "Current consumption is sustainable"}
    end
  end

  defp assess_sustainability(messages) do
    fatigue = calculate_fatigue_risk(messages)
    recovery = identify_recovery_gaps(messages)

    sustainable = fatigue.level != :high and recovery.sufficient_recovery

    %{
      is_sustainable: sustainable,
      fatigue_risk: fatigue.level,
      recovery_adequate: recovery.sufficient_recovery,
      recommendation: if(sustainable, do: "Continue with current pacing", else: "Reduce consumption rate and add breaks")
    }
  end

  defp generate_pacing_recommendations(messages) do
    fatigue = calculate_fatigue_risk(messages)
    progression = calculate_load_progression(messages)
    recovery = identify_recovery_gaps(messages)

    recommendations = []

    recommendations =
      if fatigue.level == :high do
        ["Take immediate cognitive break of at least 10-15 minutes" | recommendations]
      else
        recommendations
      end

    recommendations =
      if progression.trend == :escalating do
        ["Load is escalating - reduce intake or request simplification" | recommendations]
      else
        recommendations
      end

    recommendations =
      if not recovery.sufficient_recovery do
        ["Insert recovery gaps - lighter content or breaks between dense sections" | recommendations]
      else
        recommendations
      end

    recommendations =
      if length(messages) > 10 do
        ["Extended session detected - consider ending session and resuming later" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Current pacing is sustainable for continued engagement"]
    else
      Enum.reverse(recommendations)
    end
  end

  # Fatigue detection helpers

  defp calculate_sustained_load(text) do
    # Measure how much of the text maintains high cognitive load without breaks
    words = String.split(text, ~r/\s+/)
    word_count = length(words)

    if word_count < 50 do
      %{level: :low, score: 0.2}
    else
      load = calculate_overall_cognitive_load(text)

      # Longer text with high load = more sustained
      sustained_score = load * min(1.0, word_count / 200)

      cond do
        sustained_score > 0.6 -> %{level: :high, score: Float.round(sustained_score, 2)}
        sustained_score > 0.3 -> %{level: :moderate, score: Float.round(sustained_score, 2)}
        true -> %{level: :low, score: Float.round(sustained_score, 2)}
      end
    end
  end

  defp count_recovery_opportunities(text) do
    # Count paragraph breaks, section markers, and natural pauses
    paragraphs = String.split(text, ~r/\n\n+/)
    paragraph_count = length(paragraphs)

    # Simple sentences (short, clear) provide micro-recoveries
    sentences = String.split(text, ~r/[.!?]+/)
    short_sentences = Enum.count(sentences, fn s -> String.length(String.trim(s)) < 50 end)

    %{
      paragraph_breaks: paragraph_count - 1,
      short_sentences: short_sentences,
      total_opportunities: (paragraph_count - 1) + div(short_sentences, 3),
      assessment: if((paragraph_count - 1) + div(short_sentences, 3) >= 3, do: :adequate, else: :insufficient)
    }
  end

  defp identify_fatigue_indicators(text) do
    indicators = []

    sustained = calculate_sustained_load(text)
    recovery = count_recovery_opportunities(text)
    load = calculate_overall_cognitive_load(text)

    indicators =
      if sustained.level == :high do
        ["Sustained high cognitive demand without natural breaks" | indicators]
      else
        indicators
      end

    indicators =
      if recovery.assessment == :insufficient do
        ["Insufficient recovery opportunities in content structure" | indicators]
      else
        indicators
      end

    indicators =
      if load > 0.6 do
        ["Overall cognitive load exceeds sustainable threshold" | indicators]
      else
        indicators
      end

    indicators =
      if calculate_memory_demand(text) > 0.5 do
        ["High working memory demand may accelerate fatigue" | indicators]
      else
        indicators
      end

    if Enum.empty?(indicators) do
      ["No significant fatigue indicators detected"]
    else
      Enum.reverse(indicators)
    end
  end

  defp calculate_fatigue_risk_level(text) do
    sustained = calculate_sustained_load(text)
    recovery = count_recovery_opportunities(text)
    load = calculate_overall_cognitive_load(text)

    base_risk = load * 0.4 + sustained.score * 0.3
    recovery_modifier = if recovery.assessment == :adequate, do: 0.8, else: 1.2

    risk_score = min(1.0, base_risk * recovery_modifier)

    cond do
      risk_score > 0.6 -> %{level: :high, score: Float.round(risk_score, 2)}
      risk_score > 0.3 -> %{level: :moderate, score: Float.round(risk_score, 2)}
      true -> %{level: :low, score: Float.round(risk_score, 2)}
    end
  end

  defp generate_fatigue_recommendations(text) do
    fatigue_risk = calculate_fatigue_risk_level(text)
    sustained = calculate_sustained_load(text)
    recovery = count_recovery_opportunities(text)

    recommendations = []

    recommendations =
      if fatigue_risk.level == :high do
        ["High fatigue risk - take a cognitive break before continuing" | recommendations]
      else
        recommendations
      end

    recommendations =
      if sustained.level == :high do
        ["Content requires sustained attention - process in segments" | recommendations]
      else
        recommendations
      end

    recommendations =
      if recovery.assessment == :insufficient do
        ["Create your own recovery points - pause after each major concept" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_memory_demand(text) > 0.5 do
        ["Take notes to reduce memory load and prevent fatigue" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Fatigue risk is low - content is sustainable for continued engagement"]
    else
      Enum.reverse(recommendations)
    end
  end
end
