defmodule PrismaticEvil.DarkEpistemic.FalseConsensus do
  @moduledoc """
  False Consensus Detection Module

  Detects and analyzes manufactured agreement and artificial consensus patterns.
  Identifies astroturfing, sock puppetry, bot amplification, and manufactured consent.

  ## Detection Focus

  This module performs DEFENSIVE detection and analysis:
  - Identifies inauthentic coordination patterns
  - Detects social proof manipulation
  - Analyzes consensus verification metrics
  - Measures authenticity of apparent agreement

  ## Consensus Manufacturing Detection

  ### 1. Astroturfing Detection
  Detection of fake grassroots campaigns disguised as organic movements.
  - **Markers**: Coordinated messaging, templated responses, artificial enthusiasm
  - **Detection**: Pattern similarity analysis, coordination timing, account behavior

  ### 2. Sock Puppet Detection
  Detection of fake identities used to amplify messages.
  - **Markers**: Account clustering, identical messaging, timing patterns
  - **Detection**: Behavioral analysis, content similarity, temporal coordination

  ### 3. Bot Amplification Detection
  Detection of automated accounts artificially boosting content.
  - **Markers**: Unnatural posting patterns, lack of authentic engagement, templated responses
  - **Detection**: Temporal pattern analysis, content originality metrics

  ### 4. Bandwagon Effect Exploitation
  Detection of manufactured popularity to trigger social proof.
  - **Markers**: Inflated metrics, fake reviews, purchased engagement
  - **Detection**: Engagement authenticity analysis, metric verification

  ### 5. Silent Majority Fabrication
  Detection of false claims about majority opinion.
  - **Markers**: Unsubstantiated majority claims, suppressed opposition framing
  - **Detection**: Claim verification, opinion polling analysis

  ## Research Applications

  - Inauthentic coordination detection systems
  - Social proof manipulation analysis
  - Consensus verification frameworks
  - Platform integrity monitoring
  """

  @consensus_types [
    :astroturfing,
    :sock_puppetry,
    :bot_amplification,
    :bandwagon_exploitation,
    :silent_majority_fabrication
  ]

  @type consensus_pattern :: %{
          type: consensus_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          detection_basis: String.t(),
          authenticity_impact: authenticity_impact()
        }

  @type consensus_type ::
          :astroturfing
          | :sock_puppetry
          | :bot_amplification
          | :bandwagon_exploitation
          | :silent_majority_fabrication

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type authenticity_impact :: %{
          affected_metrics: [atom()],
          manipulation_score: float(),
          trust_erosion: float()
        }

  # Astroturfing markers
  @astroturfing_markers [
    "everyone agrees",
    "the people demand",
    "grassroots movement",
    "ordinary citizens",
    "concerned parents",
    "taxpayers want",
    "voters demand",
    "the community says"
  ]

  # Fake consensus markers
  @fake_consensus_markers [
    "everyone knows",
    "nobody disagrees",
    "it's unanimous",
    "we all agree",
    "the consensus is clear",
    "no reasonable person",
    "only extremists think",
    "fringe opinion"
  ]

  # Bot-like language patterns
  @bot_patterns [
    "check out this amazing",
    "you won't believe what",
    "this changed my life",
    "i never thought",
    "incredible results",
    "must see this"
  ]

  # Silent majority claims
  @silent_majority_markers [
    "silent majority",
    "most people agree but",
    "people are afraid to say",
    "what everyone thinks",
    "the real opinion",
    "secretly everyone knows"
  ]

  @doc """
  Analyzes content for false consensus patterns.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  List of detected false consensus patterns with evidence and severity.
  """
  @spec analyze(content :: map(), depth :: atom()) :: {:ok, [consensus_pattern()]}
  def analyze(content, depth \\ :standard) do
    patterns =
      @consensus_types
      |> Enum.flat_map(&detect_consensus_type(&1, content, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    {:ok, patterns}
  end

  @doc """
  Quick scan for false consensus indicators without full analysis.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_astroturfing_markers(text),
        scan_fake_consensus_markers(text),
        scan_bot_patterns(text),
        scan_silent_majority_markers(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :false_consensus,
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
  Analyzes a set of messages for coordination patterns.

  Detects whether messages show signs of coordinated inauthentic behavior.
  """
  @spec analyze_coordination(messages :: [map()], opts :: keyword()) :: {:ok, map()}
  def analyze_coordination(messages, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      message_count: length(messages),
      content_similarity: calculate_content_similarity(messages),
      temporal_coordination: analyze_temporal_patterns(messages),
      sender_diversity: calculate_sender_diversity(messages),
      template_detection: detect_template_usage(messages),
      coordination_score: calculate_coordination_score(messages),
      authenticity_assessment: assess_authenticity(messages),
      recommendations: generate_coordination_recommendations(messages)
    }

    {:ok, analysis}
  end

  @doc """
  Verifies consensus claims against available evidence.

  Analyzes whether stated consensus reflects actual agreement.
  """
  @spec verify_consensus(claim :: String.t(), evidence :: [map()], opts :: keyword()) ::
          {:ok, map()}
  def verify_consensus(claim, evidence, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      claim: claim,
      evidence_count: length(evidence),
      supporting_evidence: count_supporting(claim, evidence),
      contradicting_evidence: count_contradicting(claim, evidence),
      consensus_validity: calculate_consensus_validity(claim, evidence),
      fabrication_indicators: detect_fabrication_indicators(claim),
      verification_recommendations: suggest_verification_steps(claim, evidence)
    }

    {:ok, analysis}
  end

  # Detection Functions

  defp detect_consensus_type(:astroturfing, content, depth) do
    text = extract_text(content)

    patterns = []

    patterns =
      if has_astroturfing_markers?(text) do
        [
          %{
            type: :astroturfing,
            subtype: :manufactured_grassroots,
            confidence: calculate_confidence(:manufactured_grassroots, depth),
            severity: :high,
            evidence: extract_astroturfing_evidence(text),
            mechanism: "Creates artificial appearance of organic grassroots support",
            detection_basis: "Language patterns suggest coordinated rather than organic messaging",
            authenticity_impact: %{
              affected_metrics: [:public_opinion, :social_proof],
              manipulation_score: 0.7,
              trust_erosion: 0.6
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_consensus_type(:sock_puppetry, content, depth) do
    metadata = Map.get(content, :metadata, %{})

    if has_sock_puppet_indicators?(metadata) do
      [
        %{
          type: :sock_puppetry,
          subtype: :identity_fabrication,
          confidence: calculate_confidence(:identity_fabrication, depth),
          severity: :high,
          evidence: extract_sock_puppet_evidence(metadata),
          mechanism: "Multiple fake identities used to create illusion of broad support",
          detection_basis: "Account patterns suggest coordinated fake identities",
          authenticity_impact: %{
            affected_metrics: [:participant_count, :opinion_diversity],
            manipulation_score: 0.75,
            trust_erosion: 0.7
          }
        }
      ]
    else
      []
    end
  end

  defp detect_consensus_type(:bot_amplification, content, depth) do
    text = extract_text(content)
    metadata = Map.get(content, :metadata, %{})

    patterns = []

    patterns =
      if has_bot_patterns?(text) do
        [
          %{
            type: :bot_amplification,
            subtype: :automated_promotion,
            confidence: calculate_confidence(:automated_promotion, depth),
            severity: :medium,
            evidence: extract_bot_evidence(text),
            mechanism: "Automated accounts amplify messages to create false impression of popularity",
            detection_basis: "Content matches known bot-like language patterns",
            authenticity_impact: %{
              affected_metrics: [:engagement, :reach],
              manipulation_score: 0.6,
              trust_erosion: 0.5
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns =
      if has_automated_behavior?(metadata) do
        [
          %{
            type: :bot_amplification,
            subtype: :automated_behavior,
            confidence: calculate_confidence(:automated_behavior, depth),
            severity: :high,
            evidence: [%{indicator: "Automated behavior pattern", weight: 0.75, location: :metadata}],
            mechanism: "Posting patterns indicate automated rather than human behavior",
            detection_basis: "Temporal and behavioral patterns inconsistent with human activity",
            authenticity_impact: %{
              affected_metrics: [:engagement_authenticity, :reach_validity],
              manipulation_score: 0.7,
              trust_erosion: 0.65
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_consensus_type(:bandwagon_exploitation, content, depth) do
    text = extract_text(content)

    if has_fake_consensus_markers?(text) do
      [
        %{
          type: :bandwagon_exploitation,
          subtype: :social_proof_manipulation,
          confidence: calculate_confidence(:social_proof_manipulation, depth),
          severity: :high,
          evidence: extract_fake_consensus_evidence(text),
          mechanism: "Exploits social proof by claiming widespread agreement that may not exist",
          detection_basis: "Consensus claims lack verifiable evidence or use manipulative framing",
          authenticity_impact: %{
            affected_metrics: [:opinion_perception, :decision_making],
            manipulation_score: 0.65,
            trust_erosion: 0.55
          }
        }
      ]
    else
      []
    end
  end

  defp detect_consensus_type(:silent_majority_fabrication, content, depth) do
    text = extract_text(content)

    if has_silent_majority_markers?(text) do
      [
        %{
          type: :silent_majority_fabrication,
          subtype: :majority_claim,
          confidence: calculate_confidence(:majority_claim, depth),
          severity: :high,
          evidence: extract_silent_majority_evidence(text),
          mechanism: "Claims existence of silent majority to manufacture consensus without evidence",
          detection_basis: "Invokes unprovable silent majority to support positions",
          authenticity_impact: %{
            affected_metrics: [:opinion_polling, :representation],
            manipulation_score: 0.7,
            trust_erosion: 0.6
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

  defp has_astroturfing_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@astroturfing_markers, &String.contains?(downcased, &1))
  end

  defp has_sock_puppet_indicators?(metadata) do
    # Check for coordination signals in metadata
    Map.get(metadata, :suspected_sock_puppet, false) or
      Map.get(metadata, :coordinated_with, []) != [] or
      Map.get(metadata, :account_age_days, 365) < 30
  end

  defp has_bot_patterns?(text) do
    downcased = String.downcase(text)
    count = Enum.count(@bot_patterns, &String.contains?(downcased, &1))
    count >= 2
  end

  defp has_automated_behavior?(metadata) do
    # Check for signs of automated posting
    posting_interval = Map.get(metadata, :avg_posting_interval_seconds, 3600)
    posts_per_hour = Map.get(metadata, :posts_per_hour, 1)

    # Suspiciously regular intervals or high volume
    posting_interval < 30 or posts_per_hour > 20
  end

  defp has_fake_consensus_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@fake_consensus_markers, &String.contains?(downcased, &1))
  end

  defp has_silent_majority_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@silent_majority_markers, &String.contains?(downcased, &1))
  end

  # Marker scanning functions

  defp scan_astroturfing_markers(text) do
    downcased = String.downcase(text)

    @astroturfing_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :astroturfing})
  end

  defp scan_fake_consensus_markers(text) do
    downcased = String.downcase(text)

    @fake_consensus_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :fake_consensus})
  end

  defp scan_bot_patterns(text) do
    downcased = String.downcase(text)

    @bot_patterns
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :bot_amplification})
  end

  defp scan_silent_majority_markers(text) do
    downcased = String.downcase(text)

    @silent_majority_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :silent_majority})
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
        :manufactured_grassroots -> 0.8
        :identity_fabrication -> 0.85
        :automated_promotion -> 0.75
        :automated_behavior -> 0.9
        :social_proof_manipulation -> 0.8
        :majority_claim -> 0.75
        _ -> 0.7
      end

    base * pattern_modifier
  end

  # Evidence extraction functions

  defp extract_astroturfing_evidence(text) do
    downcased = String.downcase(text)

    @astroturfing_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
  end

  defp extract_sock_puppet_evidence(_metadata) do
    [
      %{
        indicator: "Account coordination indicators present",
        weight: 0.75,
        location: :metadata
      }
    ]
  end

  defp extract_bot_evidence(text) do
    downcased = String.downcase(text)

    @bot_patterns
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.65, location: :text})
  end

  defp extract_fake_consensus_evidence(text) do
    downcased = String.downcase(text)

    @fake_consensus_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
  end

  defp extract_silent_majority_evidence(text) do
    downcased = String.downcase(text)

    @silent_majority_markers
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

  # Coordination analysis functions

  defp calculate_content_similarity(messages) do
    if length(messages) < 2 do
      0.0
    else
      texts = Enum.map(messages, &extract_text/1)

      similarities =
        for t1 <- texts, t2 <- texts, t1 != t2 do
          jaccard_similarity(t1, t2)
        end

      if Enum.empty?(similarities), do: 0.0, else: Enum.sum(similarities) / length(similarities)
    end
  end

  defp jaccard_similarity(text1, text2) do
    words1 = text1 |> String.downcase() |> String.split() |> MapSet.new()
    words2 = text2 |> String.downcase() |> String.split() |> MapSet.new()

    intersection = MapSet.intersection(words1, words2) |> MapSet.size()
    union = MapSet.union(words1, words2) |> MapSet.size()

    if union == 0, do: 0.0, else: intersection / union
  end

  defp analyze_temporal_patterns(messages) do
    timestamps =
      messages
      |> Enum.map(& &1[:timestamp])
      |> Enum.filter(& &1)

    if length(timestamps) < 2 do
      %{regular: false, suspicious: false}
    else
      sorted = Enum.sort(timestamps, DateTime)

      intervals =
        sorted
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [t1, t2] -> DateTime.diff(t2, t1, :second) end)

      avg_interval = Enum.sum(intervals) / length(intervals)

      variance =
        Enum.sum(Enum.map(intervals, &((&1 - avg_interval) * (&1 - avg_interval)))) /
          length(intervals)

      %{
        avg_interval: avg_interval,
        variance: variance,
        regular: variance < avg_interval * 0.1,
        suspicious: avg_interval < 10 or variance < 5
      }
    end
  end

  defp calculate_sender_diversity(messages) do
    senders =
      messages
      |> Enum.map(& &1[:sender])
      |> Enum.filter(& &1)
      |> Enum.uniq()

    if Enum.empty?(messages) do
      1.0
    else
      length(senders) / length(messages)
    end
  end

  defp detect_template_usage(messages) do
    texts = Enum.map(messages, &extract_text/1)

    # Find repeated phrases
    all_phrases =
      texts
      |> Enum.flat_map(&extract_phrases/1)

    phrase_counts = Enum.frequencies(all_phrases)

    repeated =
      phrase_counts
      |> Enum.filter(fn {_phrase, count} -> count > 1 end)
      |> Enum.sort_by(fn {_phrase, count} -> -count end)
      |> Enum.take(10)

    %{
      templates_detected: length(repeated) > 0,
      repeated_phrases: Enum.map(repeated, fn {phrase, count} -> {phrase, count} end),
      template_ratio:
        if(Enum.empty?(messages), do: 0.0, else: length(repeated) / length(messages))
    }
  end

  defp extract_phrases(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, "")
    |> String.split()
    |> Enum.chunk_every(4, 1, :discard)
    |> Enum.map(&Enum.join(&1, " "))
  end

  defp calculate_coordination_score(messages) do
    similarity = calculate_content_similarity(messages)
    temporal = analyze_temporal_patterns(messages)
    diversity = calculate_sender_diversity(messages)
    templates = detect_template_usage(messages)

    temporal_score = if temporal.suspicious, do: 0.3, else: 0.0
    template_score = templates.template_ratio * 0.3

    similarity * 0.3 + temporal_score + (1 - diversity) * 0.2 + template_score
  end

  defp assess_authenticity(messages) do
    score = calculate_coordination_score(messages)

    cond do
      score > 0.7 -> %{level: :highly_suspicious, score: score, recommendation: "Strong coordination indicators - verify authenticity"}
      score > 0.4 -> %{level: :suspicious, score: score, recommendation: "Moderate coordination indicators - investigate further"}
      true -> %{level: :likely_authentic, score: score, recommendation: "No significant coordination detected"}
    end
  end

  defp generate_coordination_recommendations(messages) do
    score = calculate_coordination_score(messages)
    templates = detect_template_usage(messages)

    recommendations = []

    recommendations =
      if score > 0.5 do
        ["Investigate potential coordinated inauthentic behavior" | recommendations]
      else
        recommendations
      end

    recommendations =
      if templates.templates_detected do
        ["Check for template-based messaging campaigns" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_sender_diversity(messages) < 0.3 do
        ["Low sender diversity suggests potential sock puppetry" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Coordination indicators are within normal range"]
    else
      Enum.reverse(recommendations)
    end
  end

  # Consensus verification functions

  defp count_supporting(claim, evidence) do
    claim_words =
      claim
      |> String.downcase()
      |> String.split()
      |> MapSet.new()

    Enum.count(evidence, fn ev ->
      ev_text = extract_text(ev) |> String.downcase()
      ev_words = String.split(ev_text) |> MapSet.new()

      overlap = MapSet.intersection(claim_words, ev_words) |> MapSet.size()
      overlap > 2 and not (ev_text =~ ~r/\b(not|don't|disagree|wrong|false)\b/)
    end)
  end

  defp count_contradicting(claim, evidence) do
    claim_words =
      claim
      |> String.downcase()
      |> String.split()
      |> MapSet.new()

    Enum.count(evidence, fn ev ->
      ev_text = extract_text(ev) |> String.downcase()
      ev_words = String.split(ev_text) |> MapSet.new()

      overlap = MapSet.intersection(claim_words, ev_words) |> MapSet.size()
      overlap > 2 and ev_text =~ ~r/\b(not|don't|disagree|wrong|false)\b/
    end)
  end

  defp calculate_consensus_validity(claim, evidence) do
    supporting = count_supporting(claim, evidence)
    contradicting = count_contradicting(claim, evidence)
    total = supporting + contradicting

    if total == 0 do
      %{validity: :unverified, score: 0.5}
    else
      score = supporting / total

      validity =
        cond do
          score > 0.8 -> :strong
          score > 0.6 -> :moderate
          score > 0.4 -> :weak
          true -> :contradicted
        end

      %{validity: validity, score: score}
    end
  end

  defp detect_fabrication_indicators(claim) do
    downcased = String.downcase(claim)

    indicators = []

    indicators =
      if Enum.any?(@fake_consensus_markers, &String.contains?(downcased, &1)) do
        ["Uses absolute consensus language" | indicators]
      else
        indicators
      end

    indicators =
      if Enum.any?(@silent_majority_markers, &String.contains?(downcased, &1)) do
        ["Invokes unprovable silent majority" | indicators]
      else
        indicators
      end

    indicators =
      if downcased =~ ~r/\b(everyone|nobody|always|never|all|none)\b/ do
        ["Uses absolute quantifiers" | indicators]
      else
        indicators
      end

    Enum.reverse(indicators)
  end

  defp suggest_verification_steps(claim, evidence) do
    validity = calculate_consensus_validity(claim, evidence)
    fabrication = detect_fabrication_indicators(claim)

    steps = []

    steps =
      if validity.validity == :unverified do
        ["Gather additional evidence to verify consensus claim" | steps]
      else
        steps
      end

    steps =
      if length(fabrication) > 0 do
        ["Scrutinize consensus claim - fabrication indicators detected" | steps]
      else
        steps
      end

    steps =
      if length(evidence) < 5 do
        ["Seek more diverse sources for consensus verification" | steps]
      else
        steps
      end

    if Enum.empty?(steps) do
      ["Consensus claim appears supported by available evidence"]
    else
      Enum.reverse(steps)
    end
  end
end
