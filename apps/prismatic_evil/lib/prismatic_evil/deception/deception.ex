defmodule PrismaticEvil.Deception do
  @moduledoc """
  Deception Pattern Analysis Module.

  Comprehensive detection system for deception patterns based on
  forensic psychology research (Ekman, DePaulo, Bond). Analyzes content
  for falsehood, misdirection, and manipulation across 6 categories.

  ## Deception Categories

  1. **Commission** - Active creation of false impressions (fabrication, paltering, equivocation)
  2. **Omission** - Deception through withholding information
  3. **Distortion** - Manipulation of factual magnitude (exaggeration, minimization)
  4. **Diversion** - Redirecting attention (misdirection, red herrings)
  5. **Psychological** - Defense mechanism-based deception (projection, denial)
  6. **Social** - Socially-oriented deceptive behavior

  ## Research Applications

  - Detection system development for deception patterns
  - Training data for anti-deception AI
  - Psychological research on truth perception
  - Forensic analysis of communications

  ## Usage

      iex> {:ok, result} = Deception.analyze(%{text: "Sources say this is absolutely true"})
      iex> hd(result.patterns).type
      :fabrication

  """

  alias PrismaticEvil.Config

  require Logger

  @type pattern :: %{
          type: atom(),
          subtype: atom(),
          pattern_id: String.t(),
          evidence: String.t(),
          context: String.t(),
          confidence: float(),
          severity: atom(),
          detection_difficulty: float(),
          detection_strategies: [String.t()]
        }

  @type analysis_result :: %{
          patterns: [pattern()],
          severity: atom(),
          confidence: float(),
          categories_detected: [atom()],
          pattern_count: non_neg_integer(),
          recommendations: [String.t()],
          domain: :deception
        }

  @type gaslighting_analysis :: %{
          detected: boolean(),
          patterns: [pattern()],
          severity: atom(),
          confidence: float(),
          timeline: [map()],
          escalation_detected: boolean(),
          target_impact: map(),
          message_count: non_neg_integer(),
          domain: :deception
        }

  # Deception pattern categories
  @categories %{
    commission: [:fabrication, :paltering, :equivocation],
    omission: [:omission, :concealment, :selective_disclosure],
    distortion: [:exaggeration, :minimization, :spin],
    diversion: [:misdirection, :red_herring, :whataboutism],
    psychological: [:projection, :denial, :rationalization],
    social: [:impression_management, :strategic_self_presentation]
  }

  # Linguistic markers for detection
  @linguistic_markers %{
    fabrication: %{
      vague_sourcing: [
        "sources say",
        "reportedly",
        "according to insiders",
        "many believe",
        "experts claim",
        "people are saying",
        "I've heard that",
        "word is"
      ],
      certainty_markers: [
        "definitely",
        "absolutely",
        "without doubt",
        "clearly",
        "obviously",
        "100%",
        "guaranteed",
        "certainly"
      ]
    },
    paltering: %{
      technically_true: [
        "technically",
        "strictly speaking",
        "in a literal sense",
        "by definition",
        "on paper"
      ],
      implicature: [
        "as far as I know",
        "I don't recall",
        "to the best of my knowledge",
        "I'm not aware",
        "I can't say"
      ]
    },
    omission: %{
      completeness_signals: [
        "that's all",
        "nothing else",
        "the whole story",
        "everything you need to know",
        "that's it",
        "end of story",
        "period"
      ],
      deflection: [
        "let's not go there",
        "that's not important",
        "moving on",
        "anyway",
        "regardless"
      ]
    },
    equivocation: %{
      ambiguity_markers: [
        "in a sense",
        "sort of",
        "kind of",
        "in a way",
        "it depends",
        "somewhat",
        "arguably",
        "to some extent"
      ],
      qualifier_stacking: [
        "might possibly",
        "could potentially",
        "may or may not",
        "perhaps maybe"
      ]
    },
    exaggeration: %{
      magnitude_amplifiers: [
        "massive",
        "enormous",
        "unprecedented",
        "countless",
        "infinite",
        "unbelievable",
        "incredible",
        "astronomical"
      ],
      frequency_distortion: [
        "always",
        "never",
        "everyone",
        "no one",
        "constantly",
        "every single",
        "without exception"
      ],
      superlatives: [
        "best ever",
        "worst ever",
        "most amazing",
        "least possible",
        "only one"
      ]
    },
    minimization: %{
      diminishing: [
        "just",
        "only",
        "merely",
        "a little",
        "not that",
        "hardly",
        "barely",
        "slight"
      ],
      normalization: [
        "everyone does it",
        "it's normal",
        "no big deal",
        "happens all the time",
        "nothing special",
        "common practice"
      ]
    },
    misdirection: %{
      attention_redirects: [
        "but more importantly",
        "the real issue is",
        "what really matters",
        "look over here",
        "forget about that",
        "the point is"
      ],
      topic_changers: [
        "speaking of which",
        "that reminds me",
        "on another note",
        "by the way",
        "incidentally"
      ]
    },
    projection: %{
      accusation_patterns: [
        "they're the ones who",
        "not me, they",
        "I would never, but they",
        "unlike them, I",
        "they always"
      ],
      defensive_displacement: [
        "I'm not, you are",
        "that's what you do",
        "you're projecting",
        "look who's talking"
      ]
    },
    gaslighting: %{
      reality_denial: [
        "that never happened",
        "you're imagining things",
        "you're crazy",
        "I never said that",
        "you're making things up",
        "that's not what happened"
      ],
      perception_invalidation: [
        "you're too sensitive",
        "you're overreacting",
        "you're paranoid",
        "you're being dramatic",
        "you always exaggerate"
      ],
      memory_manipulation: [
        "you're remembering wrong",
        "that's not how it was",
        "you always forget",
        "your memory is bad",
        "I remember it differently"
      ],
      isolation_language: [
        "no one believes you",
        "everyone thinks you're",
        "people are concerned about you",
        "they all agree with me"
      ]
    }
  }

  @doc """
  Analyzes content for deception patterns.

  Performs comprehensive detection across all deception categories,
  identifying specific patterns with evidence extraction.

  ## Parameters

    * `content` - Content map with `:text` or `:raw` field
    * `opts` - Analysis options:
      * `:depth` - Analysis depth (:surface, :standard, :deep)
      * `:categories` - Specific categories to analyze (default: all)
      * `:threshold` - Minimum confidence threshold (default: 0.3)

  ## Returns

  `{:ok, analysis_result}` with detected patterns and recommendations.

  ## Examples

      iex> {:ok, result} = Deception.analyze(%{text: "Sources say this is absolutely true"})
      iex> result.categories_detected
      [:fabrication]

  """
  @spec analyze(content :: map(), opts :: keyword()) :: {:ok, analysis_result()}
  def analyze(content, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)
    threshold = Keyword.get(opts, :threshold, 0.3)

    text = extract_text(content)

    # Detect patterns across all pattern types
    patterns =
      @linguistic_markers
      |> Map.keys()
      |> Enum.flat_map(&detect_pattern_type(&1, text, depth))
      |> enrich_with_pattern_data()
      |> Enum.filter(&(&1.confidence >= threshold))
      |> calculate_composite_severity()
      |> Enum.sort_by(& &1.confidence, :desc)

    # Calculate aggregate metrics
    categories_detected =
      patterns
      |> Enum.map(&categorize_pattern(&1.type))
      |> Enum.uniq()

    overall_severity = calculate_overall_severity(patterns)
    overall_confidence = calculate_overall_confidence(patterns, depth)

    recommendations = generate_recommendations(patterns)

    {:ok,
     %{
       patterns: patterns,
       severity: overall_severity,
       confidence: overall_confidence,
       categories_detected: categories_detected,
       pattern_count: length(patterns),
       recommendations: recommendations,
       domain: :deception
     }}
  end

  @doc """
  Quick scan for deception indicators without full analysis.

  Performs fast pattern matching for deception markers, useful for
  initial screening before deeper analysis.

  ## Parameters

    * `content` - Content map with text to scan

  ## Returns

  `{:ok, indicators}` - List of detected deception indicators.

  ## Examples

      iex> {:ok, indicators} = Deception.quick_scan(%{text: "That's absolutely everything"})
      iex> length(indicators) > 0
      true

  """
  @spec quick_scan(content :: map()) :: {:ok, [map()]}
  def quick_scan(content) do
    text = extract_text(content) |> String.downcase()

    indicators =
      @linguistic_markers
      |> Enum.flat_map(fn {pattern_type, marker_groups} ->
        marker_groups
        |> Enum.flat_map(fn {_group, markers} when is_list(markers) ->
          markers
          |> Enum.filter(&String.contains?(text, String.downcase(&1)))
          |> Enum.map(fn marker ->
            %{
              type: :deception_indicator,
              pattern_type: pattern_type,
              marker: marker,
              confidence: 0.35,
              severity: :low,
              domain: :deception
            }
          end)
        end)
      end)
      |> deduplicate_by_type()

    {:ok, indicators}
  end

  @doc """
  Analyzes communication history for gaslighting patterns.

  Detects systematic reality manipulation across message sequences,
  identifying escalation patterns and target impact assessment.

  ## Parameters

    * `communication_history` - List of message maps with `:content`, `:sender`, `:timestamp`

  ## Returns

  `{:ok, gaslighting_analysis}` with detection results and timeline.

  ## Examples

      iex> history = [
      ...>   %{content: "That never happened", sender: "A"},
      ...>   %{content: "You're imagining things", sender: "A"},
      ...>   %{content: "Everyone thinks you're crazy", sender: "A"}
      ...> ]
      iex> {:ok, result} = Deception.analyze_gaslighting(history)
      iex> result.detected
      true

  """
  @spec analyze_gaslighting(communication_history :: [map()]) ::
          {:ok, gaslighting_analysis()}
  def analyze_gaslighting(communication_history) do
    # Analyze each message for gaslighting markers
    message_analyses =
      communication_history
      |> Enum.with_index()
      |> Enum.map(fn {msg, idx} ->
        content = Map.get(msg, :content, Map.get(msg, :text, ""))
        sender = Map.get(msg, :sender, "unknown")
        timestamp = Map.get(msg, :timestamp, idx)

        gaslighting_markers = detect_gaslighting_markers(content)

        %{
          index: idx,
          sender: sender,
          timestamp: timestamp,
          markers: gaslighting_markers,
          marker_count: length(gaslighting_markers),
          categories: categorize_gaslighting_markers(gaslighting_markers)
        }
      end)

    # Aggregate patterns
    all_markers =
      message_analyses
      |> Enum.flat_map(& &1.markers)

    all_patterns =
      all_markers
      |> Enum.map(&marker_to_pattern/1)
      |> Enum.uniq_by(& &1.subtype)

    # Calculate detection metrics
    total_markers = length(all_markers)
    detected = total_markers >= 2

    # Build timeline
    timeline = build_gaslighting_timeline(message_analyses)

    # Detect escalation
    escalation_detected = detect_gaslighting_escalation(message_analyses)

    # Assess target impact
    target_impact = assess_target_impact(message_analyses)

    # Calculate severity and confidence
    severity = calculate_gaslighting_severity(total_markers, escalation_detected)
    confidence = calculate_gaslighting_confidence(message_analyses)

    {:ok,
     %{
       detected: detected,
       patterns: all_patterns,
       severity: severity,
       confidence: confidence,
       timeline: timeline,
       escalation_detected: escalation_detected,
       target_impact: target_impact,
       message_count: length(communication_history),
       domain: :deception
     }}
  end

  @doc """
  Detects specific deception pattern in content.

  ## Parameters

    * `pattern_id` - Pattern identifier (e.g., :fabrication)
    * `content` - Content to analyze

  ## Returns

  `{:ok, detection}` if pattern detected, `{:ok, nil}` otherwise.

  """
  @spec detect_pattern(pattern_id :: atom(), content :: map()) ::
          {:ok, pattern() | nil}
  def detect_pattern(pattern_id, content) do
    text = extract_text(content)

    markers = Map.get(@linguistic_markers, pattern_id, %{})

    all_marker_lists =
      markers
      |> Map.values()
      |> List.flatten()

    matches =
      all_marker_lists
      |> Enum.filter(&pattern_matches?(text, &1))

    if length(matches) > 0 do
      {:ok,
       %{
         type: pattern_id,
         subtype: infer_subtype(pattern_id, matches),
         pattern_id: to_string(pattern_id),
         evidence: Enum.join(matches, "; "),
         context: extract_context(text, hd(matches)),
         confidence: calculate_match_confidence(matches, all_marker_lists),
         severity: severity_from_matches(matches),
         detection_difficulty: get_detection_difficulty(pattern_id),
         detection_strategies: get_detection_strategies(pattern_id)
       }}
    else
      {:ok, nil}
    end
  end

  @doc """
  Analyzes narrative consistency across statements.

  ## Parameters

    * `statements` - List of statement strings or maps
    * `opts` - Analysis options

  ## Returns

  `{:ok, consistency_analysis}` with inconsistency detection.

  """
  @spec analyze_consistency(statements :: [map() | String.t()], opts :: keyword()) ::
          {:ok, map()}
  def analyze_consistency(statements, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    texts =
      statements
      |> Enum.map(fn
        %{text: t} -> t
        %{content: c} -> c
        s when is_binary(s) -> s
        _ -> ""
      end)

    # Analyze for contradictions
    contradictions = find_contradictions(texts)

    # Analyze for timeline inconsistencies
    timeline_issues = find_timeline_issues(texts)

    # Analyze for detail variance
    detail_variance = analyze_detail_variance(texts)

    consistency_score =
      1.0 -
        (length(contradictions) * 0.2 +
           length(timeline_issues) * 0.15 +
           detail_variance * 0.1)

    {:ok,
     %{
       consistency_score: max(consistency_score, 0.0),
       contradictions: contradictions,
       timeline_issues: timeline_issues,
       detail_variance: detail_variance,
       statement_count: length(statements),
       assessment:
         cond do
           consistency_score >= 0.8 -> :highly_consistent
           consistency_score >= 0.6 -> :moderately_consistent
           consistency_score >= 0.4 -> :inconsistent
           true -> :highly_inconsistent
         end,
       domain: :deception
     }}
  end

  # Private Functions

  defp extract_text(%{text: text}) when is_binary(text), do: text
  defp extract_text(%{raw: raw}) when is_binary(raw), do: raw
  defp extract_text(%{content: content}) when is_binary(content), do: content
  defp extract_text(text) when is_binary(text), do: text
  defp extract_text(_), do: ""

  defp detect_pattern_type(pattern_type, text, depth) do
    markers = Map.get(@linguistic_markers, pattern_type, %{})
    text_lower = String.downcase(text)

    all_matches =
      markers
      |> Enum.flat_map(fn {group, marker_list} when is_list(marker_list) ->
        marker_list
        |> Enum.filter(&String.contains?(text_lower, String.downcase(&1)))
        |> Enum.map(fn marker ->
          %{
            marker: marker,
            group: group,
            context: extract_context(text, marker),
            position: find_position(text_lower, String.downcase(marker))
          }
        end)
      end)

    if length(all_matches) > 0 do
      confidence = calculate_pattern_confidence(all_matches, markers, depth)

      [
        %{
          type: pattern_type,
          subtype: infer_subtype_from_matches(pattern_type, all_matches),
          pattern_id: "#{pattern_type}",
          evidence: all_matches |> Enum.map(& &1.marker) |> Enum.join("; "),
          context: hd(all_matches).context,
          confidence: confidence,
          severity: :medium,
          detection_difficulty: get_detection_difficulty(pattern_type),
          detection_strategies: get_detection_strategies(pattern_type)
        }
      ]
    else
      []
    end
  end

  defp enrich_with_pattern_data(patterns) do
    deception_patterns = Config.deception_patterns()

    Enum.map(patterns, fn pattern ->
      pattern_data =
        Enum.find(deception_patterns, fn p ->
          p["id"] == to_string(pattern.type)
        end)

      if pattern_data do
        %{
          pattern
          | detection_difficulty: pattern_data["detection_difficulty"] || 0.5,
            detection_strategies: pattern_data["detection_strategies"] || []
        }
      else
        pattern
      end
    end)
  end

  defp calculate_composite_severity(patterns) do
    pattern_count = length(patterns)

    Enum.map(patterns, fn pattern ->
      boosted_severity =
        cond do
          pattern_count >= 5 -> boost_severity(pattern.severity, 2)
          pattern_count >= 3 -> boost_severity(pattern.severity, 1)
          true -> pattern.severity
        end

      %{pattern | severity: boosted_severity}
    end)
  end

  defp boost_severity(:low, 1), do: :medium
  defp boost_severity(:low, 2), do: :high
  defp boost_severity(:medium, 1), do: :high
  defp boost_severity(:medium, 2), do: :critical
  defp boost_severity(:high, _), do: :critical
  defp boost_severity(severity, _), do: severity

  defp calculate_overall_severity([]), do: :none

  defp calculate_overall_severity(patterns) do
    severities = Enum.map(patterns, & &1.severity)

    cond do
      :critical in severities -> :critical
      :high in severities -> :high
      :medium in severities -> :medium
      :low in severities -> :low
      true -> :none
    end
  end

  defp calculate_overall_confidence([], _depth), do: 0.0

  defp calculate_overall_confidence(patterns, depth) do
    base = depth_multiplier(depth)

    avg_confidence =
      patterns
      |> Enum.map(& &1.confidence)
      |> Enum.sum()
      |> Kernel./(length(patterns))

    min(avg_confidence * base, 1.0)
  end

  defp depth_multiplier(:deep), do: 1.0
  defp depth_multiplier(:standard), do: 0.85
  defp depth_multiplier(:surface), do: 0.7
  defp depth_multiplier(_), do: 0.7

  defp generate_recommendations(patterns) do
    patterns
    |> Enum.flat_map(& &1.detection_strategies)
    |> Enum.uniq()
    |> Enum.take(10)
  end

  defp categorize_pattern(pattern_type) do
    @categories
    |> Enum.find(fn {_cat, patterns} -> pattern_type in patterns end)
    |> case do
      {category, _} -> category
      nil -> :unknown
    end
  end

  defp detect_gaslighting_markers(content) do
    text = String.downcase(content)
    markers = Map.get(@linguistic_markers, :gaslighting, %{})

    markers
    |> Enum.flat_map(fn {category, marker_list} ->
      marker_list
      |> Enum.filter(&String.contains?(text, String.downcase(&1)))
      |> Enum.map(fn marker ->
        %{
          marker: marker,
          category: category,
          context: extract_context(content, marker)
        }
      end)
    end)
  end

  defp categorize_gaslighting_markers(markers) do
    markers
    |> Enum.map(& &1.category)
    |> Enum.uniq()
  end

  defp marker_to_pattern(marker) do
    %{
      type: :gaslighting,
      subtype: marker.category,
      pattern_id: "gaslighting_#{marker.category}",
      evidence: marker.marker,
      context: marker.context,
      confidence: 0.6,
      severity: :high,
      detection_difficulty: 0.75,
      detection_strategies: [
        "Document events contemporaneously",
        "Seek external validation",
        "Trust your perceptions",
        "Maintain support network"
      ]
    }
  end

  defp build_gaslighting_timeline(message_analyses) do
    message_analyses
    |> Enum.filter(&(&1.marker_count > 0))
    |> Enum.map(fn analysis ->
      %{
        index: analysis.index,
        timestamp: analysis.timestamp,
        sender: analysis.sender,
        marker_count: analysis.marker_count,
        categories: analysis.categories,
        intensity: min(analysis.marker_count * 0.25, 1.0)
      }
    end)
  end

  defp detect_gaslighting_escalation(message_analyses) do
    marker_counts =
      message_analyses
      |> Enum.map(& &1.marker_count)

    if length(marker_counts) >= 3 do
      first_third = Enum.take(marker_counts, div(length(marker_counts), 3))
      last_third = Enum.take(marker_counts, -div(length(marker_counts), 3))

      avg_first = if length(first_third) > 0, do: Enum.sum(first_third) / length(first_third), else: 0
      avg_last = if length(last_third) > 0, do: Enum.sum(last_third) / length(last_third), else: 0

      avg_last > avg_first * 1.5
    else
      false
    end
  end

  defp assess_target_impact(message_analyses) do
    total_markers =
      message_analyses
      |> Enum.map(& &1.marker_count)
      |> Enum.sum()

    categories_used =
      message_analyses
      |> Enum.flat_map(& &1.categories)
      |> Enum.uniq()

    %{
      exposure_level:
        cond do
          total_markers >= 10 -> :severe
          total_markers >= 5 -> :significant
          total_markers >= 2 -> :moderate
          true -> :minimal
        end,
      tactics_diversity: length(categories_used),
      reality_denial_present: :reality_denial in categories_used,
      isolation_attempts: :isolation_language in categories_used,
      memory_targeting: :memory_manipulation in categories_used
    }
  end

  defp calculate_gaslighting_severity(marker_count, escalation_detected) do
    base_severity =
      cond do
        marker_count >= 8 -> :critical
        marker_count >= 5 -> :high
        marker_count >= 2 -> :medium
        true -> :low
      end

    if escalation_detected do
      boost_severity(base_severity, 1)
    else
      base_severity
    end
  end

  defp calculate_gaslighting_confidence(message_analyses) do
    total_markers =
      message_analyses
      |> Enum.map(& &1.marker_count)
      |> Enum.sum()

    messages_with_markers =
      message_analyses
      |> Enum.count(&(&1.marker_count > 0))

    coverage = messages_with_markers / max(length(message_analyses), 1)
    intensity = min(total_markers / 10.0, 1.0)

    (coverage * 0.4 + intensity * 0.6)
    |> min(0.95)
  end

  defp pattern_matches?(text, pattern) do
    String.contains?(String.downcase(text), String.downcase(pattern))
  end

  defp extract_context(text, marker) do
    case :binary.match(String.downcase(text), String.downcase(marker)) do
      {pos, _len} ->
        start = max(0, pos - 30)
        length = min(String.length(text) - start, 80)
        "..." <> String.slice(text, start, length) <> "..."

      :nomatch ->
        String.slice(text, 0, 80) <> "..."
    end
  end

  defp find_position(text, marker) do
    case :binary.match(text, marker) do
      {pos, _len} -> pos
      :nomatch -> -1
    end
  end

  defp calculate_match_confidence(matches, all_markers) do
    match_ratio = length(matches) / max(length(all_markers), 1)
    min(0.35 + match_ratio * 0.5, 0.95)
  end

  defp calculate_pattern_confidence(matches, markers, depth) do
    base = depth_multiplier(depth)
    total_markers = markers |> Map.values() |> List.flatten() |> length()
    match_ratio = length(matches) / max(total_markers, 1)

    min(base * (0.3 + match_ratio * 0.5), 0.95)
  end

  defp severity_from_matches(matches) do
    cond do
      length(matches) >= 5 -> :critical
      length(matches) >= 3 -> :high
      length(matches) >= 2 -> :medium
      true -> :low
    end
  end

  defp get_detection_difficulty(:fabrication), do: 0.5
  defp get_detection_difficulty(:paltering), do: 0.8
  defp get_detection_difficulty(:omission), do: 0.85
  defp get_detection_difficulty(:equivocation), do: 0.75
  defp get_detection_difficulty(:exaggeration), do: 0.4
  defp get_detection_difficulty(:minimization), do: 0.5
  defp get_detection_difficulty(:misdirection), do: 0.6
  defp get_detection_difficulty(:projection), do: 0.65
  defp get_detection_difficulty(:gaslighting), do: 0.75
  defp get_detection_difficulty(_), do: 0.5

  defp get_detection_strategies(:fabrication) do
    [
      "Ask unexpected questions",
      "Request reverse-order recall",
      "Probe for sensory details",
      "Cross-reference with independent sources"
    ]
  end

  defp get_detection_strategies(:paltering) do
    [
      "Ask direct yes/no questions",
      "Request complete context",
      "Probe for omitted information",
      "Verify underlying implications"
    ]
  end

  defp get_detection_strategies(:omission) do
    [
      "Ask open-ended questions",
      "Probe for what's NOT mentioned",
      "Request timeline completeness",
      "Ask 'what else' questions"
    ]
  end

  defp get_detection_strategies(:equivocation) do
    [
      "Request specific definitions",
      "Ask for concrete examples",
      "Pin down exact meaning",
      "Paraphrase back for confirmation"
    ]
  end

  defp get_detection_strategies(:exaggeration) do
    [
      "Request specific quantities",
      "Ask for documentation",
      "Compare to baseline data",
      "Probe for edge cases"
    ]
  end

  defp get_detection_strategies(:minimization) do
    [
      "Ask about specific impacts",
      "Request affected parties' perspectives",
      "Probe for what was at stake",
      "Compare to similar incidents"
    ]
  end

  defp get_detection_strategies(:misdirection) do
    [
      "Note topic changes",
      "Return to original questions",
      "Ask why new topic is relevant",
      "Maintain conversation focus"
    ]
  end

  defp get_detection_strategies(:projection) do
    [
      "Note specificity of accusations",
      "Compare to accuser's history",
      "Probe for evidence of claims",
      "Observe reaction to reversed questions"
    ]
  end

  defp get_detection_strategies(:gaslighting) do
    [
      "Document events contemporaneously",
      "Seek external validation",
      "Trust your perceptions",
      "Maintain support network"
    ]
  end

  defp get_detection_strategies(_), do: []

  defp infer_subtype(pattern_type, matches) do
    marker_text = matches |> Enum.join(" ") |> String.downcase()

    case pattern_type do
      :fabrication ->
        cond do
          String.contains?(marker_text, "sources") -> :vague_sourcing
          String.contains?(marker_text, "absolutely") -> :false_certainty
          true -> :general_fabrication
        end

      :gaslighting ->
        cond do
          String.contains?(marker_text, "never happened") -> :reality_denial
          String.contains?(marker_text, "sensitive") -> :perception_invalidation
          String.contains?(marker_text, "remember") -> :memory_manipulation
          true -> :general_gaslighting
        end

      _ ->
        pattern_type
    end
  end

  defp infer_subtype_from_matches(pattern_type, matches) do
    groups = matches |> Enum.map(& &1.group) |> Enum.uniq()

    if length(groups) > 0 do
      hd(groups)
    else
      pattern_type
    end
  end

  defp deduplicate_by_type(indicators) do
    indicators
    |> Enum.group_by(& &1.pattern_type)
    |> Enum.flat_map(fn {_type, items} ->
      items
      |> Enum.sort_by(& &1.confidence, :desc)
      |> Enum.take(3)
    end)
  end

  defp find_contradictions(texts) do
    # Simple contradiction detection based on opposing statements
    negation_pairs = [
      {"always", "never"},
      {"everyone", "no one"},
      {"true", "false"},
      {"yes", "no"},
      {"did", "didn't"},
      {"was", "wasn't"}
    ]

    texts
    |> Enum.with_index()
    |> Enum.flat_map(fn {text, idx} ->
      text_lower = String.downcase(text)

      negation_pairs
      |> Enum.flat_map(fn {word1, word2} ->
        has_word1 = String.contains?(text_lower, word1)

        other_texts =
          texts
          |> Enum.with_index()
          |> Enum.filter(fn {_, other_idx} -> other_idx != idx end)

        contradicting =
          other_texts
          |> Enum.filter(fn {other_text, _} ->
            other_lower = String.downcase(other_text)
            has_word1 and String.contains?(other_lower, word2)
          end)

        if length(contradicting) > 0 do
          [
            %{
              type: :contradiction,
              statement_index: idx,
              word: word1,
              contradicting_word: word2
            }
          ]
        else
          []
        end
      end)
    end)
    |> Enum.uniq_by(&{&1.statement_index, &1.word})
  end

  defp find_timeline_issues(texts) do
    # Detect timeline markers and check for inconsistencies
    time_markers = [
      "yesterday",
      "today",
      "last week",
      "last month",
      "before",
      "after",
      "first",
      "then",
      "finally"
    ]

    timeline_mentions =
      texts
      |> Enum.with_index()
      |> Enum.flat_map(fn {text, idx} ->
        text_lower = String.downcase(text)

        time_markers
        |> Enum.filter(&String.contains?(text_lower, &1))
        |> Enum.map(fn marker -> {idx, marker} end)
      end)

    # Flag if "before" and "after" appear with same event
    if Enum.any?(timeline_mentions, fn {_, m} -> m == "before" end) and
         Enum.any?(timeline_mentions, fn {_, m} -> m == "after" end) do
      [%{type: :timeline_ambiguity, markers: ["before", "after"]}]
    else
      []
    end
  end

  defp analyze_detail_variance(texts) do
    # Measure variance in detail level across statements
    detail_levels =
      texts
      |> Enum.map(fn text ->
        word_count = text |> String.split() |> length()
        number_count = Regex.scan(~r/\d+/, text) |> length()
        specific_count = Regex.scan(~r/\b(exactly|specifically|precisely)\b/i, text) |> length()

        (word_count * 0.01 + number_count * 0.1 + specific_count * 0.2)
        |> min(1.0)
      end)

    if length(detail_levels) >= 2 do
      avg = Enum.sum(detail_levels) / length(detail_levels)
      variance = Enum.map(detail_levels, fn d -> (d - avg) * (d - avg) end) |> Enum.sum()
      variance / length(detail_levels)
    else
      0.0
    end
  end
end
