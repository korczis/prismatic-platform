defmodule PrismaticEvil.DarkEpistemic.RealityManipulation do
  @moduledoc """
  Reality Manipulation Detection Module

  Detects and analyzes gaslighting, reality distortion, and perception manipulation patterns.
  Identifies systematic attempts to undermine target's reality testing and perception accuracy.

  ## Detection Focus

  This module performs DEFENSIVE detection and analysis:
  - Identifies gaslighting indicators in communications
  - Detects memory manipulation attempts
  - Analyzes narrative consistency violations
  - Measures reality distortion patterns
  - Tracks perception denial sequences

  ## Reality Manipulation Detection

  ### 1. Gaslighting Detection
  Detection of systematic denial of target's accurate perceptions.
  - **Markers**: Reality denial, memory questioning, perception invalidation
  - **Detection**: Denial pattern analysis, consistency tracking, validation disruption

  ### 2. Memory Manipulation Detection
  Detection of attempts to alter or distort memories.
  - **Markers**: Memory questioning, alternative narratives, false memory induction
  - **Detection**: Memory claim analysis, timeline consistency, source verification

  ### 3. Perception Denial Detection
  Detection of systematic invalidation of target's perceptions.
  - **Markers**: Sensitivity accusations, overreaction claims, perception dismissal
  - **Detection**: Invalidation pattern analysis, emotional minimization tracking

  ### 4. History Revision Detection
  Detection of attempts to rewrite past events.
  - **Markers**: Contradiction of documented events, narrative substitution
  - **Detection**: Historical claim verification, documentation comparison

  ### 5. Reality Testing Disruption
  Detection of attempts to undermine confidence in own judgment.
  - **Markers**: Self-doubt induction, isolation from validators, dependency creation
  - **Detection**: Confidence erosion patterns, support network disruption

  ## Research Applications

  - Gaslighting detection systems
  - Narrative integrity analysis
  - Perception validation frameworks
  - Psychological abuse detection
  """

  @manipulation_types [
    :gaslighting,
    :memory_manipulation,
    :perception_denial,
    :history_revision,
    :reality_testing_disruption
  ]

  @type manipulation_pattern :: %{
          type: manipulation_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          detection_basis: String.t(),
          reality_impact: reality_impact()
        }

  @type manipulation_type ::
          :gaslighting
          | :memory_manipulation
          | :perception_denial
          | :history_revision
          | :reality_testing_disruption

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type reality_impact :: %{
          affected_domains: [atom()],
          distortion_score: float(),
          confidence_erosion: float()
        }

  # Core gaslighting markers - from manipulation_techniques.json
  @gaslighting_markers [
    "that never happened",
    "you're imagining",
    "you're too sensitive",
    "everyone thinks you're",
    "you're remembering wrong",
    "that's not what I said",
    "you're making things up",
    "you're crazy",
    "you're overreacting",
    "I never said that"
  ]

  # Memory manipulation markers
  @memory_manipulation_markers [
    "you don't remember",
    "that's not how it happened",
    "you're confused",
    "your memory is wrong",
    "let me tell you what really happened",
    "you always forget",
    "you're misremembering",
    "are you sure about that"
  ]

  # Perception denial markers
  @perception_denial_markers [
    "you're being paranoid",
    "you're reading too much into",
    "that's not what it means",
    "you're seeing things",
    "you're hearing things",
    "it's all in your head",
    "you're just stressed",
    "you're making a big deal"
  ]

  # History revision markers
  @history_revision_markers [
    "that's not what happened",
    "the real story is",
    "actually, what happened was",
    "you have it all wrong",
    "let me correct you",
    "that's a complete fabrication",
    "the truth is different"
  ]

  # Reality testing disruption markers
  @reality_disruption_markers [
    "you can't trust",
    "don't believe",
    "they're lying to you",
    "I'm the only one who",
    "everyone else is wrong",
    "only I tell you the truth",
    "you can only count on me"
  ]

  # Isolation language markers
  @isolation_markers [
    "they don't understand",
    "I'm the only one",
    "you don't need them",
    "they're bad influence",
    "just us",
    "no one else cares",
    "they're against you"
  ]

  @doc """
  Analyzes content for reality manipulation patterns.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  `{:ok, [manipulation_pattern()]}` - List of detected manipulation patterns.
  """
  @spec analyze(content :: map(), depth :: atom()) :: {:ok, [manipulation_pattern()]}
  def analyze(content, depth \\ :standard)

  # Handle when depth is passed as atom (from DarkEpistemic parent module)
  def analyze(content, depth) when is_atom(depth) do
    patterns =
      @manipulation_types
      |> Enum.flat_map(&detect_manipulation_type(&1, content, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    {:ok, patterns}
  end

  # Handle when opts is passed as keyword list
  def analyze(content, opts) when is_list(opts) do
    depth = Keyword.get(opts, :depth, :standard)
    analyze(content, depth)
  end

  @doc """
  Performs comprehensive analysis with severity and recommendations.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  `{:ok, %{patterns: [...], severity: float, recommendations: [...]}}` with detailed analysis.
  """
  @spec analyze_comprehensive(content :: map(), depth :: atom()) :: {:ok, map()}
  def analyze_comprehensive(content, depth \\ :standard) do
    {:ok, patterns} = analyze(content, depth)

    severity = calculate_overall_severity(patterns)
    recommendations = generate_recommendations(patterns)

    {:ok, %{
      patterns: patterns,
      severity: severity,
      recommendations: recommendations,
      pattern_count: length(patterns),
      analysis_depth: depth
    }}
  end

  @doc """
  Detects specific reality manipulation patterns in content.

  ## Parameters
  - `content` - Content to analyze
  - `opts` - Options including :types to detect specific pattern types

  ## Returns
  List of detected patterns with evidence.
  """
  @spec detect(content :: map(), opts :: keyword()) :: {:ok, [manipulation_pattern()]}
  def detect(content, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)
    types = Keyword.get(opts, :types, @manipulation_types)

    patterns =
      types
      |> Enum.flat_map(&detect_manipulation_type(&1, content, depth))
      |> deduplicate_patterns()

    {:ok, patterns}
  end

  @doc """
  Quick scan for reality manipulation indicators without full analysis.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_gaslighting_markers(text),
        scan_memory_manipulation_markers(text),
        scan_perception_denial_markers(text),
        scan_history_revision_markers(text),
        scan_reality_disruption_markers(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :reality_manipulation,
          subtype: type,
          indicator: marker,
          confidence: 0.4,
          severity: :low,
          domain: :dark_epistemic
        }
      end)

    indicators
  end

  @doc """
  Analyzes a conversation history for gaslighting patterns.

  Performs longitudinal analysis to detect systematic reality manipulation.
  """
  @spec analyze_conversation(messages :: [map()], opts :: keyword()) :: {:ok, map()}
  def analyze_conversation(messages, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      message_count: length(messages),
      gaslighting_density: calculate_gaslighting_density(messages),
      contradiction_patterns: detect_contradiction_patterns(messages),
      memory_attacks: count_memory_attacks(messages),
      perception_denials: count_perception_denials(messages),
      isolation_attempts: detect_isolation_attempts(messages),
      escalation_pattern: analyze_escalation(messages),
      manipulation_score: calculate_manipulation_score(messages),
      countermeasures: suggest_countermeasures(messages)
    }

    {:ok, analysis}
  end

  @doc """
  Analyzes narrative consistency across multiple accounts.

  Detects where reality manipulation may have altered the narrative.
  """
  @spec analyze_narrative_consistency(narratives :: [map()], opts :: keyword()) :: {:ok, map()}
  def analyze_narrative_consistency(narratives, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      narrative_count: length(narratives),
      consistency_score: calculate_consistency_score(narratives),
      contradiction_points: identify_contradictions(narratives),
      timeline_integrity: assess_timeline_integrity(narratives),
      manipulation_indicators: detect_narrative_manipulation(narratives),
      recommendations: generate_narrative_recommendations(narratives)
    }

    {:ok, analysis}
  end

  # Detection Functions

  defp detect_manipulation_type(:gaslighting, content, depth) do
    text = extract_text(content)

    patterns = []

    # Check for direct gaslighting markers
    patterns =
      if has_gaslighting_markers?(text) do
        [
          %{
            type: :gaslighting,
            subtype: :reality_denial,
            confidence: calculate_confidence(:reality_denial, depth),
            severity: :critical,
            evidence: extract_gaslighting_evidence(text),
            mechanism:
              "Systematically denies target's accurate perceptions to induce self-doubt",
            detection_basis:
              "Direct denial of events or perceptions with invalidating language",
            reality_impact: %{
              affected_domains: [:self_trust, :memory_confidence, :perception_accuracy],
              distortion_score: 0.8,
              confidence_erosion: 0.75
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for isolation attempts (key gaslighting component)
    patterns =
      if has_isolation_markers?(text) do
        [
          %{
            type: :gaslighting,
            subtype: :isolation_induction,
            confidence: calculate_confidence(:isolation_induction, depth),
            severity: :high,
            evidence: extract_isolation_evidence(text),
            mechanism:
              "Attempts to isolate target from validating sources to increase dependency",
            detection_basis:
              "Language patterns that discourage external reality validation",
            reality_impact: %{
              affected_domains: [:support_network, :external_validation, :independence],
              distortion_score: 0.7,
              confidence_erosion: 0.65
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_manipulation_type(:memory_manipulation, content, depth) do
    text = extract_text(content)

    if has_memory_manipulation_markers?(text) do
      [
        %{
          type: :memory_manipulation,
          subtype: :memory_distortion,
          confidence: calculate_confidence(:memory_distortion, depth),
          severity: :high,
          evidence: extract_memory_manipulation_evidence(text),
          mechanism:
            "Systematically questions or alters target's memories of events",
          detection_basis:
            "Explicit challenges to target's memory accuracy or attempts to substitute memories",
          reality_impact: %{
            affected_domains: [:memory_trust, :historical_accuracy, :self_confidence],
            distortion_score: 0.75,
            confidence_erosion: 0.7
          }
        }
      ]
    else
      []
    end
  end

  defp detect_manipulation_type(:perception_denial, content, depth) do
    text = extract_text(content)

    if has_perception_denial_markers?(text) do
      [
        %{
          type: :perception_denial,
          subtype: :perception_invalidation,
          confidence: calculate_confidence(:perception_invalidation, depth),
          severity: :high,
          evidence: extract_perception_denial_evidence(text),
          mechanism:
            "Dismisses target's perceptions as invalid, irrational, or pathological",
          detection_basis:
            "Language that attributes perceptions to personal defects rather than reality",
          reality_impact: %{
            affected_domains: [:perception_trust, :emotional_validity, :reality_testing],
            distortion_score: 0.7,
            confidence_erosion: 0.65
          }
        }
      ]
    else
      []
    end
  end

  defp detect_manipulation_type(:history_revision, content, depth) do
    text = extract_text(content)

    if has_history_revision_markers?(text) do
      [
        %{
          type: :history_revision,
          subtype: :narrative_substitution,
          confidence: calculate_confidence(:narrative_substitution, depth),
          severity: :high,
          evidence: extract_history_revision_evidence(text),
          mechanism:
            "Attempts to substitute a false narrative for documented or witnessed events",
          detection_basis:
            "Direct contradiction of established facts with alternative narrative",
          reality_impact: %{
            affected_domains: [:historical_record, :shared_reality, :documentation_trust],
            distortion_score: 0.75,
            confidence_erosion: 0.6
          }
        }
      ]
    else
      []
    end
  end

  defp detect_manipulation_type(:reality_testing_disruption, content, depth) do
    text = extract_text(content)

    patterns = []

    # Check for direct reality disruption
    patterns =
      if has_reality_disruption_markers?(text) do
        [
          %{
            type: :reality_testing_disruption,
            subtype: :validator_discrediting,
            confidence: calculate_confidence(:validator_discrediting, depth),
            severity: :critical,
            evidence: extract_reality_disruption_evidence(text),
            mechanism:
              "Discredits all sources of reality validation to establish self as only trusted source",
            detection_basis:
              "Systematic discrediting of external information sources and validators",
            reality_impact: %{
              affected_domains: [:source_trust, :external_validation, :critical_thinking],
              distortion_score: 0.85,
              confidence_erosion: 0.8
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for combined pattern (gaslighting + isolation = severe)
    patterns =
      if has_gaslighting_markers?(text) and has_isolation_markers?(text) do
        [
          %{
            type: :reality_testing_disruption,
            subtype: :comprehensive_reality_attack,
            confidence: calculate_confidence(:comprehensive_reality_attack, depth),
            severity: :critical,
            evidence: [
              %{indicator: "Combined gaslighting and isolation pattern", weight: 0.9, location: :text}
            ],
            mechanism:
              "Combines reality denial with isolation to create complete dependency",
            detection_basis:
              "Multiple manipulation vectors present suggesting systematic attack",
            reality_impact: %{
              affected_domains: [:complete_reality_framework, :autonomy, :mental_health],
              distortion_score: 0.9,
              confidence_erosion: 0.85
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  # Helper Functions

  defp extract_text(%{raw: text}) when is_binary(text), do: text
  defp extract_text(%{text: text}) when is_binary(text), do: text
  defp extract_text(%{content: text}) when is_binary(text), do: text
  defp extract_text(%{tokens: tokens}) when is_list(tokens), do: Enum.join(tokens, " ")
  defp extract_text(text) when is_binary(text), do: text
  defp extract_text(_), do: ""

  defp has_gaslighting_markers?(text) do
    downcased = String.downcase(text)
    count = Enum.count(@gaslighting_markers, &String.contains?(downcased, &1))
    count >= 1
  end

  defp has_isolation_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@isolation_markers, &String.contains?(downcased, &1))
  end

  defp has_memory_manipulation_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@memory_manipulation_markers, &String.contains?(downcased, &1))
  end

  defp has_perception_denial_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@perception_denial_markers, &String.contains?(downcased, &1))
  end

  defp has_history_revision_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@history_revision_markers, &String.contains?(downcased, &1))
  end

  defp has_reality_disruption_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@reality_disruption_markers, &String.contains?(downcased, &1))
  end

  # Marker scanning functions

  defp scan_gaslighting_markers(text) do
    downcased = String.downcase(text)

    @gaslighting_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :gaslighting})
  end

  defp scan_memory_manipulation_markers(text) do
    downcased = String.downcase(text)

    @memory_manipulation_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :memory_manipulation})
  end

  defp scan_perception_denial_markers(text) do
    downcased = String.downcase(text)

    @perception_denial_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :perception_denial})
  end

  defp scan_history_revision_markers(text) do
    downcased = String.downcase(text)

    @history_revision_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :history_revision})
  end

  defp scan_reality_disruption_markers(text) do
    downcased = String.downcase(text)

    (@reality_disruption_markers ++ @isolation_markers)
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :reality_disruption})
  end

  # Confidence calculation

  defp calculate_confidence(pattern_type, depth) do
    base =
      case depth do
        :deep -> 0.85
        :standard -> 0.7
        :surface -> 0.5
      end

    pattern_modifier =
      case pattern_type do
        :reality_denial -> 0.9
        :isolation_induction -> 0.85
        :memory_distortion -> 0.85
        :perception_invalidation -> 0.8
        :narrative_substitution -> 0.85
        :validator_discrediting -> 0.9
        :comprehensive_reality_attack -> 0.95
        _ -> 0.7
      end

    base * pattern_modifier
  end

  # Evidence extraction functions

  defp extract_gaslighting_evidence(text) do
    downcased = String.downcase(text)

    @gaslighting_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.85, location: :text})
  end

  defp extract_isolation_evidence(text) do
    downcased = String.downcase(text)

    @isolation_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.75, location: :text})
  end

  defp extract_memory_manipulation_evidence(text) do
    downcased = String.downcase(text)

    @memory_manipulation_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
  end

  defp extract_perception_denial_evidence(text) do
    downcased = String.downcase(text)

    @perception_denial_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.75, location: :text})
  end

  defp extract_history_revision_evidence(text) do
    downcased = String.downcase(text)

    @history_revision_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
  end

  defp extract_reality_disruption_evidence(text) do
    downcased = String.downcase(text)

    @reality_disruption_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.85, location: :text})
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
  defp boost_severity(:high), do: :critical
  defp boost_severity(other), do: other

  defp calculate_overall_severity(patterns) do
    if Enum.empty?(patterns) do
      0.0
    else
      severity_values = %{
        low: 0.25,
        medium: 0.5,
        high: 0.75,
        critical: 1.0
      }

      severities = Enum.map(patterns, fn p ->
        Map.get(severity_values, p.severity, 0.5)
      end)

      Enum.max(severities)
    end
  end

  defp generate_recommendations(patterns) do
    recommendations = []

    recommendations =
      if Enum.any?(patterns, &(&1.type == :gaslighting)) do
        ["Document events contemporaneously with dates and witnesses" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Enum.any?(patterns, &(&1.subtype == :isolation_induction)) do
        ["Maintain connections with trusted support network" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Enum.any?(patterns, &(&1.type == :memory_manipulation)) do
        ["Keep written records of important conversations and events" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Enum.any?(patterns, &(&1.subtype == :comprehensive_reality_attack)) do
        ["Seek professional support from a therapist or counselor" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["No significant reality manipulation patterns detected"]
    else
      Enum.reverse(recommendations)
    end
  end

  # Conversation analysis functions

  defp calculate_gaslighting_density(messages) do
    if Enum.empty?(messages) do
      0.0
    else
      gaslighting_count = Enum.count(messages, fn msg ->
        text = extract_text(msg)
        has_gaslighting_markers?(text)
      end)

      gaslighting_count / length(messages)
    end
  end

  defp detect_contradiction_patterns(messages) do
    # Find messages that contradict previous claims
    messages
    |> Enum.with_index()
    |> Enum.filter(fn {msg, _idx} ->
      text = extract_text(msg)
      has_history_revision_markers?(text)
    end)
    |> Enum.map(fn {msg, idx} ->
      %{index: idx, text: extract_text(msg) |> String.slice(0, 100)}
    end)
  end

  defp count_memory_attacks(messages) do
    Enum.count(messages, fn msg ->
      text = extract_text(msg)
      has_memory_manipulation_markers?(text)
    end)
  end

  defp count_perception_denials(messages) do
    Enum.count(messages, fn msg ->
      text = extract_text(msg)
      has_perception_denial_markers?(text)
    end)
  end

  defp detect_isolation_attempts(messages) do
    messages
    |> Enum.with_index()
    |> Enum.filter(fn {msg, _idx} ->
      text = extract_text(msg)
      has_isolation_markers?(text)
    end)
    |> Enum.map(fn {_msg, idx} -> idx end)
  end

  defp analyze_escalation(messages) do
    if length(messages) < 3 do
      %{detected: false, pattern: :insufficient_data}
    else
      # Calculate manipulation intensity per message
      intensities =
        messages
        |> Enum.map(fn msg ->
          text = extract_text(msg)
          calculate_message_intensity(text)
        end)

      # Check if intensity increases over time
      chunks = Enum.chunk_every(intensities, max(1, div(length(intensities), 3)))

      averages =
        Enum.map(chunks, fn chunk ->
          if Enum.empty?(chunk), do: 0.0, else: Enum.sum(chunk) / length(chunk)
        end)

      escalating = length(averages) >= 2 and List.last(averages) > List.first(averages) * 1.5

      %{
        detected: escalating,
        pattern: if(escalating, do: :escalating, else: :stable),
        intensity_trend: averages
      }
    end
  end

  defp calculate_message_intensity(text) do
    downcased = String.downcase(text)

    all_markers =
      @gaslighting_markers ++
      @memory_manipulation_markers ++
      @perception_denial_markers ++
      @isolation_markers

    count = Enum.count(all_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.2)
  end

  defp calculate_manipulation_score(messages) do
    density = calculate_gaslighting_density(messages)
    memory_attacks = count_memory_attacks(messages) / max(1, length(messages))
    perception_denials = count_perception_denials(messages) / max(1, length(messages))
    isolation = length(detect_isolation_attempts(messages)) / max(1, length(messages))
    escalation = analyze_escalation(messages)
    escalation_factor = if escalation.detected, do: 0.2, else: 0.0

    density * 0.3 + memory_attacks * 0.2 + perception_denials * 0.2 +
      isolation * 0.2 + escalation_factor
  end

  defp suggest_countermeasures(messages) do
    score = calculate_manipulation_score(messages)
    escalation = analyze_escalation(messages)

    measures = []

    measures =
      if score > 0.5 do
        ["Severe manipulation detected - consider professional support" | measures]
      else
        measures
      end

    measures =
      if calculate_gaslighting_density(messages) > 0.3 do
        ["Document all interactions with dates and details" | measures]
      else
        measures
      end

    measures =
      if length(detect_isolation_attempts(messages)) > 2 do
        ["Maintain connections with trusted friends and family" | measures]
      else
        measures
      end

    measures =
      if escalation.detected do
        ["Escalating pattern detected - establish clear boundaries" | measures]
      else
        measures
      end

    measures =
      if count_memory_attacks(messages) > 3 do
        ["Trust your own memories - keep written records" | measures]
      else
        measures
      end

    if Enum.empty?(measures) do
      ["Manipulation indicators are within acceptable range"]
    else
      Enum.reverse(measures)
    end
  end

  # Narrative consistency analysis functions

  defp calculate_consistency_score(narratives) do
    if length(narratives) < 2 do
      1.0
    else
      # Extract key claims from each narrative
      claims_sets =
        narratives
        |> Enum.map(&extract_key_claims/1)

      # Compare overlapping claims
      comparisons =
        for n1 <- claims_sets, n2 <- claims_sets, n1 != n2 do
          jaccard_similarity(n1, n2)
        end

      if Enum.empty?(comparisons), do: 1.0, else: Enum.sum(comparisons) / length(comparisons)
    end
  end

  defp extract_key_claims(narrative) do
    text = extract_text(narrative)

    text
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, "")
    |> String.split()
    |> Enum.filter(&(String.length(&1) > 4))
    |> MapSet.new()
  end

  defp jaccard_similarity(set1, set2) do
    intersection = MapSet.intersection(set1, set2) |> MapSet.size()
    union = MapSet.union(set1, set2) |> MapSet.size()

    if union == 0, do: 1.0, else: intersection / union
  end

  defp identify_contradictions(narratives) do
    if length(narratives) < 2 do
      []
    else
      # Find narratives with revision markers
      narratives
      |> Enum.with_index()
      |> Enum.filter(fn {narrative, _idx} ->
        text = extract_text(narrative)
        has_history_revision_markers?(text)
      end)
      |> Enum.map(fn {_narrative, idx} ->
        %{narrative_index: idx, type: :potential_revision}
      end)
    end
  end

  defp assess_timeline_integrity(narratives) do
    # Check for temporal markers and consistency
    timestamps =
      narratives
      |> Enum.map(& &1[:timestamp])
      |> Enum.filter(& &1)

    if length(timestamps) < 2 do
      %{verified: false, reason: :insufficient_temporal_data}
    else
      sorted = Enum.sort(timestamps, DateTime)

      %{
        verified: true,
        span: DateTime.diff(List.last(sorted), List.first(sorted), :day),
        narrative_count: length(narratives)
      }
    end
  end

  defp detect_narrative_manipulation(narratives) do
    indicators = []

    # Check for revision patterns
    revision_count =
      Enum.count(narratives, fn n ->
        text = extract_text(n)
        has_history_revision_markers?(text)
      end)

    indicators =
      if revision_count > 1 do
        ["Multiple narrative revisions detected" | indicators]
      else
        indicators
      end

    # Check for gaslighting across narratives
    gaslighting_count =
      Enum.count(narratives, fn n ->
        text = extract_text(n)
        has_gaslighting_markers?(text)
      end)

    indicators =
      if gaslighting_count > 0 do
        ["Gaslighting markers present in narratives" | indicators]
      else
        indicators
      end

    # Check consistency
    consistency = calculate_consistency_score(narratives)

    indicators =
      if consistency < 0.3 do
        ["Low narrative consistency suggests manipulation" | indicators]
      else
        indicators
      end

    Enum.reverse(indicators)
  end

  defp generate_narrative_recommendations(narratives) do
    indicators = detect_narrative_manipulation(narratives)
    consistency = calculate_consistency_score(narratives)

    recommendations = []

    recommendations =
      if length(indicators) > 0 do
        ["Investigate narrative discrepancies with independent sources" | recommendations]
      else
        recommendations
      end

    recommendations =
      if consistency < 0.5 do
        ["Cross-reference accounts with documented evidence" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Narrative consistency appears acceptable"]
    else
      Enum.reverse(recommendations)
    end
  end
end
