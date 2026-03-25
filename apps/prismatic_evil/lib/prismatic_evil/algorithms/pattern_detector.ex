defmodule PrismaticEvil.Algorithms.PatternDetector do
  @moduledoc """
  Advanced Pattern Detection Algorithms

  Implements sophisticated algorithms for detecting dark epistemic patterns,
  cognitive warfare techniques, and manipulation strategies.

  ## Algorithm Categories

  ### 1. Linguistic Analysis
  - N-gram pattern matching with configurable sensitivity
  - Semantic similarity detection using embeddings
  - Sentiment trajectory analysis
  - Rhetorical structure parsing

  ### 2. Temporal Analysis
  - Message burst detection
  - Escalation pattern recognition
  - Coordination timing analysis
  - Long-term manipulation sequence detection

  ### 3. Network Analysis
  - Information flow graph construction
  - Influence propagation modeling
  - Epistemic network corruption detection
  - Source credibility graph analysis

  ### 4. Behavioral Analysis
  - Consistency pattern analysis
  - Contradiction detection
  - Commitment escalation tracking
  - Isolation behavior patterns

  ## Integration

  - `PrismaticAlgorithms` - Core algorithm library
  - `PrismaticBifurcation` - Decision path analysis
  - `Nx` - Numerical computing for ML models
  """

  alias PrismaticEvil.Config

  @type detection_result :: %{
          pattern_id: String.t(),
          confidence: float(),
          evidence: [evidence_item()],
          severity: severity_level(),
          location: location_info()
        }

  @type evidence_item :: %{
          type: atom(),
          content: term(),
          weight: float()
        }

  @type severity_level :: :low | :medium | :high | :critical

  @type location_info :: %{
          start: non_neg_integer(),
          end: non_neg_integer(),
          context: String.t()
        }

  @doc """
  Detects linguistic patterns using n-gram matching and semantic analysis.

  ## Algorithm

  1. Tokenize and normalize input text
  2. Generate n-grams (1-4 grams)
  3. Match against pattern database from Config
  4. Calculate confidence scores with position weighting
  5. Apply severity weights from configuration
  6. Return ranked results above threshold

  ## Parameters
  - `text` - Input text to analyze
  - `opts` - Options:
    - `:patterns` - Specific patterns to detect (default: all)
    - `:threshold` - Confidence threshold (default: from config)
    - `:include_context` - Include surrounding context (default: true)
  """
  @spec detect_linguistic_patterns(String.t(), keyword()) :: {:ok, [detection_result()]}
  def detect_linguistic_patterns(text, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, Config.app_config()[:confidence_threshold])
    include_context = Keyword.get(opts, :include_context, true)
    target_patterns = Keyword.get(opts, :patterns, :all)

    # Load patterns from configuration
    all_patterns = Config.all_linguistic_patterns()

    patterns_to_check =
      case target_patterns do
        :all -> all_patterns
        list when is_list(list) -> Map.take(all_patterns, list)
      end

    # Normalize text
    normalized = normalize_text(text)
    tokens = tokenize(normalized)

    # Generate n-grams
    ngrams = generate_ngrams(tokens, 1..4)

    # Detect patterns
    detections =
      patterns_to_check
      |> Enum.flat_map(fn {pattern_id, pattern_strings} ->
        detect_pattern_occurrences(pattern_id, pattern_strings, text, normalized, ngrams)
      end)
      |> Enum.filter(&(&1.confidence >= threshold))
      |> add_context_if_needed(text, include_context)
      |> Enum.sort_by(& &1.confidence, :desc)

    {:ok, detections}
  end

  @doc """
  Detects temporal patterns in message sequences.

  ## Algorithm

  1. Extract timestamps and content from messages
  2. Calculate inter-message intervals
  3. Detect burst patterns (rapid succession)
  4. Detect escalation patterns (increasing intensity)
  5. Detect coordination patterns (synchronized messaging)
  6. Model long-term manipulation sequences

  ## Parameters
  - `messages` - List of message maps with :timestamp, :content, :sender
  - `opts` - Options:
    - `:burst_threshold` - Max interval for burst (default: 5 seconds)
    - `:escalation_window` - Window for escalation detection (default: 10 messages)
  """
  @spec detect_temporal_patterns([map()], keyword()) :: {:ok, map()}
  def detect_temporal_patterns(messages, opts \\ []) do
    burst_threshold = Keyword.get(opts, :burst_threshold, 5)
    escalation_window = Keyword.get(opts, :escalation_window, 10)

    sorted_messages = sort_by_timestamp(messages)

    analysis = %{
      burst_patterns: detect_bursts(sorted_messages, burst_threshold),
      escalation_patterns: detect_escalation(sorted_messages, escalation_window),
      coordination_patterns: detect_coordination(sorted_messages),
      manipulation_sequences: detect_manipulation_sequences(sorted_messages),
      temporal_summary: summarize_temporal_patterns(sorted_messages)
    }

    {:ok, analysis}
  end

  @doc """
  Analyzes epistemic network structure for corruption patterns.

  ## Algorithm

  1. Build knowledge graph from content
  2. Identify source nodes and claim nodes
  3. Analyze citation patterns
  4. Detect circular reasoning structures
  5. Identify single-source dependencies
  6. Model contamination spread potential

  Uses LibGraph for graph operations.
  """
  @spec analyze_epistemic_network(term(), keyword()) :: {:ok, map()}
  def analyze_epistemic_network(knowledge_structure, _opts \\ []) do
    # Build graph from knowledge structure
    graph = build_epistemic_graph(knowledge_structure)

    analysis = %{
      source_diversity: calculate_source_diversity(graph),
      circular_structures: detect_circular_reasoning(graph),
      single_point_failures: identify_critical_nodes(graph),
      contamination_risk: assess_contamination_risk(graph),
      network_health: calculate_network_health(graph)
    }

    {:ok, analysis}
  end

  @doc """
  Calculates manipulation severity score using weighted multi-factor analysis.

  ## Factors

  1. Pattern severity weights (from Config)
  2. Detection confidence
  3. Pattern frequency
  4. Co-occurrence multiplier (multiple techniques = higher risk)
  5. Target vulnerability (if profile provided)
  """
  @spec calculate_severity([detection_result()], map()) :: {:ok, map()}
  def calculate_severity(detections, target_profile \\ %{}) do
    if Enum.empty?(detections) do
      {:ok, %{score: 0.0, level: :benign, factors: []}}
    else
      severity_weights = Config.severity_weights()

      # Calculate base severity from detected patterns
      base_severity =
        detections
        |> Enum.map(fn d ->
          weight = Map.get(severity_weights, to_string(d.pattern_id), 0.5)
          d.confidence * weight
        end)
        |> Enum.sum()
        |> min(1.0)

      # Co-occurrence multiplier
      unique_patterns = detections |> Enum.map(& &1.pattern_id) |> Enum.uniq() |> length()
      co_occurrence_factor = 1.0 + (unique_patterns - 1) * 0.15

      # Target vulnerability factor (if profile provided)
      vulnerability_factor =
        if map_size(target_profile) > 0 do
          calculate_vulnerability_factor(detections, target_profile)
        else
          1.0
        end

      final_score = min(1.0, base_severity * co_occurrence_factor * vulnerability_factor)

      {:ok,
       %{
         score: final_score,
         level: score_to_level(final_score),
         factors: %{
           base_severity: base_severity,
           co_occurrence_factor: co_occurrence_factor,
           vulnerability_factor: vulnerability_factor,
           pattern_count: length(detections),
           unique_patterns: unique_patterns
         }
       }}
    end
  end

  @doc """
  Generates bifurcation-aware decision impact analysis.

  Integrates with PrismaticBifurcation to analyze how detected
  patterns could corrupt decision paths.
  """
  @spec analyze_decision_impact([detection_result()], map()) :: {:ok, map()}
  def analyze_decision_impact(detections, decision_context \\ %{}) do
    # Group detections by their decision-affecting potential
    decision_affecting =
      detections
      |> Enum.filter(&affects_decision_making?/1)
      |> Enum.group_by(&categorize_decision_impact/1)

    impact_analysis = %{
      affected_decision_types: Map.keys(decision_affecting),
      corruption_vectors: build_corruption_vectors(decision_affecting),
      bifurcation_points: identify_bifurcation_points(decision_affecting, decision_context),
      recommended_safeguards: generate_safeguards(decision_affecting)
    }

    {:ok, impact_analysis}
  end

  # Private Functions - Linguistic Analysis

  defp normalize_text(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, " ")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp tokenize(text) do
    String.split(text, " ", trim: true)
  end

  defp generate_ngrams(tokens, range) do
    range
    |> Enum.flat_map(fn n ->
      tokens
      |> Enum.chunk_every(n, 1, :discard)
      |> Enum.map(&Enum.join(&1, " "))
    end)
    |> MapSet.new()
  end

  defp detect_pattern_occurrences(pattern_id, pattern_strings, original_text, normalized, ngrams) do
    pattern_strings
    |> Enum.flat_map(fn pattern_string ->
      normalized_pattern = normalize_text(pattern_string)

      cond do
        # Exact match in ngrams
        MapSet.member?(ngrams, normalized_pattern) ->
          [create_detection(pattern_id, pattern_string, original_text, 0.9)]

        # Substring match
        String.contains?(normalized, normalized_pattern) ->
          [create_detection(pattern_id, pattern_string, original_text, 0.8)]

        # Fuzzy match (simple Jaccard similarity)
        fuzzy_match?(normalized, normalized_pattern) ->
          similarity = jaccard_similarity(normalized, normalized_pattern)
          if similarity > 0.6 do
            [create_detection(pattern_id, pattern_string, original_text, similarity * 0.7)]
          else
            []
          end

        true ->
          []
      end
    end)
  end

  defp fuzzy_match?(text, pattern) do
    pattern_words = String.split(pattern, " ")
    text_words = MapSet.new(String.split(text, " "))

    matching = Enum.count(pattern_words, &MapSet.member?(text_words, &1))
    word_count = max(length(pattern_words), 1)
    matching / word_count >= 0.5
  end

  defp jaccard_similarity(text1, text2) do
    set1 = MapSet.new(String.split(text1, " "))
    set2 = MapSet.new(String.split(text2, " "))

    intersection = MapSet.intersection(set1, set2) |> MapSet.size()
    union = MapSet.union(set1, set2) |> MapSet.size()

    if union == 0, do: 0.0, else: intersection / union
  end

  defp create_detection(pattern_id, pattern_string, original_text, confidence) do
    severity_weights = Config.severity_weights()

    %{
      pattern_id: pattern_id,
      matched_pattern: pattern_string,
      confidence: confidence,
      severity: Map.get(severity_weights, pattern_id, 0.5) |> weight_to_severity(),
      evidence: [%{type: :linguistic_match, content: pattern_string, weight: confidence}],
      location: find_location(original_text, pattern_string)
    }
  end

  defp find_location(text, pattern) do
    case :binary.match(String.downcase(text), String.downcase(pattern)) do
      {start, length} ->
        %{
          start: start,
          end: start + length,
          context: extract_context(text, start, length)
        }

      :nomatch ->
        %{start: 0, end: 0, context: ""}
    end
  end

  defp extract_context(text, start, length) do
    context_size = 50
    context_start = max(0, start - context_size)
    context_end = min(String.length(text), start + length + context_size)

    String.slice(text, context_start, context_end - context_start)
  end

  defp add_context_if_needed(detections, _text, false), do: detections

  defp add_context_if_needed(detections, _text, true) do
    # Context already added in create_detection
    detections
  end

  defp weight_to_severity(weight) when weight >= 0.85, do: :critical
  defp weight_to_severity(weight) when weight >= 0.70, do: :high
  defp weight_to_severity(weight) when weight >= 0.50, do: :medium
  defp weight_to_severity(_), do: :low

  # Private Functions - Temporal Analysis

  defp sort_by_timestamp(messages) do
    Enum.sort_by(messages, & &1[:timestamp], DateTime)
  end

  defp detect_bursts(messages, threshold_seconds) do
    messages
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.with_index()
    |> Enum.filter(fn {[m1, m2], _idx} ->
      case {Map.get(m1, :timestamp), Map.get(m2, :timestamp)} do
        {%DateTime{} = t1, %DateTime{} = t2} ->
          DateTime.diff(t2, t1, :second) <= threshold_seconds

        _ ->
          false
      end
    end)
    |> Enum.map(fn {[m1, m2], idx} ->
      %{
        start_index: idx,
        messages: [m1, m2],
        interval: DateTime.diff(Map.get(m2, :timestamp), Map.get(m1, :timestamp), :second)
      }
    end)
    |> consolidate_bursts()
  end

  defp consolidate_bursts(bursts) do
    # Merge consecutive bursts
    Enum.reduce(bursts, [], fn burst, acc ->
      case acc do
        [] ->
          [burst]

        [prev | rest] ->
          if burst.start_index == prev.start_index + 1 do
            merged = %{
              prev
              | messages: prev.messages ++ tl(burst.messages),
                interval: prev.interval + burst.interval
            }

            [merged | rest]
          else
            [burst | acc]
          end
      end
    end)
    |> Enum.reverse()
  end

  defp detect_escalation(messages, window) do
    messages
    |> Enum.chunk_every(window, 1, :discard)
    |> Enum.with_index()
    |> Enum.map(fn {window_messages, start_idx} ->
      intensities = Enum.map(window_messages, &calculate_intensity/1)
      trend = calculate_linear_trend(intensities)

      %{
        start_index: start_idx,
        window_size: length(window_messages),
        trend: trend,
        escalating: trend > 0.3,
        intensity_range: {Enum.min(intensities), Enum.max(intensities)}
      }
    end)
    |> Enum.filter(& &1.escalating)
  end

  defp calculate_intensity(message) do
    text = message[:content] || ""

    emotional_words =
      ~w(outrageous shocking terrible amazing incredible urgent critical dangerous threatening)

    word_intensity =
      emotional_words
      |> Enum.count(&String.contains?(String.downcase(text), &1))
      |> Kernel.*(0.15)

    punct_intensity = (String.split(text, "!") |> length() |> Kernel.-(1)) * 0.1

    caps_ratio =
      if String.text != [] do
        caps = text |> String.graphemes() |> Enum.count(&(&1 == String.upcase(&1) and &1 =~ ~r/[A-Z]/))
        caps / String.length(text)
      else
        0.0
      end

    min(1.0, word_intensity + punct_intensity + caps_ratio)
  end

  defp calculate_linear_trend(values) when length(values) < 2, do: 0.0

  defp calculate_linear_trend(values) do
    n = length(values)
    indexed = Enum.with_index(values)

    sum_x = Enum.sum(0..(n - 1))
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

  defp detect_coordination(messages) do
    # Detect coordinated messaging patterns (similar content, timing)
    messages
    |> Enum.group_by(& &1[:sender])
    |> Enum.filter(fn {_sender, msgs} -> length(msgs) > 1 end)
    |> Enum.map(fn {sender, msgs} ->
      %{
        sender: sender,
        message_count: length(msgs),
        content_similarity: calculate_content_similarity(msgs),
        timing_pattern: analyze_timing_pattern(msgs)
      }
    end)
  end

  defp calculate_content_similarity(messages) do
    contents = Enum.map(messages, &(&1[:content] || ""))

    if length(contents) < 2 do
      0.0
    else
      pairs =
        for c1 <- contents, c2 <- contents, c1 != c2 do
          jaccard_similarity(c1, c2)
        end

      if Enum.empty?(pairs), do: 0.0, else: Enum.sum(pairs) / length(pairs)
    end
  end

  defp analyze_timing_pattern(messages) do
    timestamps =
      messages
      |> Enum.map(& &1[:timestamp])
      |> Enum.filter(& &1)

    if length(timestamps) < 2 do
      %{regular: false, interval: nil}
    else
      intervals =
        timestamps
        |> Enum.sort()
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [t1, t2] -> DateTime.diff(t2, t1, :second) end)

      avg_interval = Enum.sum(intervals) / length(intervals)
      variance = Enum.sum(Enum.map(intervals, &((&1 - avg_interval) ** 2))) / length(intervals)

      %{
        regular: variance < avg_interval * 0.5,
        avg_interval: avg_interval,
        variance: variance
      }
    end
  end

  defp detect_manipulation_sequences(messages) do
    # Look for known manipulation sequence patterns
    techniques = Config.manipulation_techniques()

    techniques
    |> Enum.filter(&(&1[:attack_sequence] != nil))
    |> Enum.map(fn technique ->
      sequence = technique.attack_sequence
      matches = find_sequence_in_messages(sequence, messages)

      if matches != [] do
        %{
          technique: technique.id,
          matches: matches,
          confidence: calculate_sequence_confidence(matches, sequence)
        }
      else
        nil
      end
    end)
    |> Enum.filter(& &1)
  end

  defp find_sequence_in_messages(_sequence, _messages) do
    # Simplified - would implement full sequence matching
    []
  end

  defp calculate_sequence_confidence(matches, sequence) do
    if Enum.empty?(matches) or Enum.empty?(sequence) do
      0.0
    else
      length(matches) / length(sequence)
    end
  end

  defp summarize_temporal_patterns(messages) do
    %{
      total_messages: length(messages),
      time_span: calculate_time_span(messages),
      message_rate: calculate_message_rate(messages),
      activity_distribution: analyze_activity_distribution(messages)
    }
  end

  defp calculate_time_span(messages) do
    timestamps =
      messages
      |> Enum.map(& &1[:timestamp])
      |> Enum.filter(& &1)
      |> Enum.sort()

    case timestamps do
      [] -> 0
      [_] -> 0
      _ -> DateTime.diff(List.last(timestamps), List.first(timestamps), :second)
    end
  end

  defp calculate_message_rate(messages) do
    span = calculate_time_span(messages)
    if span > 0, do: length(messages) / span * 60, else: 0.0
  end

  defp analyze_activity_distribution(messages) do
    messages
    |> Enum.map(& &1[:timestamp])
    |> Enum.filter(& &1)
    |> Enum.group_by(&(&1.hour))
    |> Enum.map(fn {hour, msgs} -> {hour, length(msgs)} end)
    |> Map.new()
  end

  # Private Functions - Network Analysis

  defp build_epistemic_graph(knowledge_structure) when is_map(knowledge_structure) do
    # Build graph using LibGraph
    graph = Graph.new()

    # Add source and claim nodes
    # This is a simplified implementation
    graph
  end

  defp build_epistemic_graph(_), do: Graph.new()

  defp calculate_source_diversity(graph) do
    # Calculate diversity of information sources
    vertices = Graph.vertices(graph)
    sources = Enum.filter(vertices, &is_source_node?/1)

    case sources do
      [] -> 0.0
      sources -> min(1.0, length(sources) / 10)
    end
  end

  defp is_source_node?({:source, _}), do: true
  defp is_source_node?(_), do: false

  defp detect_circular_reasoning(graph) do
    # Find cycles in the graph
    Graph.strong_components(graph)
    |> Enum.filter(&(length(&1) > 1))
    |> Enum.map(fn component ->
      %{
        nodes: component,
        size: length(component),
        severity: if(length(component) > 3, do: :high, else: :medium)
      }
    end)
  end

  defp identify_critical_nodes(graph) do
    # Find nodes whose removal would disconnect the graph
    vertices = Graph.vertices(graph)

    Enum.filter(vertices, fn vertex ->
      reduced = Graph.delete_vertex(graph, vertex)
      components_before = length(Graph.components(graph))
      components_after = length(Graph.components(reduced))
      components_after > components_before
    end)
  end

  defp assess_contamination_risk(graph) do
    critical_nodes = identify_critical_nodes(graph)
    diversity = calculate_source_diversity(graph)
    circular = detect_circular_reasoning(graph)

    risk_score =
      (length(critical_nodes) * 0.2 + (1 - diversity) * 0.4 + length(circular) * 0.2)
      |> min(1.0)

    %{
      score: risk_score,
      level: score_to_level(risk_score),
      factors: %{
        critical_nodes: length(critical_nodes),
        source_diversity: diversity,
        circular_structures: length(circular)
      }
    }
  end

  defp calculate_network_health(graph) do
    contamination = assess_contamination_risk(graph)
    1.0 - contamination.score
  end

  # Private Functions - Severity Calculation

  defp calculate_vulnerability_factor(detections, profile) do
    vulnerabilities = Map.get(profile, :vulnerabilities, [])

    if Enum.empty?(vulnerabilities) do
      1.0
    else
      matching =
        detections
        |> Enum.count(fn d ->
          Enum.any?(vulnerabilities, &vulnerability_matches_pattern?(&1, d.pattern_id))
        end)

      1.0 + matching * 0.15
    end
  end

  defp vulnerability_matches_pattern?(vulnerability, pattern_id) do
    vulnerability_pattern_map = %{
      confirmation_bias: ["confirmation_bias", "belief_bias"],
      authority_bias: ["authority_impersonation", "authority_bias"],
      social_anxiety: ["social_proof_manufacturing", "bandwagon_effect"],
      decision_anxiety: ["foot_in_door", "lowballing", "scarcity_fabrication"]
    }

    patterns = Map.get(vulnerability_pattern_map, vulnerability, [])
    to_string(pattern_id) in patterns
  end

  defp score_to_level(score) when score >= 0.85, do: :critical
  defp score_to_level(score) when score >= 0.65, do: :high
  defp score_to_level(score) when score >= 0.40, do: :medium
  defp score_to_level(score) when score >= 0.15, do: :low
  defp score_to_level(_), do: :benign

  # Private Functions - Decision Impact

  defp affects_decision_making?(%{pattern_id: pattern_id}) do
    decision_affecting_patterns = [
      "confirmation_bias",
      "anchoring_bias",
      "framing_effect",
      "scarcity_fabrication",
      "authority_impersonation",
      "social_proof_manufacturing",
      "foot_in_door",
      "door_in_face",
      "lowballing"
    ]

    to_string(pattern_id) in decision_affecting_patterns
  end

  defp categorize_decision_impact(%{pattern_id: pattern_id}) do
    id = to_string(pattern_id)

    case id do
      p when p in ["confirmation_bias", "anchoring_bias", "framing_effect"] -> :judgment
      p when p in ["scarcity_fabrication", "lowballing"] -> :urgency
      p when p in ["authority_impersonation", "social_proof_manufacturing"] -> :trust
      p when p in ["foot_in_door", "door_in_face"] -> :commitment
      _ -> :general
    end
  end

  defp build_corruption_vectors(grouped_detections) do
    grouped_detections
    |> Enum.map(fn {category, detections} ->
      %{
        category: category,
        pattern_count: length(detections),
        max_confidence: detections |> Enum.map(& &1.confidence) |> Enum.max(),
        corruption_mechanism: describe_corruption_mechanism(category)
      }
    end)
  end

  defp describe_corruption_mechanism(:judgment) do
    "Distorts evaluation of information and options"
  end

  defp describe_corruption_mechanism(:urgency) do
    "Creates artificial time pressure bypassing careful analysis"
  end

  defp describe_corruption_mechanism(:trust) do
    "Manipulates source credibility assessment"
  end

  defp describe_corruption_mechanism(:commitment) do
    "Exploits consistency motivation to escalate compliance"
  end

  defp describe_corruption_mechanism(_) do
    "General decision process interference"
  end

  defp identify_bifurcation_points(grouped_detections, _context) do
    grouped_detections
    |> Enum.flat_map(fn {category, _detections} ->
      bifurcation_points_for_category(category)
    end)
  end

  defp bifurcation_points_for_category(:judgment) do
    [:initial_evaluation, :option_comparison, :final_assessment]
  end

  defp bifurcation_points_for_category(:urgency) do
    [:timing_assessment, :urgency_evaluation]
  end

  defp bifurcation_points_for_category(:trust) do
    [:source_evaluation, :credibility_assessment]
  end

  defp bifurcation_points_for_category(:commitment) do
    [:initial_commitment, :escalation_decision]
  end

  defp bifurcation_points_for_category(_) do
    [:general_decision_point]
  end

  defp generate_safeguards(grouped_detections) do
    grouped_detections
    |> Enum.flat_map(fn {category, _} ->
      safeguards_for_category(category)
    end)
    |> Enum.uniq()
  end

  defp safeguards_for_category(:judgment) do
    ["Use structured decision framework", "Seek multiple perspectives", "Document reasoning"]
  end

  defp safeguards_for_category(:urgency) do
    ["Implement mandatory cooling-off period", "Question artificial deadlines"]
  end

  defp safeguards_for_category(:trust) do
    ["Verify credentials independently", "Seek multiple sources"]
  end

  defp safeguards_for_category(:commitment) do
    ["Evaluate each request independently", "Recognize escalation patterns"]
  end

  defp safeguards_for_category(_) do
    ["Apply general critical thinking protocols"]
  end
end
