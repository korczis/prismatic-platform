defmodule Sparkline.Core.ResponseFormatter do
  @moduledoc """
  Response formatter for Sparkline engine output contract.

  Provides canonical response formatting with stratified counterfactuals
  and debug mode support for legacy fields.

  ## Canonical Contract
  - extensions.counterfactuals.stratified.{all, tier_1, tier_2, tier_3}
  - No empty strings in production responses
  - Deterministic ordering
  - Debug mode gates legacy fields
  """

  require Logger

  @doc """
  Formats the orchestrator results into the canonical API response.

  ## Options
  - debug: boolean - Enable debug mode to include legacy fields
  """
  def format_response(orchestrator_result, opts \\ []) do
    debug_mode = Keyword.get(opts, :debug, false)

    %{
      mode: orchestrator_result.mode,
      request_id: orchestrator_result.request_id,
      timestamp: orchestrator_result.timestamp,
      orchestration_time_ms: orchestrator_result.orchestration_time_ms,

      # Canonical response structure
      extensions: %{
        counterfactuals: %{
          stratified: build_stratified_counterfactuals(orchestrator_result)
        }
      },

      # Meta information
      meta: build_meta(orchestrator_result, debug_mode),

      # Summary remains for UI consumption
      summary: orchestrator_result.summary
    }
    |> maybe_add_debug_fields(orchestrator_result, debug_mode)
  end

  defp build_stratified_counterfactuals(orchestrator_result) do
    counterfactuals = extract_counterfactuals(orchestrator_result)

    # Build stratified lists
    stratified = stratify_counterfactuals(counterfactuals)

    # Build the all list with proper ordering
    all_items = build_all_list(stratified)

    %{
      all: all_items,
      tier_1: stratified.tier_1,
      tier_2: stratified.tier_2,
      tier_3: stratified.tier_3
    }
  end

  defp extract_counterfactuals(orchestrator_result) do
    case get_in(orchestrator_result, [:core_results, :counterfactual, :counterfactuals]) do
      nil -> []
      items when is_list(items) -> items
      _ -> []
    end
  end

  defp stratify_counterfactuals(counterfactuals) do
    # Initialize tiers
    tiers = %{
      tier_1: [],
      tier_2: [],
      tier_3: []
    }

    counterfactuals
    |> Enum.map(&format_counterfactual_item/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.reduce(tiers, fn item, acc ->
      tier = determine_tier(item)
      Map.update!(acc, tier, fn list -> list ++ [item] end)
    end)
  end

  defp format_counterfactual_item(item) do
    # Skip if missing required fields or if explanation is empty
    cleaned_explanation = clean_string(Map.get(item, :explanation))

    if Map.get(item, :change) && cleaned_explanation do
      %{
        content: cleaned_explanation,
        category: categorize_counterfactual(item.change),
        # Will be set by determine_tier
        tier: nil,
        type: normalize_type(item.change),
        ui_priority: calculate_ui_priority(item),

        # Metrics
        confidence: Map.get(item, :confidence, 0.0),
        impact: Map.get(item, :delta, 0.0),

        # Implementation details (no empty strings)
        implementation: format_implementation(item.implementation),

        # Optional fields - omit if empty
        signal_source: clean_optional_string(Map.get(item.implementation || %{}, :signal_source)),
        signal_key: clean_optional_string(Map.get(item.implementation || %{}, :signal_key))
      }
      |> Map.reject(fn {_, v} -> v == nil end)
    else
      nil
    end
  end

  defp determine_tier(item) do
    cond do
      # Tier 1: High confidence (>0.8), high impact (>0.2), low effort
      item.confidence > 0.8 && item.impact > 0.2 ->
        :tier_1

      # Tier 2: Moderate confidence (>0.6), moderate impact (>0.1)
      item.confidence > 0.6 && item.impact > 0.1 ->
        :tier_2

      # Tier 3: Everything else that's valid
      true ->
        :tier_3
    end
  end

  defp build_all_list(stratified) do
    # Combine all tiers
    all_items =
      (stratified.tier_1 ++ stratified.tier_2 ++ stratified.tier_3)
      |> Enum.with_index()
      |> Enum.map(fn {item, idx} ->
        # Add tier info to each item
        tier =
          cond do
            idx < length(stratified.tier_1) -> 1
            idx < length(stratified.tier_1) + length(stratified.tier_2) -> 2
            true -> 3
          end

        Map.put(item, :tier, tier)
      end)

    # Sort by: ui_priority asc → tier order → impact desc → confidence desc → content lexicographic
    all_items
    |> Enum.sort_by(fn item ->
      {
        item.ui_priority,
        item.tier,
        -item.impact,
        -item.confidence,
        item.content
      }
    end)
  end

  defp calculate_ui_priority(item) do
    # Lower number = higher priority in UI
    # Based on effort level and impact
    base_priority =
      case Map.get(item.implementation || %{}, :effort, "medium") do
        "low" -> 10
        "medium" -> 20
        "high" -> 30
        _ -> 25
      end

    # Adjust by impact
    impact_adjustment = round((1.0 - Map.get(item, :delta, 0.0)) * 10)

    base_priority + impact_adjustment
  end

  defp categorize_counterfactual(change_type) when is_binary(change_type) do
    cond do
      String.contains?(change_type, "headline") -> "headline"
      String.contains?(change_type, "timing") -> "timing"
      String.contains?(change_type, "platform") -> "platform"
      String.contains?(change_type, "hashtag") -> "hashtag"
      String.contains?(change_type, "format") -> "format"
      String.contains?(change_type, "tone") -> "tone"
      String.contains?(change_type, "cta") -> "cta"
      String.contains?(change_type, "structure") -> "structure"
      String.contains?(change_type, "audience") -> "audience"
      true -> "optimization"
    end
  end

  defp categorize_counterfactual(_), do: "optimization"

  defp normalize_type(change_type) when is_binary(change_type) do
    change_type
    |> String.replace("_", "-")
    |> String.downcase()
  end

  defp normalize_type(_), do: "general"

  defp format_implementation(nil), do: %{}

  defp format_implementation(impl) when is_map(impl) do
    %{
      before: clean_string(Map.get(impl, :before)),
      after: clean_string(Map.get(impl, :after)),
      effort: clean_string(Map.get(impl, :effort)),
      cost: clean_string(Map.get(impl, :cost))
    }
    |> Map.reject(fn {_, v} -> v == nil end)
  end

  defp format_implementation(_), do: %{}

  defp clean_string(nil), do: nil
  # Never emit empty strings
  defp clean_string(""), do: nil

  defp clean_string(str) when is_binary(str) do
    trimmed = String.trim(str)
    if trimmed == "", do: nil, else: trimmed
  end

  defp clean_string(other), do: inspect(other)

  defp clean_optional_string(nil), do: nil
  defp clean_optional_string(""), do: nil

  defp clean_optional_string(str) when is_binary(str) do
    trimmed = String.trim(str)
    if trimmed == "", do: nil, else: trimmed
  end

  defp clean_optional_string(_), do: nil

  defp build_meta(orchestrator_result, debug_mode) do
    %{
      text_length: get_in(orchestrator_result, [:metadata, :text_length]),
      author: get_in(orchestrator_result, [:metadata, :author]),
      debug: debug_mode,
      processing: %{
        orchestration_ms: orchestrator_result.orchestration_time_ms,
        components: extract_component_timings(orchestrator_result)
      }
    }
    |> Map.reject(fn {_, v} -> v == nil end)
  end

  defp extract_component_timings(orchestrator_result) do
    core_results = orchestrator_result.core_results || %{}

    core_results
    |> Enum.map(fn {component, data} ->
      {component, Map.get(data, :execution_time_ms)}
    end)
    |> Enum.reject(fn {_, time} -> is_nil(time) end)
    |> Map.new()
  end

  defp maybe_add_debug_fields(response, orchestrator_result, true) do
    # In debug mode, add legacy fields
    response
    |> Map.put(:lite_results, orchestrator_result.lite_results)
    |> Map.put(:core_results, orchestrator_result.core_results)
    |> Map.put(:errors, orchestrator_result.errors)
    |> Map.put(:counterfactuals, extract_legacy_counterfactuals(orchestrator_result))
    |> Map.put(:counterfactuals_all, extract_legacy_counterfactuals(orchestrator_result))
  end

  defp maybe_add_debug_fields(response, _, false) do
    # Production mode - no legacy fields
    response
  end

  defp extract_legacy_counterfactuals(orchestrator_result) do
    # Legacy format for backward compatibility (debug only)
    case get_in(orchestrator_result, [:core_results, :counterfactual, :counterfactuals]) do
      nil -> []
      items -> items
    end
  end

  @doc """
  Validates that a response meets the canonical contract requirements.
  """
  def validate_canonical_response(response) do
    errors = []

    # Check required structure
    errors =
      if get_in(response, [:extensions, :counterfactuals, :stratified]),
        do: errors,
        else: ["Missing extensions.counterfactuals.stratified" | errors]

    # Check stratified lists exist
    stratified = get_in(response, [:extensions, :counterfactuals, :stratified]) || %{}

    errors =
      if Map.has_key?(stratified, :all),
        do: errors,
        else: ["Missing stratified.all" | errors]

    errors =
      if Map.has_key?(stratified, :tier_1),
        do: errors,
        else: ["Missing stratified.tier_1" | errors]

    errors =
      if Map.has_key?(stratified, :tier_2),
        do: errors,
        else: ["Missing stratified.tier_2" | errors]

    errors =
      if Map.has_key?(stratified, :tier_3),
        do: errors,
        else: ["Missing stratified.tier_3" | errors]

    # Validate no empty strings in canonical fields
    errors = errors ++ check_for_empty_strings(stratified)

    # Validate invariants
    errors = errors ++ validate_invariants(stratified)

    if Enum.empty?(errors) do
      :ok
    else
      {:error, errors}
    end
  end

  defp check_for_empty_strings(stratified) do
    all_items =
      Map.get(stratified, :all, []) ++
        Map.get(stratified, :tier_1, []) ++
        Map.get(stratified, :tier_2, []) ++
        Map.get(stratified, :tier_3, [])

    Enum.flat_map(all_items, fn item ->
      check_item_for_empty_strings(item)
    end)
  end

  defp check_item_for_empty_strings(item) when is_map(item) do
    errors = []

    # Check required string fields
    errors =
      if Map.get(item, :content) == "",
        do: ["Empty string in content field" | errors],
        else: errors

    errors =
      if Map.get(item, :category) == "",
        do: ["Empty string in category field" | errors],
        else: errors

    errors =
      if Map.get(item, :type) == "",
        do: ["Empty string in type field" | errors],
        else: errors

    # Check optional string fields (should be nil, not empty)
    errors =
      if Map.get(item, :signal_source) == "",
        do: ["Empty string in signal_source (should be nil)" | errors],
        else: errors

    errors =
      if Map.get(item, :signal_key) == "",
        do: ["Empty string in signal_key (should be nil)" | errors],
        else: errors

    errors
  end

  defp check_item_for_empty_strings(_), do: []

  defp validate_invariants(stratified) do
    errors = []

    all_list = Map.get(stratified, :all, [])
    tier_1 = Map.get(stratified, :tier_1, [])
    tier_2 = Map.get(stratified, :tier_2, [])
    tier_3 = Map.get(stratified, :tier_3, [])

    # Check length invariant
    expected_length = length(tier_1) + length(tier_2) + length(tier_3)
    actual_length = length(all_list)

    errors =
      if actual_length == expected_length,
        do: errors,
        else: [
          "Length mismatch: all (#{actual_length}) != sum of tiers (#{expected_length})" | errors
        ]

    # Check no duplicates
    all_contents = Enum.map(all_list, & &1[:content])
    unique_count = all_contents |> Enum.uniq() |> length()

    errors =
      if unique_count == actual_length,
        do: errors,
        else: ["Duplicate items found in stratified.all" | errors]

    # Check required fields present
    errors = errors ++ Enum.flat_map(all_list, &check_required_fields/1)

    errors
  end

  defp check_required_fields(item) when is_map(item) do
    required = [:content, :category, :tier, :type, :ui_priority]

    Enum.flat_map(required, fn field ->
      if Map.has_key?(item, field) do
        []
      else
        ["Missing required field: #{field}"]
      end
    end)
  end

  defp check_required_fields(_), do: ["Invalid item type (not a map)"]
end
