defmodule Sparkline.Analysis.CounterfactualContractFixer do
  @moduledoc """
  Fixes counterfactual JSON output contract for dual_comparison results.

  CONTRACT FIXES:
  1. Canonicalizes counterfactuals to extensions.counterfactuals only
  2. Removes empty strings, replacing with null + status fields
  3. Ensures processing_time_ms consistency
  4. Preserves all useful data fields

  This module enforces the proper JSON contract for staging/production.
  """

  @doc """
  Fix counterfactual placement and contract issues in the response.

  CRITICAL CONTRACT REQUIREMENTS:
  - ONE canonical location: extensions.counterfactuals
  - NO empty strings (use null + status fields)
  - processing_time_ms MUST be integer, never null
  - Preserve maximal fields (don't drop useful data)
  - meta.counterfactuals_total MUST match extensions.counterfactuals count
  """
  def fix_counterfactuals_contract(response) when is_map(response) do
    response
    |> canonicalize_counterfactuals()
    |> fix_processing_time()
    |> sanitize_empty_strings()
    |> ensure_extensions_structure()
    |> sync_meta_counterfactuals_total()
  end

  # Move counterfactuals to extensions.counterfactuals canonical location
  defp canonicalize_counterfactuals(response) do
    # Extract counterfactuals from various locations
    top_level_cf = Map.get(response, "counterfactuals")
    top_level_cf_all = Map.get(response, "counterfactuals_all")
    extensions_cf = get_in(response, ["extensions", "counterfactuals"])

    # Determine the canonical counterfactuals data
    canonical_cf =
      determine_canonical_counterfactuals(
        top_level_cf,
        top_level_cf_all,
        extensions_cf
      )

    # Build the canonical structure in extensions
    response
    |> ensure_extensions_map()
    |> put_in(["extensions", "counterfactuals"], canonical_cf)
    |> remove_deprecated_fields()
  end

  defp determine_canonical_counterfactuals(top_level, top_level_all, extensions) do
    cond do
      # If extensions already has proper structure, use it
      is_proper_extensions_structure?(extensions) ->
        extensions
        |> fix_counterfactual_items()
        |> populate_flattened_fields()

      # Otherwise build from top-level data
      is_list(top_level) || is_list(top_level_all) ->
        build_canonical_from_legacy(top_level, top_level_all)

      # Default to empty structure
      true ->
        build_empty_canonical_structure()
    end
  end

  defp is_proper_extensions_structure?(extensions) when is_map(extensions) do
    Map.has_key?(extensions, "version") ||
      Map.has_key?(extensions, "items") ||
      Map.has_key?(extensions, "stratified")
  end

  defp is_proper_extensions_structure?(_), do: false

  defp build_canonical_from_legacy(items, items_all) do
    # Use items_all if available and longer, otherwise items
    all_items =
      case {items, items_all} do
        {nil, nil} ->
          []

        {nil, all} when is_list(all) ->
          all

        {some, nil} when is_list(some) ->
          some

        {some, all} when is_list(some) and is_list(all) ->
          if length(all) >= length(some), do: all, else: some

        _ ->
          []
      end

    # Take top N items (5-7 typical)
    top_items =
      if is_list(items) && items != all_items do
        items
      else
        Enum.take(all_items, 5)
      end

    %{
      "version" => "1.0.0",
      "items" => Enum.map(top_items, &fix_counterfactual_item/1),
      "items_all" => Enum.map(all_items, &fix_counterfactual_item/1),
      "total" => length(all_items),
      "source" => "engine_counterfactuals_v1"
    }
  end

  defp build_empty_canonical_structure do
    %{
      "version" => "1.0.0",
      "items" => [],
      "items_all" => [],
      "total" => 0,
      "source" => "engine_counterfactuals_v1"
    }
  end

  # Fix individual counterfactual items
  defp fix_counterfactual_item(item) when is_map(item) do
    item
    |> fix_empty_strings_in_item()
    |> ensure_required_fields()
    |> ensure_numeric_fields()
  end

  defp fix_counterfactual_item(item), do: item

  # Replace empty strings with null + status fields
  defp fix_empty_strings_in_item(item) do
    item
    |> fix_content_field()
    |> fix_signal_fields()
  end

  defp fix_content_field(item) do
    content = Map.get(item, "content", "")

    if is_binary(content) && String.trim(content) == "" do
      item
      |> Map.put("content", nil)
      |> Map.put("content_status", "not_generated")
    else
      item
    end
  end

  defp fix_signal_fields(item) do
    item
    |> fix_signal_field("signal_key")
    |> fix_signal_field("signal_source")
  end

  defp fix_signal_field(item, field_name) do
    value = Map.get(item, field_name, "")

    if is_binary(value) && String.trim(value) == "" do
      item
      |> Map.put(field_name, nil)
      |> Map.put("signal_status", "unknown")
    else
      item
    end
  end

  # Ensure required fields exist with proper types
  defp ensure_required_fields(item) do
    defaults = %{
      "change" => "Suggested improvement",
      "confidence" => 0.5,
      "delta" => 0.0,
      "explanation" => "Analysis-based suggestion"
    }

    Map.merge(defaults, item)
  end

  # Ensure numeric fields are numbers, not strings or nil
  defp ensure_numeric_fields(item) do
    item
    |> ensure_numeric_field("confidence", 0.5)
    |> ensure_numeric_field("delta", 0.0)
  end

  defp ensure_numeric_field(item, field, default) do
    case Map.get(item, field) do
      nil ->
        Map.put(item, field, default)

      value when is_number(value) ->
        item

      value when is_binary(value) ->
        case Float.parse(value) do
          {num, _} -> Map.put(item, field, num)
          _ -> Map.put(item, field, default)
        end

      _ ->
        Map.put(item, field, default)
    end
  end

  # Fix counterfactual items in extensions structure
  defp fix_counterfactual_items(cf_data) when is_map(cf_data) do
    cf_data
    |> Map.update("items", [], fn items ->
      Enum.map(items, &fix_counterfactual_item/1)
    end)
    |> Map.update("items_all", [], fn items ->
      Enum.map(items, &fix_counterfactual_item/1)
    end)
    |> Map.update("stratified", %{}, &fix_stratified_items/1)
  end

  defp fix_counterfactual_items(cf_data), do: cf_data

  defp fix_stratified_items(stratified) when is_map(stratified) do
    stratified
    |> Map.update("all", [], fn items ->
      Enum.map(items, &fix_counterfactual_item/1)
    end)
    |> Map.update("tier_1", [], fn items ->
      Enum.map(items, &fix_counterfactual_item/1)
    end)
    |> Map.update("tier_2", [], fn items ->
      Enum.map(items, &fix_counterfactual_item/1)
    end)
    |> Map.update("tier_3", [], fn items ->
      Enum.map(items, &fix_counterfactual_item/1)
    end)
  end

  defp fix_stratified_items(stratified), do: stratified

  # Populate items and items_all from stratified data
  defp populate_flattened_fields(cf_data) when is_map(cf_data) do
    stratified = Map.get(cf_data, "stratified", %{})

    # Get tier data
    tier_1 = Map.get(stratified, "tier_1", [])
    tier_2 = Map.get(stratified, "tier_2", [])
    tier_3 = Map.get(stratified, "tier_3", [])
    all_stratified = Map.get(stratified, "all", [])

    # If we have stratified data, populate the flattened fields
    if length(tier_1) + length(tier_2) + length(tier_3) > 0 do
      # Flatten tier_1, tier_2, tier_3 for items field
      # Order by: ui_priority (if exists) -> tier -> impact (desc) -> confidence (desc) -> content
      items = flatten_and_sort_tiers(tier_1, tier_2, tier_3)

      # Use stratified.all for items_all, or flatten all tiers if not present
      items_all =
        if length(all_stratified) > 0 do
          all_stratified
        else
          items
        end

      cf_data
      |> Map.put("items", items)
      |> Map.put("items_all", items_all)
      |> Map.put("total", length(items_all))
    else
      # No stratified data, keep existing or set empty
      cf_data
      |> Map.update("items", [], & &1)
      |> Map.update("items_all", [], & &1)
    end
  end

  defp populate_flattened_fields(cf_data), do: cf_data

  # Helper to flatten and sort tiers
  defp flatten_and_sort_tiers(tier_1, tier_2, tier_3) do
    # Combine all tiers with tier metadata
    all_items =
      Enum.map(tier_1, &Map.put(&1, "__tier", 1)) ++
        Enum.map(tier_2, &Map.put(&1, "__tier", 2)) ++
        Enum.map(tier_3, &Map.put(&1, "__tier", 3))

    # Sort by: ui_priority -> tier -> impact -> confidence -> content
    sorted =
      Enum.sort_by(all_items, fn item ->
        ui_priority = Map.get(item, "ui_priority", 999)
        tier = Map.get(item, "__tier", 3)
        # Negative for descending sort
        impact = -normalize_numeric(Map.get(item, "impact", 0))
        confidence = -normalize_numeric(Map.get(item, "confidence", 0))
        content = Map.get(item, "content", "")

        {ui_priority, tier, impact, confidence, content}
      end)

    # Remove the temporary __tier field
    Enum.map(sorted, &Map.delete(&1, "__tier"))
  end

  # Normalize value to numeric (handle nil, strings, etc)
  defp normalize_numeric(nil), do: 0
  defp normalize_numeric(n) when is_number(n), do: n
  defp normalize_numeric(_), do: 0

  # Remove deprecated top-level counterfactuals fields
  defp remove_deprecated_fields(response) do
    response
    |> Map.delete("counterfactuals")
    |> Map.delete("counterfactuals_all")
  end

  # Fix processing_time_ms consistency
  defp fix_processing_time(response) do
    # Get processing time from various locations
    top_level_time = Map.get(response, "processing_time_ms")
    meta_time = get_in(response, ["meta", "processing_time_ms"])
    result_time = get_in(response, ["result", "processing_time_ms"])

    # Determine the canonical processing time (prefer non-nil, non-zero)
    canonical_time = determine_processing_time(top_level_time, meta_time, result_time)

    response
    # Remove top-level
    |> Map.delete("processing_time_ms")
    |> ensure_meta_map()
    |> put_in(["meta", "processing_time_ms"], canonical_time)
    |> cleanup_result_processing_time()
  end

  defp determine_processing_time(top, meta, result) do
    # Return first valid integer time, default to 0
    [top, meta, result]
    |> Enum.find(0, fn
      nil -> false
      0 -> false
      t when is_integer(t) -> true
      _ -> false
    end)
  end

  defp cleanup_result_processing_time(response) do
    case get_in(response, ["result"]) do
      nil ->
        response

      result when is_map(result) ->
        cleaned_result = Map.delete(result, "processing_time_ms")
        put_in(response, ["result"], cleaned_result)

      _ ->
        response
    end
  end

  # Recursively sanitize empty strings in the entire response
  defp sanitize_empty_strings(response) when is_map(response) do
    response
    |> Enum.map(fn {k, v} -> {k, sanitize_empty_strings(v)} end)
    |> Map.new()
  end

  defp sanitize_empty_strings(list) when is_list(list) do
    Enum.map(list, &sanitize_empty_strings/1)
  end

  defp sanitize_empty_strings(""), do: nil
  defp sanitize_empty_strings(value), do: value

  # Ensure extensions structure exists
  defp ensure_extensions_structure(response) do
    extensions = Map.get(response, "extensions", %{})

    # Ensure counterfactuals structure
    updated_extensions =
      Map.update(extensions, "counterfactuals", build_empty_canonical_structure(), fn cf ->
        if is_proper_extensions_structure?(cf) do
          cf
        else
          build_empty_canonical_structure()
        end
      end)

    Map.put(response, "extensions", updated_extensions)
  end

  defp ensure_extensions_map(response) do
    Map.update(response, "extensions", %{}, fn
      nil -> %{}
      ext when is_map(ext) -> ext
      _ -> %{}
    end)
  end

  defp ensure_meta_map(response) do
    Map.update(response, "meta", %{}, fn
      nil -> %{}
      meta when is_map(meta) -> meta
      _ -> %{}
    end)
  end

  # Sync meta.counterfactuals_total with the actual count from extensions
  # This ensures consistency between meta and extensions counterfactual counts
  defp sync_meta_counterfactuals_total(response) do
    total = calculate_total_counterfactuals(response)

    response
    |> ensure_meta_map()
    |> put_in(["meta", "counterfactuals_total"], total)
  end

  # Calculate the total number of counterfactuals from extensions
  # Priority: stratified.all > items_all (if non-empty) > items > 0
  defp calculate_total_counterfactuals(response) do
    extensions_cf = get_in(response, ["extensions", "counterfactuals"])

    cond do
      # Use stratified.all if available and non-empty (canonical UI-ready list)
      is_map(extensions_cf) &&
        is_list(get_in(extensions_cf, ["stratified", "all"])) &&
          length(get_in(extensions_cf, ["stratified", "all"])) > 0 ->
        length(get_in(extensions_cf, ["stratified", "all"]))

      # Fallback to items_all if non-empty
      is_map(extensions_cf) &&
        is_list(extensions_cf["items_all"]) &&
          length(extensions_cf["items_all"]) > 0 ->
        length(extensions_cf["items_all"])

      # Fallback to items
      is_map(extensions_cf) && is_list(extensions_cf["items"]) ->
        length(extensions_cf["items"])

      # Legacy: check top-level counterfactuals if no extensions (shouldn't happen after canonicalize)
      is_list(response["counterfactuals"]) ->
        length(response["counterfactuals"])

      # Default to 0
      true ->
        0
    end
  end
end
