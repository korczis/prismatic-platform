defmodule Sparkline.Quality.CoherenceValidator do
  @moduledoc """
  Validates internal coherence of Sparkline analysis outputs.

  Ensures that different parts of an analysis result do NOT contradict each other:
  - Platform scores align with qualitative reasoning
  - Decision brief limitations are justified by thresholds
  - Emoji assessments match actual emoji signals
  - Confidence labels match numeric confidence bands

  This module prevents confusing or contradictory user experiences by
  validating semantic consistency across all output dimensions.
  """

  @doc """
  Validates coherence of a complete analysis result.

  Returns {:ok, analysis_result} if coherent, or {:error, contradictions} if issues found.
  """
  def validate_coherence(analysis_result) do
    contradictions = []

    contradictions =
      contradictions
      |> check_platform_score_reasoning_alignment(analysis_result)
      |> check_limitation_threshold_justification(analysis_result)
      |> check_emoji_signal_alignment(analysis_result)
      |> check_confidence_band_coherence(analysis_result)
      |> check_platform_optimization_contradiction(analysis_result)
      |> check_platform_edits_threshold_contradiction(analysis_result)
      |> check_algorithmic_lens_coherence(analysis_result)

    case contradictions do
      [] ->
        {:ok, analysis_result}

      issues ->
        # Convert contradictions to list of error strings
        error_messages =
          Enum.map(issues, fn issue ->
            rule = issue[:rule] || ""
            rule_prefix = if rule != "", do: "RULE #{rule}: ", else: ""
            platform = if issue[:platform], do: " (#{issue[:platform]})", else: ""

            "#{rule_prefix}#{issue[:issue]}#{platform}"
          end)

        {:error, error_messages}
    end
  end

  # RULE 1: Platform scores must align with reasoning language
  defp check_platform_score_reasoning_alignment(contradictions, analysis_result) do
    platform_analyses = get_in(analysis_result, [:platform_gates, :platform_analyses]) || %{}

    Enum.reduce(platform_analyses, contradictions, fn {platform, analysis}, acc ->
      score = Map.get(analysis, :total_score, 0.0)
      reasoning = analysis[:reasoning] || ""

      cond do
        # High score (>= 0.7) but negative reasoning
        score >= 0.7 and contains_negative_language?(reasoning) ->
          [
            %{
              type: :score_reasoning_mismatch,
              platform: platform,
              score: score,
              reasoning: reasoning,
              issue: "High score (#{score}) but reasoning contains negative language"
            }
            | acc
          ]

        # Low score (< 0.35) but positive reasoning
        score < 0.35 and contains_positive_language?(reasoning) ->
          [
            %{
              type: :score_reasoning_mismatch,
              platform: platform,
              score: score,
              reasoning: reasoning,
              issue: "Low score (#{score}) but reasoning contains positive language"
            }
            | acc
          ]

        true ->
          acc
      end
    end)
  end

  # RULE 2: Decision brief limitations must reference specific thresholds
  defp check_limitation_threshold_justification(contradictions, analysis_result) do
    limitations = get_in(analysis_result, [:decision_brief, :limitations]) || []

    Enum.reduce(limitations, contradictions, fn limitation, acc ->
      if is_unjustified_limitation?(limitation) do
        [
          %{
            type: :unjustified_limitation,
            limitation: limitation,
            issue: "Limitation lacks threshold justification"
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  # RULE 3: Emoji assessments must match emoji signal data
  defp check_emoji_signal_alignment(contradictions, analysis_result) do
    emoji_signal = get_in(analysis_result, [:emoji_signal]) || %{}
    emoji_reasoning = get_reasoning_about_emojis(analysis_result)

    actual_emoji_count = Enum.count(emoji_signal[:emojis] || [])

    cond do
      # Claims emojis present but none detected
      actual_emoji_count == 0 and mentions_emojis_positively?(emoji_reasoning) ->
        [
          %{
            type: :emoji_signal_mismatch,
            actual_count: actual_emoji_count,
            reasoning: emoji_reasoning,
            issue: "Claims emojis enhance content but no emojis detected"
          }
          | contradictions
        ]

      # Claims no emojis but emojis present
      actual_emoji_count > 0 and mentions_lack_of_emojis?(emoji_reasoning) ->
        [
          %{
            type: :emoji_signal_mismatch,
            actual_count: actual_emoji_count,
            reasoning: emoji_reasoning,
            issue: "Claims lack of emojis but #{actual_emoji_count} emojis detected"
          }
          | contradictions
        ]

      true ->
        contradictions
    end
  end

  # RULE 4: Confidence labels must match numeric confidence bands
  defp check_confidence_band_coherence(contradictions, analysis_result) do
    confidence_score = Map.get(analysis_result, :confidence_score, 0.0)

    # Check various places where confidence might be described
    confidence_descriptions = extract_confidence_descriptions(analysis_result)

    Enum.reduce(confidence_descriptions, contradictions, fn description, acc ->
      expected_band = get_confidence_band(confidence_score)

      if confidence_description_conflicts?(description, expected_band) do
        [
          %{
            type: :confidence_band_mismatch,
            numeric_confidence: confidence_score,
            expected_band: expected_band,
            actual_description: description,
            issue: "Confidence description doesn't match numeric confidence"
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  # RULE 5: Platform cannot be both "optimized" and "poor/weak fit"
  defp check_platform_optimization_contradiction(contradictions, analysis_result) do
    platform_analyses = get_in(analysis_result, [:platform_gates, :platform_analyses]) || %{}
    decision_brief = get_in(analysis_result, [:decision_brief]) || %{}

    Enum.reduce(platform_analyses, contradictions, fn {platform, analysis}, acc ->
      reasoning = analysis[:reasoning] || ""
      limitations = decision_brief[:limitations] || []

      is_optimized =
        String.contains?(reasoning, "optimized") or
          String.contains?(reasoning, "excellent fit") or
          String.contains?(reasoning, "perfect for")

      is_poor_fit =
        Enum.any?(limitations, fn limitation ->
          String.contains?(limitation, "Poor fit for #{platform}") or
            String.contains?(limitation, "Weak fit for #{platform}")
        end)

      if is_optimized and is_poor_fit do
        [
          %{
            type: :optimization_contradiction,
            platform: platform,
            reasoning: reasoning,
            limitations: Enum.filter(limitations, &String.contains?(&1, platform)),
            issue: "Platform described as both optimized and poor fit"
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  # RULE 6: Platform edits must align with platform reasoning
  # If reasoning says "Reasonable fit" or "Optimized for", platform_specific_edits must NOT contain "Consider different platform"
  defp check_platform_edits_threshold_contradiction(contradictions, analysis_result) do
    platform_analyses = get_in(analysis_result, [:platform_gates, :platform_analyses]) || %{}
    platform_gates = get_in(analysis_result, [:platform_gates]) || %{}

    Enum.reduce(platform_analyses, contradictions, fn {platform, analysis}, acc ->
      reasoning = analysis[:reasoning] || ""
      platform_edits = get_in(platform_gates, [:platform_specific_edits, platform]) || []

      has_positive_reasoning =
        String.contains?(reasoning, "Reasonable fit") or
          String.contains?(reasoning, "Optimized for") or
          String.contains?(reasoning, "excellent fit")

      has_low_compatibility_edit =
        Enum.any?(platform_edits, fn edit ->
          String.contains?(edit, "Consider different platform - low compatibility score")
        end)

      if has_positive_reasoning and has_low_compatibility_edit do
        [
          %{
            type: :platform_edits_threshold_contradiction,
            platform: platform,
            reasoning: reasoning,
            contradictory_edit: "Consider different platform - low compatibility score",
            issue: "Platform reasoning indicates good fit but edits suggest switching platforms"
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  # RULE 7: Algorithmic lens coherence
  defp check_algorithmic_lens_coherence(contradictions, analysis_result) do
    algorithmic_lens = get_in(analysis_result, [:platform_algorithm_lens]) || %{}

    contradictions
    |> check_rule_7a_no_override_do_not_post(analysis_result, algorithmic_lens)
    |> check_rule_7b_high_divergence_disclaimer(algorithmic_lens)
    |> check_rule_7c_explainable_factors(algorithmic_lens)
    |> check_rule_7d_threshold_references(algorithmic_lens)
    |> check_rule_7e_reach_platform_alignment(analysis_result, algorithmic_lens)
  end

  # RULE 7A: Lens must not override "Do not post" verdicts
  # If verdict = "Do not post", NO platform in platform_lens should have risk = :low
  defp check_rule_7a_no_override_do_not_post(contradictions, analysis_result, algorithmic_lens) do
    # Check both possible verdict locations
    verdict =
      get_in(analysis_result, [:verdict]) ||
        get_in(analysis_result, [:decision_brief, :verdict]) || ""

    platform_lens = Map.get(algorithmic_lens, :platform_lens, %{})

    if String.downcase(verdict) == "do not post" do
      violating_platforms =
        Enum.filter(platform_lens, fn {_platform, lens_data} ->
          Map.get(lens_data, :risk) == :low
        end)

      Enum.reduce(violating_platforms, contradictions, fn {platform, lens_data}, acc ->
        [
          %{
            type: :algorithmic_lens_coherence,
            rule: "7A",
            platform: platform,
            issue: "Do not post verdict conflicts with low risk recommendation",
            expected: "No :low risk platforms when verdict is 'Do not post'",
            actual: "Platform #{platform} has risk: #{inspect(lens_data[:risk])}"
          }
          | acc
        ]
      end)
    else
      contradictions
    end
  end

  # RULE 7B: High divergence must have explicit disclaimer
  # If divergence_band = :high, disclaimer must contain warning language
  defp check_rule_7b_high_divergence_disclaimer(contradictions, algorithmic_lens) do
    summary = Map.get(algorithmic_lens, :summary, %{})
    divergence_band = Map.get(summary, :divergence_band)
    disclaimer = summary[:disclaimer] || ""

    if divergence_band == :high do
      required_phrases = [
        "high divergence",
        "divergence detected",
        "critical review"
      ]

      has_warning =
        Enum.any?(required_phrases, fn phrase ->
          String.contains?(String.downcase(disclaimer), phrase)
        end)

      if not has_warning do
        [
          %{
            type: :algorithmic_lens_coherence,
            rule: "7B",
            issue: "High divergence lacks explicit warning disclaimer",
            expected:
              "Disclaimer must contain: 'significant disagreement', 'epistemic uncertainty', or 'proceed with caution'",
            actual: "Disclaimer: #{disclaimer}"
          }
          | contradictions
        ]
      else
        contradictions
      end
    else
      contradictions
    end
  end

  # RULE 7C: Algorithm factors must be explainable
  # Every algorithm_factor must have non-empty type, reason, and strength 0.0-1.0
  defp check_rule_7c_explainable_factors(contradictions, algorithmic_lens) do
    platform_lens = Map.get(algorithmic_lens, :platform_lens, %{})

    # Collect all algorithm factors from all platforms
    all_factors =
      Enum.flat_map(platform_lens, fn {_platform, lens_data} ->
        lens_data[:algorithm_factors] || []
      end)

    Enum.reduce(all_factors, contradictions, fn factor, acc ->
      type = factor[:type] || ""
      reason = factor[:reason] || ""
      strength = Map.get(factor, :strength)

      issues = []

      issues =
        if String.trim(type) == "" do
          ["missing type" | issues]
        else
          issues
        end

      issues =
        if String.trim(reason) == "" do
          ["missing reason" | issues]
        else
          # Check for generic/unexplained factors
          if String.contains?(String.downcase(reason), "engagement") and
               String.length(reason) < 20 do
            ["generic 'engagement' without specific reasoning" | issues]
          else
            issues
          end
        end

      issues =
        cond do
          is_nil(strength) ->
            ["missing strength" | issues]

          not is_number(strength) ->
            ["strength must be a number" | issues]

          strength < 0.0 or strength > 1.0 ->
            ["strength #{strength} outside 0.0-1.0 range" | issues]

          true ->
            issues
        end

      if issues != [] do
        [
          %{
            type: :algorithmic_lens_coherence,
            rule: "7C",
            issue: "Algorithm factor not properly explainable",
            expected: "Non-empty type, reason, and strength 0.0-1.0",
            actual: "Factor has: #{Enum.join(issues, ", ")}"
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  # RULE 7D: Epistemic conflicts must reference thresholds
  # All epistemic_conflicts must include specific threshold values
  defp check_rule_7d_threshold_references(contradictions, algorithmic_lens) do
    platform_lens = Map.get(algorithmic_lens, :platform_lens, %{})

    # Collect all epistemic conflicts from all platforms
    all_conflicts =
      Enum.flat_map(platform_lens, fn {_platform, lens_data} ->
        lens_data[:epistemic_conflicts] || []
      end)

    Enum.reduce(all_conflicts, contradictions, fn conflict, acc ->
      # Conflicts can be either strings or maps with threshold/current fields
      has_threshold_reference =
        cond do
          is_map(conflict) ->
            # Check if map has threshold and current fields with numeric values
            threshold = conflict[:threshold] || ""
            current = conflict[:current] || ""

            # Check if both contain numeric references
            has_numeric?(threshold) and has_numeric?(current)

          is_binary(conflict) ->
            # Legacy string format - check for numeric patterns
            threshold_patterns = [
              # Any decimal number
              ~r/\d+\.\d+/,
              # Confidence with number
              ~r/confidence.*\d/,
              # Threshold with number
              ~r/threshold.*\d/,
              # Below with number
              ~r/below.*\d/,
              # Above with number
              ~r/above.*\d/,
              # Less than with number
              ~r/<.*\d/,
              # Greater than with number
              ~r/>.*\d/
            ]

            Enum.any?(threshold_patterns, fn pattern ->
              Regex.match?(pattern, conflict)
            end)

          true ->
            false
        end

      if not has_threshold_reference do
        conflict_str = if is_map(conflict), do: inspect(conflict), else: conflict

        [
          %{
            type: :algorithmic_lens_coherence,
            rule: "7D",
            issue: "Epistemic conflict lacks specific threshold reference",
            expected:
              "Must include specific threshold values (e.g., 'confidence 0.XX < threshold 0.YY')",
            actual: "Conflict: #{conflict_str}"
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  # RULE 7E: Reach scores must align with platform gates
  # If platform_gates has platform_score < 0.35, algorithmic reach_score should be < 0.7
  defp check_rule_7e_reach_platform_alignment(contradictions, analysis_result, algorithmic_lens) do
    # Check platform_scores from platform_gates structure
    platform_scores = get_in(analysis_result, [:platform_gates, :platform_scores]) || %{}
    platform_lens = Map.get(algorithmic_lens, :platform_lens, %{})

    Enum.reduce(platform_scores, contradictions, fn {platform, platform_score}, acc ->
      reach_score = get_in(platform_lens, [platform, :reach_score]) || 0.0

      if platform_score < 0.35 and reach_score >= 0.7 do
        [
          %{
            type: :algorithmic_lens_coherence,
            rule: "7E",
            platform: platform,
            issue: "Reach score contradicts low platform compatibility",
            expected: "Reach score < 0.7 when platform score < 0.35",
            actual: "Platform score: #{platform_score}, Reach score: #{reach_score}"
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  # Helper functions for language detection
  defp contains_negative_language?(text) do
    negative_phrases = [
      "poor fit",
      "weak fit",
      "not suitable",
      "inadequate",
      "lacks",
      "missing",
      "insufficient",
      "too brief",
      "too long",
      "problematic",
      "challenging",
      "difficult"
    ]

    Enum.any?(negative_phrases, &String.contains?(String.downcase(text), &1))
  end

  defp contains_positive_language?(text) do
    positive_phrases = [
      "excellent fit",
      "great for",
      "perfect",
      "optimized",
      "ideal",
      "strong",
      "effective",
      "suitable",
      "good match"
    ]

    Enum.any?(positive_phrases, &String.contains?(String.downcase(text), &1))
  end

  defp is_unjustified_limitation?(limitation) do
    justification_patterns = [
      ~r/score.*below.*\d+\.\d+/,
      ~r/under.*\d+.*characters?/,
      ~r/less than.*\d+/,
      ~r/below.*\d+/,
      ~r/above.*\d+/,
      ~r/over.*\d+/,
      # "60 words", "100 words"
      ~r/\d+.*words?/,
      # "150 characters"
      ~r/\d+.*characters?/,
      ~r/below.*threshold/,
      ~r/\d+%/,
      ~r/0\.\d+/,
      # New patterns for coherence fix validations
      # "0 signals, need 3"
      ~r/\d+\s+signals,\s+need\s+\d+/,
      # "3 words, need 40"
      ~r/\d+\s+words,\s+need\s+\d+/,
      # "confidence 0.22 < 0.4"
      ~r/confidence\s+\d+\.\d+\s*<\s*\d+\.\d+/,
      # "1 warnings detected"
      ~r/\d+\s+warnings\s+detected/,
      # "1 warnings, confidence..."
      ~r/\d+\s+warnings,\s+confidence/,
      # Language discipline patterns
      # "score 0.25 < 0.35 threshold"
      ~r/score\s+\d+\.\d+\s*<\s*\d+\.\d+\s+threshold/,
      # "below Instagram threshold"
      ~r/below\s+\w+\s+threshold/,
      # "for linkedin (score 0.3 < 0.35 threshold)"
      ~r/for\s+\w+\s+\(score\s+\d+\.\d+\s*<\s*\d+\.\d+\s+threshold\)/
    ]

    not Enum.any?(justification_patterns, &Regex.match?(&1, limitation))
  end

  defp mentions_emojis_positively?(reasoning) do
    reasoning_lower = String.downcase(reasoning)

    # Look for specific positive emoji phrases
    positive_emoji_phrases = [
      "excellent use of emojis",
      "emojis enhance",
      "good emoji usage",
      "emojis add",
      "effective emoji",
      "engaging emojis"
    ]

    # Must contain a specific positive emoji phrase AND positive language
    Enum.any?(positive_emoji_phrases, &String.contains?(reasoning_lower, &1)) and
      contains_positive_language?(reasoning)
  end

  defp mentions_lack_of_emojis?(reasoning) do
    patterns = [
      "no emojis",
      "lacks emojis",
      "without emojis",
      "missing emojis",
      "add emojis"
    ]

    Enum.any?(patterns, &String.contains?(String.downcase(reasoning), &1))
  end

  defp get_reasoning_about_emojis(analysis_result) do
    # Collect all reasoning text that might mention emojis
    platform_analyses = get_in(analysis_result, [:platform_gates, :platform_analyses]) || %{}
    decision_brief = get_in(analysis_result, [:decision_brief, :summary]) || ""
    epistemic_evidence = get_in(analysis_result, [:epistemic, :evidence]) || []

    all_text =
      [decision_brief] ++
        (platform_analyses |> Map.values() |> Enum.map(&(&1[:reasoning] || ""))) ++
        (epistemic_evidence |> Enum.map(&(&1[:reason] || "")))

    all_text
    |> Enum.join(" ")
    |> String.downcase()
  end

  defp extract_confidence_descriptions(analysis_result) do
    # Extract confidence-related descriptions from various parts of the analysis
    decision_brief = get_in(analysis_result, [:decision_brief, :summary]) || ""
    epistemic_evidence = get_in(analysis_result, [:epistemic, :evidence]) || []

    confidence_mentions = []

    # Look for confidence descriptions in decision brief
    confidence_mentions =
      if String.contains?(decision_brief, "confidence") do
        [decision_brief | confidence_mentions]
      else
        confidence_mentions
      end

    # Look for confidence descriptions in epistemic evidence
    confidence_evidence =
      Enum.filter(epistemic_evidence, fn evidence ->
        reason = evidence[:reason] || ""

        String.contains?(reason, "confidence") or
          String.contains?(reason, "certain") or
          String.contains?(reason, "uncertain")
      end)

    confidence_mentions ++ Enum.map(confidence_evidence, &(&1[:reason] || ""))
  end

  defp get_confidence_band(score) when score >= 0.8, do: :high
  defp get_confidence_band(score) when score >= 0.6, do: :medium
  defp get_confidence_band(score) when score >= 0.4, do: :moderate
  defp get_confidence_band(_score), do: :low

  defp confidence_description_conflicts?(description, expected_band) do
    description_lower = String.downcase(description)

    case expected_band do
      :high ->
        String.contains?(description_lower, "low confidence") or
          String.contains?(description_lower, "uncertain") or
          String.contains?(description_lower, "not confident")

      :low ->
        String.contains?(description_lower, "high confidence") or
          String.contains?(description_lower, "very confident") or
          String.contains?(description_lower, "certain")

      # Medium and moderate bands are more flexible
      _ ->
        false
    end
  end

  # Helper function to check if a string contains numeric values
  defp has_numeric?(text) when is_binary(text) do
    Regex.match?(~r/\d+\.?\d*/, text)
  end

  defp has_numeric?(_), do: false
end
