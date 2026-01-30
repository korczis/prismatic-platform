defmodule PrismaticEvil.Manipulation do
  @moduledoc """
  Manipulation Detection and Analysis Module.

  Comprehensive detection system for manipulation tactics based on
  psychological research (Cialdini, Perloff, O'Keefe). Analyzes content
  for influence techniques across 8 categories with 48+ documented patterns.

  ## Manipulation Categories

  1. **Commitment & Consistency** - Foot-in-door, lowballing, escalation
  2. **Reciprocity** - Door-in-face, pregiving, that's-not-all
  3. **Social Proof** - Manufactured consensus, fake testimonials
  4. **Scarcity** - Artificial urgency, limited availability
  5. **Authority** - Credential impersonation, expert framing
  6. **Reality Manipulation** - Gaslighting, history revision
  7. **Emotional Manipulation** - Fear appeals, love bombing, guilt
  8. **Control Tactics** - Isolation, financial control

  ## Research Applications

  - Detection system development for manipulation patterns
  - Training data for anti-manipulation AI
  - Psychological research on influence resistance

  ## Usage

      iex> {:ok, result} = Manipulation.analyze(%{text: "Everyone is buying this!"})
      iex> result.patterns
      [%{type: :social_proof, subtype: :manufactured_consensus, ...}]

  """

  alias PrismaticEvil.Config

  require Logger

  @type pattern :: %{
          type: atom(),
          subtype: atom(),
          technique_id: String.t(),
          evidence: String.t(),
          context: String.t(),
          confidence: float(),
          severity: atom(),
          psychological_mechanism: String.t(),
          countermeasures: [String.t()]
        }

  @type analysis_result :: %{
          patterns: [pattern()],
          severity: atom(),
          confidence: float(),
          categories_detected: [atom()],
          technique_count: non_neg_integer(),
          recommendations: [String.t()],
          domain: :manipulation
        }

  @type discourse_analysis :: %{
          patterns: [pattern()],
          severity: atom(),
          confidence: float(),
          influence_vectors: [map()],
          progression: [map()],
          relationship_dynamics: map(),
          message_count: non_neg_integer(),
          domain: :manipulation
        }

  # Category mappings for detection
  @categories %{
    commitment_consistency: [
      :foot_in_door,
      :lowballing,
      :escalation,
      :sunk_cost,
      :public_commitment
    ],
    reciprocity: [
      :door_in_face,
      :pregiving,
      :that_not_all,
      :guilt_gift,
      :favor_bank
    ],
    social_proof: [
      :manufactured_consensus,
      :fake_testimonials,
      :bandwagon,
      :popularity_claims,
      :peer_pressure
    ],
    scarcity: [
      :artificial_urgency,
      :limited_availability,
      :deadline_pressure,
      :exclusive_access,
      :fomo_induction
    ],
    authority: [
      :credential_impersonation,
      :expert_framing,
      :institutional_claim,
      :title_exploitation,
      :jargon_overload
    ],
    reality_manipulation: [
      :gaslighting,
      :history_revision,
      :perception_denial,
      :memory_manipulation,
      :reality_substitution
    ],
    emotional_manipulation: [
      :love_bombing,
      :fear_appeal,
      :guilt_induction,
      :shame_weaponization,
      :flattery_exploitation
    ],
    control: [
      :isolation_tactics,
      :financial_control,
      :information_control,
      :time_monopolization,
      :dependency_creation
    ]
  }

  # Linguistic markers by category
  @linguistic_markers %{
    commitment_consistency: [
      "since you already",
      "you've shown",
      "consistent with",
      "as someone who",
      "building on",
      "you're already committed",
      "we've come this far",
      "you agreed to",
      "your track record",
      "stay true to"
    ],
    reciprocity: [
      "I did this for you",
      "return the favor",
      "I'll meet you halfway",
      "how about instead",
      "compromise",
      "at least",
      "after all I've done",
      "you owe",
      "fair exchange",
      "give and take"
    ],
    social_proof: [
      "everyone is",
      "millions have",
      "fastest growing",
      "don't miss out",
      "join now",
      "others like you",
      "most people",
      "trending",
      "viral",
      "popular choice"
    ],
    scarcity: [
      "only X left",
      "limited time",
      "exclusive",
      "act now",
      "while supplies last",
      "last chance",
      "offer expires",
      "don't wait",
      "running out",
      "final opportunity"
    ],
    authority: [
      "as an expert",
      "in my professional opinion",
      "studies show",
      "the science is clear",
      "research proves",
      "experts agree",
      "according to",
      "certified",
      "PhD",
      "prestigious"
    ],
    reality_manipulation: [
      "that never happened",
      "you're imagining",
      "you're too sensitive",
      "everyone thinks you're",
      "you're remembering wrong",
      "you're crazy",
      "you always",
      "you never",
      "I never said",
      "you're making things up"
    ],
    emotional_manipulation: [
      "never felt this way",
      "you're perfect",
      "soulmate",
      "meant to be",
      "can't live without",
      "dangerous",
      "risk",
      "threat",
      "protect yourself",
      "before it's too late",
      "you should feel",
      "ashamed",
      "disappointing"
    ],
    control: [
      "they don't understand",
      "I'm the only one",
      "you don't need",
      "they're bad influence",
      "just us",
      "don't tell",
      "our secret",
      "no one else",
      "trust only me",
      "they're against us"
    ]
  }

  @doc """
  Analyzes content for manipulation patterns.

  Performs comprehensive detection across all manipulation categories,
  identifying specific techniques with evidence extraction.

  ## Parameters

    * `content` - Content map with `:text` or `:raw` field
    * `opts` - Analysis options:
      * `:depth` - Analysis depth (:surface, :standard, :deep)
      * `:categories` - Specific categories to analyze (default: all)
      * `:threshold` - Minimum confidence threshold (default: 0.3)

  ## Returns

  `{:ok, analysis_result}` with detected patterns and recommendations.

  ## Examples

      iex> {:ok, result} = Manipulation.analyze(%{text: "Act now! Only 3 left!"})
      iex> hd(result.patterns).type
      :scarcity

  """
  @spec analyze(content :: map(), opts :: keyword()) :: {:ok, analysis_result()}
  def analyze(content, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)
    categories = Keyword.get(opts, :categories, Map.keys(@categories))
    threshold = Keyword.get(opts, :threshold, 0.3)

    text = extract_text(content)

    # Detect patterns across all requested categories
    patterns =
      categories
      |> Enum.flat_map(&detect_category_patterns(&1, text, depth))
      |> enrich_with_technique_data()
      |> Enum.filter(&(&1.confidence >= threshold))
      |> calculate_composite_severity()
      |> Enum.sort_by(& &1.confidence, :desc)

    # Calculate aggregate metrics
    categories_detected =
      patterns
      |> Enum.map(& &1.type)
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
       technique_count: length(patterns),
       recommendations: recommendations,
       domain: :manipulation
     }}
  end

  @doc """
  Quick scan for manipulation indicators without full analysis.

  Performs fast pattern matching for manipulation markers, useful for
  initial screening before deeper analysis.

  ## Parameters

    * `content` - Content map with text to scan

  ## Returns

  `{:ok, indicators}` - List of detected manipulation indicators.

  ## Examples

      iex> {:ok, indicators} = Manipulation.quick_scan(%{text: "Everyone is doing it!"})
      iex> length(indicators) > 0
      true

  """
  @spec quick_scan(content :: map()) :: {:ok, [map()]}
  def quick_scan(content) do
    text = extract_text(content) |> String.downcase()

    indicators =
      @linguistic_markers
      |> Enum.flat_map(fn {category, markers} ->
        markers
        |> Enum.filter(&String.contains?(text, String.downcase(&1)))
        |> Enum.map(fn marker ->
          %{
            type: :manipulation_indicator,
            category: category,
            marker: marker,
            confidence: 0.4,
            severity: :low,
            domain: :manipulation
          }
        end)
      end)
      |> deduplicate_by_category()

    {:ok, indicators}
  end

  @doc """
  Analyzes multi-message discourse for manipulation techniques.

  Detects manipulation patterns across message sequences, identifying
  progression tactics, influence vectors, and relationship dynamics.

  ## Parameters

    * `messages` - List of message maps with `:content`, `:sender`, `:timestamp`
    * `opts` - Analysis options:
      * `:depth` - Analysis depth
      * `:track_progression` - Whether to track escalation (default: true)

  ## Returns

  `{:ok, discourse_analysis}` with patterns, progression, and dynamics.

  ## Examples

      iex> messages = [
      ...>   %{content: "Can you do a small favor?", sender: "A"},
      ...>   %{content: "Since you helped before, how about this?", sender: "A"}
      ...> ]
      iex> {:ok, result} = Manipulation.analyze_discourse(messages)
      iex> result.progression
      [%{phase: :initial_contact, technique: :foot_in_door}]

  """
  @spec analyze_discourse(messages :: [map()], opts :: keyword()) ::
          {:ok, discourse_analysis()}
  def analyze_discourse(messages, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)
    track_progression = Keyword.get(opts, :track_progression, true)

    # Analyze each message
    message_analyses =
      messages
      |> Enum.with_index()
      |> Enum.map(fn {msg, idx} ->
        content = Map.get(msg, :content, Map.get(msg, :text, ""))
        sender = Map.get(msg, :sender, "unknown")
        timestamp = Map.get(msg, :timestamp, idx)

        {:ok, analysis} = analyze(%{text: content}, depth: depth)

        %{
          index: idx,
          sender: sender,
          timestamp: timestamp,
          patterns: analysis.patterns,
          severity: analysis.severity
        }
      end)

    # Aggregate patterns
    all_patterns =
      message_analyses
      |> Enum.flat_map(& &1.patterns)
      |> deduplicate_patterns()

    # Detect influence vectors
    influence_vectors = detect_influence_vectors(message_analyses)

    # Track progression if enabled
    progression =
      if track_progression do
        detect_manipulation_progression(message_analyses)
      else
        []
      end

    # Analyze relationship dynamics
    dynamics = analyze_relationship_dynamics(message_analyses)

    overall_severity = calculate_overall_severity(all_patterns)
    overall_confidence = calculate_discourse_confidence(message_analyses, depth)

    {:ok,
     %{
       patterns: all_patterns,
       severity: overall_severity,
       confidence: overall_confidence,
       influence_vectors: influence_vectors,
       progression: progression,
       relationship_dynamics: dynamics,
       message_count: length(messages),
       domain: :manipulation
     }}
  end

  @doc """
  Detects specific manipulation technique in content.

  ## Parameters

    * `technique_id` - Technique identifier (e.g., :foot_in_door)
    * `content` - Content to analyze

  ## Returns

  `{:ok, detection}` if technique detected, `{:ok, nil}` otherwise.

  """
  @spec detect_technique(technique_id :: atom(), content :: map()) ::
          {:ok, pattern() | nil}
  def detect_technique(technique_id, content) do
    text = extract_text(content)

    # Get technique data from config
    technique_data = get_technique_data(technique_id)

    if technique_data do
      patterns = technique_data["linguistic_patterns"] || []

      matches =
        patterns
        |> Enum.filter(&pattern_matches?(text, &1))

      if length(matches) > 0 do
        {:ok,
         %{
           type: categorize_technique(technique_id),
           subtype: technique_id,
           technique_id: to_string(technique_id),
           evidence: Enum.join(matches, "; "),
           context: extract_context(text, hd(matches)),
           confidence: calculate_match_confidence(matches, patterns),
           severity: severity_from_rating(technique_data["effectiveness_rating"]),
           psychological_mechanism: technique_data["psychological_mechanism"] || "Unknown",
           countermeasures: technique_data["countermeasures"] || []
         }}
      else
        {:ok, nil}
      end
    else
      {:ok, nil}
    end
  end

  @doc """
  Gets countermeasures for detected manipulation patterns.

  ## Parameters

    * `patterns` - List of detected patterns

  ## Returns

  Map of countermeasures organized by category.

  """
  @spec get_countermeasures(patterns :: [pattern()]) :: %{atom() => [String.t()]}
  def get_countermeasures(patterns) do
    patterns
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {category, category_patterns} ->
      countermeasures =
        category_patterns
        |> Enum.flat_map(&Map.get(&1, :countermeasures, []))
        |> Enum.uniq()

      {category, countermeasures}
    end)
    |> Map.new()
  end

  # Private Functions

  defp extract_text(%{text: text}) when is_binary(text), do: text
  defp extract_text(%{raw: raw}) when is_binary(raw), do: raw
  defp extract_text(%{content: content}) when is_binary(content), do: content
  defp extract_text(text) when is_binary(text), do: text
  defp extract_text(_), do: ""

  defp detect_category_patterns(category, text, depth) do
    markers = Map.get(@linguistic_markers, category, [])
    text_lower = String.downcase(text)

    # Find matching markers
    matches =
      markers
      |> Enum.filter(&String.contains?(text_lower, String.downcase(&1)))
      |> Enum.map(fn marker ->
        %{
          marker: marker,
          context: extract_context(text, marker),
          position: find_position(text_lower, String.downcase(marker))
        }
      end)

    if length(matches) > 0 do
      # Determine specific technique
      technique = infer_technique(category, matches)
      confidence = calculate_pattern_confidence(matches, markers, depth)

      [
        %{
          type: category,
          subtype: technique,
          technique_id: "#{category}_#{technique}",
          evidence: matches |> Enum.map(& &1.marker) |> Enum.join("; "),
          context: hd(matches).context,
          confidence: confidence,
          severity: :medium,
          psychological_mechanism: get_mechanism(category),
          countermeasures: get_category_countermeasures(category)
        }
      ]
    else
      []
    end
  end

  defp enrich_with_technique_data(patterns) do
    Enum.map(patterns, fn pattern ->
      technique_data = get_technique_data(pattern.subtype)

      if technique_data do
        %{
          pattern
          | severity: severity_from_rating(technique_data["effectiveness_rating"]),
            psychological_mechanism:
              technique_data["psychological_mechanism"] || pattern.psychological_mechanism,
            countermeasures: technique_data["countermeasures"] || pattern.countermeasures
        }
      else
        pattern
      end
    end)
  end

  defp get_technique_data(technique_id) do
    techniques = Config.manipulation_techniques()

    Enum.find(techniques, fn t ->
      t["id"] == to_string(technique_id) ||
        String.contains?(to_string(technique_id), t["id"] || "")
    end)
  end

  defp calculate_composite_severity(patterns) do
    # Boost severity when multiple techniques detected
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

  defp calculate_discourse_confidence(analyses, depth) do
    base = depth_multiplier(depth)

    total_patterns =
      analyses
      |> Enum.flat_map(& &1.patterns)
      |> length()

    coverage = min(total_patterns / 10.0, 1.0)

    base * 0.5 + coverage * 0.5
  end

  defp depth_multiplier(:deep), do: 1.0
  defp depth_multiplier(:standard), do: 0.85
  defp depth_multiplier(:surface), do: 0.7
  defp depth_multiplier(_), do: 0.7

  defp generate_recommendations(patterns) do
    patterns
    |> Enum.flat_map(& &1.countermeasures)
    |> Enum.uniq()
    |> Enum.take(10)
  end

  defp detect_influence_vectors(message_analyses) do
    # Group by sender to identify influence sources
    by_sender =
      message_analyses
      |> Enum.group_by(& &1.sender)

    by_sender
    |> Enum.map(fn {sender, analyses} ->
      total_patterns = Enum.sum(Enum.map(analyses, &length(&1.patterns)))

      techniques =
        analyses
        |> Enum.flat_map(& &1.patterns)
        |> Enum.map(& &1.subtype)
        |> Enum.uniq()

      %{
        source: sender,
        influence_score: min(total_patterns * 0.15, 1.0),
        techniques_used: techniques,
        message_count: length(analyses)
      }
    end)
    |> Enum.filter(&(&1.influence_score > 0))
  end

  defp detect_manipulation_progression(message_analyses) do
    message_analyses
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.with_index()
    |> Enum.flat_map(fn {window, phase_idx} ->
      patterns_in_window = Enum.flat_map(window, & &1.patterns)

      if length(patterns_in_window) > 0 do
        [
          %{
            phase: phase_name(phase_idx),
            phase_index: phase_idx,
            patterns_count: length(patterns_in_window),
            primary_technique: detect_primary_technique(patterns_in_window),
            escalation: detect_escalation(window)
          }
        ]
      else
        []
      end
    end)
  end

  defp phase_name(0), do: :initial_contact
  defp phase_name(1), do: :rapport_building
  defp phase_name(2), do: :commitment_seeking
  defp phase_name(3), do: :escalation
  defp phase_name(_), do: :sustained_pressure

  defp detect_primary_technique(patterns) do
    patterns
    |> Enum.group_by(& &1.subtype)
    |> Enum.max_by(fn {_k, v} -> length(v) end, fn -> {:unknown, []} end)
    |> elem(0)
  end

  defp detect_escalation(window) do
    severities =
      window
      |> Enum.map(&severity_to_score(&1.severity))

    if length(severities) >= 2 do
      first_half = Enum.take(severities, div(length(severities), 2))
      second_half = Enum.drop(severities, div(length(severities), 2))

      avg_first = if length(first_half) > 0, do: Enum.sum(first_half) / length(first_half), else: 0
      avg_second = if length(second_half) > 0, do: Enum.sum(second_half) / length(second_half), else: 0

      cond do
        avg_second > avg_first + 0.5 -> :escalating
        avg_second < avg_first - 0.5 -> :deescalating
        true -> :stable
      end
    else
      :insufficient_data
    end
  end

  defp severity_to_score(:critical), do: 4
  defp severity_to_score(:high), do: 3
  defp severity_to_score(:medium), do: 2
  defp severity_to_score(:low), do: 1
  defp severity_to_score(_), do: 0

  defp analyze_relationship_dynamics(message_analyses) do
    senders = message_analyses |> Enum.map(& &1.sender) |> Enum.uniq()

    if length(senders) >= 2 do
      sender_patterns =
        message_analyses
        |> Enum.group_by(& &1.sender)
        |> Enum.map(fn {sender, analyses} ->
          pattern_count = Enum.sum(Enum.map(analyses, &length(&1.patterns)))
          {sender, pattern_count}
        end)
        |> Map.new()

      max_patterns = Enum.max(Map.values(sender_patterns), fn -> 0 end)

      dominant_party =
        sender_patterns
        |> Enum.find(fn {_k, v} -> v == max_patterns end)
        |> case do
          {sender, _} -> sender
          nil -> :unknown
        end

      %{
        participants: senders,
        dominant_party: dominant_party,
        power_imbalance: calculate_power_imbalance(sender_patterns),
        interaction_type: infer_interaction_type(message_analyses)
      }
    else
      %{
        participants: senders,
        dominant_party: :single_party,
        power_imbalance: 0.0,
        interaction_type: :monologue
      }
    end
  end

  defp calculate_power_imbalance(sender_patterns) do
    values = Map.values(sender_patterns)

    if length(values) >= 2 do
      max_val = Enum.max(values)
      min_val = Enum.min(values)

      if max_val > 0 do
        (max_val - min_val) / max_val
      else
        0.0
      end
    else
      0.0
    end
  end

  defp infer_interaction_type(message_analyses) do
    total_patterns =
      message_analyses
      |> Enum.flat_map(& &1.patterns)
      |> length()

    cond do
      total_patterns >= 10 -> :high_manipulation
      total_patterns >= 5 -> :moderate_manipulation
      total_patterns >= 1 -> :low_manipulation
      true -> :neutral
    end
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

  defp calculate_match_confidence(matches, all_patterns) do
    match_ratio = length(matches) / max(length(all_patterns), 1)
    min(0.4 + match_ratio * 0.5, 0.95)
  end

  defp calculate_pattern_confidence(matches, markers, depth) do
    base = depth_multiplier(depth)
    match_ratio = length(matches) / max(length(markers), 1)

    min(base * (0.3 + match_ratio * 0.6), 0.95)
  end

  defp severity_from_rating(nil), do: :medium

  defp severity_from_rating(rating) when is_number(rating) do
    cond do
      rating >= 0.85 -> :critical
      rating >= 0.70 -> :high
      rating >= 0.50 -> :medium
      true -> :low
    end
  end

  defp severity_from_rating(_), do: :medium

  defp infer_technique(category, matches) do
    # Infer specific technique based on markers
    marker_text =
      matches
      |> Enum.map(& &1.marker)
      |> Enum.join(" ")
      |> String.downcase()

    case category do
      :commitment_consistency ->
        cond do
          String.contains?(marker_text, "already") -> :foot_in_door
          String.contains?(marker_text, "come this far") -> :sunk_cost
          String.contains?(marker_text, "committed") -> :public_commitment
          true -> :escalation
        end

      :reciprocity ->
        cond do
          String.contains?(marker_text, "halfway") -> :door_in_face
          String.contains?(marker_text, "owe") -> :guilt_gift
          String.contains?(marker_text, "favor") -> :favor_bank
          true -> :pregiving
        end

      :social_proof ->
        cond do
          String.contains?(marker_text, "everyone") -> :manufactured_consensus
          String.contains?(marker_text, "millions") -> :popularity_claims
          String.contains?(marker_text, "trending") -> :bandwagon
          true -> :peer_pressure
        end

      :scarcity ->
        cond do
          String.contains?(marker_text, "left") -> :limited_availability
          String.contains?(marker_text, "time") -> :deadline_pressure
          String.contains?(marker_text, "exclusive") -> :exclusive_access
          true -> :artificial_urgency
        end

      :authority ->
        cond do
          String.contains?(marker_text, "expert") -> :expert_framing
          String.contains?(marker_text, "studies") -> :credential_impersonation
          String.contains?(marker_text, "PhD") -> :title_exploitation
          true -> :institutional_claim
        end

      :reality_manipulation ->
        cond do
          String.contains?(marker_text, "never happened") -> :gaslighting
          String.contains?(marker_text, "remembering") -> :memory_manipulation
          String.contains?(marker_text, "imagining") -> :perception_denial
          true -> :reality_substitution
        end

      :emotional_manipulation ->
        cond do
          String.contains?(marker_text, "perfect") -> :love_bombing
          String.contains?(marker_text, "danger") -> :fear_appeal
          String.contains?(marker_text, "ashamed") -> :shame_weaponization
          true -> :guilt_induction
        end

      :control ->
        cond do
          String.contains?(marker_text, "only one") -> :isolation_tactics
          String.contains?(marker_text, "trust") -> :dependency_creation
          String.contains?(marker_text, "secret") -> :information_control
          true -> :time_monopolization
        end

      _ ->
        :unknown
    end
  end

  defp categorize_technique(technique_id) do
    technique_str = to_string(technique_id)

    @categories
    |> Enum.find(fn {_cat, techniques} ->
      Enum.any?(techniques, &String.contains?(technique_str, to_string(&1)))
    end)
    |> case do
      {category, _} -> category
      nil -> :unknown
    end
  end

  defp get_mechanism(:commitment_consistency),
    do: "Self-perception theory and cognitive consistency"

  defp get_mechanism(:reciprocity), do: "Reciprocal concession and social exchange"
  defp get_mechanism(:social_proof), do: "Informational social influence and conformity"
  defp get_mechanism(:scarcity), do: "Loss aversion and commodity theory"
  defp get_mechanism(:authority), do: "Authority heuristic and trust transfer"
  defp get_mechanism(:reality_manipulation), do: "Reality testing disruption and dependency creation"
  defp get_mechanism(:emotional_manipulation), do: "Emotional arousal and attachment exploitation"
  defp get_mechanism(:control), do: "Dependency creation and isolation dynamics"
  defp get_mechanism(_), do: "Unknown psychological mechanism"

  defp get_category_countermeasures(:commitment_consistency) do
    [
      "Evaluate each request independently",
      "Recognize escalation patterns",
      "Feel free to change position"
    ]
  end

  defp get_category_countermeasures(:reciprocity) do
    [
      "Evaluate final request on merits",
      "Don't feel obligated to reciprocate",
      "Take time before responding"
    ]
  end

  defp get_category_countermeasures(:social_proof) do
    [
      "Verify popularity independently",
      "Check for fake reviews",
      "Evaluate on personal merits"
    ]
  end

  defp get_category_countermeasures(:scarcity) do
    [
      "Verify scarcity claims",
      "Take time to decide",
      "Consider if really needed"
    ]
  end

  defp get_category_countermeasures(:authority) do
    [
      "Verify credentials",
      "Check relevance of expertise",
      "Seek second opinions"
    ]
  end

  defp get_category_countermeasures(:reality_manipulation) do
    [
      "Document events contemporaneously",
      "Seek external validation",
      "Trust your perceptions",
      "Maintain support network"
    ]
  end

  defp get_category_countermeasures(:emotional_manipulation) do
    [
      "Maintain boundaries",
      "Allow emotional cooling",
      "Seek balanced information"
    ]
  end

  defp get_category_countermeasures(:control) do
    [
      "Maintain diverse relationships",
      "Notice isolation patterns",
      "Preserve support network"
    ]
  end

  defp get_category_countermeasures(_), do: []

  defp deduplicate_patterns(patterns) do
    patterns
    |> Enum.uniq_by(fn p -> {p.type, p.subtype, p.evidence} end)
  end

  defp deduplicate_by_category(indicators) do
    indicators
    |> Enum.group_by(& &1.category)
    |> Enum.flat_map(fn {_cat, items} ->
      # Take the most confident indicator per category
      items
      |> Enum.sort_by(& &1.confidence, :desc)
      |> Enum.take(3)
    end)
  end
end
