defmodule PrismaticEvil.CognitiveWarfare.AttentionHijacking do
  @moduledoc """
  Attention Hijacking Detection Module

  Detects and analyzes patterns designed to capture and misdirect attention.
  Identifies outrage manufacturing, novelty flooding, fear signaling, and distraction patterns.

  ## Detection Focus

  This module performs DEFENSIVE detection and analysis:
  - Identifies attention manipulation patterns in content
  - Detects salience exploitation and focus hijacking
  - Analyzes novelty flooding and outrage manufacturing
  - Recommends attention protection strategies

  ## Hijacking Mechanism Detection

  ### 1. Outrage Manufacturing Detection
  Detection of content designed to trigger anger and moral outrage.
  - **Markers**: Inflammatory language, villainization, moral boundary violations
  - **Detection**: Outrage trigger density, emotional escalation patterns

  ### 2. Novelty Flooding Detection
  Detection of excessive novelty designed to overwhelm filtering capacity.
  - **Markers**: Constant new claims, rapid topic shifting, information cascades
  - **Detection**: Novelty rate analysis, topic coherence metrics

  ### 3. Fear/Threat Signaling Detection
  Detection of fear-based attention capture techniques.
  - **Markers**: Threat language, danger emphasis, survival triggers
  - **Detection**: Fear marker density, threat framing analysis

  ### 4. Curiosity Gap Exploitation Detection
  Detection of manipulative curiosity triggers.
  - **Markers**: Incomplete information, teaser patterns, cliffhangers
  - **Detection**: Gap creation patterns, information withholding analysis

  ### 5. Salience Manipulation Detection
  Detection of artificial salience amplification.
  - **Markers**: Emphasis manipulation, priority distortion, relevance fabrication
  - **Detection**: Salience marker analysis, attention direction patterns

  ## Research Applications

  - Attention manipulation detection systems
  - Focus protection mechanisms
  - Information diet analysis tools
  - Digital wellbeing frameworks
  """

  @hijacking_types [
    :outrage_manufacturing,
    :novelty_flooding,
    :fear_signaling,
    :curiosity_gap_exploitation,
    :salience_manipulation
  ]

  @type hijacking_pattern :: %{
          type: hijacking_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          detection_basis: String.t(),
          attention_impact: attention_impact()
        }

  @type hijacking_type ::
          :outrage_manufacturing
          | :novelty_flooding
          | :fear_signaling
          | :curiosity_gap_exploitation
          | :salience_manipulation

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type attention_impact :: %{
          affected_capacities: [atom()],
          hijacking_score: float(),
          recovery_difficulty: float()
        }

  # Outrage manufacturing markers
  @outrage_markers [
    "outrageous",
    "unbelievable",
    "shocking",
    "disgusting",
    "shameful",
    "unacceptable",
    "infuriating",
    "enraging",
    "despicable",
    "how dare",
    "cannot believe",
    "absolutely wrong",
    "moral failure"
  ]

  # Novelty flooding markers
  @novelty_markers [
    "breaking",
    "just in",
    "new development",
    "update",
    "latest",
    "just released",
    "brand new",
    "never before",
    "first time",
    "unprecedented",
    "exclusive",
    "developing story"
  ]

  # Fear/threat signaling markers
  @fear_markers [
    "danger",
    "threat",
    "warning",
    "alert",
    "urgent",
    "critical",
    "emergency",
    "deadly",
    "harmful",
    "risk",
    "unsafe",
    "terrifying",
    "alarming",
    "devastating"
  ]

  # Curiosity gap markers
  @curiosity_markers [
    "you won't believe",
    "what happens next",
    "the secret",
    "they don't want you to know",
    "hidden truth",
    "find out",
    "discover",
    "revealed",
    "the real reason",
    "shocking truth",
    "wait until you see",
    "number X will shock you"
  ]

  # Salience manipulation markers
  @salience_markers [
    "important",
    "crucial",
    "essential",
    "must see",
    "must know",
    "can't miss",
    "critical",
    "vital",
    "key",
    "pay attention",
    "don't ignore",
    "this matters"
  ]

  @doc """
  Detects attention hijacking patterns in content.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  `{:ok, %{patterns: [...], confidence: float}}` with detected patterns and overall confidence.
  """
  @spec detect(content :: map(), depth :: atom()) :: {:ok, %{patterns: [hijacking_pattern()], confidence: float()}}
  def detect(content, depth \\ :standard) do
    text = extract_text(content)

    patterns =
      @hijacking_types
      |> Enum.flat_map(&detect_hijacking_type(&1, text, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    confidence = calculate_overall_confidence(patterns)

    {:ok, %{patterns: patterns, confidence: confidence}}
  end

  @doc """
  Quick scan for attention hijacking indicators.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_outrage_markers(text),
        scan_novelty_markers(text),
        scan_fear_markers(text),
        scan_curiosity_markers(text),
        scan_salience_markers(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :attention_hijacking,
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
  Analyzes attention capture intensity in content.
  """
  @spec analyze_attention_load(content :: map(), opts :: keyword()) :: {:ok, map()}
  def analyze_attention_load(content, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)
    text = extract_text(content)

    analysis = %{
      outrage_level: calculate_outrage_level(text),
      novelty_density: calculate_novelty_density(text),
      fear_intensity: calculate_fear_intensity(text),
      curiosity_gap_score: calculate_curiosity_score(text),
      salience_manipulation_level: calculate_salience_level(text),
      overall_hijacking_risk: calculate_overall_hijacking_risk(text),
      attention_drains: identify_attention_drains(text),
      recommendations: generate_attention_recommendations(text)
    }

    {:ok, analysis}
  end

  @doc """
  Detects distraction patterns in a message stream.
  """
  @spec detect_distraction_patterns(messages :: [map()], opts :: keyword()) :: {:ok, map()}
  def detect_distraction_patterns(messages, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      topic_coherence: calculate_topic_coherence(messages),
      novelty_rate: calculate_novelty_rate(messages),
      emotional_volatility: calculate_emotional_volatility(messages),
      attention_fragmentation: calculate_fragmentation(messages),
      distraction_risk: calculate_distraction_risk(messages),
      recommended_filters: generate_filter_recommendations(messages)
    }

    {:ok, analysis}
  end

  # Detection Functions

  defp detect_hijacking_type(:outrage_manufacturing, text, depth) do
    downcased = String.downcase(text)

    if has_outrage_manufacturing?(downcased) do
      [
        %{
          type: :outrage_manufacturing,
          subtype: :moral_outrage_trigger,
          confidence: calculate_confidence(:outrage_manufacturing, depth),
          severity: :high,
          evidence: extract_outrage_evidence(text),
          mechanism: "Triggers moral outrage to capture attention and bypass rational evaluation",
          detection_basis: "High density of inflammatory language and moral violation framing",
          attention_impact: %{
            affected_capacities: [:focus_control, :emotional_regulation, :rational_evaluation],
            hijacking_score: 0.8,
            recovery_difficulty: 0.7
          }
        }
      ]
    else
      []
    end
  end

  defp detect_hijacking_type(:novelty_flooding, text, depth) do
    downcased = String.downcase(text)

    if has_novelty_flooding?(downcased) do
      [
        %{
          type: :novelty_flooding,
          subtype: :information_cascade,
          confidence: calculate_confidence(:novelty_flooding, depth),
          severity: :medium,
          evidence: extract_novelty_evidence(text),
          mechanism: "Overwhelms attention filtering through constant novelty stimulation",
          detection_basis: "Excessive novelty markers and urgency language patterns",
          attention_impact: %{
            affected_capacities: [:information_filtering, :priority_assessment, :depth_processing],
            hijacking_score: 0.65,
            recovery_difficulty: 0.5
          }
        }
      ]
    else
      []
    end
  end

  defp detect_hijacking_type(:fear_signaling, text, depth) do
    downcased = String.downcase(text)

    if has_fear_signaling?(downcased) do
      [
        %{
          type: :fear_signaling,
          subtype: :threat_attention_capture,
          confidence: calculate_confidence(:fear_signaling, depth),
          severity: :high,
          evidence: extract_fear_evidence(text),
          mechanism: "Exploits survival instincts to capture and hold attention through fear",
          detection_basis: "Concentrated threat language and danger framing patterns",
          attention_impact: %{
            affected_capacities: [:calm_assessment, :threat_calibration, :attention_release],
            hijacking_score: 0.85,
            recovery_difficulty: 0.75
          }
        }
      ]
    else
      []
    end
  end

  defp detect_hijacking_type(:curiosity_gap_exploitation, text, depth) do
    downcased = String.downcase(text)

    if has_curiosity_exploitation?(downcased) do
      [
        %{
          type: :curiosity_gap_exploitation,
          subtype: :information_withholding,
          confidence: calculate_confidence(:curiosity_gap_exploitation, depth),
          severity: :medium,
          evidence: extract_curiosity_evidence(text),
          mechanism: "Creates artificial information gaps to compel continued attention",
          detection_basis: "Teaser language and incomplete information patterns",
          attention_impact: %{
            affected_capacities: [:attention_allocation, :closure_seeking, :information_satisfaction],
            hijacking_score: 0.6,
            recovery_difficulty: 0.4
          }
        }
      ]
    else
      []
    end
  end

  defp detect_hijacking_type(:salience_manipulation, text, depth) do
    downcased = String.downcase(text)

    if has_salience_manipulation?(downcased) do
      [
        %{
          type: :salience_manipulation,
          subtype: :priority_distortion,
          confidence: calculate_confidence(:salience_manipulation, depth),
          severity: :medium,
          evidence: extract_salience_evidence(text),
          mechanism: "Artificially amplifies perceived importance to capture attention",
          detection_basis: "Excessive importance markers and urgency inflation",
          attention_impact: %{
            affected_capacities: [:priority_ranking, :relevance_assessment, :attention_budgeting],
            hijacking_score: 0.55,
            recovery_difficulty: 0.35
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

  defp has_outrage_manufacturing?(text) do
    count = Enum.count(@outrage_markers, &String.contains?(text, &1))
    count >= 2
  end

  defp has_novelty_flooding?(text) do
    count = Enum.count(@novelty_markers, &String.contains?(text, &1))
    count >= 3
  end

  defp has_fear_signaling?(text) do
    count = Enum.count(@fear_markers, &String.contains?(text, &1))
    count >= 3
  end

  defp has_curiosity_exploitation?(text) do
    count = Enum.count(@curiosity_markers, &String.contains?(text, &1))
    count >= 2
  end

  defp has_salience_manipulation?(text) do
    count = Enum.count(@salience_markers, &String.contains?(text, &1))
    count >= 3
  end

  # Marker scanning functions

  defp scan_outrage_markers(text) do
    downcased = String.downcase(text)

    @outrage_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :outrage_manufacturing})
  end

  defp scan_novelty_markers(text) do
    downcased = String.downcase(text)

    @novelty_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :novelty_flooding})
  end

  defp scan_fear_markers(text) do
    downcased = String.downcase(text)

    @fear_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :fear_signaling})
  end

  defp scan_curiosity_markers(text) do
    downcased = String.downcase(text)

    @curiosity_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :curiosity_gap_exploitation})
  end

  defp scan_salience_markers(text) do
    downcased = String.downcase(text)

    @salience_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :salience_manipulation})
  end

  # Confidence calculation

  defp calculate_confidence(hijacking_type, depth) do
    base =
      case depth do
        :deep -> 0.85
        :standard -> 0.7
        :surface -> 0.5
      end

    modifier =
      case hijacking_type do
        :outrage_manufacturing -> 0.85
        :novelty_flooding -> 0.75
        :fear_signaling -> 0.9
        :curiosity_gap_exploitation -> 0.7
        :salience_manipulation -> 0.65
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

  defp extract_outrage_evidence(text) do
    downcased = String.downcase(text)

    @outrage_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
  end

  defp extract_novelty_evidence(text) do
    downcased = String.downcase(text)

    @novelty_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.65, location: :text})
  end

  defp extract_fear_evidence(text) do
    downcased = String.downcase(text)

    @fear_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.85, location: :text})
  end

  defp extract_curiosity_evidence(text) do
    downcased = String.downcase(text)

    @curiosity_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
  end

  defp extract_salience_evidence(text) do
    downcased = String.downcase(text)

    @salience_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.6, location: :text})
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

  defp calculate_outrage_level(text) do
    downcased = String.downcase(text)
    count = Enum.count(@outrage_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_novelty_density(text) do
    downcased = String.downcase(text)
    count = Enum.count(@novelty_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_fear_intensity(text) do
    downcased = String.downcase(text)
    count = Enum.count(@fear_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.1)
  end

  defp calculate_curiosity_score(text) do
    downcased = String.downcase(text)
    count = Enum.count(@curiosity_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.15)
  end

  defp calculate_salience_level(text) do
    downcased = String.downcase(text)
    count = Enum.count(@salience_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_overall_hijacking_risk(text) do
    outrage = calculate_outrage_level(text)
    novelty = calculate_novelty_density(text)
    fear = calculate_fear_intensity(text)
    curiosity = calculate_curiosity_score(text)
    salience = calculate_salience_level(text)

    outrage * 0.25 + novelty * 0.15 + fear * 0.3 + curiosity * 0.15 + salience * 0.15
  end

  defp identify_attention_drains(text) do
    drains = []

    drains =
      if calculate_outrage_level(text) > 0.3 do
        ["Outrage triggers consuming attention and emotional energy" | drains]
      else
        drains
      end

    drains =
      if calculate_novelty_density(text) > 0.4 do
        ["Novelty flooding fragmenting sustained attention" | drains]
      else
        drains
      end

    drains =
      if calculate_fear_intensity(text) > 0.3 do
        ["Fear signaling hijacking threat-detection systems" | drains]
      else
        drains
      end

    drains =
      if calculate_curiosity_score(text) > 0.4 do
        ["Curiosity gaps creating compulsive engagement loops" | drains]
      else
        drains
      end

    if Enum.empty?(drains) do
      ["No significant attention drains detected"]
    else
      Enum.reverse(drains)
    end
  end

  defp generate_attention_recommendations(text) do
    risk = calculate_overall_hijacking_risk(text)

    recommendations = []

    recommendations =
      if calculate_outrage_level(text) > 0.3 do
        ["Delay engagement with outrage-triggering content for emotional regulation" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_novelty_density(text) > 0.3 do
        ["Batch novelty consumption to reduce attention fragmentation" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_fear_intensity(text) > 0.3 do
        ["Verify threat claims before allowing attention capture" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_curiosity_score(text) > 0.3 do
        ["Recognize curiosity gaps as manipulation and choose engagement deliberately" | recommendations]
      else
        recommendations
      end

    recommendations =
      if risk > 0.5 do
        ["Apply attention budgeting - set explicit time limits for this content" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Content shows normal attention demands"]
    else
      Enum.reverse(recommendations)
    end
  end

  # Stream analysis helpers

  defp calculate_topic_coherence(messages) do
    if length(messages) < 2 do
      %{level: :high, score: 1.0}
    else
      # Simplified coherence check based on content overlap
      texts = Enum.map(messages, &extract_text/1)

      word_sets =
        texts
        |> Enum.map(&String.downcase/1)
        |> Enum.map(&String.split(&1, ~r/\s+/))
        |> Enum.map(&MapSet.new/1)

      # Calculate average overlap between consecutive messages
      overlaps =
        word_sets
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [set1, set2] ->
          intersection = MapSet.intersection(set1, set2) |> MapSet.size()
          union = MapSet.union(set1, set2) |> MapSet.size()
          if union > 0, do: intersection / union, else: 0.0
        end)

      avg_overlap =
        if Enum.empty?(overlaps) do
          1.0
        else
          Enum.sum(overlaps) / length(overlaps)
        end

      cond do
        avg_overlap > 0.3 -> %{level: :high, score: avg_overlap}
        avg_overlap > 0.15 -> %{level: :moderate, score: avg_overlap}
        true -> %{level: :low, score: avg_overlap}
      end
    end
  end

  defp calculate_novelty_rate(messages) do
    if length(messages) < 2 do
      %{rate: :normal, score: 0.0}
    else
      novelty_counts =
        messages
        |> Enum.map(&extract_text/1)
        |> Enum.map(&String.downcase/1)
        |> Enum.map(fn text ->
          Enum.count(@novelty_markers, &String.contains?(text, &1))
        end)

      avg_novelty = Enum.sum(novelty_counts) / length(novelty_counts)

      cond do
        avg_novelty > 3 -> %{rate: :flooding, score: min(1.0, avg_novelty / 5)}
        avg_novelty > 1.5 -> %{rate: :elevated, score: avg_novelty / 5}
        true -> %{rate: :normal, score: avg_novelty / 5}
      end
    end
  end

  defp calculate_emotional_volatility(messages) do
    if length(messages) < 2 do
      %{level: :stable, score: 0.0}
    else
      emotional_scores =
        messages
        |> Enum.map(&extract_text/1)
        |> Enum.map(fn text ->
          outrage = calculate_outrage_level(text)
          fear = calculate_fear_intensity(text)
          outrage + fear
        end)

      # Calculate variance in emotional intensity
      avg = Enum.sum(emotional_scores) / length(emotional_scores)

      variance =
        emotional_scores
        |> Enum.map(&:math.pow(&1 - avg, 2))
        |> Enum.sum()
        |> Kernel./(length(emotional_scores))

      volatility = :math.sqrt(variance)

      cond do
        volatility > 0.3 -> %{level: :high, score: min(1.0, volatility * 2)}
        volatility > 0.15 -> %{level: :moderate, score: volatility * 2}
        true -> %{level: :stable, score: volatility * 2}
      end
    end
  end

  defp calculate_fragmentation(messages) do
    coherence = calculate_topic_coherence(messages)
    novelty = calculate_novelty_rate(messages)

    # Fragmentation is inverse of coherence combined with novelty rate
    fragmentation_score = (1.0 - coherence.score) * 0.6 + novelty.score * 0.4

    cond do
      fragmentation_score > 0.6 -> %{level: :severe, score: fragmentation_score}
      fragmentation_score > 0.3 -> %{level: :moderate, score: fragmentation_score}
      true -> %{level: :low, score: fragmentation_score}
    end
  end

  defp calculate_distraction_risk(messages) do
    fragmentation = calculate_fragmentation(messages)
    volatility = calculate_emotional_volatility(messages)

    risk_score = fragmentation.score * 0.5 + volatility.score * 0.5

    cond do
      risk_score > 0.6 -> %{level: :high, score: risk_score, recommendation: "Apply strict attention filtering"}
      risk_score > 0.3 -> %{level: :moderate, score: risk_score, recommendation: "Monitor attention allocation"}
      true -> %{level: :low, score: risk_score, recommendation: "Normal engagement acceptable"}
    end
  end

  defp generate_filter_recommendations(messages) do
    distraction = calculate_distraction_risk(messages)
    novelty = calculate_novelty_rate(messages)
    volatility = calculate_emotional_volatility(messages)

    recommendations = []

    recommendations =
      if novelty.rate == :flooding do
        ["Apply novelty rate limiting - batch updates rather than continuous stream" | recommendations]
      else
        recommendations
      end

    recommendations =
      if volatility.level == :high do
        ["Enable emotional content filtering to reduce volatility exposure" | recommendations]
      else
        recommendations
      end

    recommendations =
      if distraction.level == :high do
        ["Use attention protection mode - limit exposure to this content stream" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Content stream shows acceptable attention demands"]
    else
      Enum.reverse(recommendations)
    end
  end
end
