defmodule PrismaticOverride.RationalizationAnalyzer do
  @moduledoc """
  Analyzes rationalization structures to EXPOSE their logical and psychological flaws.

  This module deconstructs rationalizations to reveal:
  - Logical fallacies embedded in justification chains
  - Psychological defense mechanisms at work
  - Structural weaknesses that can be challenged
  - Entry points for ethical intervention

  ## Purpose

  The analyzer EXPOSES rationalizations, it does NOT generate them.
  Every analysis is designed to weaken rationalization structures,
  not strengthen them.

  ## Rationalization Patterns

  Common patterns detected:

  1. **Post-hoc Justification** - Constructing reasons after the fact
  2. **Necessity Framing** - "Had no other choice"
  3. **Lesser Evil Arguments** - "At least it wasn't X"
  4. **Ends-Justify-Means** - Outcome-based rationalization
  5. **Circular Reasoning** - Self-referential justification
  6. **Appeal to Authority** - "They said it was okay"
  7. **Appeal to Popularity** - "Everyone does it"
  8. **Slippery Slope Normalization** - Gradual boundary erosion
  """

  require Logger

  alias PrismaticOverride.Ethics

  @type analysis_result :: %{
          structure: structure_type(),
          logical_flaws: [logical_flaw()],
          psychological_mechanisms: [atom()],
          exposure_points: [exposure_point()],
          deconstruction: deconstruction(),
          confidence: float()
        }

  @type structure_type :: :chain | :circular | :tree | :network | :simple

  @type logical_flaw :: %{
          type: atom(),
          description: String.t(),
          location: String.t(),
          severity: PrismaticOverride.severity_level()
        }

  @type exposure_point :: %{
          weakness: String.t(),
          challenge_question: String.t(),
          intervention_approach: String.t()
        }

  @type deconstruction :: %{
          premises: [String.t()],
          conclusions: [String.t()],
          invalid_inferences: [String.t()],
          hidden_assumptions: [String.t()]
        }

  # Rationalization patterns with detection markers
  @rationalization_patterns %{
    post_hoc_justification: %{
      markers: [
        "looking back",
        "in retrospect",
        "the reason was",
        "because we needed to",
        "that's why we"
      ],
      flaws: [:constructed_after_fact, :reverse_causation],
      challenge: "Was this reasoning present before the decision?"
    },
    necessity_framing: %{
      markers: [
        "had no choice",
        "only option",
        "forced to",
        "no alternative",
        "backed into a corner",
        "necessary"
      ],
      flaws: [:false_dichotomy, :manufactured_constraint],
      challenge: "What alternatives were actually available?"
    },
    lesser_evil: %{
      markers: [
        "at least",
        "could have been worse",
        "better than",
        "lesser of",
        "compared to the alternative"
      ],
      flaws: [:relative_comparison_fallacy, :false_baseline],
      challenge: "Is 'less bad' the same as 'good'?"
    },
    ends_justify_means: %{
      markers: [
        "for the outcome",
        "worth it because",
        "results justify",
        "in service of",
        "to achieve"
      ],
      flaws: [:consequentialist_override, :means_blindness],
      challenge: "Are the means ethically acceptable regardless of outcome?"
    },
    circular_reasoning: %{
      markers: [
        "because it is",
        "that's just how",
        "it's obvious",
        "self-evident",
        "by definition"
      ],
      flaws: [:begging_the_question, :tautology],
      challenge: "What external evidence supports this claim?"
    },
    appeal_to_authority: %{
      markers: [
        "they said",
        "management approved",
        "experts agree",
        "leadership decided",
        "authorized by"
      ],
      flaws: [:authority_worship, :responsibility_delegation],
      challenge: "Does authority make something ethical?"
    },
    appeal_to_popularity: %{
      markers: [
        "everyone does",
        "common practice",
        "industry standard",
        "normal",
        "accepted"
      ],
      flaws: [:bandwagon_fallacy, :normalization_of_deviance],
      challenge: "Does prevalence make something right?"
    },
    slippery_slope_normalization: %{
      markers: [
        "small step",
        "just this once",
        "exception",
        "special case",
        "minor deviation"
      ],
      flaws: [:boundary_erosion, :incremental_compromise],
      challenge: "What prevents the next 'small step'?"
    }
  }

  @doc """
  Analyzes content to expose rationalization structures and their flaws.

  ## Parameters
  - `content` - Text or structured content containing rationalization
  - `opts` - Analysis options:
    - `:depth` - Analysis depth
    - `:patterns` - Specific patterns to check

  ## Returns
  Analysis exposing the rationalization structure and vulnerabilities.
  """
  @spec analyze(String.t() | map(), keyword()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze(content, opts \\ []) do
    with :ok <- Ethics.validate_detection_only_mode() do
      text = extract_text(content)
      depth = Keyword.get(opts, :depth, :standard)

      Logger.debug("[RationalizationAnalyzer] Analyzing content for rationalization patterns")

      # Detect patterns
      detected_patterns = detect_patterns(text, depth)

      # Analyze structure
      structure = analyze_structure(detected_patterns)

      # Extract logical flaws
      logical_flaws = extract_logical_flaws(detected_patterns)

      # Identify psychological mechanisms
      psych_mechanisms = identify_psychological_mechanisms(detected_patterns)

      # Generate exposure points
      exposure_points = generate_exposure_points(detected_patterns, logical_flaws)

      # Deconstruct the rationalization
      deconstruction = deconstruct_rationalization(text, detected_patterns)

      result = %{
        structure: structure,
        logical_flaws: logical_flaws,
        psychological_mechanisms: psych_mechanisms,
        exposure_points: exposure_points,
        deconstruction: deconstruction,
        detected_patterns: Enum.map(detected_patterns, & &1.type),
        confidence: calculate_confidence(detected_patterns),
        analysis_mode: :exposure_only,
        analyzed_at: DateTime.utc_now()
      }

      Logger.info(
        "[RationalizationAnalyzer] Found #{length(detected_patterns)} rationalization patterns"
      )

      {:ok, result}
    end
  end

  @doc """
  Returns all rationalization patterns with their markers.

  Exposed for transparency.
  """
  @spec list_patterns() :: map()
  def list_patterns, do: @rationalization_patterns

  @doc """
  Generates challenge questions for a specific rationalization pattern.
  """
  @spec challenge_questions(atom()) :: [String.t()]
  def challenge_questions(pattern_type) do
    case Map.get(@rationalization_patterns, pattern_type) do
      nil ->
        []

      config ->
        base_challenge = [config.challenge]

        additional =
          case pattern_type do
            :post_hoc_justification ->
              [
                "What was the actual reason at the time of decision?",
                "Can you document pre-decision reasoning?"
              ]

            :necessity_framing ->
              [
                "Who determined there was no alternative?",
                "What constraints were self-imposed?"
              ]

            :lesser_evil ->
              ["What is the absolute ethical standard here?", "Who suffers from the 'lesser' harm?"]

            :ends_justify_means ->
              [
                "Would you accept these means if applied to you?",
                "What are the long-term consequences of normalizing these means?"
              ]

            _ ->
              []
          end

        base_challenge ++ additional
    end
  end

  # Private functions

  defp extract_text(content) when is_binary(content), do: String.downcase(content)

  defp extract_text(content) when is_map(content) do
    [
      Map.get(content, :text, ""),
      Map.get(content, :justification, ""),
      Map.get(content, :reasoning, "")
    ]
    |> Enum.join(" ")
    |> String.downcase()
  end

  defp detect_patterns(text, depth) do
    @rationalization_patterns
    |> Enum.map(fn {type, config} ->
      matches = find_marker_matches(text, config.markers, depth)

      %{
        type: type,
        matches: matches,
        confidence: calculate_pattern_confidence(matches, depth),
        config: config
      }
    end)
    |> Enum.filter(&(&1.confidence > 0.2))
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  defp find_marker_matches(text, markers, depth) do
    markers
    |> Enum.flat_map(fn marker ->
      marker_lower = String.downcase(marker)

      cond do
        String.contains?(text, marker_lower) ->
          [%{marker: marker, match_type: :exact, weight: 1.0}]

        depth == :deep and partial_match?(text, marker_lower) ->
          [%{marker: marker, match_type: :partial, weight: 0.5}]

        true ->
          []
      end
    end)
  end

  defp partial_match?(text, marker) do
    words = String.split(marker)
    significant_words = Enum.reject(words, &(&1 in ["the", "a", "to", "of", "it", "is"]))

    if length(significant_words) > 0 do
      matches = Enum.count(significant_words, &String.contains?(text, &1))
      matches / length(significant_words) >= 0.5
    else
      false
    end
  end

  defp calculate_pattern_confidence(matches, depth) do
    if Enum.empty?(matches) do
      0.0
    else
      base = Enum.sum(Enum.map(matches, & &1.weight)) / max(length(matches), 1)
      multiplier = if depth == :deep, do: 1.1, else: 1.0
      min(base * multiplier, 1.0)
    end
  end

  defp analyze_structure(patterns) do
    count = length(patterns)

    cond do
      count == 0 -> :simple
      count == 1 -> :simple
      has_circular?(patterns) -> :circular
      count >= 3 and has_connections?(patterns) -> :network
      count >= 2 -> :chain
      true -> :simple
    end
  end

  defp has_circular?(patterns) do
    # Check for patterns that reference each other
    types = Enum.map(patterns, & &1.type)
    :circular_reasoning in types
  end

  defp has_connections?(patterns) do
    # Check if multiple patterns reinforce each other
    length(patterns) >= 3
  end

  defp extract_logical_flaws(patterns) do
    patterns
    |> Enum.flat_map(fn pattern ->
      pattern.config.flaws
      |> Enum.map(fn flaw_type ->
        %{
          type: flaw_type,
          description: describe_flaw(flaw_type),
          location: "Pattern: #{pattern.type}",
          severity: flaw_severity(flaw_type)
        }
      end)
    end)
    |> Enum.uniq_by(& &1.type)
  end

  defp describe_flaw(:constructed_after_fact),
    do: "Reasoning was constructed after the decision was made"

  defp describe_flaw(:reverse_causation), do: "Cause and effect are reversed in the justification"
  defp describe_flaw(:false_dichotomy), do: "Presents only two options when more exist"
  defp describe_flaw(:manufactured_constraint), do: "Constraints are self-imposed or exaggerated"

  defp describe_flaw(:relative_comparison_fallacy),
    do: "Compares to worse cases rather than ethical standards"

  defp describe_flaw(:false_baseline), do: "Uses an inappropriate reference point"

  defp describe_flaw(:consequentialist_override),
    do: "Outcomes used to override ethical process"

  defp describe_flaw(:means_blindness), do: "Ignores ethical problems with methods used"
  defp describe_flaw(:begging_the_question), do: "Assumes the conclusion in the premise"
  defp describe_flaw(:tautology), do: "Statement is true by definition, not evidence"
  defp describe_flaw(:authority_worship), do: "Authority confused with ethical correctness"

  defp describe_flaw(:responsibility_delegation),
    do: "Attempts to transfer moral responsibility"

  defp describe_flaw(:bandwagon_fallacy), do: "Popularity confused with correctness"
  defp describe_flaw(:normalization_of_deviance), do: "Deviance treated as acceptable norm"
  defp describe_flaw(:boundary_erosion), do: "Ethical boundaries gradually compromised"
  defp describe_flaw(:incremental_compromise), do: "Small compromises accumulate into large ones"
  defp describe_flaw(type), do: "Logical flaw: #{type}"

  defp flaw_severity(flaw) when flaw in [:means_blindness, :boundary_erosion], do: :high

  defp flaw_severity(flaw) when flaw in [:normalization_of_deviance, :authority_worship],
    do: :moderate

  defp flaw_severity(_), do: :low

  defp identify_psychological_mechanisms(patterns) do
    patterns
    |> Enum.flat_map(fn pattern ->
      case pattern.type do
        :post_hoc_justification -> [:cognitive_dissonance_reduction]
        :necessity_framing -> [:external_locus_of_control, :learned_helplessness]
        :lesser_evil -> [:moral_licensing]
        :ends_justify_means -> [:utilitarian_override]
        :circular_reasoning -> [:confirmation_bias]
        :appeal_to_authority -> [:obedience_to_authority]
        :appeal_to_popularity -> [:conformity_pressure]
        :slippery_slope_normalization -> [:habituation, :desensitization]
        _ -> []
      end
    end)
    |> Enum.uniq()
  end

  defp generate_exposure_points(patterns, flaws) do
    pattern_exposures =
      patterns
      |> Enum.map(fn pattern ->
        %{
          weakness: "Relies on #{pattern.type} pattern",
          challenge_question: pattern.config.challenge,
          intervention_approach: "Question the #{pattern.type} assumption directly"
        }
      end)

    flaw_exposures =
      flaws
      |> Enum.take(3)
      |> Enum.map(fn flaw ->
        %{
          weakness: flaw.description,
          challenge_question: "Can you address the #{flaw.type} in your reasoning?",
          intervention_approach: "Highlight the logical flaw and request correction"
        }
      end)

    pattern_exposures ++ flaw_exposures
  end

  defp deconstruct_rationalization(text, patterns) do
    sentences = String.split(text, ~r/[.!?]/, trim: true)

    premises =
      sentences
      |> Enum.filter(&String.contains?(&1, "because"))
      |> Enum.map(&String.trim/1)

    conclusions =
      sentences
      |> Enum.filter(&(String.contains?(&1, "therefore") or String.contains?(&1, "so we")))
      |> Enum.map(&String.trim/1)

    invalid_inferences =
      patterns
      |> Enum.map(fn p -> "#{p.type}: #{p.config.flaws |> Enum.join(", ")}" end)

    hidden_assumptions =
      patterns
      |> Enum.flat_map(fn pattern ->
        case pattern.type do
          :necessity_framing -> ["Assumption: alternatives were impossible"]
          :appeal_to_authority -> ["Assumption: authority equals ethical correctness"]
          :appeal_to_popularity -> ["Assumption: common practice is acceptable practice"]
          :lesser_evil -> ["Assumption: relative comparison is valid ethical reasoning"]
          _ -> []
        end
      end)
      |> Enum.uniq()

    %{
      premises: premises,
      conclusions: conclusions,
      invalid_inferences: invalid_inferences,
      hidden_assumptions: hidden_assumptions
    }
  end

  defp calculate_confidence(patterns) do
    if Enum.empty?(patterns) do
      0.0
    else
      patterns
      |> Enum.map(& &1.confidence)
      |> Enum.sum()
      |> Kernel./(length(patterns))
      |> Float.round(3)
    end
  end
end
