defmodule PrismaticEvil.CognitiveWarfare.MetacognitionDisruption do
  @moduledoc """
  Metacognition Disruption Detection Module

  Detects and analyzes attacks on self-awareness and reflective thinking capacity.
  Identifies confidence manipulation, self-doubt induction, and cognitive blind spot exploitation.

  ## Detection Focus

  This module performs DEFENSIVE detection and analysis:
  - Identifies metacognitive attack patterns in content
  - Detects confidence manipulation and self-doubt induction
  - Analyzes Dunning-Kruger exploitation and knowledge illusion creation
  - Recommends metacognitive defense strategies

  ## Disruption Mechanism Detection

  ### 1. Confidence Manipulation Detection
  Detection of inappropriate confidence calibration attacks.
  - **Markers**: False certainty language, unwarranted expertise claims
  - **Detection**: Confidence claim analysis, calibration assessment

  ### 2. Self-Doubt Induction Detection
  Detection of content designed to undermine self-trust.
  - **Markers**: "Are you sure?", questioning competence, gaslighting patterns
  - **Detection**: Doubt language density, trust erosion patterns

  ### 3. Dunning-Kruger Exploitation Detection
  Detection of content exploiting overconfidence or underconfidence.
  - **Markers**: Oversimplification, false complexity, expertise misdirection
  - **Detection**: Complexity mismatch analysis, expertise signal patterns

  ### 4. Illusion of Knowledge Detection
  Detection of content creating false sense of understanding.
  - **Markers**: Pseudo-explanations, jargon dumping, circular reasoning
  - **Detection**: Explanation depth analysis, knowledge gap hiding

  ### 5. Reflective Capacity Degradation Detection
  Detection of patterns that reduce ability to think about thinking.
  - **Markers**: Speed pressure, complexity overload, distraction injection
  - **Detection**: Reflection barrier analysis, metacognitive load assessment

  ## Research Applications

  - Metacognitive awareness training systems
  - Self-assessment calibration tools
  - Cognitive integrity monitoring frameworks
  - Critical thinking enhancement programs
  """

  @disruption_types [
    :confidence_manipulation,
    :self_doubt_induction,
    :dunning_kruger_exploitation,
    :knowledge_illusion,
    :reflective_degradation
  ]

  @type disruption_pattern :: %{
          type: disruption_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          detection_basis: String.t(),
          metacognitive_impact: metacognitive_impact()
        }

  @type disruption_type ::
          :confidence_manipulation
          | :self_doubt_induction
          | :dunning_kruger_exploitation
          | :knowledge_illusion
          | :reflective_degradation

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type metacognitive_impact :: %{
          affected_capacities: [atom()],
          disruption_score: float(),
          recovery_difficulty: float()
        }

  # Confidence manipulation markers
  @confidence_markers [
    "obviously",
    "clearly",
    "without a doubt",
    "everyone knows",
    "it's common knowledge",
    "undeniably",
    "unquestionably",
    "absolutely certain",
    "100% sure",
    "guaranteed"
  ]

  # Self-doubt induction markers
  @doubt_markers [
    "are you sure",
    "but have you considered",
    "you might be wrong",
    "that's not quite right",
    "actually",
    "well, actually",
    "you seem confused",
    "you don't understand",
    "let me correct you",
    "you're mistaken"
  ]

  # Dunning-Kruger exploitation markers
  @dk_markers [
    "it's simple",
    "it's easy",
    "anyone can",
    "it's complicated",
    "you wouldn't understand",
    "experts say",
    "trust me",
    "I know better",
    "as an expert",
    "in my expertise"
  ]

  # Knowledge illusion markers
  @illusion_markers [
    "essentially",
    "basically",
    "in other words",
    "as you know",
    "you understand",
    "makes sense right",
    "self-explanatory",
    "obvious when you think about it",
    "intuitively",
    "naturally"
  ]

  # Reflective degradation markers
  @degradation_markers [
    "don't overthink",
    "just trust",
    "go with your gut",
    "don't question",
    "stop analyzing",
    "quick decision",
    "no time to think",
    "act now",
    "don't hesitate",
    "stop second-guessing"
  ]

  @doc """
  Detects metacognition disruption patterns in content.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  List of detected disruption patterns with evidence and severity.
  """
  @spec detect(content :: map(), depth :: atom()) :: {:ok, [disruption_pattern()]}
  def detect(content, depth \\ :standard) do
    text = extract_text(content)

    patterns =
      @disruption_types
      |> Enum.flat_map(&detect_disruption_type(&1, text, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    {:ok, patterns}
  end

  @doc """
  Quick scan for metacognition disruption indicators.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_confidence_markers(text),
        scan_doubt_markers(text),
        scan_dk_markers(text),
        scan_illusion_markers(text),
        scan_degradation_markers(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :metacognition_disruption,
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
  Analyzes metacognitive integrity of content consumption.
  """
  @spec analyze_metacognitive_load(content :: map(), opts :: keyword()) :: {:ok, map()}
  def analyze_metacognitive_load(content, opts \\ []) do
    _depth = Keyword.get(opts, :depth, :standard)
    text = extract_text(content)

    analysis = %{
      confidence_manipulation_level: calculate_confidence_manipulation(text),
      doubt_induction_level: calculate_doubt_induction(text),
      dk_exploitation_level: calculate_dk_exploitation(text),
      illusion_level: calculate_illusion_level(text),
      reflection_barrier_level: calculate_reflection_barriers(text),
      overall_metacognitive_threat: calculate_overall_threat(text),
      calibration_risks: identify_calibration_risks(text),
      recommendations: generate_metacognitive_recommendations(text)
    }

    {:ok, analysis}
  end

  @doc """
  Assesses confidence calibration quality in a claim.
  """
  @spec assess_confidence_calibration(claim :: String.t(), stated_confidence :: float()) ::
          {:ok, map()}
  def assess_confidence_calibration(claim, stated_confidence) do
    text = String.downcase(claim)

    hedging_words = ~w(might could possibly perhaps maybe probably likely unlikely)
    certainty_words = ~w(definitely certainly absolutely always never)

    hedging_count = Enum.count(hedging_words, &String.contains?(text, &1))
    certainty_count = Enum.count(certainty_words, &String.contains?(text, &1))

    implied_confidence =
      cond do
        certainty_count > hedging_count -> 0.9 + certainty_count * 0.02
        hedging_count > certainty_count -> 0.5 - hedging_count * 0.05
        true -> 0.7
      end
      |> min(1.0)
      |> max(0.0)

    calibration_gap = abs(stated_confidence - implied_confidence)

    assessment = %{
      stated_confidence: stated_confidence,
      implied_confidence: Float.round(implied_confidence, 2),
      calibration_gap: Float.round(calibration_gap, 2),
      calibration_quality:
        cond do
          calibration_gap < 0.1 -> :well_calibrated
          calibration_gap < 0.25 -> :slightly_miscalibrated
          calibration_gap < 0.4 -> :moderately_miscalibrated
          true -> :severely_miscalibrated
        end,
      warning:
        if calibration_gap > 0.3 do
          "Significant gap between stated confidence and language suggests miscalibration"
        else
          nil
        end
    }

    {:ok, assessment}
  end

  # Detection Functions

  defp detect_disruption_type(:confidence_manipulation, text, depth) do
    downcased = String.downcase(text)

    if has_confidence_manipulation?(downcased) do
      [
        %{
          type: :confidence_manipulation,
          subtype: :false_certainty,
          confidence: calculate_confidence(:confidence_manipulation, depth),
          severity: :high,
          evidence: extract_confidence_evidence(text),
          mechanism:
            "Injects unwarranted certainty to bypass critical evaluation and calibration",
          detection_basis:
            "High density of false certainty language without supporting evidence",
          metacognitive_impact: %{
            affected_capacities: [
              :uncertainty_awareness,
              :confidence_calibration,
              :doubt_capacity
            ],
            disruption_score: 0.75,
            recovery_difficulty: 0.6
          }
        }
      ]
    else
      []
    end
  end

  defp detect_disruption_type(:self_doubt_induction, text, depth) do
    downcased = String.downcase(text)

    if has_doubt_induction?(downcased) do
      [
        %{
          type: :self_doubt_induction,
          subtype: :competence_undermining,
          confidence: calculate_confidence(:self_doubt_induction, depth),
          severity: :high,
          evidence: extract_doubt_evidence(text),
          mechanism:
            "Systematically undermines self-trust to create dependence on external authority",
          detection_basis:
            "Pattern of competence questioning and correction without substance",
          metacognitive_impact: %{
            affected_capacities: [:self_trust, :judgment_confidence, :independent_thinking],
            disruption_score: 0.8,
            recovery_difficulty: 0.7
          }
        }
      ]
    else
      []
    end
  end

  defp detect_disruption_type(:dunning_kruger_exploitation, text, depth) do
    downcased = String.downcase(text)

    if has_dk_exploitation?(downcased) do
      [
        %{
          type: :dunning_kruger_exploitation,
          subtype: :expertise_misdirection,
          confidence: calculate_confidence(:dunning_kruger_exploitation, depth),
          severity: :high,
          evidence: extract_dk_evidence(text),
          mechanism:
            "Exploits meta-ignorance by misdirecting competence perception up or down",
          detection_basis: "Expertise claims combined with complexity manipulation",
          metacognitive_impact: %{
            affected_capacities: [
              :competence_assessment,
              :learning_recognition,
              :expertise_evaluation
            ],
            disruption_score: 0.7,
            recovery_difficulty: 0.65
          }
        }
      ]
    else
      []
    end
  end

  defp detect_disruption_type(:knowledge_illusion, text, depth) do
    downcased = String.downcase(text)

    if has_knowledge_illusion?(downcased) do
      [
        %{
          type: :knowledge_illusion,
          subtype: :false_understanding,
          confidence: calculate_confidence(:knowledge_illusion, depth),
          severity: :medium,
          evidence: extract_illusion_evidence(text),
          mechanism: "Creates false sense of understanding through pseudo-explanations",
          detection_basis: "Explanation markers without substantive content or depth",
          metacognitive_impact: %{
            affected_capacities: [:knowledge_monitoring, :comprehension_checking, :gap_awareness],
            disruption_score: 0.65,
            recovery_difficulty: 0.55
          }
        }
      ]
    else
      []
    end
  end

  defp detect_disruption_type(:reflective_degradation, text, depth) do
    downcased = String.downcase(text)

    if has_reflective_degradation?(downcased) do
      [
        %{
          type: :reflective_degradation,
          subtype: :reflection_suppression,
          confidence: calculate_confidence(:reflective_degradation, depth),
          severity: :high,
          evidence: extract_degradation_evidence(text),
          mechanism:
            "Actively suppresses reflective thinking through pressure and distraction",
          detection_basis: "Anti-reflection language combined with urgency or authority",
          metacognitive_impact: %{
            affected_capacities: [:reflection_time, :analytical_depth, :second_order_thinking],
            disruption_score: 0.75,
            recovery_difficulty: 0.5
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

  defp has_confidence_manipulation?(text) do
    count = Enum.count(@confidence_markers, &String.contains?(text, &1))
    count >= 2
  end

  defp has_doubt_induction?(text) do
    count = Enum.count(@doubt_markers, &String.contains?(text, &1))
    count >= 2
  end

  defp has_dk_exploitation?(text) do
    count = Enum.count(@dk_markers, &String.contains?(text, &1))
    count >= 2
  end

  defp has_knowledge_illusion?(text) do
    count = Enum.count(@illusion_markers, &String.contains?(text, &1))
    count >= 3
  end

  defp has_reflective_degradation?(text) do
    count = Enum.count(@degradation_markers, &String.contains?(text, &1))
    count >= 2
  end

  # Marker scanning functions

  defp scan_confidence_markers(text) do
    downcased = String.downcase(text)

    @confidence_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :confidence_manipulation})
  end

  defp scan_doubt_markers(text) do
    downcased = String.downcase(text)

    @doubt_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :self_doubt_induction})
  end

  defp scan_dk_markers(text) do
    downcased = String.downcase(text)

    @dk_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :dunning_kruger_exploitation})
  end

  defp scan_illusion_markers(text) do
    downcased = String.downcase(text)

    @illusion_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :knowledge_illusion})
  end

  defp scan_degradation_markers(text) do
    downcased = String.downcase(text)

    @degradation_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :reflective_degradation})
  end

  # Confidence calculation

  defp calculate_confidence(disruption_type, depth) do
    base =
      case depth do
        :deep -> 0.85
        :standard -> 0.7
        :surface -> 0.5
      end

    modifier =
      case disruption_type do
        :confidence_manipulation -> 0.85
        :self_doubt_induction -> 0.9
        :dunning_kruger_exploitation -> 0.8
        :knowledge_illusion -> 0.75
        :reflective_degradation -> 0.85
        _ -> 0.7
      end

    base * modifier
  end

  # Evidence extraction functions

  defp extract_confidence_evidence(text) do
    downcased = String.downcase(text)

    @confidence_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.75, location: :text})
  end

  defp extract_doubt_evidence(text) do
    downcased = String.downcase(text)

    @doubt_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
  end

  defp extract_dk_evidence(text) do
    downcased = String.downcase(text)

    @dk_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.75, location: :text})
  end

  defp extract_illusion_evidence(text) do
    downcased = String.downcase(text)

    @illusion_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
  end

  defp extract_degradation_evidence(text) do
    downcased = String.downcase(text)

    @degradation_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.8, location: :text})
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

  defp calculate_confidence_manipulation(text) do
    downcased = String.downcase(text)
    count = Enum.count(@confidence_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.15)
  end

  defp calculate_doubt_induction(text) do
    downcased = String.downcase(text)
    count = Enum.count(@doubt_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.15)
  end

  defp calculate_dk_exploitation(text) do
    downcased = String.downcase(text)
    count = Enum.count(@dk_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.15)
  end

  defp calculate_illusion_level(text) do
    downcased = String.downcase(text)
    count = Enum.count(@illusion_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.12)
  end

  defp calculate_reflection_barriers(text) do
    downcased = String.downcase(text)
    count = Enum.count(@degradation_markers, &String.contains?(downcased, &1))
    min(1.0, count * 0.15)
  end

  defp calculate_overall_threat(text) do
    confidence = calculate_confidence_manipulation(text)
    doubt = calculate_doubt_induction(text)
    dk = calculate_dk_exploitation(text)
    illusion = calculate_illusion_level(text)
    degradation = calculate_reflection_barriers(text)

    confidence * 0.2 + doubt * 0.25 + dk * 0.2 + illusion * 0.15 + degradation * 0.2
  end

  defp identify_calibration_risks(text) do
    risks = []

    risks =
      if calculate_confidence_manipulation(text) > 0.3 do
        ["False certainty may lead to overconfidence in claims" | risks]
      else
        risks
      end

    risks =
      if calculate_doubt_induction(text) > 0.3 do
        ["Self-doubt patterns may undermine valid knowledge" | risks]
      else
        risks
      end

    risks =
      if calculate_dk_exploitation(text) > 0.3 do
        ["Expertise misdirection may distort competence assessment" | risks]
      else
        risks
      end

    risks =
      if calculate_illusion_level(text) > 0.4 do
        ["Pseudo-explanations may create false sense of understanding" | risks]
      else
        risks
      end

    if Enum.empty?(risks) do
      ["No significant metacognitive calibration risks detected"]
    else
      Enum.reverse(risks)
    end
  end

  defp generate_metacognitive_recommendations(text) do
    threat = calculate_overall_threat(text)

    recommendations = []

    recommendations =
      if calculate_confidence_manipulation(text) > 0.3 do
        ["Question certainty claims - look for supporting evidence" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_doubt_induction(text) > 0.3 do
        ["Validate corrections against your own knowledge before accepting" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_dk_exploitation(text) > 0.3 do
        ["Independently verify expertise claims and complexity assessments" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_reflection_barriers(text) > 0.3 do
        ["Take time for reflection despite pressure to act quickly" | recommendations]
      else
        recommendations
      end

    recommendations =
      if threat > 0.5 do
        ["Apply active metacognitive monitoring during content consumption" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Content shows normal metacognitive demands"]
    else
      Enum.reverse(recommendations)
    end
  end
end
