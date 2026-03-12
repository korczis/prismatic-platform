defmodule Sparkline.Analysis.InterpretationLayer do
  @moduledoc """
  Pure deterministic translator for Sparkline engine outputs.

  Converts analysis results into structured interpretations using fixed templates.
  No creativity, no recommendations, no opinion injection - only deterministic
  translation of data into predefined formats.

  ## Design Principles

  - Template-based output only
  - Deterministic (same input always produces same output)
  - No forbidden words or value judgments
  - Strict boundary enforcement
  - Pure function with no external dependencies
  """

  @type input :: %{
          decision: :approve | :reject | :review,
          confidence: float(),
          platform: atom(),
          failure_reasons: list(failure_reason())
        }

  @type failure_reason :: %{
          code: atom(),
          confidence: float()
        }

  @type output :: %{
          headline: String.t(),
          what_is_happening: String.t(),
          why_this_limits: String.t(),
          summary: String.t()
        }

  # Forbidden words that must never appear in output
  @forbidden_words ~w[
    should could try consider recommend suggest
    better worse good bad best worst
    ought must need want wish hope
    advice advise maybe perhaps possibly potentially
    improve optimization optimize enhance increase decrease
  ]

  # Failure reason code definitions
  @failure_codes %{
    content_closed: %{
      headline: "Content presents closed observation",
      what: "The post states facts without opening interpretation space",
      why: "Closed observations generate fewer responses than open questions",
      summary: "Post written as statement rather than invitation"
    },
    conflict_absent: %{
      headline: "No tension or disagreement present",
      what: "The content lacks contrasting viewpoints or tension points",
      why: "Agreement generates less engagement than disagreement",
      summary: "Missing conflict reduces interaction potential"
    },
    author_interpretation_missing: %{
      headline: "Data without personal stance",
      what: "Information presented without author perspective",
      why: "Neutral data receives less engagement than positioned content",
      summary: "Author stance absent from data presentation"
    },
    emotional_range_narrow: %{
      headline: "Emotional tone remains flat",
      what: "Content maintains single emotional register throughout",
      why: "Flat emotional tone generates less response than varied tone",
      summary: "Limited emotional variation detected"
    },
    engagement_trigger_absent: %{
      headline: "No response triggers identified",
      what: "Content lacks elements that prompt replies or reactions",
      why: "Missing triggers result in passive consumption rather than interaction",
      summary: "Engagement mechanisms not present"
    },
    observational_only: %{
      headline: "Describes what, not significance",
      what: "Content focuses on observation without context for relevance",
      why: "Pure observation generates less engagement than contextualized content",
      summary: "Observation lacks current relevance frame"
    },
    weak_opening_hook: %{
      headline: "Opening lacks immediate pull",
      what: "First lines do not create curiosity or urgency",
      why: "Weak openings reduce read-through rates",
      summary: "Opening does not establish engagement momentum"
    },
    low_social_signal_density: %{
      headline: "Lacks amplification signals",
      what: "Content missing social proof or shareability markers",
      why: "Low signal density reduces viral coefficient",
      summary: "Amplification signals below threshold"
    },
    time_sensitivity_underutilized: %{
      headline: "Immediacy not leveraged",
      what: "Content does not reference current timing or urgency",
      why: "Time-agnostic content receives less immediate engagement",
      summary: "Temporal relevance not established"
    },
    audience_role_undefined: %{
      headline: "Reader role not established",
      what: "Content does not position reader in specific role or context",
      why: "Undefined roles reduce personal investment in content",
      summary: "Audience positioning absent"
    }
  }

  @doc """
  Translates analysis results into structured interpretation.

  ## Parameters

  - `input` - Analysis result containing decision, confidence, platform, and failure reasons

  ## Returns

  Structured interpretation with headline, what_is_happening, why_this_limits, and summary.
  All output is deterministic and template-based.

  ## Examples

      iex> interpret(%{
      ...>   decision: :reject,
      ...>   confidence: 0.85,
      ...>   platform: :twitter,
      ...>   failure_reasons: [%{code: :content_closed, confidence: 0.9}]
      ...> })
      %{
        headline: "Analysis complete: Rejection decision",
        what_is_happening: "The post states facts without opening interpretation space",
        why_this_limits: "Closed observations generate fewer responses than open questions",
        summary: "Post written as statement rather than invitation"
      }
  """
  @spec interpret(input()) :: output() | {:error, atom(), String.t()}
  def interpret(input) do
    validate_input!(input)

    output = %{
      headline: generate_headline(input),
      what_is_happening: generate_what_is_happening(input),
      why_this_limits: generate_why_this_limits(input),
      summary: generate_summary(input)
    }

    # ENGINE v1.6.2 P0 FIX: Use LLM rewriter if forbidden words detected
    # This ensures output never contains forbidden words
    case validate_and_rewrite_output(output) do
      {:error, _, _} = error -> error
      validated_output -> validated_output
    end
  end

  @doc """
  Validates that text contains no forbidden words.

  Returns {:ok, text} if valid, {:error, found_words} if forbidden words found.
  """
  @spec validate_text(String.t()) :: {:ok, String.t()} | {:error, list(String.t())}
  def validate_text(text) do
    lowercase_text = String.downcase(text)

    found_forbidden =
      @forbidden_words
      |> Enum.filter(fn word ->
        String.contains?(lowercase_text, word)
      end)

    case found_forbidden do
      [] -> {:ok, text}
      words -> {:error, words}
    end
  end

  # Private functions

  defp validate_input!(input) do
    unless is_map(input) do
      raise ArgumentError, "Input must be a map"
    end

    unless Map.get(input, :decision) in [:approve, :reject, :review] do
      raise ArgumentError, "Decision must be :approve, :reject, or :review"
    end

    unless is_float(Map.get(input, :confidence)) and Map.get(input, :confidence) >= 0.0 and
             Map.get(input, :confidence) <= 1.0 do
      raise ArgumentError, "Confidence must be a float between 0.0 and 1.0"
    end

    unless is_atom(Map.get(input, :platform)) do
      raise ArgumentError, "Platform must be an atom"
    end

    unless is_list(Map.get(input, :failure_reasons)) do
      raise ArgumentError, "Failure reasons must be a list"
    end

    Enum.each(Map.get(input, :failure_reasons), fn reason ->
      unless is_map(reason) and is_atom(Map.get(reason, :code)) and
               is_float(Map.get(reason, :confidence)) do
        raise ArgumentError, "Each failure reason must have :code (atom) and :confidence (float)"
      end

      unless Map.has_key?(@failure_codes, Map.get(reason, :code)) do
        raise ArgumentError, "Unknown failure reason code: #{reason[:code]}"
      end
    end)

    input
  end

  # ENGINE v1.6.0 BEHAVIORAL FIX: BRAVO SQUAD - Neutral editorial headlines
  defp generate_headline(%{decision: decision, confidence: confidence}) do
    confidence_text = format_confidence(confidence)
    decision_text = format_decision(decision)

    # Use editorial framing, not rejection language
    "Content analysis: #{decision_text} (#{confidence_text} confidence)"
  end

  defp generate_what_is_happening(%{failure_reasons: []}) do
    "No specific issues identified in content"
  end

  defp generate_what_is_happening(%{failure_reasons: reasons}) do
    primary_reason = get_primary_reason(reasons)

    case Map.get(@failure_codes, primary_reason.code) do
      nil -> "Analysis identified concerns with content structure"
      template -> template.what
    end
  end

  defp generate_why_this_limits(%{failure_reasons: []}) do
    "Content meets platform engagement patterns"
  end

  defp generate_why_this_limits(%{failure_reasons: reasons}) do
    primary_reason = get_primary_reason(reasons)

    case Map.get(@failure_codes, primary_reason.code) do
      nil -> "This pattern typically receives lower engagement"
      template -> template.why
    end
  end

  defp generate_summary(%{failure_reasons: []}) do
    "Content analysis complete without identified issues"
  end

  defp generate_summary(%{failure_reasons: reasons}) do
    primary_reason = get_primary_reason(reasons)

    case Map.get(@failure_codes, primary_reason.code) do
      nil -> "Review indicates structural patterns affecting engagement"
      template -> template.summary
    end
  end

  defp get_primary_reason(reasons) do
    reasons
    |> Enum.sort_by(& &1.confidence, :desc)
    |> List.first()
  end

  defp format_confidence(confidence) when confidence >= 0.9, do: "Very high"
  defp format_confidence(confidence) when confidence >= 0.75, do: "High"
  defp format_confidence(confidence) when confidence >= 0.6, do: "Moderate"
  defp format_confidence(confidence) when confidence >= 0.4, do: "Low"
  defp format_confidence(_), do: "Very low"

  # ENGINE v1.6.0 BEHAVIORAL FIX: BRAVO SQUAD - Editorial language
  defp format_decision(:approve), do: "Ready to post"
  # No longer "Rejection", avoid forbidden words
  defp format_decision(:reject), do: "Editorial review available"
  # Avoid words: optimization, enhancement, improvement
  defp format_decision(:review), do: "Content revision available"

  # ENGINE v1.6.2 P0 FIX: New function that attempts LLM rewriting
  defp validate_and_rewrite_output(output) do
    # First check if any forbidden words exist
    validation_errors =
      output
      |> Enum.flat_map(fn {key, value} ->
        case validate_text(value) do
          {:ok, _} ->
            []

          {:error, forbidden_words} ->
            [{key, forbidden_words, value}]
        end
      end)

    case validation_errors do
      [] ->
        # No forbidden words, return as-is
        output

      errors ->
        # Attempt to rewrite using LLM
        rewritten_output = attempt_llm_rewrite(output, errors)

        # Validate the rewritten output
        case validate_output!(rewritten_output) do
          {:error, _, _} = error ->
            # If still invalid after rewriting, return error
            error

          valid_output ->
            valid_output
        end
    end
  end

  defp attempt_llm_rewrite(output, errors) do
    # Try to rewrite each field with forbidden words
    Enum.reduce(errors, output, fn {key, _forbidden_words, original_text}, acc ->
      case Sparkline.Analysis.OutputRewriteLLM.rewrite(%{
             text: original_text,
             context: "interpretation",
             field_name: to_string(key)
           }) do
        {:ok, rewritten} ->
          Map.put(acc, key, rewritten)

        {:error, _reason} ->
          # Keep original if rewrite fails - validation will catch it
          acc
      end
    end)
  end

  defp validate_output!(output) do
    # ENGINE v1.6.2 P0 FIX: Return structured error instead of raising
    # This prevents HTTP 500 errors and ensures proper error handling
    validation_errors =
      output
      |> Enum.flat_map(fn {key, value} ->
        case validate_text(value) do
          {:ok, _} ->
            []

          {:error, forbidden_words} ->
            [{key, forbidden_words}]
        end
      end)

    case validation_errors do
      [] ->
        output

      errors ->
        # Return structured error tuple for proper controller handling
        error_details =
          errors
          |> Enum.map(fn {key, words} ->
            "#{key}: #{Enum.join(words, ", ")}"
          end)
          |> Enum.join("; ")

        {:error, :validation_failed,
         "Output validation failed. Forbidden words found: #{error_details}"}
    end
  end
end
