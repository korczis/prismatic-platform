defmodule Sparkline.PlatformIntelligence.Builder do
  @moduledoc """
  Shared builder for platform intelligence data extraction.

  Extracts platform intelligence from analysis results and normalizes
  for JSON serialization (string keys instead of atoms).

  Used by both SparklineAnalyzeController and DevSparklineConsoleController
  to ensure consistent platform intelligence structure across API and UI.

  ## Security Notes
  - NO atom creation from user input
  - All platform IDs handled as strings
  - Deep normalization for JSON safety
  """

  @doc """
  Builds platform intelligence map from analysis result.

  Reads :platform_decision_gates (preferred) or :platform_gates (fallback) from
  analysis_result and transforms into JSON-safe structure with string keys.

  ## Priority Order
    1. :platform_decision_gates - New location from CoreEngine integration (real gates)
    2. :platform_gates with real structure - Backward compatibility
    3. :platform_gates with legacy structure - Fallback

  ## Parameters
    - analysis_result: map with :platform_decision_gates or :platform_gates key containing gate evaluation data
    - request_params: map with :platform key for requested platform

  ## Returns
    Map with platform intelligence including:
    - platform: requested platform
    - optimal_platform: best platform from analysis
    - decision_gates: per-platform gate evaluations
    - decision_gates_summary: summary with best platform, probabilities, viral detection
    - legacy fields: gates_passed, platform_scores, etc.

  ## Examples

      iex> analysis_result = %{
      ...>   platform_gates: %{
      ...>     platforms: %{x: %{gate_type: "retweet_velocity", passes_gate: true}},
      ...>     summary: %{best_platform: :x, best_platform_probability: 0.87}
      ...>   }
      ...> }
      iex> request_params = %{platform: "x"}
      iex> Builder.build(analysis_result, request_params)
      %{
        "platform" => "x",
        "optimal_platform" => "x",
        "decision_gates" => %{"x" => %{gate_type: "retweet_velocity", passes_gate: true}},
        "decision_gates_summary" => %{
          "best_platform" => "x",
          "best_platform_probability" => 0.87,
          ...
        },
        ...
      }
  """
  @spec build(map(), map()) :: map()
  def build(analysis_result, request_params)
      when is_map(analysis_result) and is_map(request_params) do
    # Normalize platform to string (SECURITY: no atom creation)
    platform = normalize_platform_id(Map.get(request_params, :platform)) || "x"

    # Get both platform_gates and platform_decision_gates from analysis_result (handles both atom and string keys)
    platform_gates =
      Map.get(analysis_result, :platform_gates) || Map.get(analysis_result, "platform_gates") ||
        %{}

    platform_decision_gates =
      Map.get(analysis_result, :platform_decision_gates) ||
        Map.get(analysis_result, "platform_decision_gates") || %{}

    # SHAPE DETECTION: Determine if we have REAL or LEGACY gates
    # Priority order:
    # 1. platform_decision_gates (new location from CoreEngine integration)
    # 2. platform_gates with real structure (backward compatibility)
    # 3. platform_gates with legacy structure (fallback)
    {real_gates, gate_summary, gates_available, gates_mode} =
      cond do
        # Priority 1: Check for platform_decision_gates (new location)
        # Shape: %{platforms: %{...}, summary: %{...}, metadata: %{...}}
        Map.has_key?(platform_decision_gates, :platforms) &&
            Map.has_key?(platform_decision_gates, :summary) ->
          {Map.get(platform_decision_gates, :platforms),
           Map.get(platform_decision_gates, :summary), true, "decision_gates"}

        # Priority 2: Check for gates/gates_summary shape (alternative naming)
        # Shape: %{gates: %{...}, gates_summary: %{...}}
        Map.has_key?(platform_decision_gates, :gates) &&
            Map.has_key?(platform_decision_gates, :gates_summary) ->
          {Map.get(platform_decision_gates, :gates),
           Map.get(platform_decision_gates, :gates_summary), true, "decision_gates"}

        # Priority 3: Check for real gates in platform_gates (backward compatibility)
        # Shape: %{platforms: %{...}, summary: %{...}, metadata: %{...}}
        Map.has_key?(platform_gates, :platforms) && Map.has_key?(platform_gates, :summary) ->
          {Map.get(platform_gates, :platforms), Map.get(platform_gates, :summary), true,
           "decision_gates"}

        # Priority 4: Check for gates/gates_summary in platform_gates
        Map.has_key?(platform_gates, :gates) && Map.has_key?(platform_gates, :gates_summary) ->
          {Map.get(platform_gates, :gates), Map.get(platform_gates, :gates_summary), true,
           "decision_gates"}

        # Priority 5: Legacy gates in platform_gates
        # Shape: %{platform_scores: %{...}, cross_posting_strategy: %{...}}
        # When we have legacy gates, we can't populate decision_gates
        Map.has_key?(platform_gates, :platform_scores) &&
            Map.has_key?(platform_gates, :cross_posting_strategy) ->
          # Return empty maps for real gates since we have legacy structure
          # Future improvement: call PlatformGates.evaluate_gates directly for real gate evaluation
          {%{}, %{}, false, "legacy"}

        # Empty or unknown structure
        true ->
          {%{}, %{}, false, "legacy"}
      end

    # SECURITY FIX: Extract platform-specific edits using string keys only
    # No atom creation from user input!
    platform_edits = extract_platform_specific_edits(platform_gates, platform)

    # DELTA FIX: Use real gates best_platform if available, otherwise fall back to legacy
    # Only use real gates best_platform when we have valid gate_summary with actual platform
    optimal_from_gates =
      if gates_available and is_map(gate_summary) and Map.get(gate_summary, :best_platform) do
        normalize_platform_id(Map.get(gate_summary, :best_platform))
      else
        normalize_platform_id(get_in(platform_gates, [:primary_platform])) || platform
      end

    %{
      "platform" => platform,
      "rules_applied" => extract_platform_rules(platform, analysis_result),
      # DELTA FIX: Include platforms that pass real gates, not just score-based threshold
      "gates_passed" =>
        extract_passed_gates_comprehensive(platform_gates, real_gates, gates_available),
      "optimal_platform" => optimal_from_gates,
      "platform_scores" =>
        normalize_platform_scores(get_in(platform_gates, [:platform_scores]) || %{}),
      # Note: cross_posting_strategy preserves its internal structure for backward compatibility
      # Only the top-level platform keys need normalization for JSON safety
      "cross_posting_strategy" =>
        normalize_cross_posting_strategy(
          get_in(platform_gates, [:cross_posting_strategy]) || %{},
          get_in(platform_gates, [:platform_scores]) || %{}
        ),
      "platform_specific_edits" => platform_edits,

      # NEW: Real Platform Decision Gates data
      # These are the actual gates evaluated by PlatformGates.evaluate_gates/2
      "decision_gates" => normalize_platform_ids(real_gates),

      # NEW: Summary of gate evaluation results
      # DELTA FIX: Build summary with consistency, handling nil gate_summary
      "decision_gates_summary" =>
        if is_map(gate_summary) and map_size(gate_summary) > 0 do
          %{
            # Use optimal_from_gates to ensure consistency
            "best_platform" => optimal_from_gates,
            "best_platform_probability" => Map.get(gate_summary, :best_platform_probability),
            "average_gate_probability" => Map.get(gate_summary, :average_gate_probability),
            "viral_potential_detected" => Map.get(gate_summary, :viral_potential_detected),
            # NEW: Expose viral detection threshold for transparency
            # Threshold used in platform_gates.ex line 267
            "viral_detection_threshold" => 0.1,
            "recommended_platforms" =>
              normalize_recommended_platforms(Map.get(gate_summary, :recommended_platforms))
          }
        else
          # Empty summary when no real gates available
          %{
            "best_platform" => nil,
            "best_platform_probability" => nil,
            "average_gate_probability" => nil,
            "viral_potential_detected" => false,
            # Always expose threshold for consistency
            "viral_detection_threshold" => 0.1,
            "recommended_platforms" => []
          }
        end,

      # NEW: Explicit availability tracking
      "decision_gates_available" => gates_available,
      "platform_gates_mode" => gates_mode
    }
  end

  # Fallback for missing data
  def build(_analysis_result, _request_params), do: %{}

  # Private helper functions

  # Helper to normalize platform IDs from atoms to strings for JSON consistency
  # Also normalizes internal gate data to ensure all atoms are stringified
  defp normalize_platform_ids(platforms_map) when is_map(platforms_map) do
    platforms_map
    |> Enum.map(fn {platform, data} ->
      {normalize_platform_id(platform), normalize_gate_data(data)}
    end)
    |> Enum.into(%{})
  end

  defp normalize_platform_ids(_), do: %{}

  # Deep normalization of gate data to convert all atom values to strings
  defp normalize_gate_data(gate_data) when is_map(gate_data) do
    gate_data
    |> Enum.map(fn
      {:gate_type, value} when is_atom(value) -> {"gate_type", to_string(value)}
      {k, v} when is_atom(k) -> {to_string(k), normalize_gate_value(v)}
      {k, v} -> {k, normalize_gate_value(v)}
    end)
    |> Enum.into(%{})
  end

  defp normalize_gate_data(data), do: data

  # Normalize individual gate values
  defp normalize_gate_value(value) when is_atom(value) and not is_boolean(value),
    do: to_string(value)

  defp normalize_gate_value(value) when is_map(value), do: normalize_gate_data(value)

  defp normalize_gate_value(value) when is_list(value),
    do: Enum.map(value, &normalize_gate_value/1)

  defp normalize_gate_value(value), do: value

  defp normalize_platform_id(nil), do: nil

  defp normalize_platform_id(platform) when is_atom(platform) do
    # Canonicalize threads -> facebook
    canonical = if platform == :threads, do: :facebook, else: platform
    to_string(canonical)
  end

  defp normalize_platform_id(platform) when is_binary(platform) do
    # Canonicalize threads -> facebook for string platforms
    Sparkline.Core.PlatformLimits.normalize_platform(platform)
  end

  defp normalize_platform_id(_), do: nil

  # Normalize recommended platforms list - filters out "none" and ensures proper string conversion
  defp normalize_recommended_platforms(nil), do: []

  defp normalize_recommended_platforms(platforms) when is_list(platforms) do
    platforms
    |> Enum.map(&normalize_platform_id/1)
    |> Enum.reject(fn
      nil -> true
      "none" -> true
      "" -> true
      _ -> false
    end)
  end

  defp normalize_recommended_platforms(_), do: []

  # Normalize platform scores map (atom keys -> string keys)
  defp normalize_platform_scores(scores_map) when is_map(scores_map) do
    scores_map
    |> Enum.map(fn {platform, score} ->
      {normalize_platform_id(platform), score}
    end)
    |> Enum.into(%{})
  end

  defp normalize_platform_scores(_), do: %{}

  # SECURITY: Extract platform-specific edits without atom creation
  # Uses string-based lookup to avoid atom exhaustion attacks
  defp extract_platform_specific_edits(platform_gates, platform_string)
       when is_binary(platform_string) do
    edits_map = Map.get(platform_gates, :platform_specific_edits)

    if is_map(edits_map) do
      # Try to find the edits using known platform atoms
      # This is safe because we're not creating atoms from user input
      platform_edits =
        case platform_string do
          "x" -> Map.get(edits_map, :x)
          # twitter fallback to x
          "twitter" -> edits_map[:twitter] || Map.get(edits_map, :x)
          "linkedin" -> Map.get(edits_map, :linkedin)
          "facebook" -> Map.get(edits_map, :facebook)
          "instagram" -> Map.get(edits_map, :instagram)
          "tiktok" -> Map.get(edits_map, :tiktok)
          _ -> nil
        end

      # Return edits or empty list
      platform_edits || []
    else
      []
    end
  end

  defp extract_platform_specific_edits(_platform_gates, _platform), do: []

  # Normalize cross_posting_strategy - preserves internal structure
  # Only normalizes platform IDs where needed for JSON safety
  defp normalize_cross_posting_strategy(strategy, platform_scores) when is_map(strategy) do
    # First sanitize the strategy to prevent duplicate platforms
    sanitized = sanitize_cross_posting_strategy(strategy, platform_scores)

    # Cross posting strategy has specific structure we want to preserve
    # Only normalize timing_delays platform keys to strings for JSON safety
    timing_delays =
      case Map.get(sanitized, :timing_delays) do
        delays when is_map(delays) ->
          delays
          |> Enum.map(fn {platform, delay} ->
            {normalize_platform_id(platform), delay}
          end)
          |> Enum.into(%{})

        _ ->
          %{}
      end

    # Build normalized strategy, preserving the original structure
    result = %{}

    result =
      if Map.has_key?(sanitized, :recommended_order),
        do: Map.put(result, :recommended_order, Map.get(sanitized, :recommended_order)),
        else: result

    result =
      if Map.has_key?(sanitized, :timing_delays) and map_size(timing_delays) > 0,
        do: Map.put(result, :timing_delays, timing_delays),
        else: result

    # Include any other fields that might be present
    Enum.reduce(sanitized, result, fn {k, v}, acc ->
      if k not in [:recommended_order, :timing_delays] do
        Map.put(acc, k, v)
      else
        acc
      end
    end)
  end

  defp normalize_cross_posting_strategy(_, _), do: %{}

  # Sanitize cross-posting strategy to prevent duplicate platform recommendations
  # Ensures primary != secondary != tertiary by finding next best alternatives from platform_scores
  defp sanitize_cross_posting_strategy(strategy, platform_scores) when is_map(strategy) do
    primary = Map.get(strategy, :primary)
    secondary = Map.get(strategy, :secondary)
    tertiary = Map.get(strategy, :tertiary)

    # Get sorted list of platforms by score (descending)
    sorted_platforms =
      if is_map(platform_scores) and map_size(platform_scores) > 0 do
        platform_scores
        |> Enum.sort_by(fn {_platform, score} -> score end, :desc)
        |> Enum.map(fn {platform, _score} -> platform end)
      else
        []
      end

    # Find distinct platforms for secondary and tertiary
    used_platforms = [primary]

    # Fix secondary if it's duplicate
    {secondary, used_platforms} =
      if secondary == primary do
        # Find next best platform not in used_platforms
        alternative = Enum.find(sorted_platforms, fn p -> p not in used_platforms end)
        {alternative, if(alternative, do: [alternative | used_platforms], else: used_platforms)}
      else
        {secondary, if(secondary, do: [secondary | used_platforms], else: used_platforms)}
      end

    # Fix tertiary if it's duplicate
    tertiary =
      cond do
        tertiary == primary or tertiary == secondary ->
          # Find next best platform not in used_platforms
          Enum.find(sorted_platforms, fn p -> p not in used_platforms end)

        true ->
          tertiary
      end

    # Build sanitized strategy
    strategy
    |> Map.put(:secondary, secondary)
    |> Map.put(:tertiary, tertiary)
  end

  defp sanitize_cross_posting_strategy(strategy, _platform_scores), do: strategy

  # Extract platform-specific rules applied (SECURITY: no atom creation)
  defp extract_platform_rules(platform_string, analysis_result) when is_binary(platform_string) do
    # Look for platform-specific analysis or features
    features_map = Map.get(analysis_result, :features)

    if is_map(features_map) do
      # Use known platform atoms without creating new ones
      platform_features =
        case platform_string do
          "x" -> Map.get(features_map, :x)
          # twitter fallback to x
          "twitter" -> features_map[:twitter] || Map.get(features_map, :x)
          "linkedin" -> Map.get(features_map, :linkedin)
          "facebook" -> Map.get(features_map, :facebook)
          "instagram" -> Map.get(features_map, :instagram)
          "tiktok" -> Map.get(features_map, :tiktok)
          _ -> nil
        end

      # Return features if it's a list, otherwise empty
      case platform_features do
        [_ | _] -> platform_features
        _ -> []
      end
    else
      []
    end
  end

  defp extract_platform_rules(_platform, _analysis_result), do: []

  # Extract legacy gates_passed (threshold-based, kept for compatibility)
  defp extract_passed_gates(platform_gates) when is_map(platform_gates) do
    platform_scores = Map.get(platform_gates, :platform_scores, %{})

    # Handle nil platform_scores
    if is_map(platform_scores) do
      platform_scores
      |> Enum.filter(fn {_platform, score} -> is_number(score) and score > 0.7 end)
      |> Enum.map(fn {platform, _score} -> normalize_platform_id(platform) end)
    else
      []
    end
  end

  defp extract_passed_gates(_), do: []

  # DELTA FIX: Comprehensive gates_passed that considers both real gates and legacy scores
  defp extract_passed_gates_comprehensive(platform_gates, real_gates, gates_available) do
    if gates_available and is_map(real_gates) do
      # Use real gates - include platforms where passes_gate == true
      real_gates
      |> Enum.filter(fn {_platform, data} ->
        is_map(data) and Map.get(data, :passes_gate, false) == true
      end)
      |> Enum.map(fn {platform, _data} -> normalize_platform_id(platform) end)
    else
      # Fall back to legacy score-based logic
      extract_passed_gates(platform_gates)
    end
  end
end
