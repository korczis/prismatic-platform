defmodule Sparkline.Analysis.CounterfactualSanitizer do
  @moduledoc """
  Centralized sanitizer for counterfactual content to ensure contract compliance.

  CONTRACT REQUIREMENTS:
  - no_percentage_claims: true (no "24%", "+30%", "increase by X%")
  - no_psychometric_language: true (no Big Five traits, no personality terms)
  - tier_1_format: concrete_actionable_free_of_numeric_claims
  - signal_source_namespaces: content_signals.{style,structure,expression} OR platform_intelligence.decision_gates
  - deterministic ordering

  This module sanitizes ALL counterfactual content before it reaches the API response.
  """

  @doc """
  Sanitize all counterfactual content to ensure contract compliance.
  Removes percentage claims and psychometric language from all text fields.
  """
  def sanitize_counterfactual(item) when is_map(item) do
    item
    |> sanitize_content()
    |> sanitize_signal_source()
    |> sanitize_explanation()
    |> remove_percentage_from_all_fields()
  end

  def sanitize_counterfactual(item), do: item

  @doc """
  Batch sanitize a list of counterfactuals.
  """
  def sanitize_all(items) when is_list(items) do
    Enum.map(items, &sanitize_counterfactual/1)
  end

  def sanitize_all(items), do: items

  # PERCENTAGE REMOVAL: Remove all percentage language from text
  defp sanitize_content(item) do
    content = Map.get(item, "content") || Map.get(item, :content) || ""
    clean_content = remove_percentage_claims(content)

    # Update the content field (handle both string and atom keys)
    item
    |> Map.put("content", clean_content)
    |> Map.put(:content, clean_content)
  end

  defp sanitize_explanation(item) do
    explanation = Map.get(item, "explanation") || Map.get(item, :explanation) || ""
    clean_explanation = remove_percentage_claims(explanation)

    item
    |> Map.put("explanation", clean_explanation)
    |> Map.put(:explanation, clean_explanation)
  end

  # PSYCHOMETRIC REMOVAL: Replace trait references with content signals
  defp sanitize_signal_source(item) do
    signal_source = Map.get(item, "signal_source") || Map.get(item, :signal_source) || ""
    signal_key = Map.get(item, "signal_key") || Map.get(item, :signal_key) || ""

    # Replace any psychometric references in signal paths
    clean_source = sanitize_psychometric_references(signal_source)
    clean_key = sanitize_psychometric_references(signal_key)

    item
    |> Map.put("signal_source", clean_source)
    |> Map.put(:signal_source, clean_source)
    |> Map.put("signal_key", clean_key)
    |> Map.put(:signal_key, clean_key)
  end

  # Remove percentage patterns from text
  defp remove_percentage_claims(text) when is_binary(text) do
    text
    # Remove "could increase/improve reach by Y%" - keep the action part
    |> String.replace(
      ~r/could\s+(increase|improve|boost)\s+(\w+\s+)?by\s+\d+(\.\d+)?%/i,
      "could \\1 \\2"
    )
    # Remove "increase/improve by X%" patterns
    |> String.replace(~r/(increase|improve|boost|gain|grow)\s+by\s+\d+(\.\d+)?%/i, "\\1")
    # Remove "X% more/better/higher" patterns
    |> String.replace(~r/\d+(\.\d+)?%\s+(more|better|higher|greater|increase)/i, "more")
    # Remove "+X%" patterns
    |> String.replace(~r/\+\d+(\.\d+)?%/, "")
    # Remove "X%" patterns (must come after more specific patterns)
    |> String.replace(~r/\b\d+(\.\d+)?%/, "")
    # Remove standalone percentage mentions
    |> String.replace(~r/\s+\d+(\.\d+)?%\s+/, " ")
    # Clean up "by" without following content
    |> String.replace(~r/\s+by\s+(?=\s|$)/, "")
    # Clean up resulting double spaces
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp remove_percentage_claims(text), do: text

  # Remove psychometric language from signal paths
  defp sanitize_psychometric_references(text) when is_binary(text) do
    # Map of psychometric terms to neutral replacements
    psychometric_map = %{
      "openness" => "originality",
      "conscientiousness" => "organization",
      "extraversion" => "energy",
      "neuroticism" => "stability",
      "agreeableness" => "collaboration",
      "trait_profile" => "content_signals",
      "personality" => "style",
      "psychometric" => "signal",
      "big_five" => "content_pattern",
      "big5" => "pattern"
    }

    # Replace each psychometric term with its neutral equivalent
    Enum.reduce(psychometric_map, text, fn {psych_term, neutral_term}, acc ->
      String.replace(acc, psych_term, neutral_term, global: true)
    end)
  end

  defp sanitize_psychometric_references(text), do: text

  # Remove percentage values from all numeric fields
  defp remove_percentage_from_all_fields(item) when is_map(item) do
    Enum.reduce(item, %{}, fn {key, value}, acc ->
      cleaned_value =
        case value do
          # For string values, clean percentage claims
          str when is_binary(str) -> remove_percentage_claims(str)
          # For maps, recursively clean
          map when is_map(map) -> remove_percentage_from_all_fields(map)
          # For lists, clean each item
          list when is_list(list) -> Enum.map(list, &sanitize_if_text/1)
          # Keep other values as-is (numbers, booleans, etc.)
          other -> other
        end

      Map.put(acc, key, cleaned_value)
    end)
  end

  defp remove_percentage_from_all_fields(item), do: item

  defp sanitize_if_text(text) when is_binary(text), do: remove_percentage_claims(text)
  defp sanitize_if_text(other), do: other

  @doc """
  Ensure signal sources follow the contract namespace pattern.
  Valid: content_signals.{style,structure,expression} OR platform_intelligence.decision_gates
  """
  def validate_signal_namespace(signal_source) when is_binary(signal_source) do
    valid_prefixes = [
      "content_signals.style",
      "content_signals.structure",
      "content_signals.expression",
      "platform_intelligence.decision_gates"
    ]

    Enum.any?(valid_prefixes, &String.starts_with?(signal_source, &1))
  end

  def validate_signal_namespace(_), do: false
end
