defmodule PrismaticEvil.DarkEpistemic.KnowledgeSuppression do
  @moduledoc """
  Knowledge Suppression Detection Module

  Detects and analyzes methods of preventing access to information and suppressing knowledge.
  Identifies censorship patterns, information throttling, and access denial mechanisms.

  ## Detection Focus

  This module performs DEFENSIVE detection and analysis:
  - Identifies censorship indicators in content
  - Detects shadow banning and de-platforming patterns
  - Analyzes information flooding tactics (burying)
  - Measures access gatekeeping patterns

  ## Suppression Mechanism Detection

  ### 1. Direct Censorship Detection
  Detection of explicit removal or blocking of information.
  - **Markers**: Removed content references, blocked topics, redacted sections
  - **Detection**: Content gap analysis, topic blocking patterns

  ### 2. Shadow Banning Detection
  Detection of invisible suppression where content appears to creator but not others.
  - **Markers**: Engagement anomalies, reach disparities, visibility gaps
  - **Detection**: Engagement pattern analysis, visibility metrics

  ### 3. De-platforming Pattern Detection
  Detection of systematic removal of voices or perspectives.
  - **Markers**: Account suspension patterns, platform migration, voice silencing
  - **Detection**: Participant presence analysis, platform coverage gaps

  ### 4. Information Flooding Detection
  Detection of drowning important information in noise.
  - **Markers**: Topic dilution, irrelevant content spikes, attention diversion
  - **Detection**: Signal-to-noise analysis, topic persistence measurement

  ### 5. Access Gatekeeping Detection
  Detection of barriers to information access.
  - **Markers**: Paywalls, credential requirements, geographic restrictions
  - **Detection**: Access barrier analysis, information availability patterns

  ## Research Applications

  - Censorship detection systems
  - Information access analysis tools
  - Knowledge freedom assessment frameworks
  - Platform transparency monitoring
  """

  @suppression_types [
    :direct_censorship,
    :shadow_banning,
    :deplatforming,
    :information_flooding,
    :access_gatekeeping
  ]

  @type suppression_pattern :: %{
          type: suppression_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          detection_basis: String.t(),
          information_impact: information_impact()
        }

  @type suppression_type ::
          :direct_censorship
          | :shadow_banning
          | :deplatforming
          | :information_flooding
          | :access_gatekeeping

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type information_impact :: %{
          affected_topics: [atom()],
          suppression_score: float(),
          access_limitation: float()
        }

  # Censorship indicator markers
  @censorship_markers [
    "removed for",
    "deleted because",
    "content unavailable",
    "this post has been",
    "violates community",
    "suspended",
    "taken down",
    "no longer available"
  ]

  # Information flooding markers
  @flooding_markers [
    "breaking news",
    "developing story",
    "just in",
    "urgent update",
    "you won't believe",
    "shocking revelation",
    "must see",
    "going viral"
  ]

  # Access gatekeeping markers
  @gatekeeping_markers [
    "subscribe to read",
    "premium content",
    "members only",
    "exclusive access",
    "sign up required",
    "paywall",
    "login to view",
    "restricted content"
  ]

  # Topic suppression indicators
  @topic_suppression_indicators [
    "banned topic",
    "can't discuss",
    "not allowed to talk about",
    "silenced",
    "censored",
    "forbidden subject",
    "off limits"
  ]

  @doc """
  Analyzes content for knowledge suppression patterns.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  List of detected suppression patterns with evidence and severity.
  """
  @spec analyze(content :: map(), depth :: atom()) :: {:ok, [suppression_pattern()]}
  def analyze(content, depth \\ :standard) do
    patterns =
      @suppression_types
      |> Enum.flat_map(&detect_suppression_type(&1, content, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    {:ok, patterns}
  end

  @doc """
  Quick scan for knowledge suppression indicators without full analysis.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_censorship_markers(text),
        scan_flooding_markers(text),
        scan_gatekeeping_markers(text),
        scan_suppression_indicators(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :knowledge_suppression,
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
  Analyzes information coverage gaps in a content set.

  Identifies topics or perspectives that may be systematically underrepresented.
  """
  @spec analyze_coverage_gaps(contents :: [map()], expected_topics :: [String.t()], opts :: keyword()) ::
          {:ok, map()}
  def analyze_coverage_gaps(contents, expected_topics, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    covered_topics = extract_covered_topics(contents)
    missing = expected_topics -- covered_topics
    partial = identify_partial_coverage(contents, expected_topics)

    analysis = %{
      expected_topic_count: length(expected_topics),
      covered_topic_count: length(covered_topics),
      coverage_ratio: length(covered_topics) / max(1, length(expected_topics)),
      missing_topics: missing,
      partial_coverage: partial,
      gap_severity: calculate_gap_severity(missing, expected_topics),
      suppression_likelihood: assess_suppression_likelihood(missing, contents),
      recommendations: generate_coverage_recommendations(missing, partial)
    }

    {:ok, analysis}
  end

  @doc """
  Analyzes information flow for flooding patterns.

  Detects when important information may be drowned in noise.
  """
  @spec analyze_information_flow(messages :: [map()], opts :: keyword()) :: {:ok, map()}
  def analyze_information_flow(messages, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      message_count: length(messages),
      signal_to_noise: calculate_signal_to_noise(messages),
      topic_persistence: measure_topic_persistence(messages),
      flooding_indicators: detect_flooding_patterns(messages),
      attention_dilution: measure_attention_dilution(messages),
      flow_health: calculate_flow_health(messages),
      countermeasures: suggest_flow_countermeasures(messages)
    }

    {:ok, analysis}
  end

  # Detection Functions

  defp detect_suppression_type(:direct_censorship, content, depth) do
    text = extract_text(content)

    patterns = []

    # Check for explicit censorship indicators
    patterns =
      if has_censorship_markers?(text) do
        [
          %{
            type: :direct_censorship,
            subtype: :content_removal,
            confidence: calculate_confidence(:content_removal, depth),
            severity: :high,
            evidence: extract_censorship_evidence(text),
            mechanism: "Content has been explicitly removed or marked as unavailable",
            detection_basis: "Direct references to content removal or restriction",
            information_impact: %{
              affected_topics: [:content_access, :information_availability],
              suppression_score: 0.7,
              access_limitation: 0.75
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for topic suppression indicators
    patterns =
      if has_topic_suppression?(text) do
        [
          %{
            type: :direct_censorship,
            subtype: :topic_blocking,
            confidence: calculate_confidence(:topic_blocking, depth),
            severity: :critical,
            evidence: extract_topic_suppression_evidence(text),
            mechanism: "Specific topics are being systematically blocked or discouraged",
            detection_basis: "References to forbidden topics or silenced discussions",
            information_impact: %{
              affected_topics: [:topic_diversity, :discourse_freedom],
              suppression_score: 0.8,
              access_limitation: 0.85
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_suppression_type(:shadow_banning, content, depth) do
    metadata = Map.get(content, :metadata, %{})

    if has_shadow_ban_indicators?(metadata) do
      [
        %{
          type: :shadow_banning,
          subtype: :visibility_reduction,
          confidence: calculate_confidence(:visibility_reduction, depth),
          severity: :high,
          evidence: extract_shadow_ban_evidence(metadata),
          mechanism: "Content visibility is reduced without explicit notification",
          detection_basis: "Engagement metrics suggest reduced visibility not explained by content quality",
          information_impact: %{
            affected_topics: [:reach, :audience_access],
            suppression_score: 0.6,
            access_limitation: 0.65
          }
        }
      ]
    else
      []
    end
  end

  defp detect_suppression_type(:deplatforming, content, depth) do
    text = extract_text(content)
    metadata = Map.get(content, :metadata, %{})

    if has_deplatforming_indicators?(text, metadata) do
      [
        %{
          type: :deplatforming,
          subtype: :account_suspension,
          confidence: calculate_confidence(:account_suspension, depth),
          severity: :critical,
          evidence: extract_deplatforming_evidence(text),
          mechanism: "Voices are systematically removed from platforms",
          detection_basis: "References to account suspensions, bans, or platform migrations",
          information_impact: %{
            affected_topics: [:voice_diversity, :perspective_access],
            suppression_score: 0.85,
            access_limitation: 0.9
          }
        }
      ]
    else
      []
    end
  end

  defp detect_suppression_type(:information_flooding, content, depth) do
    text = extract_text(content)
    metadata = Map.get(content, :metadata, %{})

    patterns = []

    # Check for flooding markers
    patterns =
      if has_flooding_markers?(text) do
        [
          %{
            type: :information_flooding,
            subtype: :attention_diversion,
            confidence: calculate_confidence(:attention_diversion, depth),
            severity: :medium,
            evidence: extract_flooding_evidence(text),
            mechanism: "Important information is drowned in sensational or irrelevant content",
            detection_basis: "High density of attention-grabbing phrases suggesting distraction tactics",
            information_impact: %{
              affected_topics: [:signal_clarity, :information_prioritization],
              suppression_score: 0.5,
              access_limitation: 0.4
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for topic dilution
    patterns =
      if has_topic_dilution?(metadata) do
        [
          %{
            type: :information_flooding,
            subtype: :topic_dilution,
            confidence: calculate_confidence(:topic_dilution, depth),
            severity: :medium,
            evidence: [%{indicator: "Topic dilution pattern", weight: 0.6, location: :metadata}],
            mechanism: "Specific topics are buried under volume of tangentially related content",
            detection_basis: "Topic ratio analysis suggests intentional dilution",
            information_impact: %{
              affected_topics: [:topic_focus, :issue_salience],
              suppression_score: 0.45,
              access_limitation: 0.35
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_suppression_type(:access_gatekeeping, content, depth) do
    text = extract_text(content)

    if has_gatekeeping_markers?(text) do
      [
        %{
          type: :access_gatekeeping,
          subtype: :paywall_barrier,
          confidence: calculate_confidence(:paywall_barrier, depth),
          severity: :medium,
          evidence: extract_gatekeeping_evidence(text),
          mechanism: "Information access is restricted by financial or credential barriers",
          detection_basis: "Explicit references to access restrictions or membership requirements",
          information_impact: %{
            affected_topics: [:information_equity, :knowledge_access],
            suppression_score: 0.5,
            access_limitation: 0.6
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

  defp has_censorship_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@censorship_markers, &String.contains?(downcased, &1))
  end

  defp has_topic_suppression?(text) do
    downcased = String.downcase(text)
    Enum.any?(@topic_suppression_indicators, &String.contains?(downcased, &1))
  end

  defp has_shadow_ban_indicators?(metadata) do
    # Check for engagement anomalies
    reach = Map.get(metadata, :reach, 1)
    expected_reach = Map.get(metadata, :expected_reach, reach)

    reach < expected_reach * 0.2 and expected_reach > 10
  end

  defp has_deplatforming_indicators?(text, metadata) do
    text_indicators =
      text =~ ~r/\b(banned|suspended|deplatformed|account removed|kicked off)\b/i

    metadata_indicators = Map.get(metadata, :account_status) == :suspended

    text_indicators or metadata_indicators
  end

  defp has_flooding_markers?(text) do
    downcased = String.downcase(text)
    count = Enum.count(@flooding_markers, &String.contains?(downcased, &1))
    count >= 2
  end

  defp has_topic_dilution?(metadata) do
    topic_ratio = Map.get(metadata, :topic_ratio, 1.0)
    topic_ratio < 0.3
  end

  defp has_gatekeeping_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@gatekeeping_markers, &String.contains?(downcased, &1))
  end

  # Marker scanning functions

  defp scan_censorship_markers(text) do
    downcased = String.downcase(text)

    @censorship_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :direct_censorship})
  end

  defp scan_flooding_markers(text) do
    downcased = String.downcase(text)

    @flooding_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :information_flooding})
  end

  defp scan_gatekeeping_markers(text) do
    downcased = String.downcase(text)

    @gatekeeping_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :access_gatekeeping})
  end

  defp scan_suppression_indicators(text) do
    downcased = String.downcase(text)

    @topic_suppression_indicators
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :topic_suppression})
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
        :content_removal -> 0.9
        :topic_blocking -> 0.85
        :visibility_reduction -> 0.75
        :account_suspension -> 0.9
        :attention_diversion -> 0.7
        :topic_dilution -> 0.65
        :paywall_barrier -> 0.85
        _ -> 0.7
      end

    base * pattern_modifier
  end

  # Evidence extraction functions

  defp extract_censorship_evidence(text) do
    downcased = String.downcase(text)

    @censorship_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.75, location: :text})
  end

  defp extract_topic_suppression_evidence(text) do
    downcased = String.downcase(text)

    @topic_suppression_indicators
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
  end

  defp extract_shadow_ban_evidence(metadata) do
    [
      %{
        indicator: "Reach anomaly: #{Map.get(metadata, :reach, 0)} vs expected #{Map.get(metadata, :expected_reach, 0)}",
        weight: 0.7,
        location: :metadata
      }
    ]
  end

  defp extract_deplatforming_evidence(_text) do
    [%{indicator: "Deplatforming reference detected", weight: 0.8, location: :text}]
  end

  defp extract_flooding_evidence(text) do
    downcased = String.downcase(text)

    @flooding_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.6, location: :text})
  end

  defp extract_gatekeeping_evidence(text) do
    downcased = String.downcase(text)

    @gatekeeping_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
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

  # Coverage gap analysis functions

  defp extract_covered_topics(contents) do
    contents
    |> Enum.flat_map(fn content ->
      text = extract_text(content)
      extract_topic_keywords(text)
    end)
    |> Enum.uniq()
  end

  defp extract_topic_keywords(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, "")
    |> String.split()
    |> Enum.filter(&(String.length(&1) > 5))
    |> Enum.take(10)
  end

  defp identify_partial_coverage(contents, expected_topics) do
    covered = extract_covered_topics(contents)

    expected_topics
    |> Enum.filter(fn topic ->
      topic_words = String.split(String.downcase(topic))

      partial_match =
        Enum.any?(topic_words, fn word ->
          Enum.any?(covered, &String.contains?(&1, word))
        end)

      partial_match and topic not in covered
    end)
  end

  defp calculate_gap_severity(missing, expected) do
    if Enum.empty?(expected) do
      0.0
    else
      length(missing) / length(expected)
    end
  end

  defp assess_suppression_likelihood(missing, contents) do
    if Enum.empty?(missing) do
      0.0
    else
      # Check if missing topics are mentioned as suppressed
      all_text = Enum.map(contents, &extract_text/1) |> Enum.join(" ")

      suppression_refs =
        Enum.count(missing, fn topic ->
          String.contains?(String.downcase(all_text), String.downcase(topic)) and
            has_topic_suppression?(all_text)
        end)

      min(1.0, suppression_refs / length(missing))
    end
  end

  defp generate_coverage_recommendations(missing, partial) do
    recommendations = []

    recommendations =
      if length(missing) > 0 do
        ["Seek additional sources covering: #{Enum.join(Enum.take(missing, 3), ", ")}" | recommendations]
      else
        recommendations
      end

    recommendations =
      if length(partial) > 0 do
        ["Deepen coverage of partially addressed topics" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Topic coverage is adequate"]
    else
      Enum.reverse(recommendations)
    end
  end

  # Information flow analysis functions

  defp calculate_signal_to_noise(messages) do
    if Enum.empty?(messages) do
      0.5
    else
      signal_count = Enum.count(messages, &is_substantive?/1)
      signal_count / length(messages)
    end
  end

  defp is_substantive?(message) do
    text = extract_text(message)
    # Substantive if longer than 100 chars and not mostly flooding markers
    String.length(text) > 100 and not has_flooding_markers?(text)
  end

  defp measure_topic_persistence(messages) do
    if length(messages) < 2 do
      1.0
    else
      # Measure how long topics persist across messages
      topics =
        messages
        |> Enum.map(fn msg ->
          extract_topic_keywords(extract_text(msg))
        end)

      persistence_scores =
        topics
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [t1, t2] ->
          common = length(t1 -- (t1 -- t2))
          if Enum.empty?(t1), do: 0.0, else: common / length(t1)
        end)

      if Enum.empty?(persistence_scores), do: 1.0, else: Enum.sum(persistence_scores) / length(persistence_scores)
    end
  end

  defp detect_flooding_patterns(messages) do
    messages
    |> Enum.with_index()
    |> Enum.filter(fn {msg, _idx} ->
      has_flooding_markers?(extract_text(msg))
    end)
    |> Enum.map(fn {msg, idx} ->
      %{index: idx, message: extract_text(msg) |> String.slice(0, 100)}
    end)
  end

  defp measure_attention_dilution(messages) do
    flooding = detect_flooding_patterns(messages)
    if Enum.empty?(messages), do: 0.0, else: length(flooding) / length(messages)
  end

  defp calculate_flow_health(messages) do
    signal = calculate_signal_to_noise(messages)
    persistence = measure_topic_persistence(messages)
    dilution = 1.0 - measure_attention_dilution(messages)

    (signal * 0.4 + persistence * 0.3 + dilution * 0.3)
  end

  defp suggest_flow_countermeasures(messages) do
    health = calculate_flow_health(messages)

    measures = []

    measures =
      if health < 0.4 do
        ["Information flow shows suppression patterns - verify important topics are covered" | measures]
      else
        measures
      end

    measures =
      if calculate_signal_to_noise(messages) < 0.5 do
        ["High noise level detected - filter for substantive content" | measures]
      else
        measures
      end

    measures =
      if measure_attention_dilution(messages) > 0.3 do
        ["Attention dilution detected - focus on core topics" | measures]
      else
        measures
      end

    if Enum.empty?(measures) do
      ["Information flow appears healthy"]
    else
      Enum.reverse(measures)
    end
  end
end
