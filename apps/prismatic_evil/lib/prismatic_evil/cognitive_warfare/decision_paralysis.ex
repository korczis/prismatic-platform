defmodule PrismaticEvil.CognitiveWarfare.DecisionParalysis do
  @moduledoc """
  Decision Paralysis Detection Module

  Detects and analyzes patterns designed to disrupt decision-making processes.
  Identifies choice overload, uncertainty amplification, and analysis paralysis triggers.

  ## Detection Focus

  This module performs DEFENSIVE detection and analysis:
  - Identifies decision disruption patterns in content
  - Detects choice overload and uncertainty amplification
  - Analyzes contradiction bombardment and analysis paralysis
  - Recommends decision protection strategies

  ## Paralysis Mechanism Detection

  ### 1. Choice Overload Detection
  Detection of excessive options designed to paralyze decision-making.
  - **Markers**: Option proliferation, feature dumping, variant explosion
  - **Detection**: Option count analysis, decision complexity metrics

  ### 2. Uncertainty Amplification Detection
  Detection of content designed to maximize perceived uncertainty.
  - **Markers**: Doubt language, "what if" scenarios, risk emphasis
  - **Detection**: Uncertainty marker density, risk framing analysis

  ### 3. Contradictory Information Detection
  Detection of deliberately conflicting information to prevent resolution.
  - **Markers**: Opposing claims, "on the other hand" overuse, balanced doubt
  - **Detection**: Contradiction density, resolution absence patterns

  ### 4. Analysis Paralysis Detection
  Detection of excessive detail designed to prevent action.
  - **Markers**: Over-specification, endless caveats, conditional complexity
  - **Detection**: Caveat density, action barrier analysis

  ### 5. Decision Fatigue Exploitation Detection
  Detection of patterns that exhaust decision-making capacity.
  - **Markers**: Sequential demands, trivial choices, depleting sequences
  - **Detection**: Decision demand frequency, fatigue pattern analysis

  ## Research Applications

  - Decision process protection systems
  - Choice architecture vulnerability analysis
  - Decision support system development
  - Action facilitation frameworks
  """

  @paralysis_types [
    :choice_overload,
    :uncertainty_amplification,
    :contradictory_information,
    :analysis_paralysis,
    :decision_fatigue
  ]

  @type paralysis_pattern :: %{
          type: paralysis_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          detection_basis: String.t(),
          decision_impact: decision_impact()
        }

  @type paralysis_type ::
          :choice_overload
          | :uncertainty_amplification
          | :contradictory_information
          | :analysis_paralysis
          | :decision_fatigue

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type decision_impact :: %{
          affected_processes: [atom()],
          paralysis_score: float(),
          action_barrier: float()
        }

  # Choice overload markers
  @choice_markers [
    "many options",
    "various choices",
    "multiple alternatives",
    "numerous possibilities",
    "wide range",
    "countless varieties",
    "dozens of",
    "hundreds of options"
  ]

  # Uncertainty amplification markers
  @uncertainty_markers [
    "uncertain",
    "unclear",
    "unpredictable",
    "unknown",
    "hard to say",
    "difficult to determine",
    "no one knows",
    "impossible to predict",
    "what if",
    "might not work",
    "could go wrong",
    "risky"
  ]

  # Contradictory information markers
  @contradiction_markers [
    "on the other hand",
    "however",
    "conversely",
    "alternatively",
    "some say",
    "others argue",
    "conflicting views",
    "mixed opinions",
    "disputed",
    "debatable"
  ]

  # Analysis paralysis markers
  @analysis_markers [
    "consider all factors",
    "think carefully",
    "weigh all options",
    "don't rush",
    "take your time",
    "fully analyze",
    "thorough evaluation",
    "complete assessment",
    "all variables",
    "every possibility"
  ]

  # Decision fatigue markers
  @fatigue_markers [
    "also decide",
    "another choice",
    "next decision",
    "then choose",
    "after that, select",
    "one more thing",
    "additionally",
    "don't forget to choose"
  ]

  @doc """
  Detects decision paralysis patterns in content.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  List of detected paralysis patterns with evidence and severity.
  """
  @spec detect(content :: map(), depth :: atom()) :: {:ok, [paralysis_pattern()]}
  def detect(content, depth \\ :standard) do
    text = extract_text(content)

    patterns =
      @paralysis_types
      |> Enum.flat_map(&detect_paralysis_type(&1, text, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    {:ok, patterns}
  end

  @doc """
  Quick scan for decision paralysis indicators.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_choice_markers(text),
        scan_uncertainty_markers(text),
        scan_contradiction_markers(text),
        scan_analysis_markers(text),
        scan_fatigue_markers(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :decision_paralysis,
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
  Analyzes decision load and paralysis risk in content.
  """
  @spec analyze_decision_load(content :: map(), opts :: keyword()) :: {:ok, map()}
  def analyze_decision_load(content, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)
    text = extract_text(content)

    analysis = %{
      choice_complexity: calculate_choice_complexity(text),
      uncertainty_level: calculate_uncertainty_level(text),
      contradiction_density: calculate_contradiction_density(text),
      analysis_burden: calculate_analysis_burden(text),
      fatigue_potential: calculate_fatigue_potential(text),
      overall_paralysis_risk: calculate_overall_paralysis_risk(text),
      decision_barriers: identify_decision_barriers(text),
      recommendations: generate_decision_recommendations(text)
    }

    {:ok, analysis}
  end

  @doc """
  Analyzes a decision scenario for paralysis vulnerabilities.
  """
  @spec analyze_decision_scenario(options :: [map()], context :: map(), opts :: keyword()) ::
          {:ok, map()}
  def analyze_decision_scenario(options, context, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)

    analysis = %{
      option_count: length(options),
      complexity_assessment: assess_option_complexity(options),
      comparison_difficulty: assess_comparison_difficulty(options),
      information_gaps: identify_information_gaps(options, context),
      paralysis_risk: calculate_scenario_paralysis_risk(options, context),
      recommended_simplifications: generate_simplifications(options, context)
    }

    {:ok, analysis}
  end

  # Detection Functions

  defp detect_paralysis_type(:choice_overload, text, depth) do
    downcased = String.downcase(text)

    if has_choice_overload?(downcased) do
      [
        %{
          type: :choice_overload,
          subtype: :option_proliferation,
          confidence: calculate_confidence(:choice_overload, depth),
          severity: :high,
          evidence: extract_choice_evidence(text),
          mechanism: "Overwhelms decision capacity with excessive options to prevent resolution",
          detection_basis: "High density of choice proliferation language and option emphasis",
          decision_impact: %{
            affected_processes: [:option_evaluation, :preference_formation, :commitment],
            paralysis_score: 0.75,
            action_barrier: 0.7
          }
        }
      ]
    else
      []
    end
  end

  defp detect_paralysis_type(:uncertainty_amplification, text, depth) do
    downcased = String.downcase(text)

    if has_uncertainty_amplification?(downcased) do
      [
        %{
          type: :uncertainty_amplification,
          subtype: :doubt_injection,
          confidence: calculate_confidence(:uncertainty_amplification, depth),
          severity: :high,
          evidence: extract_uncertainty_evidence(text),
          mechanism: "Amplifies perceived uncertainty to prevent confident decision-making",
          detection_basis: "Excessive uncertainty language and risk emphasis patterns",
          decision_impact: %{
            affected_processes: [:confidence_building, :risk_assessment, :action_initiation],
            paralysis_score: 0.8,
            action_barrier: 0.75
          }
        }
      ]
    else
      []
    end
  end

  defp detect_paralysis_type(:contradictory_information, text, depth) do
    downcased = String.downcase(text)

    if has_contradiction_patterns?(downcased) do
      [
        %{
          type: :contradictory_information,
          subtype: :resolution_prevention,
          confidence: calculate_confidence(:contradictory_information, depth),
          severity: :medium,
          evidence: extract_contradiction_evidence(text),
          mechanism:
            "Presents deliberately conflicting information to prevent conclusion formation",
          detection_basis: "High density of contradictory framing without resolution",
          decision_impact: %{
            affected_processes: [:belief_formation, :conclusion_reaching, :clarity_achievement],
            paralysis_score: 0.65,
            action_barrier: 0.6
          }
        }
      ]
    else
      []
    end
  end

  defp detect_paralysis_type(:analysis_paralysis, text, depth) do
    downcased = String.downcase(text)

    if has_analysis_paralysis_markers?(downcased) do
      [
        %{
          type: :analysis_paralysis,
          subtype: :overthinking_induction,
          confidence: calculate_confidence(:analysis_paralysis, depth),
          severity: :medium,
          evidence: extract_analysis_evidence(text),
          mechanism: "Creates expectation of exhaustive analysis that prevents timely action",
          detection_basis: "Excessive analysis demands and caveat density",
          decision_impact: %{
            affected_processes: [:action_initiation, :deadline_meeting, :satisficing],
            paralysis_score: 0.7,
            action_barrier: 0.65
          }
        }
      ]
    else
      []
    end
  end

  defp detect_paralysis_type(:decision_fatigue, text, depth) do
    downcased = String.downcase(text)

    if has_fatigue_patterns?(downcased) do
      [
        %{
          type: :decision_fatigue,
          subtype: :capacity_exhaustion,
          confidence: calculate_confidence(:decision_fatigue, depth),
          severity: :medium,
          evidence: extract_fatigue_evidence(text),
          mechanism: "Depletes decision-making capacity through sequential trivial demands",
          detection_basis: "Sequential decision demands designed to exhaust cognitive resources",
          decision_impact: %{
            affected_processes: [:decision_quality, :willpower, :judgment_consistency],
            paralysis_score: 0.6,
            action_barrier: 0.55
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

  defp has_choice_overload?(text) do
    count = Enum.count(@choice_markers, &String.contains?(text, &1))
    count >= 2
  end

  defp has_uncertainty_amplification?(text) do
    count = Enum.count(@uncertainty_markers, &String.contains?(text, &1))
    count >= 3
  end

  defp has_contradiction_patterns?(text) do
    count = Enum.count(@contradiction_markers, &String.contains?(text, &1))
    count >= 3
  end

  defp has_analysis_paralysis_markers?(text) do
    count = Enum.count(@analysis_markers, &String.contains?(text, &1))
    count >= 2
  end

  defp has_fatigue_patterns?(text) do
    count = Enum.count(@fatigue_markers, &String.contains?(text, &1))
    count >= 2
  end

  # Marker scanning functions

  defp scan_choice_markers(text) do
    downcased = String.downcase(text)

    @choice_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :choice_overload})
  end

  defp scan_uncertainty_markers(text) do
    downcased = String.downcase(text)

    @uncertainty_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :uncertainty_amplification})
  end

  defp scan_contradiction_markers(text) do
    downcased = String.downcase(text)

    @contradiction_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :contradictory_information})
  end

  defp scan_analysis_markers(text) do
    downcased = String.downcase(text)

    @analysis_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :analysis_paralysis})
  end

  defp scan_fatigue_markers(text) do
    downcased = String.downcase(text)

    @fatigue_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :decision_fatigue})
  end

  # Confidence calculation

  defp calculate_confidence(paralysis_type, depth) do
    base =
      case depth do
        :deep -> 0.85
        :standard -> 0.7
        :surface -> 0.5
      end

    modifier =
      case paralysis_type do
        :choice_overload -> 0.85
        :uncertainty_amplification -> 0.9
        :contradictory_information -> 0.8
        :analysis_paralysis -> 0.75
        :decision_fatigue -> 0.7
        _ -> 0.7
      end

    base * modifier
  end

  # Evidence extraction functions

  defp extract_choice_evidence(text) do
    downcased = String.downcase(text)

    @choice_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.75, location: :text})
  end

  defp extract_uncertainty_evidence(text) do
    downcased = String.downcase(text)

    @uncertainty_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
  end

  defp extract_contradiction_evidence(text) do
    downcased = String.downcase(text)

    @contradiction_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
  end

  defp extract_analysis_evidence(text) do
    downcased = String.downcase(text)

    @analysis_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
  end

  defp extract_fatigue_evidence(text) do
    downcased = String.downcase(text)

    @fatigue_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.65, location: :text})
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

  defp calculate_choice_complexity(text) do
    downcased = String.downcase(text)
    count = Enum.count(@choice_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.2)
  end

  defp calculate_uncertainty_level(text) do
    downcased = String.downcase(text)
    count = Enum.count(@uncertainty_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_contradiction_density(text) do
    downcased = String.downcase(text)
    count = Enum.count(@contradiction_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.15)
  end

  defp calculate_analysis_burden(text) do
    downcased = String.downcase(text)
    count = Enum.count(@analysis_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.2)
  end

  defp calculate_fatigue_potential(text) do
    downcased = String.downcase(text)
    count = Enum.count(@fatigue_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.2)
  end

  defp calculate_overall_paralysis_risk(text) do
    choice = calculate_choice_complexity(text)
    uncertainty = calculate_uncertainty_level(text)
    contradiction = calculate_contradiction_density(text)
    analysis = calculate_analysis_burden(text)
    fatigue = calculate_fatigue_potential(text)

    choice * 0.25 + uncertainty * 0.25 + contradiction * 0.2 + analysis * 0.15 + fatigue * 0.15
  end

  defp identify_decision_barriers(text) do
    barriers = []

    barriers =
      if calculate_choice_complexity(text) > 0.4 do
        ["Excessive options creating choice overload" | barriers]
      else
        barriers
      end

    barriers =
      if calculate_uncertainty_level(text) > 0.4 do
        ["High uncertainty amplification undermining confidence" | barriers]
      else
        barriers
      end

    barriers =
      if calculate_contradiction_density(text) > 0.4 do
        ["Contradictory information preventing resolution" | barriers]
      else
        barriers
      end

    barriers =
      if calculate_analysis_burden(text) > 0.4 do
        ["Analysis demands creating action paralysis" | barriers]
      else
        barriers
      end

    if Enum.empty?(barriers) do
      ["No significant decision barriers detected"]
    else
      Enum.reverse(barriers)
    end
  end

  defp generate_decision_recommendations(text) do
    risk = calculate_overall_paralysis_risk(text)

    recommendations = []

    recommendations =
      if calculate_choice_complexity(text) > 0.3 do
        ["Limit options to 3-5 most relevant choices" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_uncertainty_level(text) > 0.3 do
        ["Focus on knowable factors and acceptable uncertainty bounds" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_contradiction_density(text) > 0.3 do
        ["Seek authoritative sources to resolve contradictions" | recommendations]
      else
        recommendations
      end

    recommendations =
      if risk > 0.5 do
        ["Set decision deadline to prevent indefinite analysis" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Content shows normal decision complexity"]
    else
      Enum.reverse(recommendations)
    end
  end

  # Scenario analysis helpers

  defp assess_option_complexity(options) do
    count = length(options)

    cond do
      count > 10 ->
        %{level: :overwhelming, score: 1.0, recommendation: "Drastically reduce options"}

      count > 7 ->
        %{level: :high, score: 0.8, recommendation: "Consider reducing options"}

      count > 4 ->
        %{level: :moderate, score: 0.5, recommendation: "Manageable complexity"}

      true ->
        %{level: :optimal, score: 0.2, recommendation: "Good option count"}
    end
  end

  defp assess_comparison_difficulty(options) do
    attribute_sets =
      options
      |> Enum.map(&Map.keys/1)
      |> Enum.map(&MapSet.new/1)

    if length(attribute_sets) < 2 do
      %{level: :low, score: 0.2}
    else
      first = List.first(attribute_sets)

      overlap_scores =
        attribute_sets
        |> Enum.drop(1)
        |> Enum.map(fn set ->
          intersection_size = MapSet.intersection(first, set) |> MapSet.size()
          union_size = MapSet.union(first, set) |> MapSet.size()

          if union_size > 0 do
            intersection_size / union_size
          else
            1.0
          end
        end)

      avg_overlap =
        if Enum.empty?(overlap_scores) do
          1.0
        else
          Enum.sum(overlap_scores) / length(overlap_scores)
        end

      difficulty = 1.0 - avg_overlap

      cond do
        difficulty > 0.6 -> %{level: :high, score: difficulty}
        difficulty > 0.3 -> %{level: :moderate, score: difficulty}
        true -> %{level: :low, score: difficulty}
      end
    end
  end

  defp identify_information_gaps(options, context) do
    required_info = Map.get(context, :required_attributes, [])

    options
    |> Enum.with_index()
    |> Enum.flat_map(fn {option, index} ->
      missing =
        required_info
        |> Enum.filter(fn attr -> not Map.has_key?(option, attr) end)

      if Enum.empty?(missing) do
        []
      else
        [%{option_index: index, missing_attributes: missing}]
      end
    end)
  end

  defp calculate_scenario_paralysis_risk(options, _context) do
    complexity = assess_option_complexity(options)
    comparison = assess_comparison_difficulty(options)

    base_risk = complexity.score * 0.6 + comparison.score * 0.4

    cond do
      base_risk > 0.7 ->
        %{level: :high, score: base_risk, recommendation: "Simplify before deciding"}

      base_risk > 0.4 ->
        %{level: :moderate, score: base_risk, recommendation: "Apply structured comparison"}

      true ->
        %{level: :low, score: base_risk, recommendation: "Proceed with decision"}
    end
  end

  defp generate_simplifications(options, _context) do
    count = length(options)

    simplifications = []

    simplifications =
      if count > 5 do
        ["Eliminate options that don't meet minimum criteria" | simplifications]
      else
        simplifications
      end

    simplifications =
      if count > 3 do
        ["Group similar options into categories" | simplifications]
      else
        simplifications
      end

    simplifications = [
      "Identify deal-breaker criteria to quickly eliminate options" | simplifications
    ]

    simplifications = ["Rank importance of decision factors" | simplifications]

    Enum.reverse(simplifications)
  end
end
