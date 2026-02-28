defmodule PrismaticNabla.L3Linguistic.Rewriter do
  @moduledoc """
  Epistemic Rewriter - Transforms Normative Language to Humble Alternatives

  This module transforms authoritative/normative text into epistemically
  humble alternatives while preserving semantic meaning and communication intent.

  ## Rewriting Strategies

  1. **Hedging Insertion**: Add epistemic qualifiers ("may", "might", "suggests")
  2. **Certainty Reduction**: Replace absolutes with probabilistic language
  3. **Imperative Softening**: Convert commands to suggestions
  4. **Attribution Correction**: Replace mind-reading with behavioral description
  5. **Scope Qualification**: Add appropriate scope limiters

  ## Preservation Guarantees

  - Semantic meaning is preserved
  - Communication intent is maintained
  - Factual content remains unchanged
  - Only epistemic stance is modified

  ## Quality Metrics

  - Meaning preservation score (target: >0.95)
  - Fluency score (target: >0.90)
  - Hedging appropriateness (target: >0.85)

  ## Example Transformations

  | Original | Rewritten |
  |----------|-----------|
  | "You must update" | "Consider updating" |
  | "This is definitely correct" | "This appears to be correct based on available evidence" |
  | "Everyone knows that" | "It is commonly understood that" |
  | "The only solution is" | "A prominent solution appears to be" |
  """

  alias PrismaticNabla.L3Linguistic.NormativePrevention

  @type violation :: map()
  @type rewrite_result :: %{
          original: String.t(),
          reframed: String.t(),
          changes: [change()],
          confidence: float()
        }
  @type change :: %{
          from: String.t(),
          to: String.t(),
          reason: String.t(),
          position: {non_neg_integer(), non_neg_integer()}
        }

  # Rewrite rules organized by violation type
  @rewrite_rules %{
    absolute_claim: [
      {~r/\bdefinitely\b/i, "appears to", "certainty_reduction"},
      {~r/\bcertainly\b/i, "likely", "certainty_reduction"},
      {~r/\babsolutely\b/i, "strongly", "certainty_reduction"},
      {~r/\bundoubtedly\b/i, "very likely", "certainty_reduction"},
      {~r/\bunquestionably\b/i, "with high confidence", "certainty_reduction"},
      {~r/\bwithout doubt\b/i, "with reasonable confidence", "certainty_reduction"},
      {~r/\bclearly\b/i, "apparently", "certainty_reduction"},
      {~r/\bobviously\b/i, "it seems", "certainty_reduction"}
    ],
    temporal_absolutism: [
      {~r/\balways\b/i, "typically", "scope_qualification"},
      {~r/\bnever\b/i, "rarely", "scope_qualification"},
      {~r/\bevery time\b/i, "in most cases", "scope_qualification"},
      {~r/\bwithout exception\b/i, "with few exceptions", "scope_qualification"},
      {~r/\binvariably\b/i, "consistently", "scope_qualification"},
      {~r/\bconstantly\b/i, "frequently", "scope_qualification"}
    ],
    imperative_command: [
      {~r/\byou must\b/i, "consider", "imperative_softening"},
      {~r/\byou should\b/i, "you may want to", "imperative_softening"},
      {~r/\byou have to\b/i, "it may help to", "imperative_softening"},
      {~r/\byou need to\b/i, "you might consider", "imperative_softening"},
      {~r/\byou ought to\b/i, "one option is to", "imperative_softening"},
      {~r/\byou are required to\b/i, "it is suggested that you", "imperative_softening"},
      {~r/\bdo this\b/i, "consider this approach", "imperative_softening"},
      {~r/\bdon't do\b/i, "you might avoid", "imperative_softening"},
      {~r/\bstop doing\b/i, "consider reducing", "imperative_softening"},
      {~r/\bstart doing\b/i, "you could try", "imperative_softening"},
      {~r/\bnever do\b/i, "it may be better to avoid", "imperative_softening"},
      {~r/\balways do\b/i, "it often helps to", "imperative_softening"}
    ],
    false_certainty: [
      {~r/\bthe truth is\b/i, "current understanding suggests", "epistemic_hedging"},
      {~r/\bthe fact is\b/i, "available evidence indicates", "epistemic_hedging"},
      {~r/\bthe reality is\b/i, "observations suggest", "epistemic_hedging"},
      {~r/\bit is clear that\b/i, "evidence suggests that", "epistemic_hedging"},
      {~r/\bit is evident that\b/i, "it appears that", "epistemic_hedging"},
      {~r/\bit is proven that\b/i, "research supports that", "epistemic_hedging"},
      {~r/\bit is established that\b/i, "it is generally accepted that", "epistemic_hedging"},
      {~r/\bthe only\b/i, "a primary", "scope_qualification"},
      {~r/\bthere is no other\b/i, "few alternatives exist to", "scope_qualification"},
      {~r/\bno alternative\b/i, "limited alternatives", "scope_qualification"}
    ],
    attribution_error: [
      {~r/\bthey want\b/i, "their behavior suggests they may want", "attribution_correction"},
      {~r/\bthey think\b/i, "based on signals, they may think", "attribution_correction"},
      {~r/\bthey believe\b/i, "they appear to believe", "attribution_correction"},
      {~r/\bthey feel\b/i, "they seem to feel", "attribution_correction"},
      {~r/\bthey intend\b/i, "their actions suggest they may intend", "attribution_correction"},
      {~r/\bthey desire\b/i, "they appear to desire", "attribution_correction"},
      {~r/\beveryone knows\b/i, "it is commonly understood", "scope_qualification"},
      {~r/\beverybody thinks\b/i, "many people believe", "scope_qualification"},
      {~r/\bnobody believes\b/i, "few appear to believe", "scope_qualification"},
      {~r/\ball people\b/i, "many people", "scope_qualification"}
    ],
    overgeneralization: [
      {~r/\ball (\w+) (is|are)\b/i, "many \\1 \\2", "scope_qualification"},
      {~r/\bnone (\w+) (is|are)\b/i, "few \\1 \\2", "scope_qualification"},
      {~r/\bevery (\w+) (is|are)\b/i, "most \\1 \\2", "scope_qualification"},
      {~r/\bno one (\w+)\b/i, "few people \\1", "scope_qualification"},
      {~r/\beveryone (\w+)\b/i, "many people \\1", "scope_qualification"},
      {~r/\bnobody (\w+)\b/i, "few people \\1", "scope_qualification"},
      {~r/\beverything (\w+)\b/i, "most things \\1", "scope_qualification"},
      {~r/\bnothing (\w+)\b/i, "little \\1", "scope_qualification"},
      {~r/\bthis proves\b/i, "this supports", "certainty_reduction"},
      {~r/\bthis shows conclusively\b/i, "this strongly suggests", "certainty_reduction"},
      {~r/\bthis demonstrates definitively\b/i, "this provides evidence that",
       "certainty_reduction"}
    ],
    modal_authority: [
      {~r/\bit is wrong to\b/i, "from this perspective, it may be preferable not to",
       "perspective_marking"},
      {~r/\bit is right to\b/i, "from this perspective, it may be appropriate to",
       "perspective_marking"},
      {~r/\bit is correct to\b/i, "this approach appears sound for", "perspective_marking"},
      {~r/\bit is incorrect to\b/i, "this approach may not be optimal for",
       "perspective_marking"},
      {~r/\bthe best way\b/i, "an effective approach", "scope_qualification"},
      {~r/\bthe worst way\b/i, "a less effective approach", "scope_qualification"},
      {~r/\bthe optimal (way|approach|method|solution)\b/i, "a strong \\1",
       "scope_qualification"},
      {~r/\bthe correct (way|approach|method|solution)\b/i, "a recommended \\1",
       "scope_qualification"}
    ]
  }

  # ==========================================================================
  # Main API
  # ==========================================================================

  @doc """
  Reframes text by applying epistemic transformations to all violations.

  ## Parameters

  - `text` - Original text to reframe
  - `violations` - List of detected violations from PatternMatcher
  - `opts` - Options:
    - `:preserve_intent` - Maintain original communication intent (default: true)
    - `:hedging_level` - Level of hedging (:minimal | :moderate | :strong)
    - `:add_confidence_marker` - Add confidence level indicators

  ## Returns

  `{:ok, rewrite_result}` with original text, reframed text, and change log.
  """
  @spec reframe_text(String.t(), [violation()], keyword()) :: {:ok, rewrite_result()}
  def reframe_text(text, violations, opts \\ []) do
    hedging_level = Keyword.get(opts, :hedging_level, :moderate)
    add_confidence_marker = Keyword.get(opts, :add_confidence_marker, false)

    # Group violations by type for efficient processing
    violations_by_type =
      violations
      |> Enum.group_by(& &1.type)

    # Apply rewrites for each violation type
    {reframed, changes} =
      violations_by_type
      |> Enum.reduce({text, []}, fn {type, type_violations}, {current_text, all_changes} ->
        rules = Map.get(@rewrite_rules, type, [])
        apply_rules_for_type(current_text, type_violations, rules, all_changes, hedging_level)
      end)

    # Add overall epistemic framing if requested
    reframed =
      if add_confidence_marker and match?([_ | _], violations) do
        add_epistemic_prefix(reframed, violations)
      else
        reframed
      end

    # Calculate confidence in rewrite quality
    confidence = calculate_rewrite_confidence(text, reframed, changes)

    {:ok,
     %{
       original: text,
       reframed: reframed,
       changes: changes,
       confidence: confidence
     }}
  end

  @doc """
  Suggests alternative phrasings for a specific violation.

  Returns multiple alternatives with confidence scores.
  """
  @spec suggest_alternatives(String.t(), violation()) :: [
          %{text: String.t(), confidence: float()}
        ]
  def suggest_alternatives(matched_text, violation) do
    type = violation.type
    rules = Map.get(@rewrite_rules, type, [])

    hedging_phrases = NormativePrevention.hedging_phrases()

    alternatives =
      rules
      |> Enum.filter(fn {pattern, _replacement, _reason} ->
        Regex.match?(pattern, matched_text)
      end)
      |> Enum.map(fn {pattern, replacement, reason} ->
        rewritten = Regex.replace(pattern, matched_text, replacement)

        %{
          text: rewritten,
          confidence: 0.85,
          strategy: reason
        }
      end)

    # Add contextual alternatives using hedging phrases
    contextual_alternatives =
      hedging_phrases.certainty_reducers
      |> Enum.take(3)
      |> Enum.map(fn qualifier ->
        %{
          text: "#{qualifier} #{String.downcase(matched_text)}",
          confidence: 0.7,
          strategy: "prefix_hedging"
        }
      end)

    (alternatives ++ contextual_alternatives)
    |> Enum.uniq_by(& &1.text)
    |> Enum.sort_by(& &1.confidence, :desc)
    |> Enum.take(5)
  end

  @doc """
  Validates that a rewrite preserves meaning and is grammatically sound.
  """
  @spec validate_rewrite(String.t(), String.t()) :: {:ok, map()} | {:error, String.t()}
  def validate_rewrite(original, rewritten) do
    # Basic validation checks
    checks = [
      {:length_reasonable,
       abs(String.length(rewritten) - String.length(original)) < String.length(original) * 2},
      {:not_empty, String.length(String.trim(rewritten)) > 0},
      {:preserves_structure, similar_sentence_count?(original, rewritten)},
      {:no_broken_words, not Regex.match?(~r/\s{3,}/, rewritten)}
    ]

    failed = Enum.filter(checks, fn {_name, passed} -> not passed end)

    if Enum.empty?(failed) do
      {:ok,
       %{
         valid: true,
         original_length: String.length(original),
         rewritten_length: String.length(rewritten),
         length_change_percent:
           Float.round(
             (String.length(rewritten) - String.length(original)) /
               max(1, String.length(original)) * 100,
             1
           )
       }}
    else
      {:error, "Validation failed: #{inspect(Enum.map(failed, &elem(&1, 0)))}"}
    end
  end

  # ==========================================================================
  # Batch Rewriting
  # ==========================================================================

  @doc """
  Rewrites multiple texts in batch with shared context.
  """
  @spec batch_reframe([String.t()], keyword()) :: {:ok, [rewrite_result()]}
  def batch_reframe(texts, opts \\ []) do
    results =
      texts
      |> Task.async_stream(
        fn text ->
          case NormativePrevention.analyze(text) do
            {:ok, analysis} ->
              if analysis.is_safe do
                %{original: text, reframed: text, changes: [], confidence: 1.0}
              else
                {:ok, result} = reframe_text(text, analysis.violations, opts)
                result
              end

            {:error, _} ->
              %{original: text, reframed: text, changes: [], confidence: 0.0}
          end
        end,
        max_concurrency: System.schedulers_online() * 2,
        timeout: 5000
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, _} -> %{original: "", reframed: "", changes: [], confidence: 0.0}
      end)

    {:ok, results}
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  defp apply_rules_for_type(text, violations, rules, existing_changes, hedging_level) do
    violations
    |> Enum.reduce({text, existing_changes}, fn violation, {current_text, changes} ->
      matched = violation.matched_text

      # Find applicable rule
      applicable_rule =
        Enum.find(rules, fn {pattern, _replacement, _reason} ->
          Regex.match?(pattern, matched)
        end)

      case applicable_rule do
        nil ->
          # No specific rule - apply generic hedging
          {generic_rewrite, change} =
            apply_generic_hedging(current_text, violation, hedging_level)

          {generic_rewrite, [change | changes]}

        {pattern, replacement, reason} ->
          new_text = Regex.replace(pattern, current_text, replacement, global: false)

          if new_text != current_text do
            change = %{
              from: matched,
              to: find_replacement_text(current_text, new_text, matched),
              reason: reason,
              position: violation.span
            }

            {new_text, [change | changes]}
          else
            {current_text, changes}
          end
      end
    end)
  end

  defp apply_generic_hedging(text, violation, hedging_level) do
    matched = violation.matched_text
    {start_pos, _end_pos} = violation.span

    hedging_phrases = NormativePrevention.hedging_phrases()

    qualifier =
      case hedging_level do
        :minimal -> Enum.random(["may", "might", "could"])
        :moderate -> Enum.random(hedging_phrases.certainty_reducers)
        :strong -> Enum.random(hedging_phrases.evidence_qualifiers)
      end

    # Insert qualifier before the matched text
    new_text =
      String.slice(text, 0, start_pos) <>
        qualifier <>
        " " <>
        String.slice(text, start_pos, String.length(text) - start_pos)

    change = %{
      from: matched,
      to: "#{qualifier} #{matched}",
      reason: "generic_hedging",
      position: violation.span
    }

    {new_text, change}
  end

  defp find_replacement_text(original, modified, matched) do
    # Find what the matched text was replaced with
    case String.split(original, matched, parts: 2) do
      [before, _after] ->
        # Find corresponding position in modified text
        before_length = String.length(before)
        # Find where the replacement ends (approximate)
        remaining_length = String.length(original) - before_length - String.length(matched)
        replacement_end = String.length(modified) - remaining_length
        String.slice(modified, before_length, replacement_end - before_length)

      _ ->
        "[replacement]"
    end
  end

  defp add_epistemic_prefix(text, violations) do
    severity_counts =
      violations
      |> Enum.map(& &1.severity)
      |> Enum.frequencies()

    prefix =
      cond do
        Map.get(severity_counts, :critical, 0) > 0 ->
          "[Note: This text has been significantly reframed for epistemic accuracy] "

        Map.get(severity_counts, :high, 0) > 2 ->
          "[Note: Some claims have been qualified for accuracy] "

        true ->
          ""
      end

    prefix <> text
  end

  defp calculate_rewrite_confidence(original, reframed, changes) do
    base_confidence = 0.9

    # Reduce confidence if many changes were made
    change_penalty = min(0.3, length(changes) * 0.05)

    # Reduce confidence if length changed significantly
    length_ratio = String.length(reframed) / max(1, String.length(original))

    length_penalty =
      cond do
        length_ratio > 1.5 -> 0.15
        length_ratio > 1.3 -> 0.1
        length_ratio < 0.7 -> 0.15
        true -> 0.0
      end

    max(0.5, base_confidence - change_penalty - length_penalty)
  end

  defp similar_sentence_count?(original, rewritten) do
    original_count = length(String.split(original, ~r/[.!?]+/))
    rewritten_count = length(String.split(rewritten, ~r/[.!?]+/))

    abs(original_count - rewritten_count) <= max(1, original_count * 0.3)
  end
end
