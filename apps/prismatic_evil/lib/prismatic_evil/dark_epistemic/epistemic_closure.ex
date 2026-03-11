defmodule PrismaticEvil.DarkEpistemic.EpistemicClosure do
  @moduledoc """
  Epistemic Closure Detection Module

  Detects and analyzes sealed belief systems that resist contradicting information.
  Identifies filter bubbles, echo chambers, and information isolation patterns.

  ## Detection Focus

  This module performs DEFENSIVE detection and analysis:
  - Identifies echo chamber indicators in content
  - Measures information diversity metrics
  - Detects outgroup demonization patterns
  - Calculates exposure recommendations for balanced perspectives

  ## Closure Mechanism Detection

  ### 1. Filter Bubble Detection
  Detection of algorithmically reinforced information isolation.
  - **Markers**: Limited source diversity, repetitive framing, confirmation loops
  - **Detection**: Source diversity analysis, topic coverage gaps

  ### 2. Echo Chamber Detection
  Detection of socially reinforced belief systems.
  - **Markers**: In-group validation, outgroup dismissal, consensus enforcement
  - **Detection**: Perspective diversity analysis, dissent tolerance measurement

  ### 3. Outgroup Demonization
  Detection of othering and enemy construction patterns.
  - **Markers**: Dehumanizing language, categorical attributions, threat framing
  - **Detection**: Language analysis, attribution patterns

  ### 4. Information Quarantine
  Detection of active suppression of contradicting information.
  - **Markers**: Dismissal phrases, source blacklisting, preemptive discrediting
  - **Detection**: Information filtering patterns, source rejection analysis

  ### 5. Alternative Reality Construction
  Detection of comprehensive alternative worldview building.
  - **Markers**: Systematic reframing, alternative facts, parallel narratives
  - **Detection**: Narrative coherence analysis, fact alignment verification

  ## Research Applications

  - Echo chamber detection algorithms
  - Information diversity assessment tools
  - Cognitive isolation pattern recognition
  - Media diet analysis systems
  """

  @closure_types [
    :filter_bubble,
    :echo_chamber,
    :outgroup_demonization,
    :information_quarantine,
    :alternative_reality
  ]

  @type closure_pattern :: %{
          type: closure_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          detection_basis: String.t(),
          diversity_impact: diversity_impact()
        }

  @type closure_type ::
          :filter_bubble
          | :echo_chamber
          | :outgroup_demonization
          | :information_quarantine
          | :alternative_reality

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type diversity_impact :: %{
          affected_domains: [atom()],
          isolation_score: float(),
          perspective_limitation: float()
        }

  # Echo chamber reinforcement markers
  @echo_chamber_markers [
    "everyone knows",
    "we all agree",
    "nobody believes",
    "all of us",
    "our side",
    "people like us",
    "any reasonable person",
    "common sense tells us"
  ]

  # Outgroup demonization markers
  @demonization_markers [
    "those people",
    "the enemy",
    "they want to destroy",
    "they're trying to",
    "they always",
    "they never",
    "typical of them",
    "what do you expect from"
  ]

  # Information quarantine markers
  @quarantine_markers [
    "don't trust",
    "fake news",
    "mainstream media lies",
    "they're hiding",
    "what they don't want you to know",
    "the truth they're covering up",
    "ignore what they say",
    "propaganda"
  ]

  # In-group validation markers
  @ingroup_markers [
    "we know the truth",
    "we're the only ones",
    "we understand",
    "unlike them",
    "the awakened",
    "those who see",
    "real patriots",
    "true believers"
  ]

  @doc """
  Analyzes content for epistemic closure patterns.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  List of detected closure patterns with evidence and severity.
  """
  @spec analyze(content :: map(), depth :: atom()) :: {:ok, [closure_pattern()]}
  def analyze(content, depth \\ :standard) do
    patterns =
      @closure_types
      |> Enum.flat_map(&detect_closure_type(&1, content, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    {:ok, patterns}
  end

  @doc """
  Quick scan for epistemic closure indicators without full analysis.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_echo_markers(text),
        scan_demonization_markers(text),
        scan_quarantine_markers(text),
        scan_ingroup_markers(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :epistemic_closure,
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
  Analyzes information diversity in a content set.

  Measures how diverse or homogeneous the information sources and perspectives are.
  """
  @spec analyze_diversity(contents :: [map()], opts :: keyword()) :: {:ok, map()}
  def analyze_diversity(contents, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      content_count: length(contents),
      source_diversity: calculate_source_diversity(contents),
      perspective_diversity: calculate_perspective_diversity(contents),
      topic_coverage: analyze_topic_coverage(contents),
      closure_indicators: aggregate_closure_indicators(contents),
      diversity_score: calculate_overall_diversity(contents),
      recommendations: generate_diversity_recommendations(contents)
    }

    {:ok, analysis}
  end

  @doc """
  Assesses echo chamber strength in a communication pattern.
  """
  @spec assess_echo_chamber(messages :: [map()], opts :: keyword()) :: {:ok, map()}
  def assess_echo_chamber(messages, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      message_count: length(messages),
      consensus_pressure: measure_consensus_pressure(messages),
      dissent_tolerance: measure_dissent_tolerance(messages),
      ingroup_cohesion: measure_ingroup_cohesion(messages),
      outgroup_hostility: measure_outgroup_hostility(messages),
      echo_chamber_score: calculate_echo_chamber_score(messages),
      countermeasures: suggest_echo_chamber_countermeasures(messages)
    }

    {:ok, analysis}
  end

  # Detection Functions

  defp detect_closure_type(:filter_bubble, content, depth) do
    text = extract_text(content)
    metadata = Map.get(content, :metadata, %{})

    patterns = []

    # Check for limited perspective indicators
    patterns =
      if has_limited_perspective?(text, metadata) do
        [
          %{
            type: :filter_bubble,
            subtype: :perspective_limitation,
            confidence: calculate_confidence(:perspective_limitation, depth),
            severity: :medium,
            evidence: extract_perspective_evidence(text),
            mechanism:
              "Content reflects narrow perspective range, suggesting filter bubble effects",
            detection_basis:
              "Limited viewpoint diversity and repetitive framing patterns detected",
            diversity_impact: %{
              affected_domains: [:information_access, :perspective_exposure],
              isolation_score: 0.4,
              perspective_limitation: 0.45
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for confirmation loop indicators
    patterns =
      if has_confirmation_loop?(text) do
        [
          %{
            type: :filter_bubble,
            subtype: :confirmation_loop,
            confidence: calculate_confidence(:confirmation_loop, depth),
            severity: :medium,
            evidence: [
              %{indicator: "Confirmation loop pattern", weight: 0.6, location: :text}
            ],
            mechanism:
              "Content reinforces existing beliefs without introducing challenging perspectives",
            detection_basis: "Self-reinforcing narrative structure with no counter-arguments",
            diversity_impact: %{
              affected_domains: [:belief_challenge, :perspective_growth],
              isolation_score: 0.35,
              perspective_limitation: 0.4
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_closure_type(:echo_chamber, content, depth) do
    text = extract_text(content)

    patterns = []

    # Check for echo chamber enforcement
    patterns =
      if has_echo_chamber_markers?(text) do
        [
          %{
            type: :echo_chamber,
            subtype: :consensus_enforcement,
            confidence: calculate_confidence(:consensus_enforcement, depth),
            severity: :high,
            evidence: extract_echo_evidence(text),
            mechanism: "Language enforces group consensus and suppresses dissent",
            detection_basis: "Phrases that assume universal agreement within the group",
            diversity_impact: %{
              affected_domains: [:opinion_diversity, :critical_thinking],
              isolation_score: 0.5,
              perspective_limitation: 0.55
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for in-group validation patterns
    patterns =
      if has_ingroup_validation?(text) do
        [
          %{
            type: :echo_chamber,
            subtype: :ingroup_validation,
            confidence: calculate_confidence(:ingroup_validation, depth),
            severity: :medium,
            evidence: extract_ingroup_evidence(text),
            mechanism: "Content creates exclusive in-group identity and validates shared beliefs",
            detection_basis: "Language patterns that define and validate group membership",
            diversity_impact: %{
              affected_domains: [:group_identity, :individual_thinking],
              isolation_score: 0.45,
              perspective_limitation: 0.5
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_closure_type(:outgroup_demonization, content, depth) do
    text = extract_text(content)

    if has_demonization_markers?(text) do
      [
        %{
          type: :outgroup_demonization,
          subtype: :othering,
          confidence: calculate_confidence(:othering, depth),
          severity: :high,
          evidence: extract_demonization_evidence(text),
          mechanism: "Content frames outgroup as inherently negative, threatening, or inferior",
          detection_basis: "Categorical negative attributions and dehumanizing language patterns",
          diversity_impact: %{
            affected_domains: [:empathy, :understanding, :dialogue],
            isolation_score: 0.6,
            perspective_limitation: 0.65
          }
        }
      ]
    else
      []
    end
  end

  defp detect_closure_type(:information_quarantine, content, depth) do
    text = extract_text(content)

    if has_quarantine_markers?(text) do
      [
        %{
          type: :information_quarantine,
          subtype: :source_rejection,
          confidence: calculate_confidence(:source_rejection, depth),
          severity: :high,
          evidence: extract_quarantine_evidence(text),
          mechanism:
            "Content actively discourages engagement with outside information sources",
          detection_basis: "Explicit calls to reject or distrust external information sources",
          diversity_impact: %{
            affected_domains: [:information_access, :source_diversity, :fact_checking],
            isolation_score: 0.65,
            perspective_limitation: 0.7
          }
        }
      ]
    else
      []
    end
  end

  defp detect_closure_type(:alternative_reality, content, depth) do
    text = extract_text(content)

    if has_alternative_reality_indicators?(text) do
      [
        %{
          type: :alternative_reality,
          subtype: :narrative_substitution,
          confidence: calculate_confidence(:narrative_substitution, depth),
          severity: :critical,
          evidence: extract_alternative_reality_evidence(text),
          mechanism:
            "Content constructs comprehensive alternative narrative to replace mainstream understanding",
          detection_basis:
            "Systematic reframing of established facts with alternative explanations",
          diversity_impact: %{
            affected_domains: [:reality_testing, :shared_understanding, :factual_grounding],
            isolation_score: 0.75,
            perspective_limitation: 0.8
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

  defp has_limited_perspective?(text, metadata) do
    # Check for limited source references
    source_count = Map.get(metadata, :source_count, 1)

    # Check for repetitive framing
    downcased = String.downcase(text)

    repetitive_phrases =
      Enum.any?(@echo_chamber_markers, &String.contains?(downcased, &1))

    source_count < 3 and repetitive_phrases
  end

  defp has_confirmation_loop?(text) do
    # Check for self-referential validation patterns
    downcased = String.downcase(text)

    confirmation_indicators = [
      "this proves",
      "as we always said",
      "just as we predicted",
      "confirms what we knew",
      "proves us right"
    ]

    Enum.any?(confirmation_indicators, &String.contains?(downcased, &1))
  end

  defp has_echo_chamber_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@echo_chamber_markers, &String.contains?(downcased, &1))
  end

  defp has_ingroup_validation?(text) do
    downcased = String.downcase(text)
    Enum.any?(@ingroup_markers, &String.contains?(downcased, &1))
  end

  defp has_demonization_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@demonization_markers, &String.contains?(downcased, &1))
  end

  defp has_quarantine_markers?(text) do
    downcased = String.downcase(text)
    Enum.any?(@quarantine_markers, &String.contains?(downcased, &1))
  end

  defp has_alternative_reality_indicators?(text) do
    downcased = String.downcase(text)

    alternative_indicators = [
      "the real truth",
      "what really happened",
      "the hidden story",
      "wake up",
      "open your eyes",
      "secret agenda",
      "they don't want you to know"
    ]

    count = Enum.count(alternative_indicators, &String.contains?(downcased, &1))
    count >= 2
  end

  # Marker scanning functions

  defp scan_echo_markers(text) do
    downcased = String.downcase(text)

    @echo_chamber_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :echo_chamber})
  end

  defp scan_demonization_markers(text) do
    downcased = String.downcase(text)

    @demonization_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :outgroup_demonization})
  end

  defp scan_quarantine_markers(text) do
    downcased = String.downcase(text)

    @quarantine_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :information_quarantine})
  end

  defp scan_ingroup_markers(text) do
    downcased = String.downcase(text)

    @ingroup_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :ingroup_validation})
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
        :perspective_limitation -> 0.75
        :confirmation_loop -> 0.8
        :consensus_enforcement -> 0.85
        :ingroup_validation -> 0.8
        :othering -> 0.9
        :source_rejection -> 0.85
        :narrative_substitution -> 0.9
        _ -> 0.7
      end

    base * pattern_modifier
  end

  # Evidence extraction functions

  defp extract_perspective_evidence(_text) do
    [%{indicator: "Limited perspective diversity", weight: 0.6, location: :text}]
  end

  defp extract_echo_evidence(text) do
    downcased = String.downcase(text)

    @echo_chamber_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
  end

  defp extract_ingroup_evidence(text) do
    downcased = String.downcase(text)

    @ingroup_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.65, location: :text})
  end

  defp extract_demonization_evidence(text) do
    downcased = String.downcase(text)

    @demonization_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
  end

  defp extract_quarantine_evidence(text) do
    downcased = String.downcase(text)

    @quarantine_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.75, location: :text})
  end

  defp extract_alternative_reality_evidence(_text) do
    [%{indicator: "Alternative reality construction", weight: 0.85, location: :text}]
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

  # Diversity analysis functions

  defp calculate_source_diversity(contents) do
    sources =
      contents
      |> Enum.map(&(&1[:source] || &1[:metadata][:source] || "unknown"))
      |> Enum.uniq()

    unique_count = length(sources)
    total_count = length(contents)

    if total_count == 0 do
      0.0
    else
      min(1.0, unique_count / max(1, total_count))
    end
  end

  defp calculate_perspective_diversity(contents) do
    # Analyze perspective markers across content
    all_text =
      contents
      |> Enum.map(&extract_text/1)
      |> Enum.join(" ")

    # Count perspective indicators
    positive_perspectives = count_perspective_type(all_text, :positive)
    negative_perspectives = count_perspective_type(all_text, :negative)
    neutral_perspectives = count_perspective_type(all_text, :neutral)

    total = positive_perspectives + negative_perspectives + neutral_perspectives

    if total == 0 do
      0.0
    else
      # Higher diversity when perspectives are balanced
      balance = 1.0 - abs(positive_perspectives - negative_perspectives) / total
      balance * 0.7 + (if neutral_perspectives > 0, do: 0.3, else: 0.0)
    end
  end

  defp count_perspective_type(text, :positive) do
    markers = ~w(good excellent positive benefit advantage progress)
    count_markers(text, markers)
  end

  defp count_perspective_type(text, :negative) do
    markers = ~w(bad terrible negative harm disadvantage decline)
    count_markers(text, markers)
  end

  defp count_perspective_type(text, :neutral) do
    markers = ~w(however although alternatively consider perspective)
    count_markers(text, markers)
  end

  defp count_markers(text, markers) do
    downcased = String.downcase(text)
    Enum.count(markers, &String.contains?(downcased, &1))
  end

  defp analyze_topic_coverage(contents) do
    # Simple topic extraction based on keyword frequency
    all_words =
      contents
      |> Enum.flat_map(fn content ->
        text = extract_text(content)

        String.downcase(text)
        |> String.replace(~r/[^\w\s]/, "")
        |> String.split()
        |> Enum.filter(&(String.length(&1) > 4))
      end)

    word_freq =
      all_words
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_word, count} -> -count end)
      |> Enum.take(20)

    %{
      top_topics: Enum.map(word_freq, fn {word, _} -> word end),
      topic_concentration: calculate_topic_concentration(word_freq),
      coverage_breadth: min(1.0, length(word_freq) / 20)
    }
  end

  defp calculate_topic_concentration(word_freq) do
    if Enum.empty?(word_freq) do
      0.0
    else
      total = Enum.sum(Enum.map(word_freq, fn {_, count} -> count end))
      top_3 = word_freq |> Enum.take(3) |> Enum.map(fn {_, count} -> count end) |> Enum.sum()

      if total == 0, do: 0.0, else: top_3 / total
    end
  end

  defp aggregate_closure_indicators(contents) do
    contents
    |> Enum.flat_map(fn content ->
      quick_indicators(content)
    end)
    |> Enum.group_by(& &1.subtype)
    |> Enum.map(fn {subtype, indicators} ->
      {subtype, length(indicators)}
    end)
    |> Map.new()
  end

  defp calculate_overall_diversity(contents) do
    source_div = calculate_source_diversity(contents)
    perspective_div = calculate_perspective_diversity(contents)
    topic_coverage = analyze_topic_coverage(contents)

    (source_div * 0.4 + perspective_div * 0.4 + topic_coverage.coverage_breadth * 0.2)
  end

  defp generate_diversity_recommendations(contents) do
    diversity = calculate_overall_diversity(contents)
    recommendations = []

    recommendations =
      if diversity < 0.3 do
        ["Seek out sources with opposing viewpoints" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_source_diversity(contents) < 0.4 do
        ["Diversify information sources across different media types" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_perspective_diversity(contents) < 0.4 do
        ["Actively seek content presenting alternative perspectives" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Information diversity is within acceptable range"]
    else
      Enum.reverse(recommendations)
    end
  end

  # Echo chamber analysis functions

  defp measure_consensus_pressure(messages) do
    all_text = Enum.map(messages, &extract_text/1) |> Enum.join(" ")
    downcased = String.downcase(all_text)

    pressure_markers = @echo_chamber_markers ++ ["agree or leave", "if you don't agree", "real"]
    count = Enum.count(pressure_markers, &String.contains?(downcased, &1))

    min(1.0, count * 0.15)
  end

  defp measure_dissent_tolerance(messages) do
    all_text = Enum.map(messages, &extract_text/1) |> Enum.join(" ")
    downcased = String.downcase(all_text)

    tolerance_markers = [
      "valid point",
      "I see what you mean",
      "good question",
      "fair criticism",
      "let's consider"
    ]

    intolerance_markers = [
      "wrong",
      "stupid",
      "idiot",
      "troll",
      "blocked",
      "banned"
    ]

    tolerance = Enum.count(tolerance_markers, &String.contains?(downcased, &1))
    intolerance = Enum.count(intolerance_markers, &String.contains?(downcased, &1))

    if tolerance + intolerance == 0 do
      0.5
    else
      tolerance / (tolerance + intolerance)
    end
  end

  defp measure_ingroup_cohesion(messages) do
    all_text = Enum.map(messages, &extract_text/1) |> Enum.join(" ")
    downcased = String.downcase(all_text)

    count = Enum.count(@ingroup_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp measure_outgroup_hostility(messages) do
    all_text = Enum.map(messages, &extract_text/1) |> Enum.join(" ")
    downcased = String.downcase(all_text)

    count = Enum.count(@demonization_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_echo_chamber_score(messages) do
    consensus = measure_consensus_pressure(messages)
    dissent = 1.0 - measure_dissent_tolerance(messages)
    cohesion = measure_ingroup_cohesion(messages)
    hostility = measure_outgroup_hostility(messages)

    (consensus * 0.3 + dissent * 0.25 + cohesion * 0.25 + hostility * 0.2)
  end

  defp suggest_echo_chamber_countermeasures(messages) do
    score = calculate_echo_chamber_score(messages)

    measures = []

    measures =
      if score > 0.6 do
        ["Strong echo chamber indicators - actively seek diverse perspectives" | measures]
      else
        measures
      end

    measures =
      if measure_outgroup_hostility(messages) > 0.4 do
        ["Reduce outgroup hostility by engaging with opposing views charitably" | measures]
      else
        measures
      end

    measures =
      if measure_dissent_tolerance(messages) < 0.4 do
        ["Practice tolerance for dissenting opinions" | measures]
      else
        measures
      end

    if Enum.empty?(measures) do
      ["Echo chamber indicators are within acceptable range"]
    else
      Enum.reverse(measures)
    end
  end
end
