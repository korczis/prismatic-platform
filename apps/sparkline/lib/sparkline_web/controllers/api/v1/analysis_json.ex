defmodule SparklineWeb.Api.V1.AnalysisJSON do
  @moduledoc """
  JSON view for Analysis API responses.
  """

  alias Sparkline.Analysis.{Analysis, CounterfactualSanitizer, CounterfactualContractFixer}
  require Logger

  # FIX C: Centralized version management for consistency
  @engine_version "1.6.1"
  @counterfactuals_schema_version "1.0.0"

  @doc """
  Renders a list of analyses.
  """
  def index(%{analyses: analyses, metadata: metadata}) do
    %{
      data: Enum.map(analyses, &data/1),
      metadata: pagination_metadata(metadata)
    }
  end

  @doc """
  Renders a single analysis.
  """
  def show(%{analysis: analysis}) do
    %{data: data(analysis)}
  end

  @doc """
  Renders a create response with minimal data and permalink.
  """
  def create(%{analysis: analysis}) do
    %{
      data: %{
        id: analysis.id,
        status: analysis.status,
        permalink: "/api/v1/analyses/#{analysis.id}"
      }
    }
  end

  @doc """
  Renders canonical response with root-level structure (no wrapper).
  This is for Lovable integration - returns the exact canonical format.
  CRITICAL: Must return IDENTICAL structure for all states (processing/completed/failed).
  """
  def canonical(%{analysis: analysis} = assigns) do
    # ALWAYS return canonical skeleton, regardless of status
    # The only differences are values within fields, NOT the structure

    # Clean up the result_data to remove any non-JSON-serializable values like microsecond tuples
    cleaned_result = clean_for_json(analysis.result_data || %{})

    # SINGLE CANONICAL AUTHORITY: All JWT responses pass through this enforcement
    base_response = enforce_golden_compliance(cleaned_result, analysis)

    # Add extensions if enabled
    final_response =
      base_response
      |> add_decision_layer_extension(analysis, assigns)
      |> add_stratified_counterfactuals_extension(analysis, assigns)
      |> CounterfactualContractFixer.fix_counterfactuals_contract()

    # Final cleanup to ensure no non-serializable values remain
    clean_for_json(final_response)
  end

  defp data(%Analysis{} = analysis) do
    %{
      id: analysis.id,
      permalink: "/api/v1/analyses/#{analysis.id}",
      external_id: analysis.external_id,
      title: analysis.title,
      description: analysis.description,
      status: analysis.status,
      mode: analysis.analysis_type,
      platform: get_in(analysis.input_metadata, ["platform"]),
      input: %{
        type: analysis.input_type,
        content: truncate_content(analysis.input_content),
        metadata: analysis.input_metadata,
        character_count: analysis.character_count,
        word_count: analysis.word_count
      },
      result: render_result(analysis),
      processing: %{
        started_at: analysis.started_at,
        completed_at: analysis.completed_at,
        failed_at: analysis.failed_at,
        processing_time_ms: analysis.processing_time_ms,
        retry_count: analysis.retry_count
      },
      error: render_error(analysis),
      metadata: analysis.metadata,
      tags: analysis.tags,
      created_at: analysis.inserted_at,
      updated_at: analysis.updated_at
    }
  end

  defp render_result(%{status: "completed"} = analysis) do
    result = analysis.result_data || %{}

    # CANONICAL PASSTHROUGH: The result_data ALREADY contains the fully formatted canonical structure
    # from ResponseFormatter.format_response(). We just need to pass it through directly.
    # This ensures 1:1 parity with the sync endpoint which returns the same formatted structure.

    # Check if this is already a canonical formatted response (has the canonical structure)
    if is_canonical_response?(result) do
      # Already formatted by ResponseFormatter - return as-is with minimal transformation
      # Just ensure atom keys are converted to strings for JSON consistency
      result
      |> ensure_string_keys()
    else
      # Legacy path for old data before canonical fix
      render_legacy_result(analysis, result)
    end
  end

  # Check if the result has the canonical structure from ResponseFormatter
  defp is_canonical_response?(result) when is_map(result) do
    # A canonical response will have these top-level keys from ResponseFormatter
    # Check for both string and atom keys since JSONB might store as atoms
    (Map.has_key?(result, "meta") or Map.has_key?(result, :meta)) and
      (Map.has_key?(result, "analysis") or Map.has_key?(result, :analysis)) and
      (Map.has_key?(result, "platform_intelligence") or
         Map.has_key?(result, :platform_intelligence)) and
      (Map.has_key?(result, "interpretation") or Map.has_key?(result, :interpretation))
  end

  defp is_canonical_response?(_), do: false

  # ENHANCED STRING KEY CONVERSION: Ensures NO atom keys remain at any nesting level
  defp ensure_string_keys(struct) when is_struct(struct) do
    # Convert struct to map first, then ensure string keys recursively
    struct
    |> Map.from_struct()
    |> ensure_string_keys()
  end

  defp ensure_string_keys(map) when is_map(map) do
    # Convert all keys to strings recursively with comprehensive type handling
    map
    |> Enum.map(fn {k, v} ->
      # Enhanced key conversion: handles atoms, strings, and other key types
      key =
        case k do
          atom when is_atom(atom) and atom != nil -> Atom.to_string(atom)
          string when is_binary(string) -> string
          # Handle integers, etc.
          other -> to_string(other)
        end

      {key, ensure_string_keys(v)}
    end)
    |> Map.new()
  end

  defp ensure_string_keys(list) when is_list(list) do
    # Process each list element recursively
    Enum.map(list, &ensure_string_keys/1)
  end

  defp ensure_string_keys(value), do: value

  # SINGLE CANONICAL AUTHORITY: Enforces Golden compliance for ALL JWT responses
  # STEP 3: LEGACY CONTAMINATION ELIMINATION - Ensures ONLY Golden 9-field structure
  defp enforce_golden_compliance(result, analysis) do
    golden_result =
      case analysis.status do
        "completed" ->
          if is_canonical_response?(result) do
            # Already formatted by ResponseFormatter - keep as-is
            result
          else
            # Fallback for legacy data - reconstruct canonical ONLY
            build_canonical_from_legacy(analysis, result)
          end

        "processing" ->
          # Return canonical skeleton with processing indicators
          build_canonical_skeleton(analysis, "processing")

        "failed" ->
          # Return canonical skeleton with error information
          build_canonical_skeleton(analysis, "failed")

        _ ->
          # Any other status (pending, etc.) - return skeleton
          build_canonical_skeleton(analysis, analysis.status)
      end

    # UNBYPASSABLE: ALL paths now go through contract enforcement
    golden_result
    |> ensure_string_keys()
    |> normalize_processing_time_to_meta()
    |> normalize_input_type_golden_safe()
    |> enforce_golden_field_compliance()
    |> append_viral_detection_clarification()
  end

  # STEP 3: Enforces Golden CORE + Extensions model
  defp enforce_golden_field_compliance(result) when is_map(result) do
    golden_keys = [
      "meta",
      "analysis",
      "analysis_traits",
      "platform_intelligence",
      "interpretation",
      "counterfactuals",
      "counterfactuals_all",
      # ADD extensions to golden
      "explanations",
      "debug_available",
      "extensions"
    ]

    golden_fields = Map.take(result, golden_keys)

    # Ensure extensions exists and is properly structured
    final_result =
      if Map.has_key?(golden_fields, "extensions") do
        golden_fields
      else
        Map.put(golden_fields, "extensions", %{})
      end

    final_result
  end

  # Clean data for JSON serialization - remove microsecond tuples and other non-serializable values
  defp clean_for_json(data) when is_map(data) do
    data
    |> Enum.map(fn {k, v} -> {k, clean_for_json(v)} end)
    |> Map.new()
  end

  defp clean_for_json(data) when is_list(data) do
    Enum.map(data, &clean_for_json/1)
  end

  # Handle microsecond tuples from DateTime/Time structures
  defp clean_for_json({microseconds, precision})
       when is_integer(microseconds) and is_integer(precision) do
    # Return 0 for microsecond tuples - they shouldn't be in JSON responses
    0
  end

  defp clean_for_json(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp clean_for_json(%NaiveDateTime{} = dt), do: NaiveDateTime.to_iso8601(dt)
  defp clean_for_json(%Date{} = d), do: Date.to_iso8601(d)
  defp clean_for_json(%Time{} = t), do: Time.to_iso8601(t)

  # Handle other tuples by converting to list
  defp clean_for_json(data) when is_tuple(data) do
    data |> Tuple.to_list() |> clean_for_json()
  end

  defp clean_for_json(data), do: data

  # CONTRACT ENFORCEMENT: Move processing_time_ms from top-level to meta
  defp normalize_processing_time_to_meta(result) when is_map(result) do
    top_level_processing_time = Map.get(result, "processing_time_ms")

    # If processing_time_ms exists at top level, move it to meta
    if top_level_processing_time != nil do
      result_without_top_processing = Map.delete(result, "processing_time_ms")

      # Update meta.processing_time_ms with the top-level value
      updated_meta =
        result_without_top_processing
        |> get_in(["meta"])
        |> case do
          nil -> %{"processing_time_ms" => top_level_processing_time}
          meta when is_map(meta) -> Map.put(meta, "processing_time_ms", top_level_processing_time)
          _ -> %{"processing_time_ms" => top_level_processing_time}
        end

      put_in(result_without_top_processing, ["meta"], updated_meta)
    else
      # Ensure meta.processing_time_ms is not null if meta exists
      case get_in(result, ["meta"]) do
        nil ->
          result

        meta when is_map(meta) ->
          if Map.get(meta, "processing_time_ms") == nil do
            updated_meta = Map.put(meta, "processing_time_ms", 0)
            put_in(result, ["meta"], updated_meta)
          else
            result
          end

        _ ->
          result
      end
    end
  end

  defp normalize_processing_time_to_meta(result), do: result

  # CONTRACT ENFORCEMENT: Preserve actual input type for correct metadata reporting
  defp normalize_input_type_golden_safe(result) when is_map(result) do
    # No longer force all input types to "text" - preserve the actual input type
    # The ResponseFormatter already provides the correct input_type value
    result
  end

  defp normalize_input_type_golden_safe(result), do: result

  # VIRAL DETECTION CLARIFICATION: Append extension explaining virality analysis
  # Adds explanatory context when viral potential is detected (>50%)
  # This ensures users understand virality predictions are indicators, not guarantees
  defp append_viral_detection_clarification(result) when is_map(result) do
    viral_potential = get_in(result, ["analysis_traits", "virality_scores", "viral_potential"])

    # Check if viral potential is significant (above 0.5 threshold)
    viral_detected = is_number(viral_potential) and viral_potential > 0.5

    if viral_detected do
      # Add clarification to explanations.why
      current_why = get_in(result, ["explanations", "why"]) || []

      viral_clarification =
        "Virality potential detected through pattern analysis - threshold crossings are predictive indicators, not guaranteed outcomes"

      # Only add if not already present (check for string content)
      if Enum.any?(current_why, fn item ->
           (is_binary(item) and item =~ "Virality potential detected") or
             (is_map(item) and Map.get(item, "content", "") =~ "Virality potential detected")
         end) do
        result
      else
        # Add as string to match existing format
        updated_why = current_why ++ [viral_clarification]

        # Ensure explanations exists before trying to put_in
        result_with_explanations =
          if Map.has_key?(result, "explanations") do
            result
          else
            Map.put(result, "explanations", %{})
          end

        put_in(result_with_explanations, ["explanations", "why"], updated_why)
      end
    else
      result
    end
  end

  defp append_viral_detection_clarification(result), do: result

  # Legacy rendering path for old data (before canonical fix)
  defp render_legacy_result(analysis, result) do
    # LEGACY: Reconstruct canonical structure from raw engine output
    # This path is only for backwards compatibility with old data
    base_result = %{
      # Core identification
      summary: analysis.result_summary,
      confidence_score: analysis.confidence_score || result["confidence_score"],
      mode: result["mode"] || result["analysis_mode"],

      # Viral and engagement metrics
      viral_potential: result["viral_potential"],

      # Signals and recommendations
      top_signals: render_top_signals(result),
      recommendations: result["recommendations"],

      # Epistemic analysis - PRESERVE CANONICAL FIELD NAMES
      epistemic: render_epistemic(result["epistemic"]),
      epistemic_split: render_epistemic_split(result["epistemic_split"]),

      # Platform optimization
      platform_optimization: result["platform_recommendations"],

      # Extracted metadata
      categories: analysis.result_categories,
      entities: analysis.result_entities,
      keywords: analysis.result_keywords,
      language: analysis.language,

      # Enhanced UX fields
      emoji_signal: render_emoji_signal(result["emoji_signal"]),
      decision_brief: render_decision_brief(result["decision_brief"]),

      # Platform intelligence (decision gates)
      platform_intelligence: render_platform_intelligence(result),

      # Trait-based analysis
      analysis_traits: render_analysis_traits(result),

      # CANONICAL FIELDS - Convert to proper structure
      # ResponseFormatter ensures these are present in result_data
      counterfactuals: render_counterfactuals_list(result["counterfactuals"]),
      counterfactuals_total:
        get_in(result, ["meta", "counterfactuals_total"]) ||
          count_counterfactuals(result["counterfactuals"]),
      counterfactuals_all: render_counterfactuals_list(result["counterfactuals_all"]),
      distribution_simulation: result["distribution_simulation"],
      audience_resonance: result["audience_resonance"],

      # CANONICAL EXPLANATIONS BLOCK - Convert to atom keys
      explanations: render_explanations(result["explanations"]),

      # DEBUG AVAILABILITY FLAG - Direct passthrough
      debug_available: result["debug_available"],

      # Meta information - Convert to atom keys for API consistency
      meta: render_meta(result["meta"], result),

      # Interpretation layer - Convert to atom keys for API consistency
      interpretation: render_interpretation(result["interpretation"]),

      # Final analysis summary - Convert to atom keys for API consistency
      analysis: render_analysis(result["analysis"])
    }

    # Add vision analysis if present
    if result["has_vision"] || result["vision_analysis"] do
      Map.put(base_result, :vision_analysis, render_vision_analysis(result["vision_analysis"]))
    else
      base_result
    end
  end

  defp render_error(%{status: "failed"} = analysis) do
    %{
      message: analysis.error_message,
      details: analysis.error_details
    }
  end

  defp render_error(_), do: nil

  defp render_top_signals(result) do
    case result["top_reasons"] || result["weak_signals"] do
      nil ->
        []

      signals when is_list(signals) ->
        Enum.map(signals, fn signal ->
          case signal do
            %{} = s ->
              %{
                type: s["type"] || Map.get(s, :type),
                confidence: s["confidence"] || Map.get(s, :confidence),
                description:
                  s["description"] || s[:description] || s["reason"] || Map.get(s, :reason)
              }

            reason when is_binary(reason) ->
              %{description: reason}

            _ ->
              nil
          end
        end)
        |> Enum.filter(& &1)

      _ ->
        []
    end
  end

  # Helper to convert input_type strings to integer enums per golden standard
  # "text" -> 0, "image" -> 1, "combined" -> 2
  defp input_type_to_enum("text"), do: 0
  defp input_type_to_enum("image"), do: 1
  defp input_type_to_enum("combined"), do: 2
  # Default to text
  defp input_type_to_enum(nil), do: 0
  # Fallback to text
  defp input_type_to_enum(_), do: 0

  defp render_meta(nil, nil), do: %{warnings: []}

  defp render_meta(nil, result) when is_map(result) do
    # When no meta exists, still build meta with warnings from epistemic_warnings
    %{
      warnings: result["epistemic_warnings"] || []
    }
  end

  defp render_meta(nil, _), do: %{warnings: []}

  defp render_meta(meta, result) when is_map(meta) and is_map(result) do
    %{
      engine_version: meta["engine_version"],
      request_id: meta["request_id"],
      deterministic: meta["deterministic"],
      timestamp: meta["timestamp"],
      processing_time_ms: meta["processing_time_ms"],
      deterministic_seed: meta["deterministic_seed"],
      input_type: input_type_to_enum(meta["input_type"]),
      vision_analyzed: meta["vision_analyzed"],
      vision: meta["vision"],
      # First check meta["warnings"], then fall back to root epistemic_warnings
      warnings: meta["warnings"] || result["epistemic_warnings"] || [],
      counterfactuals_total: meta["counterfactuals_total"],
      has_vision: meta["has_vision"]
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp render_meta(meta, _result) when is_map(meta) do
    %{
      engine_version: meta["engine_version"],
      request_id: meta["request_id"],
      deterministic: meta["deterministic"],
      timestamp: meta["timestamp"],
      processing_time_ms: meta["processing_time_ms"],
      deterministic_seed: meta["deterministic_seed"],
      input_type: input_type_to_enum(meta["input_type"]),
      vision_analyzed: meta["vision_analyzed"],
      vision: meta["vision"],
      warnings: meta["warnings"] || [],
      counterfactuals_total: meta["counterfactuals_total"],
      has_vision: meta["has_vision"]
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp render_meta(_, _), do: %{warnings: []}

  defp render_interpretation(nil), do: nil

  defp render_interpretation(interpretation) when is_map(interpretation) do
    %{
      summary: interpretation["summary"],
      headline: interpretation["headline"],
      what_is_happening: interpretation["what_is_happening"],
      why_this_limits: interpretation["why_this_limits"],
      context: interpretation["context"],
      recommendations: interpretation["recommendations"]
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp render_interpretation(_), do: nil

  defp render_analysis(nil), do: nil

  defp render_analysis(analysis) when is_map(analysis) do
    %{
      score: analysis["score"],
      confidence: analysis["confidence"],
      uncertainty: analysis["uncertainty"],
      decision: analysis["decision"],
      decision_label: analysis["decision_label"],
      epistemic_status: analysis["epistemic_status"]
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp render_analysis(_), do: nil

  defp render_counterfactuals_list(nil), do: []

  defp render_counterfactuals_list(counterfactuals) when is_list(counterfactuals) do
    # Already formatted as list by ResponseFormatter
    counterfactuals
  end

  defp render_counterfactuals_list(counterfactuals) when is_map(counterfactuals) do
    # For canonical pass-through, preserve the map structure
    # Check if this is canonical data (has both scenario_count and scenarios)
    if Map.has_key?(counterfactuals, "scenario_count") and
         Map.has_key?(counterfactuals, "scenarios") do
      # Preserve full map for canonical data
      counterfactuals
    else
      # Legacy format: extract scenarios list
      scenarios = counterfactuals["scenarios"] || []
      if is_list(scenarios), do: scenarios, else: []
    end
  end

  defp render_counterfactuals_list(_), do: []

  defp count_counterfactuals(nil), do: 0

  defp count_counterfactuals(counterfactuals) when is_list(counterfactuals),
    do: Enum.count(counterfactuals)

  defp count_counterfactuals(counterfactuals) when is_map(counterfactuals) do
    # Handle map format with scenario_count or scenarios list
    cond do
      Map.has_key?(counterfactuals, "scenario_count") ->
        counterfactuals["scenario_count"]

      Map.has_key?(counterfactuals, "scenarios") and is_list(counterfactuals["scenarios"]) ->
        Enum.count(counterfactuals["scenarios"])

      true ->
        0
    end
  end

  defp count_counterfactuals(_), do: 0

  defp render_explanations(nil), do: nil

  defp render_explanations(explanations) when is_map(explanations) do
    %{
      why: explanations["why"] || [],
      assumptions: explanations["assumptions"] || [],
      limits: explanations["limits"] || []
    }
  end

  defp render_explanations(_), do: nil

  defp render_epistemic(nil), do: nil

  defp render_epistemic(epistemic) when is_map(epistemic) do
    %{
      confidence: epistemic["confidence"],
      uncertainty: epistemic["uncertainty"],
      signal_strength: epistemic["signals_strength"],
      evidence_count: Enum.count(epistemic["evidence"] || []),
      recommendation: epistemic["recommendation"]
    }
  end

  defp render_epistemic(_), do: nil

  defp render_epistemic_split(nil), do: nil

  defp render_epistemic_split(epistemic_split) when is_map(epistemic_split) do
    %{
      content_confidence:
        epistemic_split["content_confidence"] || Map.get(epistemic_split, :content_confidence),
      model_confidence:
        epistemic_split["model_confidence"] || Map.get(epistemic_split, :model_confidence),
      total_confidence:
        epistemic_split["total_confidence"] || Map.get(epistemic_split, :total_confidence),
      epistemic_warnings:
        epistemic_split["epistemic_warnings"] || epistemic_split[:epistemic_warnings] || [],
      confidence_factors: %{
        content:
          epistemic_split["confidence_factors"]["content"] ||
            get_in(epistemic_split, [:confidence_factors, :content]) || %{},
        model:
          epistemic_split["confidence_factors"]["model"] ||
            get_in(epistemic_split, [:confidence_factors, :model]) || %{}
      },
      recommendations:
        epistemic_split["recommendations"] || epistemic_split[:recommendations] || []
    }
  end

  defp render_epistemic_split(_), do: nil

  defp truncate_content(nil), do: nil
  defp truncate_content(content) when byte_size(content) <= 500, do: content

  defp truncate_content(content) do
    String.slice(content, 0, 497) <> "..."
  end

  defp pagination_metadata(metadata) do
    %{
      page: metadata.page_number,
      per_page: metadata.page_size,
      total_pages: metadata.total_pages,
      total_entries: metadata.total_entries
    }
  end

  defp render_emoji_signal(nil), do: nil

  defp render_emoji_signal(emoji_signal) when is_map(emoji_signal) do
    # Only return if emojis were detected
    if emoji_signal["detected"] || Map.get(emoji_signal, :detected) do
      %{
        detected: true,
        count: emoji_signal["count"] || Map.get(emoji_signal, :count),
        density: emoji_signal["density"] || Map.get(emoji_signal, :density),
        emojis: emoji_signal["emojis"] || emoji_signal[:emojis] || [],
        effect_summary: emoji_signal["effect_summary"] || Map.get(emoji_signal, :effect_summary),
        platform_impact:
          emoji_signal["platform_impact"] || Map.get(emoji_signal, :platform_impact)
      }
    else
      nil
    end
  end

  defp render_emoji_signal(_), do: nil

  defp render_decision_brief(nil), do: nil

  defp render_decision_brief(brief) when is_map(brief) do
    %{
      confidence: brief["confidence"] || Map.get(brief, :confidence),
      verdict: brief["verdict"] || Map.get(brief, :verdict),
      platform: brief["platform"] || Map.get(brief, :platform),
      strengths: brief["strengths"] || brief[:strengths] || [],
      limitations: brief["limitations"] || brief[:limitations] || [],
      improvements: brief["improvements"] || brief[:improvements] || [],
      viral_odds: brief["viral_odds"] || Map.get(brief, :viral_odds),
      emoji_note: brief["emoji_note"] || Map.get(brief, :emoji_note)
    }
  end

  defp render_decision_brief(_), do: nil

  defp render_vision_analysis(nil), do: nil

  defp render_vision_analysis(vision_data) when is_map(vision_data) do
    %{
      confidence: vision_data["confidence"] || vision_data["vision_confidence"],
      cost: vision_data["cost"],
      warnings: vision_data["warnings"] || [],
      perception: render_perception_data(vision_data["vision_results"]),
      truth_laundering: render_truth_laundering(vision_data["vision_results"]),
      epistemic_assessment: render_epistemic_assessment(vision_data["vision_results"]),
      metadata: vision_data["metadata"]
    }
  end

  defp render_vision_analysis(_), do: nil

  defp render_perception_data(nil), do: nil

  defp render_perception_data(vision_results) when is_map(vision_results) do
    perception = vision_results["perception"] || %{}
    extracted = vision_results["extracted_content"] || %{}

    %{
      visible_text: extracted["visible_text"],
      visual_elements: extracted["visual_elements"],
      persuasion_cues: extracted["persuasion_cues"],
      image_type: get_in(extracted, ["metadata", "image_type"]),
      confidence: perception["confidence"]
    }
  end

  defp render_perception_data(_), do: nil

  defp render_truth_laundering(nil), do: nil

  defp render_truth_laundering(vision_results) when is_map(vision_results) do
    assessment = vision_results["epistemic_assessment"] || %{}

    if assessment["truth_laundering_detected"] do
      %{
        detected: true,
        score: assessment["truth_laundering_score"],
        evidence_quality: assessment["evidence_quality"],
        specific_issues: assessment["specific_issues"] || []
      }
    else
      nil
    end
  end

  defp render_truth_laundering(_), do: nil

  defp render_epistemic_assessment(nil), do: nil

  defp render_epistemic_assessment(vision_results) when is_map(vision_results) do
    assessment = vision_results["epistemic_assessment"] || %{}

    %{
      confidence: assessment["confidence"],
      warnings: assessment["epistemic_warnings"] || [],
      coherence: vision_results["coherence_result"]
    }
  end

  defp render_epistemic_assessment(_), do: nil

  defp render_platform_intelligence(nil), do: nil

  defp render_platform_intelligence(result) when is_map(result) do
    # Extract platform intelligence from result_data
    platform_intelligence = result["platform_intelligence"] || %{}

    # CANONICAL FIX: Check for both legacy and new decision gates fields
    decision_gates =
      result["platform_decision_gates"] ||
        result["decision_gates"] ||
        platform_intelligence["decision_gates"] ||
        %{}

    platform_recommendations = result["platform_recommendations"] || %{}

    # Extract platform scores if available (this also filters out empty gates)
    platform_scores = extract_platform_scores(decision_gates, result)

    # Normalized gates (filters out empty/placeholder gates)
    normalized_gates = normalize_decision_gates(decision_gates)

    # Check if we have MEANINGFUL decision gates data after filtering
    has_decision_gates = map_size(normalized_gates) > 0

    # Build platform intelligence response (JSON-normalized)
    %{
      platform: normalize_platform_value(result["platform"] || platform_intelligence["platform"]),
      optimal_platform:
        normalize_platform_value(
          platform_recommendations["recommended_platform"] ||
            platform_intelligence["optimal_platform"] ||
            extract_best_platform(decision_gates)
        ),
      decision_gates_available: has_decision_gates,
      platform_gates_mode: if(has_decision_gates, do: "decision_gates", else: "legacy"),
      decision_gates_summary: build_decision_gates_summary(decision_gates, result),
      decision_gates: normalized_gates,
      platform_scores: platform_scores,
      cross_posting_strategy:
        result["cross_posting_strategy"] ||
          extract_cross_posting_strategy(platform_scores)
    }
  end

  defp render_platform_intelligence(_), do: nil

  # Extract best platform from decision gates
  defp extract_best_platform(decision_gates) when map_size(decision_gates) > 0 do
    # Extract platforms from nested structure if present
    platforms_data = decision_gates["platforms"] || decision_gates

    # Filter out gates with nil/empty data first
    valid_gates =
      platforms_data
      |> Enum.filter(fn {_platform, gate_data} ->
        case gate_data do
          data when is_map(data) ->
            # Gate must have meaningful data (gate_pass_probability or probability or score that's not nil/0)
            gate_prob = data["gate_pass_probability"] || Map.get(data, :gate_pass_probability)
            prob = data["probability"] || Map.get(data, :probability)
            score = data["score"] || Map.get(data, :score)

            (is_number(gate_prob) && gate_prob > 0) ||
              (is_number(prob) && prob > 0) ||
              (is_number(score) && score > 0)

          value when is_number(value) ->
            value > 0

          _ ->
            false
        end
      end)

    # Only extract best if we have valid gates
    if Enum.any?(valid_gates) do
      valid_gates
      |> Enum.max_by(fn {_platform, gate_data} ->
        cond do
          is_map(gate_data) ->
            gate_data["gate_pass_probability"] || gate_data[:gate_pass_probability] ||
              gate_data["probability"] || gate_data[:probability] ||
              gate_data["score"] || Map.get(gate_data, :score, 0.0)

          is_number(gate_data) ->
            gate_data

          true ->
            0.0
        end
      end)
      |> case do
        {platform, _} when is_binary(platform) -> platform
        {platform, _} when is_atom(platform) -> Atom.to_string(platform)
        _ -> nil
      end
    else
      nil
    end
  end

  defp extract_best_platform(_), do: nil

  # Build decision gates summary
  defp build_decision_gates_summary(decision_gates, result)
       when map_size(decision_gates) > 0 do
    # Check if we have the new structure with summary
    if Map.has_key?(decision_gates, "summary") do
      # Use the pre-computed summary from PlatformGates module
      summary = decision_gates["summary"]

      %{
        best_platform:
          normalize_platform_value(summary["best_platform"] || Map.get(summary, :best_platform)),
        best_platform_probability:
          summary["best_platform_probability"] ||
            Map.get(summary, :best_platform_probability, 0.0),
        average_gate_probability:
          summary["average_gate_probability"] || Map.get(summary, :average_gate_probability),
        viral_potential_detected:
          summary["viral_potential_detected"] ||
            Map.get(summary, :viral_potential_detected, false),
        recommended_platforms:
          normalize_platform_list(
            summary["recommended_platforms"] || summary[:recommended_platforms] || []
          )
      }
    else
      # Legacy fallback - compute from gates
      best_platform = extract_best_platform(decision_gates)

      if best_platform do
        platforms_data = decision_gates["platforms"] || decision_gates
        # Try string key first, then existing atom to prevent atom table exhaustion
        gate_data =
          platforms_data[best_platform] ||
            try do
              platforms_data[String.to_existing_atom(best_platform)]
            rescue
              ArgumentError -> nil
            end

        best_platform_probability =
          cond do
            is_map(gate_data) ->
              gate_data["gate_pass_probability"] || gate_data[:gate_pass_probability] ||
                gate_data["probability"] || Map.get(gate_data, :probability, 0.0)

            is_number(gate_data) ->
              gate_data

            true ->
              0.0
          end

        viral_potential_detected =
          result["viral_potential"] != nil ||
            (is_map(result["distribution_simulation"]) &&
               (result["distribution_simulation"]["viral_probability"] ||
                  result["distribution_simulation"][:viral_probability]) != nil)

        %{
          best_platform: best_platform,
          best_platform_probability: best_platform_probability,
          viral_potential_detected: viral_potential_detected
        }
      else
        # No valid gates, return minimal summary or nil
        nil
      end
    end
  end

  defp build_decision_gates_summary(_, _), do: nil

  # Helper to normalize platform list
  defp normalize_platform_list(platforms) when is_list(platforms) do
    Enum.map(platforms, &normalize_platform_value/1)
    |> Enum.reject(&is_nil/1)
  end

  defp normalize_platform_list(_), do: []

  # Normalize decision gates to JSON-safe format (string keys, no atoms)
  defp normalize_decision_gates(decision_gates) when is_map(decision_gates) do
    # Extract platforms from nested structure (new format from PlatformGates module)
    # Structure is: %{"platforms" => %{"x" => %{...}, "facebook" => %{...}}}
    platforms_data = decision_gates["platforms"] || decision_gates

    platforms_data
    |> Enum.map(fn {platform, gate_data} ->
      platform_key = if is_atom(platform), do: Atom.to_string(platform), else: platform

      gate_value =
        case gate_data do
          data when is_map(data) ->
            # Extract CANONICAL gate fields from PlatformGates module
            # Helper to get boolean value with proper fallback
            get_bool = fn key1, key2 ->
              case data[key1] do
                nil -> data[key2]
                val -> val
              end
            end

            %{
              "gate_pass_probability" =>
                data["gate_pass_probability"] || Map.get(data, :gate_pass_probability),
              "gate_type" => normalize_gate_type(data["gate_type"] || Map.get(data, :gate_type)),
              "threshold" => data["threshold"] || Map.get(data, :threshold),
              "measured_value" => data["measured_value"] || Map.get(data, :measured_value),
              "passes_gate" => get_bool.("passes_gate", :passes_gate),
              "expected_reach_multiplier" =>
                data["expected_reach_multiplier"] || Map.get(data, :expected_reach_multiplier),
              "notes" => data["notes"] || Map.get(data, :notes),
              # Legacy field mapping for backward compatibility
              "probability" =>
                data["gate_pass_probability"] || data[:gate_pass_probability] ||
                  data["probability"] || Map.get(data, :probability),
              "score" => data["score"] || Map.get(data, :score),
              "passed" =>
                case get_bool.("passes_gate", :passes_gate) do
                  nil -> get_bool.("passed", :passed)
                  val -> val
                end,
              "reasons" => data["reasons"] || data[:reasons] || []
            }
            |> Enum.reject(fn {_, v} -> is_nil(v) end)
            |> Map.new()

          value when is_number(value) ->
            %{"score" => value}

          _ ->
            %{}
        end

      {platform_key, gate_value}
    end)
    # Filter out completely empty gates (placeholder contamination)
    |> Enum.reject(fn {_, gate_value} ->
      # Filter out gates with only empty reasons
      # Filter out gates with zero scores and empty reasons
      map_size(gate_value) == 0 ||
        (map_size(gate_value) == 1 && Map.has_key?(gate_value, "reasons") &&
           gate_value["reasons"] == []) ||
        (Map.get(gate_value, "score") == 0 && Map.get(gate_value, "reasons", []) == [] &&
           map_size(gate_value) <= 2)
    end)
    |> Map.new()
  end

  defp normalize_decision_gates(_), do: %{}

  # Normalize gate_type (convert atom to string)
  # Handle nil explicitly before atom conversion
  defp normalize_gate_type(nil), do: nil
  defp normalize_gate_type(gate_type) when is_atom(gate_type), do: Atom.to_string(gate_type)
  defp normalize_gate_type(gate_type) when is_binary(gate_type), do: gate_type
  defp normalize_gate_type(_), do: nil

  # Normalize platform value (ensure string)
  # Handle nil explicitly before atom conversion
  defp normalize_platform_value(nil), do: nil
  defp normalize_platform_value(platform) when is_atom(platform), do: Atom.to_string(platform)
  defp normalize_platform_value(platform) when is_binary(platform), do: platform
  defp normalize_platform_value(_), do: nil

  defp render_analysis_traits(nil), do: nil

  defp render_analysis_traits(result) when is_map(result) do
    # Extract trait data from various possible locations in the result
    trait_data =
      result["trait_analysis"] || result["trait_profile"] || Map.get(result, :trait_analysis)

    if trait_data && is_map(trait_data) do
      # Extract virality scores properly from the virality_scores nested structure
      virality_scores =
        trait_data["virality_scores"] || Map.get(trait_data, :virality_scores, %{})

      # Try to extract viral_potential from multiple possible locations
      # First check virality_scores.viral_potential (the correct location)
      # Fallback to legacy fields for backward compatibility
      virality_score =
        virality_scores["viral_potential"] ||
          virality_scores[:viral_potential] ||
          trait_data["virality_score"] ||
          trait_data[:virality_score] ||
          trait_data["viral_potential"] ||
          trait_data[:viral_potential] ||
          result["trait_virality_score"]

      %{
        # Include the complete virality_scores structure for full data access
        virality_scores: normalize_virality_scores(virality_scores),
        virality_score: normalize_trait_score(virality_score),
        # STEP 3.2.1: Keep trait categories but filter Big Five names in output
        personality_traits:
          extract_trait_category_filtered(trait_data, [
            "openness",
            "conscientiousness",
            # Replaced extraversion
            "engagement_style",
            # Replaced agreeableness
            "collaborative_tone",
            # Replaced neuroticism
            "consistency_level"
          ]),
        communication_traits:
          extract_trait_category(trait_data, [
            "assertiveness",
            "enthusiasm",
            "warmth"
          ]),
        cognitive_traits:
          extract_trait_category_filtered(trait_data, [
            "analytical_thinking",
            "creativity",
            "curiosity"
          ]),
        social_traits:
          extract_trait_category(trait_data, [
            "social_confidence",
            "empathy",
            "leadership"
          ]),
        dominant_traits: extract_dominant_traits_from_data(trait_data),
        trait_confidence: calculate_trait_data_confidence(trait_data)
      }
    else
      nil
    end
  end

  defp render_analysis_traits(_), do: nil

  defp extract_trait_category(trait_data, trait_names) do
    trait_names
    |> Enum.reduce(%{}, fn trait_name, acc ->
      # Memory Safety: Use safe_trait_to_atom instead of unbounded String.to_atom
      # Try both string and atom keys
      atom_key = safe_trait_to_atom(trait_name)
      value = trait_data[trait_name] || (atom_key && trait_data[atom_key])

      if value && is_number(value) do
        Map.put(acc, trait_name, normalize_trait_score(value))
      else
        acc
      end
    end)
    |> case do
      empty when map_size(empty) == 0 -> nil
      traits -> traits
    end
  end

  # STEP 3.2.1: Filtered version that maps Big Five names to neutral content-focused names
  defp extract_trait_category_filtered(trait_data, trait_names) do
    trait_names
    |> Enum.reduce(%{}, fn trait_name, acc ->
      # Try both string and atom keys using safe conversion
      atom_key = safe_trait_to_atom(trait_name)
      value = trait_data[trait_name] || (atom_key && trait_data[atom_key])

      if value && is_number(value) do
        # Map Big Five names to neutral content-focused names
        neutral_name =
          case trait_name do
            "openness" -> "creative_thinking"
            "conscientiousness" -> "structured_approach"
            # Psychometric term replaced
            "extraversion" -> "engagement_style"
            # Psychometric term replaced
            "agreeableness" -> "collaborative_tone"
            # Psychometric term replaced
            "neuroticism" -> "consistency_level"
            "creativity" -> "original_content"
            other -> other
          end

        Map.put(acc, neutral_name, normalize_trait_score(value))
      else
        acc
      end
    end)
    |> case do
      empty when map_size(empty) == 0 -> nil
      traits -> traits
    end
  end

  defp extract_dominant_traits_from_data(trait_data) do
    # Extract and sort all trait scores
    all_traits =
      trait_data
      |> Enum.filter(fn {k, v} ->
        key_str = if is_atom(k), do: Atom.to_string(k), else: k
        is_number(v) && not String.starts_with?(key_str, "_")
      end)
      |> Enum.sort_by(fn {_k, v} -> v end, :desc)
      |> Enum.take(3)
      |> Enum.map(fn {k, v} ->
        trait_name = if is_atom(k), do: Atom.to_string(k), else: k

        %{
          trait: trait_name,
          score: normalize_trait_score(v),
          category: categorize_trait_name(trait_name)
        }
      end)

    if Enum.any?(all_traits), do: all_traits, else: nil
  end

  # Safe conversion of trait name to atom - returns nil if atom doesn't exist
  defp safe_trait_to_atom(trait_name) when is_binary(trait_name) do
    String.to_existing_atom(trait_name)
  rescue
    ArgumentError -> nil
  end

  defp categorize_trait_name(trait_name) when is_binary(trait_name) do
    cond do
      # STEP 3.2.1: Map neutral names for categorization
      trait_name in [
        # was openness
        "creative_thinking",
        # was conscientiousness
        "structured_approach",
        # replaced extraversion (psychometric term)
        "engagement_style",
        # replaced agreeableness (psychometric term)
        "collaborative_tone",
        # replaced neuroticism (psychometric term)
        "consistency_level"
      ] ->
        # was "personality"
        "content_style"

      trait_name in ["assertiveness", "enthusiasm", "warmth"] ->
        "communication"

      trait_name in ["analytical_thinking", "original_content", "curiosity"] ->
        "cognitive"

      trait_name in ["social_confidence", "empathy", "leadership"] ->
        "social"

      trait_name in ["achievement_orientation", "persistence", "risk_taking"] ->
        "task"

      true ->
        "other"
    end
  end

  defp calculate_trait_data_confidence(trait_data) do
    numeric_values =
      trait_data
      |> Map.values()
      |> Enum.filter(&is_number/1)

    value_count = Enum.count(numeric_values)

    if value_count >= 3 do
      mean = Enum.sum(numeric_values) / value_count

      variance =
        Enum.reduce(numeric_values, 0, fn v, acc ->
          acc + :math.pow(v - mean, 2)
        end) / value_count

      # Lower variance = higher confidence
      confidence = 1.0 - min(variance * 4, 1.0)
      Float.round(confidence, 2)
    else
      nil
    end
  end

  defp normalize_trait_score(nil), do: nil
  defp normalize_trait_score(score) when is_number(score), do: Float.round(score, 2)
  defp normalize_trait_score(_), do: nil

  defp normalize_virality_scores(nil), do: nil

  defp normalize_virality_scores(virality_scores) when is_map(virality_scores) do
    # Normalize the complete virality scores structure INCLUDING MODALITY SCORES
    base_scores = %{
      viral_potential:
        normalize_trait_score(
          virality_scores["viral_potential"] || Map.get(virality_scores, :viral_potential)
        ),
      subscores:
        normalize_subscores(virality_scores["subscores"] || Map.get(virality_scores, :subscores)),
      reach_score:
        normalize_trait_score(
          virality_scores["reach_score"] || Map.get(virality_scores, :reach_score)
        ),
      share_score:
        normalize_trait_score(
          virality_scores["share_score"] || Map.get(virality_scores, :share_score)
        ),
      comment_score:
        normalize_trait_score(
          virality_scores["comment_score"] || Map.get(virality_scores, :comment_score)
        ),
      risk_score:
        normalize_trait_score(
          virality_scores["risk_score"] || Map.get(virality_scores, :risk_score)
        ),
      confidence:
        normalize_trait_score(
          virality_scores["confidence"] || Map.get(virality_scores, :confidence)
        ),
      dominant_category:
        virality_scores["dominant_category"] || Map.get(virality_scores, :dominant_category),
      # CANONICAL: Include modality_scores with full breakdown
      modality_scores:
        normalize_modality_scores(
          virality_scores["modality_scores"] || Map.get(virality_scores, :modality_scores)
        ),
      active_modalities:
        virality_scores["active_modalities"] || Map.get(virality_scores, :active_modalities)
    }

    base_scores
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp normalize_virality_scores(_), do: nil

  defp normalize_subscores(nil), do: nil

  defp normalize_subscores(subscores) when is_map(subscores) do
    %{
      emotional_contagion:
        normalize_trait_score(
          subscores["emotional_contagion"] || Map.get(subscores, :emotional_contagion)
        ),
      social_amplification:
        normalize_trait_score(
          subscores["social_amplification"] || Map.get(subscores, :social_amplification)
        ),
      content_shareability:
        normalize_trait_score(
          subscores["content_shareability"] || Map.get(subscores, :content_shareability)
        ),
      engagement_triggers:
        normalize_trait_score(
          subscores["engagement_triggers"] || Map.get(subscores, :engagement_triggers)
        )
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp normalize_subscores(_), do: nil

  # CANONICAL: Normalize the full modality_scores breakdown
  defp normalize_modality_scores(nil), do: nil

  defp normalize_modality_scores(modality_scores) when is_map(modality_scores) do
    # Include ALL modalities from the canonical structure (25+ modalities)
    modality_scores
    |> Enum.map(fn {modality, score} ->
      key = if is_atom(modality), do: Atom.to_string(modality), else: modality
      {key, normalize_trait_score(score)}
    end)
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp normalize_modality_scores(_), do: nil

  # Extract platform scores from decision gates or result
  defp extract_platform_scores(decision_gates, _result) when map_size(decision_gates) > 0 do
    # Try to extract from platforms sub-key (new format)
    platforms = decision_gates["platforms"] || %{}

    scores =
      if map_size(platforms) > 0 do
        platforms
        |> Enum.map(fn {platform, data} ->
          score = data["gate_pass_probability"] || data["probability"] || data["score"] || 0.0
          {normalize_platform_value(platform), score}
        end)
        # Filter out 0 scores
        |> Enum.filter(fn {_platform, score} -> score > 0 end)
        |> Map.new()
      else
        # Fallback to legacy format
        decision_gates
        |> Enum.map(fn {platform, gate_data} ->
          value =
            case gate_data do
              s when is_number(s) -> s
              s when is_map(s) -> s["probability"] || s["score"] || 0.0
              _ -> 0.0
            end

          {normalize_platform_value(platform), value}
        end)
        # Filter out 0 scores
        |> Enum.filter(fn {_platform, score} -> score > 0 end)
        |> Map.new()
      end

    # Only return scores if we have valid data
    if map_size(scores) > 0, do: scores, else: %{}
  end

  defp extract_platform_scores(_, result) do
    # Fallback to platform_scores in result or platform_gates
    result["platform_scores"] ||
      get_in(result, ["platform_gates", "platform_scores"]) ||
      %{}
  end

  # Generate cross-posting strategy from platform scores
  defp extract_cross_posting_strategy(platform_scores) when map_size(platform_scores) > 0 do
    sorted_platforms =
      platform_scores
      |> Enum.sort_by(fn {_, score} -> score end, :desc)
      |> Enum.take(3)

    %{
      primary_platform: elem(List.first(sorted_platforms) || {"x", 0}, 0),
      secondary_platforms: sorted_platforms |> Enum.drop(1) |> Enum.map(&elem(&1, 0)),
      recommended_order: sorted_platforms |> Enum.map(&elem(&1, 0))
    }
  end

  defp extract_cross_posting_strategy(_), do: nil

  # Build canonical skeleton for non-completed states
  # CRITICAL: This MUST have the exact same keys as a completed response
  defp build_canonical_skeleton(analysis, status) do
    %{
      "meta" => %{
        "engine_version" => @engine_version,
        "request_id" => analysis.id,
        "deterministic" => true,
        "timestamp" => analysis.inserted_at,
        "processing_time_ms" => analysis.processing_time_ms || 0,
        "input_type" => input_type_to_enum(analysis.input_type || "text"),
        "vision_analyzed" => false,
        "vision" => %{
          "status" => "skipped",
          "provider" => nil,
          "duration_ms" => nil,
          "confidence" => nil
        },
        "warnings" => build_status_warnings(status, analysis),
        "counterfactuals_total" => 0,
        # CRITICAL: Include status in meta for state differentiation
        "status" => status
      },
      "analysis" => %{
        "score" => nil,
        "confidence" => 0.0,
        "uncertainty" => 1.0,
        "decision" => nil,
        "decision_label" => nil,
        "epistemic_status" => status_to_epistemic(status)
      },
      "analysis_traits" => nil,
      "platform_intelligence" => %{
        "platform" => get_in(analysis.input_metadata || %{}, ["platform"]) || "x",
        "optimal_platform" => nil,
        "decision_gates_available" => false,
        "platform_gates_mode" => "pending",
        "decision_gates_summary" => nil,
        "decision_gates" => %{},
        "platform_scores" => %{},
        "cross_posting_strategy" => nil
      },
      "interpretation" => build_status_interpretation(status, analysis),
      # FIX B: Set legacy counterfactuals fields to null instead of empty arrays
      # These fields are deprecated - use extensions.counterfactuals instead
      "counterfactuals" => nil,
      "counterfactuals_all" => nil,
      "explanations" => %{
        "why" => [],
        "assumptions" => [],
        "limits" => []
      },
      "debug_available" => false
    }
  end

  defp build_status_warnings("processing", _analysis) do
    [
      %{
        "code" => "analysis_processing",
        "message" => "Analysis is currently being processed",
        "details" => %{"retry_after_seconds" => 2}
      }
    ]
  end

  defp build_status_warnings("failed", analysis) do
    [
      %{
        "code" => "analysis_failed",
        "message" => analysis.error_message || "Analysis failed",
        "details" => analysis.error_details || %{}
      }
    ]
  end

  defp build_status_warnings(_status, _analysis), do: []

  defp status_to_epistemic("processing"), do: "processing"
  defp status_to_epistemic("failed"), do: "failed"
  defp status_to_epistemic("pending"), do: "pending"
  defp status_to_epistemic(_), do: "unknown"

  defp build_status_interpretation("processing", _analysis) do
    %{
      "summary" => "Analysis in progress",
      "headline" => "Processing...",
      "what_is_happening" => "Your content is being analyzed",
      "why_this_limits" => nil,
      "context" => "Please poll this endpoint to check for completion",
      "recommendations" => []
    }
  end

  defp build_status_interpretation("failed", analysis) do
    %{
      "summary" => "Analysis failed",
      "headline" => "Error",
      "what_is_happening" => analysis.error_message || "An error occurred during analysis",
      "why_this_limits" => "Unable to provide insights",
      "context" => "Please retry or contact support if issue persists",
      "recommendations" => ["Retry the analysis", "Check input format"]
    }
  end

  defp build_status_interpretation(_status, _analysis) do
    %{
      "summary" => "Analysis pending",
      "headline" => "Waiting",
      "what_is_happening" => "Analysis queued for processing",
      "why_this_limits" => nil,
      "context" => "Analysis will begin shortly",
      "recommendations" => []
    }
  end

  # Build canonical structure from legacy data
  defp build_canonical_from_legacy(analysis, result) do
    # Reconstruct the exact canonical structure
    %{
      "meta" => %{
        "engine_version" => result["api_version"] || @engine_version,
        "request_id" => analysis.id,
        "deterministic" => result["deterministic"] || true,
        "timestamp" => analysis.inserted_at,
        "processing_time_ms" => analysis.processing_time_ms,
        "counterfactuals_total" =>
          Enum.count(get_in(result, ["counterfactuals", "scenarios"]) || [])
      },
      "analysis" => %{
        "score" => result["engagement_score"] || calculate_engagement_score(result),
        "confidence" => result["confidence_score"] || extract_confidence(result),
        "uncertainty" => result["uncertainty"] || 0.0,
        "decision" => result["decision"] || "review",
        "decision_label" => result["decision_label"] || "Review",
        "epistemic_status" =>
          get_in(result, ["epistemic_metadata", "epistemic_status"]) || "moderate_confidence"
      },
      "analysis_traits" => build_canonical_analysis_traits(analysis, result),
      "platform_intelligence" => build_canonical_platform_intelligence(result),
      "interpretation" => result["interpretation"] || %{},
      # FIX B: Set legacy counterfactuals fields to null for completed analyses too
      # Use extensions.counterfactuals for stratified counterfactuals data
      "counterfactuals" => nil,
      "counterfactuals_all" => nil,
      "explanations" =>
        result["explanations"] ||
          %{
            "why" => [],
            "assumptions" => [],
            "limits" => []
          },
      "debug_available" => true
    }
  end

  defp build_canonical_analysis_traits(analysis, result) do
    trait_data = result["trait_analysis"] || result["trait_profile"] || %{}
    virality_scores = trait_data["virality_scores"] || %{}

    %{
      "status" => analysis.status,
      "method" => "advanced_behavioral_ai",
      "insights" => extract_insights(result),
      "trait_profile" => trait_data,
      "virality_scores" => %{
        "viral_potential" => virality_scores["viral_potential"] || result["viral_potential"],
        "subscores" => virality_scores["subscores"] || %{},
        "reach_score" => virality_scores["reach_score"],
        "share_score" => virality_scores["share_score"],
        "comment_score" => virality_scores["comment_score"],
        "risk_score" => virality_scores["risk_score"],
        "confidence" => virality_scores["confidence"],
        "dominant_category" => virality_scores["dominant_category"],
        "modality_scores" => virality_scores["modality_scores"] || %{},
        "active_modalities" => virality_scores["active_modalities"] || []
      }
    }
  end

  defp build_canonical_platform_intelligence(result) do
    decision_gates = result["platform_decision_gates"] || result["decision_gates"] || %{}
    platforms = decision_gates["platforms"] || %{}

    # Extract best platform
    best_platform =
      if map_size(platforms) > 0 do
        {platform, _} =
          Enum.max_by(platforms, fn {_, data} ->
            data["gate_pass_probability"] || 0
          end)

        platform
      else
        result["platform"] || "x"
      end

    %{
      "platform" => result["platform"] || "x",
      "optimal_platform" => best_platform,
      "decision_gates_available" => map_size(decision_gates) > 0,
      "decision_gates" => decision_gates,
      "platform_scores" => extract_canonical_platform_scores(platforms),
      "cross_posting_strategy" => result["cross_posting_strategy"] || %{}
    }
  end

  defp extract_canonical_platform_scores(platforms) when map_size(platforms) > 0 do
    platforms
    |> Enum.map(fn {platform, data} ->
      score = data["gate_pass_probability"] || data["probability"] || 0.0
      {platform, score}
    end)
    |> Map.new()
  end

  defp extract_canonical_platform_scores(_), do: %{}

  defp extract_insights(result) do
    # Extract insights from various sources
    insights = []

    # From top_signals
    signals = result["top_signals"] || result["weak_signals"] || []

    signal_insights =
      Enum.map(signals, fn signal ->
        %{
          "type" => "signal",
          "content" => signal["description"] || signal["reason"],
          "confidence" => signal["confidence"]
        }
      end)

    # From recommendations
    recs = result["recommendations"] || []

    rec_insights =
      Enum.map(Enum.take(recs, 3), fn rec ->
        %{
          "type" => "recommendation",
          "content" => rec
        }
      end)

    insights ++ signal_insights ++ rec_insights
  end

  defp calculate_engagement_score(result) do
    viral_prob = get_in(result, ["distribution_simulation", "viral_probability"]) || 0.3
    confidence = result["confidence_score"] || 0.5
    Float.round(viral_prob * 0.6 + confidence * 0.4, 2)
  end

  defp extract_confidence(result) do
    result["confidence_score"] ||
      get_in(result, ["epistemic", "confidence"]) ||
      0.0
  end

  # These helper functions are no longer needed since ResponseFormatter
  # ensures the canonical structure is already persisted.
  # Keeping minimal helpers for backward compatibility with old data.

  # Add decision_layer to extensions if enabled
  defp add_decision_layer_extension(response, analysis, assigns) do
    # Check if we have conn in assigns
    conn = Map.get(assigns, :conn)

    # Only add decision_layer for completed analyses with result_data
    if analysis.status == "completed" && analysis.result_data do
      # Check if DecisionLayerV2 is enabled
      decision_layer_enabled =
        cond do
          # No conn provided - check environment
          is_nil(conn) ->
            # Check for staging environment or env variable
            Application.get_env(:sparkline, :is_staging, false) ||
              System.get_env("DECISION_LAYER_V2") == "1"

          # Conn provided - use DecisionLayerV2.enabled? logic
          true ->
            Sparkline.Analysis.DecisionLayerV2.enabled?(conn)
        end

      if decision_layer_enabled do
        # FIX: Pass the formatted response, not raw result_data
        # DecisionLayerV2.interpret expects the formatted response structure
        # with analysis_traits, virality_scores, etc. already extracted
        decision_layer_data = Sparkline.Analysis.DecisionLayerV2.interpret(response)

        # Add to extensions
        existing_extensions = Map.get(response, "extensions", %{})
        updated_extensions = Map.put(existing_extensions, "decision_layer", decision_layer_data)

        Map.put(response, "extensions", updated_extensions)
      else
        response
      end
    else
      response
    end
  end

  # STRATIFIED COUNTERFACTUALS EXTENSION - STEP 1: SKELETON ONLY
  # Feature flag check for stratified counterfactuals extension
  defp stratified_counterfactuals_enabled?() do
    System.get_env("STRATIFIED_COUNTERFACTUALS") == "true"
  end

  # FIX A: Content-based deduplication to honor no_duplication=true contract
  # Uses stable hashing based on normalized content to identify duplicates
  # Preserves the highest confidence item when duplicates are found
  defp deduplicate_counterfactuals(items) when is_list(items) do
    items
    |> Enum.reduce({%{}, []}, fn item, {seen_hashes, unique_items} ->
      # Generate stable content hash for deduplication
      content_hash = generate_content_hash(item)

      case Map.get(seen_hashes, content_hash) do
        nil ->
          # First time seeing this content, add it
          {Map.put(seen_hashes, content_hash, item), [item | unique_items]}

        existing_item ->
          # Duplicate found - keep the one with higher confidence
          existing_confidence = existing_item["confidence"] || 0.0
          new_confidence = item["confidence"] || 0.0

          if new_confidence > existing_confidence do
            # Replace with higher confidence version
            updated_items =
              Enum.map(unique_items, fn i ->
                if generate_content_hash(i) == content_hash, do: item, else: i
              end)

            {Map.put(seen_hashes, content_hash, item), updated_items}
          else
            # Keep existing item
            {seen_hashes, unique_items}
          end
      end
    end)
    |> elem(1)
    |> Enum.reverse()
  end

  defp deduplicate_counterfactuals(items), do: items

  # Generate stable hash based on normalized content for deduplication
  defp generate_content_hash(item) when is_map(item) do
    # Normalize and combine key content fields for comparison
    content = String.downcase(item["content"] || "")
    explanation = String.downcase(item["explanation"] || "")
    signal_source = item["signal_source"] || ""
    tier = item["tier"] || ""

    # Create normalized key removing punctuation and extra whitespace
    normalized =
      "#{content}|#{explanation}|#{signal_source}|#{tier}"
      |> String.replace(~r/[^\w\s|]/, "")
      |> String.replace(~r/\s+/, " ")
      |> String.trim()

    # Use Erlang's phash2 for stable hashing
    :erlang.phash2(normalized)
  end

  # Add stratified counterfactuals extension with Tier 1, 2, and 3
  defp add_stratified_counterfactuals_extension(response, _analysis, _assigns) do
    if stratified_counterfactuals_enabled?() do
      # Get canonical decision for proper framing
      canonical_decision =
        case response do
          %{"analysis" => %{"decision" => decision}} when is_binary(decision) -> decision
          _ -> "post"
        end

      # Generate Tier 1 (Fundamentals from legacy counterfactuals)
      tier_1_items =
        select_tier_1_items(response["counterfactuals"] || [], canonical_decision)
        |> CounterfactualSanitizer.sanitize_all()

      # ENGINE v1.6.1 LLM JUDGE: Check Tier 1 specificity if enabled
      tier_1_items =
        if llm_judge_enabled?() && !Enum.empty?(tier_1_items) do
          # Get content text for judgment
          content = response["content"] || ""
          tier_1_texts = Enum.map(tier_1_items, & &1["content"])

          case Sparkline.Analysis.LLMJudgeV1.judge(content, tier1_items: tier_1_texts) do
            {:ok, %{tier1_specificity_ok: false}} ->
              # LLM Judge says Tier 1 is too generic, return empty
              Logger.debug("LLMJudgeV1: Tier 1 counterfactuals too generic, returning empty")
              []

            _ ->
              # Either specificity is OK or LLM failed, keep items
              tier_1_items
          end
        else
          tier_1_items
        end

      # Generate Tier 2 (Strategic from traits and gates)
      tier_2_items =
        select_tier_2_items(response, canonical_decision)
        |> CounterfactualSanitizer.sanitize_all()

      # ENGINE v1.6.1 LLM JUDGE: Apply genre-aware filtering if enabled
      tier_2_items =
        if llm_judge_enabled?() do
          apply_llm_genre_filtering(response, tier_2_items)
        else
          tier_2_items
        end

      # Generate Tier 3 (Experimental)
      tier_3_items =
        select_tier_3_items(response, tier_1_items, tier_2_items, canonical_decision)
        |> CounterfactualSanitizer.sanitize_all()

      # STEP 3.2.1: Option A - UI-ready flattened list with deterministic ordering
      # Combine all tiers into a single flattened list for UI consumption
      # PRODUCTION FIX: Deterministic sorting for consistent API responses
      all_items_flattened =
        (tier_1_items ++ tier_2_items ++ tier_3_items)
        |> Enum.map(fn item ->
          # Ensure ui_priority is set (fallback if missing)
          priority =
            item["ui_priority"] ||
              case item["tier"] do
                "fundamentals" -> 1
                "strategic" -> 2
                "experimental" -> 3
                _ -> 4
              end

          Map.put(item, "ui_priority", priority)
        end)
        |> deduplicate_counterfactuals()
        |> Enum.sort_by(fn item ->
          # DETERMINISTIC SORT: ui_priority → tier → delta (desc) → confidence (desc) → content (lexicographic)
          ui_priority = item["ui_priority"] || 999

          tier_order =
            case item["tier"] do
              "fundamentals" -> 1
              "strategic" -> 2
              "experimental" -> 3
              _ -> 4
            end

          # Use delta for tier_1, improvement_potential for tier_2/3
          # Negative for descending
          impact = -(item["delta"] || item["improvement_potential"] || 0.0)
          # Negative for descending
          confidence = -(item["confidence"] || 0.0)
          content = item["content"] || ""

          {ui_priority, tier_order, impact, confidence, content}
        end)

      extension_data = %{
        # FIX C: Clarify this is the counterfactuals schema version, not engine version
        # Engine version is in meta.engine_version
        "schema_version" => @counterfactuals_schema_version,
        "enabled" => true,
        "status" => "production",
        "message" => "Stratified counterfactuals - Production compliant",
        "contract" => %{
          "all_format" => "ui_ready_flattened_list",
          "all_description" =>
            "Deterministic list sorted by: ui_priority→tier→impact(desc)→confidence(desc)→content(lexicographic)",
          "ui_priority_contract" =>
            "1=fundamentals (concrete actions), 2=strategic (signal-based), 3=experimental (marked as EXPERIMENT)",
          "no_duplication" => true,
          "ordering" => "deterministic",
          # VERIFIED: No trait_profile in signal_source paths
          "no_psychometric_language" => true,
          # VERIFIED: No % symbols in content strings
          "no_percentage_claims" => true,
          "signal_source_namespaces" =>
            "content_signals.{style,structure,expression} and platform_intelligence.decision_gates",
          "tier_1_format" => "concrete_actionable_free_of_numeric_claims",
          "tier_3_safety" => "clearly_marked_experimental"
        },
        "stratified" => %{
          "tier_1" => tier_1_items,
          "tier_2" => tier_2_items,
          "tier_3" => tier_3_items,
          # UI-ready flattened list with ui_priority
          "all" => all_items_flattened
        }
      }

      # Add to extensions (create extensions map if it doesn't exist)
      existing_extensions = Map.get(response, "extensions", %{})
      updated_extensions = Map.put(existing_extensions, "counterfactuals", extension_data)

      # Add deprecation markers to meta (REQUIRED: Mark legacy fields as deprecated)
      existing_meta = Map.get(response, "meta", %{})

      updated_meta =
        Map.put(existing_meta, "deprecations", %{
          "counterfactuals" => %{
            "status" => "deprecated",
            "use_instead" => "extensions.counterfactuals.stratified.all",
            "deprecation_date" => "2026-01-20"
          },
          "counterfactuals_all" => %{
            "status" => "deprecated",
            "use_instead" => "extensions.counterfactuals.stratified.all",
            "deprecation_date" => "2026-01-20"
          }
        })

      response
      |> Map.put("extensions", updated_extensions)
      |> Map.put("meta", updated_meta)
    else
      # Extension disabled - return response unchanged
      response
    end
  end

  # TIER 1: Select 2-3 items from legacy counterfactuals with intent deduplication
  defp select_tier_1_items(legacy_counterfactuals, canonical_decision)
       when is_list(legacy_counterfactuals) do
    legacy_counterfactuals
    |> Enum.with_index(fn item, index ->
      # ISSUE 1 FIX: Extract concrete actions from legacy counterfactuals[*].explanation
      # Strip "Transform to:" prefixes and use specific, measurable actions
      explanation = item["explanation"] || item["content"]

      # Clean and make content concrete
      content =
        if explanation && String.length(explanation) > 10 do
          # Strip "Transform to:" prefix if present
          cleaned = String.replace(explanation, ~r/^Transform to:\s*/i, "")

          # If explanation is already concrete and specific, use it
          if String.contains?(cleaned, [
               "Add",
               "Include",
               "Use",
               "Insert",
               "Replace",
               "Convert",
               "Post",
               "Apply"
             ]) do
            cleaned
          else
            # Otherwise generate specific actionable content
            generate_concrete_tier1_content(item["type"] || "general", item["delta"] || 0.0)
          end
        else
          # Generate specific, actionable content based on type and delta
          generate_concrete_tier1_content(item["type"] || "general", item["delta"] || 0.0)
        end

      # ENGINE v1.6.0: Allow sparse Tier 1 - skip nil content
      if content == nil do
        nil
      else
        %{
          "type" => item["type"] || "general",
          "content" => frame_for_decision(content, canonical_decision),
          "delta" => item["delta"] || 0.0,
          "confidence" => item["confidence"] || 0.0,
          "source_index" => index,
          "tier" => "fundamentals",
          "category" => determine_category_from_type(item["type"] || "general"),
          # ISSUE 2 FIX: Add ui_priority for tier 1
          "ui_priority" => 1
        }
      end
    end)
    # ENGINE v1.6.0: Filter out sparse/nil items
    |> Enum.reject(&is_nil/1)
    |> Enum.group_by(fn item -> item["type"] end)
    |> Enum.map(fn {_type, items} ->
      # Select best item from each type group (highest delta, then confidence, then lowest index)
      Enum.sort_by(items, fn item ->
        {-item["delta"], -item["confidence"], item["source_index"]}
      end)
      |> List.first()
    end)
    |> Enum.sort_by(fn item -> {-item["delta"], -item["confidence"], item["source_index"]} end)
    # Max 3 items for Tier 1
    |> Enum.take(3)
  end

  defp select_tier_1_items(_legacy_counterfactuals, _canonical_decision), do: []

  # ENGINE v1.6.0 BEHAVIORAL FIX: CHARLIE SQUAD - Specific Tier 1 advice
  # Block generic growth advice, enforce specificity
  defp generate_concrete_tier1_content(type, _delta) do
    # NO numeric claims, percentages, or performance guarantees in human-visible text
    # v1.6.0: More specific, credible advice that passes human editor test
    case type do
      "headline" ->
        "Rewrite headline as a direct question your reader would actually ask themselves"

      "format" ->
        "Convert your main points into a numbered list with clear transitions between each"

      "timing" ->
        "Test posting during your industry's known discussion hours (varies by field)"

      "platform" ->
        "Match format to platform convention: thread for X, carousel for Instagram, article for LinkedIn"

      "audience" ->
        "Address the specific problem your reader faces today, not general challenges"

      "cta" ->
        "Replace vague CTA with specific next step: 'Which approach worked for you?'"

      "length" ->
        "Cut any sentence that doesn't directly serve your main point"

      "tone" ->
        "Mirror the language your specific audience uses in their own discussions"

      "visual" ->
        "Add visual that shows the concept, not just decorates the post"

      _ ->
        # Sparse response when no specific advice applies
        nil
    end
  end

  # TIER 2: Strategic counterfactuals from traits and platform gates
  defp select_tier_2_items(response, canonical_decision) do
    traits_items =
      select_trait_based_items(response["analysis_traits"] || %{}, canonical_decision)

    gates_items =
      select_gate_based_items(
        get_in(response, ["platform_intelligence", "decision_gates"]) || %{},
        canonical_decision
      )

    # Combine and limit to 3 total items
    (traits_items ++ gates_items)
    |> Enum.take(3)
  end

  # TIER 3: Experimental counterfactuals (0-2 items)
  defp select_tier_3_items(response, tier_1_items, tier_2_items, canonical_decision) do
    # Only generate experiments for certain conditions
    _analysis_confidence =
      case response do
        %{"analysis" => %{"confidence" => confidence}} when is_number(confidence) -> confidence
        _ -> 0.0
      end

    traits = response["analysis_traits"] || %{}

    gates =
      case response do
        %{"platform_intelligence" => %{"decision_gates" => gates}} when is_map(gates) -> gates
        _ -> %{}
      end

    existing_types = (tier_1_items ++ tier_2_items) |> Enum.map(& &1["type"]) |> MapSet.new()

    experiments = []

    # Experiment 1: High-leverage trait with uncertainty (if conditions met)
    experiments =
      if should_generate_trait_experiment?(traits, canonical_decision, existing_types) do
        experiments ++ [generate_trait_experiment(traits, canonical_decision)]
      else
        experiments
      end

    # Experiment 2: Platform-specific growth hack (if conditions met)
    experiments =
      if should_generate_platform_experiment?(gates, canonical_decision, existing_types) do
        experiments ++ [generate_platform_experiment(gates, canonical_decision)]
      else
        experiments
      end

    # Limit to 2 experiments maximum
    Enum.take(experiments, 2)
  end

  # Helper functions for Tier 1
  defp determine_category_from_type(type) do
    case type do
      "headline" -> "content"
      "format" -> "structural"
      "timing" -> "distributional"
      "platform" -> "distributional"
      "audience" -> "distributional"
      "cta" -> "content"
      "length" -> "structural"
      "tone" -> "content"
      "visual" -> "structural"
      _ -> "content"
    end
  end

  # Helper functions for Tier 2 - Trait-based items
  # V1.6 ENHANCED: Integrated suppression engine and content anchoring
  defp select_trait_based_items(traits, canonical_decision) when is_map(traits) do
    # Build mock analysis for suppression checks
    mock_analysis = %{input_type: "text", input_content: ""}

    # EXPANDED: Look for traits from actual staging data structure
    # Priority 2: Extract from nested trait structures (trait_profile, etc.)
    trait_values = extract_all_trait_values(traits)

    # V1.6: Apply suppression engine filtering
    filtered_traits =
      trait_values
      |> Enum.filter(fn {key, value} ->
        # Check suppression triggers
        case should_suppress_advice?(mock_analysis, key, value, "text") do
          {:suppress, _reason} ->
            false

          {:allow, _} ->
            # Original filtering logic
            is_number(value) and value > 0.0 and value < 0.85
        end
      end)
      |> Enum.sort_by(fn {_key, value} ->
        # Prioritize mid-range values (0.4-0.7) that have most improvement potential
        distance_from_optimal = abs(value - 0.7)
        {distance_from_optimal, -value}
      end)
      # Max 2 trait-based items
      |> Enum.take(2)

    if Enum.empty?(filtered_traits) do
      # Fallback: Generate from known trait patterns
      generate_default_trait_items(traits, canonical_decision)
    else
      Enum.map(filtered_traits, fn {trait_key, trait_value} ->
        # STEP 3.2: Map Big Five traits to neutral proxy names
        {signal_source, signal_key} = map_trait_to_neutral_proxy(trait_key)

        %{
          "type" => "trait_optimization",
          "content" => generate_enhanced_trait_advice(trait_key, trait_value, canonical_decision),
          "signal_source" => signal_source,
          "signal_key" => signal_key,
          "signal_value" => trait_value,
          "threshold_crossed" => categorize_trait_threshold(trait_value),
          "improvement_potential" => calculate_improvement_potential(trait_value),
          "tier" => "strategic",
          "category" => "content_optimization",
          # ISSUE 2 FIX: Add ui_priority for tier 2 traits
          "ui_priority" => 2
        }
      end)
    end
  end

  defp select_trait_based_items(_, _), do: []

  # Extract trait values from nested structures
  defp extract_all_trait_values(traits) when is_map(traits) do
    # Flatten nested trait structures into key-value pairs
    direct_traits =
      traits
      |> Enum.filter(fn {k, v} ->
        is_binary(k) and is_number(v) and not String.starts_with?(k, "_")
      end)

    # Also check nested structures like trait_profile
    nested_traits =
      case traits["trait_profile"] do
        profile when is_map(profile) ->
          profile
          |> Enum.filter(fn {k, v} -> is_binary(k) and is_number(v) end)
          |> Enum.map(fn {k, v} -> {"trait_profile.#{k}", v} end)

        _ ->
          []
      end

    Map.new(direct_traits ++ nested_traits)
  end

  defp categorize_trait_threshold(value) when value < 0.4, do: "low"
  defp categorize_trait_threshold(value) when value < 0.7, do: "medium"
  defp categorize_trait_threshold(_value), do: "high"

  # Generate default trait items when no suitable traits found
  defp generate_default_trait_items(_traits, canonical_decision) do
    [
      %{
        "type" => "trait_optimization",
        "content" =>
          frame_for_decision(
            "Add 'I/we' personal pronouns and specific emotion words to enhance emotional resonance",
            canonical_decision
          ),
        # STEP 3.2: Neutral signal source
        "signal_source" => "content_signals.emotional_hooks",
        "signal_key" => "emotional_hooks",
        "signal_value" => 0.5,
        "threshold_crossed" => "medium",
        "improvement_potential" => 0.25,
        "tier" => "strategic",
        "category" => "content_optimization",
        # ISSUE 2 FIX: Add ui_priority
        "ui_priority" => 2
      }
    ]
  end

  # Helper functions for Tier 2 - Gate-based items
  defp select_gate_based_items(gates, canonical_decision) when is_map(gates) do
    # EXPANDED: Work with real probability ranges from staging (0.405 - 0.5)
    filtered_gates =
      gates
      |> Enum.filter(fn {_platform, gate_data} ->
        is_map(gate_data) and
          (is_number(gate_data["probability"]) or is_number(gate_data["gate_pass_probability"]))
      end)
      |> Enum.map(fn {platform, gate_data} ->
        # Support both probability field names
        prob = gate_data["gate_pass_probability"] || gate_data["probability"] || 0.0
        {platform, Map.put(gate_data, "normalized_probability", prob)}
      end)
      |> Enum.filter(fn {_platform, gate_data} ->
        # EXPANDED range: 0.3 to 0.8 (covers real staging data)
        prob = gate_data["normalized_probability"]
        prob >= 0.3 and prob <= 0.8
      end)
      |> Enum.sort_by(fn {_platform, gate_data} ->
        # Prioritize near-threshold values (around 0.5-0.6)
        prob = gate_data["normalized_probability"]
        distance_from_threshold = abs(prob - 0.55)
        {distance_from_threshold, -prob}
      end)
      # Max 2 gate-based items
      |> Enum.take(2)

    if Enum.empty?(filtered_gates) do
      # Fallback: Generate from any available gates
      generate_default_gate_items(gates, canonical_decision)
    else
      Enum.map(filtered_gates, fn {platform, gate_data} ->
        prob = gate_data["normalized_probability"]

        %{
          "type" => "platform_gate_optimization",
          "content" => generate_enhanced_gate_advice(platform, prob, canonical_decision),
          "signal_source" => "platform_intelligence.decision_gates.#{platform}",
          "signal_key" => "probability",
          "signal_value" => prob,
          "threshold_crossed" => categorize_gate_threshold(prob),
          # STEP 3.2: Semantic clarity
          "near_miss_probability_threshold" => 0.60,
          "tier" => "strategic",
          "category" => "platform_optimization",
          # ISSUE 2 FIX: Add ui_priority for tier 2 gates
          "ui_priority" => 2
        }
      end)
    end
  end

  defp select_gate_based_items(_, _), do: []

  defp categorize_gate_threshold(prob) when prob < 0.4, do: "low"
  defp categorize_gate_threshold(prob) when prob < 0.6, do: "near_miss"
  defp categorize_gate_threshold(prob) when prob < 0.75, do: "promising"
  defp categorize_gate_threshold(_prob), do: "high"

  defp generate_default_gate_items(_gates, canonical_decision) do
    [
      %{
        "type" => "platform_gate_optimization",
        "content" =>
          frame_for_decision(
            "Add 3-5 trending hashtags and optimize posting time for peak engagement",
            canonical_decision
          ),
        "signal_source" => "platform_intelligence.decision_gates.x",
        "signal_key" => "probability",
        "signal_value" => 0.45,
        "threshold_crossed" => "near_miss",
        # STEP 3.2: Semantic clarity
        "near_miss_probability_threshold" => 0.60,
        "tier" => "strategic",
        "category" => "platform_optimization",
        # ISSUE 2 FIX: Add ui_priority
        "ui_priority" => 2
      }
    ]
  end

  # Convert trait signals to specific content actions (no psychometric language or numeric claims)
  # Maps trait signals → concrete content actions users can take
  # V1.6 ENHANCED: Content-aware trait advice with specificity and suppression
  defp generate_enhanced_trait_advice(trait_key, trait_value, canonical_decision) do
    # Mapping table: trait signal → specific content action with concrete examples
    # No percentage claims or performance guarantees in human-visible text

    # V1.6: More specific, actionable advice for each trait
    base_advice =
      case trait_key do
        # Content structure traits → specific format changes
        "headline_attention" ->
          "Replace your first 3 words with a number + power word: '7 Proven...', '3 Essential...', '5 Unexpected...'"

        # Content element traits → specific elements with examples
        "question_formulation" ->
          "End with binary choice question: 'Agree or disagree?' or 'Which would you choose: A or B?'"

        # Emotional traits → specific content elements with examples
        "emotional_hooks" ->
          "Start with 'I felt [emotion] when...' or 'Remember when you [emotional moment]...'"

        # Urgency traits → specific time markers with examples
        "urgency_signals" ->
          "Add countdown element: 'Only 48 hours left' or 'Last chance this week'"

        # Curiosity traits → specific gap creation techniques
        "curiosity_gaps" ->
          "Use pattern: 'Most people think X, but actually Y' or 'The one thing nobody tells you about...'"

        # Social proof traits → specific evidence types
        "social_proof" ->
          "Insert testimonial format: '[Name] from [Company] says: [specific quote]'"

        # Resilience traits → specific narrative elements
        "resilience_display" ->
          "Add failure-to-success arc: 'Failed 3 times at X before discovering Y approach'"

        # Risk traits → specific assurance language
        "risk_assessment" ->
          "Include risk reversal: 'Try it free for 14 days' or 'No questions asked refund'"

        # Threat traits → specific positive framing
        "threat_reduction" ->
          "Flip negative to positive: Change 'Stop losing...' to 'Start gaining...'"

        # Clarity traits → specific simplification techniques
        "clarity_optimization" ->
          "Replace jargon with grade 6 language: 'utilize' → 'use', 'implement' → 'start', 'optimize' → 'improve'"

        # Content modality traits - COMPLETELY NEUTRAL language
        "openness" ->
          "Insert unexpected comparison: 'Building a business is like training a puppy - both need...'"

        "conscientiousness" ->
          "Add numbered action plan: '1. Identify problem → 2. List solutions → 3. Pick best option'"

        "engagement_style" ->
          "Triple your energy markers: More exclamations! Shorter sentences! Action verbs!"

        "collaborative_tone" ->
          "Switch from 'I achieved' to 'Together we can achieve' throughout your content"

        "consistency_level" ->
          "Keep same paragraph length (3-4 sentences) and tone intensity throughout"

        # V1.6: Enhanced specificity for nested traits
        trait ->
          if String.starts_with?(trait, "trait_profile.") do
            trait_name =
              String.replace(trait, "trait_profile.", "")
              |> String.replace("_", " ")

            case trait_name do
              "creativity" ->
                "Add unexpected metaphor: 'Marketing is jazz - improvise within structure'"

              "analytical thinking" ->
                "Include data sandwich: claim → number → source (e.g., '2x faster (Study, 2024)')"

              "enthusiasm" ->
                "Start 3 sentences with power verbs: 'Discover!', 'Transform!', 'Achieve!'"

              "assertiveness" ->
                "Replace 'maybe' with 'definitely', 'could' with 'will', 'might' with 'must'"

              _ ->
                "Add before/after example: 'Instead of [weak version], try [strong version]'"
            end
          else
            # V1.6: Suppress generic fallback advice when evidence is weak
            if trait_value && trait_value < 0.4 do
              "Focus on fundamentals: clear headline, specific examples, direct call-to-action"
            else
              "Strengthen '#{String.replace(trait, "_", " ")}' with concrete example or data point"
            end
          end
      end

    frame_for_decision(base_advice, canonical_decision)
  end

  # Enhanced gate advice generator with clear signal→action mapping - NO numeric claims in text
  # V1.6 ENHANCED: More specific platform tactics with step-by-step actions
  defp generate_enhanced_gate_advice(platform, _probability, canonical_decision)
       when is_binary(platform) or is_atom(platform) do
    # Use clear actionable format with concrete examples
    # NO percentage claims or performance guarantees in human-visible text

    # V1.6: More granular, specific platform tactics
    base_advice =
      case platform do
        "x" ->
          "Thread structure: Tweet 1: Bold claim → Tweet 2: Evidence → Tweet 3: Your take → Tweet 4: Question to audience"

        "linkedin" ->
          "Format: Emoji + bold statement (line 1) → White space → 3 bullet points → 'Agree? Disagree?' (last line)"

        "instagram" ->
          "Carousel hack: Problem (slide 1, red bg) → Steps (slides 2-4, blue bg) → Result (slide 5, green bg)"

        "tiktok" ->
          "Hook formula: 'Wait for it...' (0-1 sec) → Setup (1-10 sec) → Payoff (10-20 sec) → 'Follow for part 2'"

        "facebook" ->
          "Engagement formula: Personal story (3 sentences) → Lesson learned → 'Has this happened to you?'"

        "youtube" ->
          "Title structure: '[Number] [Keyword] That [Benefit]' + Thumbnail: Your face + 3-word overlay + arrow"

        "threads" ->
          "Reply strategy: Find thread with 10+ replies in last hour → Add contrarian take → Tag original poster"

        _ ->
          "Platform test: Same content, 3 variables: Time (morning/afternoon/evening), Format (text/image/video), Length (short/medium/long)"
      end

    frame_for_decision(base_advice, canonical_decision)
  end

  defp generate_enhanced_gate_advice(_platform, _probability, canonical_decision) do
    # V1.6: More specific fallback advice
    frame_for_decision(
      "A/B test protocol: Post at 9am Mon vs 2pm Wed vs 6pm Fri → Track best performing time → Make it your default",
      canonical_decision
    )
  end

  # Helper functions for Tier 3 experiments
  defp should_generate_trait_experiment?(traits, canonical_decision, existing_types) do
    # RELAXED: Generate experiments more liberally
    # Accept any traits data as opportunity for experiment
    has_traits = is_map(traits) and map_size(traits) > 0

    not_covered = not MapSet.member?(existing_types, "experimental_trait")
    decision_allows = canonical_decision in ["post", "revise_content", "review"]

    has_traits and not_covered and decision_allows
  end

  defp should_generate_platform_experiment?(gates, canonical_decision, existing_types) do
    # RELAXED: Generate platform experiments for any gates present
    has_gates = is_map(gates) and map_size(gates) > 0

    not_covered = not MapSet.member?(existing_types, "experimental_platform")
    decision_allows = canonical_decision in ["post", "revise_content", "review"]

    has_gates and not_covered and decision_allows
  end

  # STEP 3.2 FIX: Tier 3 experiments use safe "content modality" framing, not trait labels
  # V1.6 ENHANCED: Procedural 3-step experiments with concrete actions
  defp generate_trait_experiment(traits, canonical_decision) do
    # FLEXIBLE: Work with any available traits
    all_trait_values = extract_all_trait_values(traits)

    experimental_trait =
      if map_size(all_trait_values) > 0 do
        # Find most promising trait for experimentation
        all_trait_values
        |> Enum.filter(fn {_key, value} -> is_number(value) and value > 0.2 end)
        |> Enum.sort_by(fn {_key, value} ->
          # Prefer mid-range values with highest improvement potential
          improvement_score =
            cond do
              value < 0.4 -> 0.9
              value < 0.6 -> 0.7
              value < 0.8 -> 0.5
              true -> 0.3
            end

          {-improvement_score, value}
        end)
        |> List.first()
      else
        nil
      end

    {trait_key, trait_value} = experimental_trait || {"engagement_optimization", 0.5}

    # SAFE REFRAMING: Convert trait names to content modalities
    safe_modality = convert_trait_to_safe_modality(trait_key)

    # STEP 3.2: Map to neutral proxy for signal source
    {signal_source, signal_key} = map_trait_to_neutral_proxy(trait_key)

    # Generate contextual experiment based on signal strength (not "trait")
    experiment_type =
      cond do
        trait_value < 0.4 -> "content foundation"
        trait_value < 0.6 -> "engagement optimization"
        true -> "performance refinement"
      end

    # V1.6: Generate procedural experiment with concrete 3-step process
    context = %{trait_key: trait_key, trait_value: trait_value}
    base_content = "EXPERIMENT: Test #{experiment_type} for #{safe_modality}"

    procedural_content =
      generate_procedural_experiment("content_modality_test", base_content, context)

    %{
      # Changed from "experimental_trait"
      "type" => "experimental_modality",
      "content" => frame_for_decision(procedural_content, canonical_decision),
      # STEP 3.2: Use neutral proxy
      "signal_source" => signal_source,
      # STEP 3.2: Use neutral proxy
      "signal_key" => signal_key,
      "signal_value" => trait_value,
      # Changed from "trait_leverage"
      "experiment_type" => "content_modality_test",
      "effort_level" => if(trait_value < 0.4, do: "high", else: "medium"),
      "risk_level" => "low",
      "tier" => "experimental",
      "category" => "controlled_experiment",
      # ISSUE 2 FIX: Add ui_priority for tier 3
      "ui_priority" => 3
    }
  end

  # ISSUE 4 FIX: Safe conversion table - traits to content modalities
  defp convert_trait_to_safe_modality(trait_key) do
    case trait_key do
      # Big Five → Content modalities (never use psychological terms)
      "openness" ->
        "creative format variations"

      "conscientiousness" ->
        "structured content patterns"

      # Replaced extraversion
      "engagement_style" ->
        "engagement intensity levels"

      # Replaced agreeableness
      "collaborative_tone" ->
        "collaborative content elements"

      # Replaced neuroticism
      "consistency_level" ->
        "tone consistency patterns"

      # Communication traits → Content techniques
      "assertiveness" ->
        "direct messaging style"

      "enthusiasm" ->
        "energy level calibration"

      "warmth" ->
        "personal connection elements"

      # Cognitive traits → Content strategies
      "analytical_thinking" ->
        "data-driven content"

      "creativity" ->
        "original format testing"

      "curiosity" ->
        "question-based hooks"

      # Social traits → Engagement modalities
      "social_confidence" ->
        "audience interaction style"

      "empathy" ->
        "reader perspective alignment"

      "leadership" ->
        "authoritative voice testing"

      # Generic traits → Safe content terms
      trait when is_binary(trait) ->
        trait
        |> String.replace("_", " ")
        |> String.replace("trait profile.", "")
        # Safety filter
        |> String.replace("neuroticism", "consistency")
        # Safety filter
        |> String.replace("extraversion", "engagement")
        # Safety filter
        |> String.replace("agreeableness", "collaboration")
        |> String.replace("personality", "content style")
        |> (fn s -> "#{s} optimization" end).()

      _ ->
        "content performance optimization"
    end
  end

  # V1.6 ENHANCED: Platform experiments with procedural steps
  defp generate_platform_experiment(gates, canonical_decision) do
    # FLEXIBLE: Work with actual gate probability ranges
    experimental_gate =
      gates
      |> Enum.filter(fn {_platform, gate_data} ->
        is_map(gate_data) and
          (is_number(gate_data["probability"]) or is_number(gate_data["gate_pass_probability"]))
      end)
      |> Enum.map(fn {platform, gate_data} ->
        prob = gate_data["gate_pass_probability"] || gate_data["probability"] || 0.0
        {platform, prob}
      end)
      |> Enum.filter(fn {_platform, prob} -> prob > 0.2 end)
      |> Enum.sort_by(fn {_platform, prob} ->
        # Prefer platforms with mid-range probabilities (most room for improvement)
        distance_from_optimal = abs(prob - 0.65)
        {distance_from_optimal, -prob}
      end)
      |> List.first()

    {platform, probability} = experimental_gate || {"x", 0.45}

    # Generate contextual experiment based on probability
    tactic =
      cond do
        probability < 0.4 -> "foundation building"
        probability < 0.6 -> "algorithmic optimization"
        true -> "engagement amplification"
      end

    platform_name =
      case platform do
        p when is_binary(p) -> String.capitalize(p)
        p when is_atom(p) -> p |> Atom.to_string() |> String.capitalize()
        _ -> "Platform"
      end

    # V1.6: Generate procedural experiment with concrete steps
    context = %{platform: platform}
    base_content = "EXPERIMENT: #{platform_name} #{tactic}"
    procedural_content = generate_procedural_experiment("platform_growth", base_content, context)

    %{
      "type" => "experimental_platform",
      "content" => frame_for_decision(procedural_content, canonical_decision),
      "signal_source" => "platform_intelligence.decision_gates.#{platform}",
      "signal_value" => probability,
      "experiment_type" => "platform_growth",
      "effort_level" => "medium",
      "risk_level" => "low",
      "tier" => "experimental",
      "category" => "controlled_experiment",
      # ISSUE 2 FIX: Add ui_priority for tier 3
      "ui_priority" => 3
    }
  end

  # ENGINE v1.6.0 BEHAVIORAL FIX: BRAVO SQUAD - Editorial framing
  # Use neutral, constructive language instead of punitive framing
  defp frame_for_decision(base_advice, canonical_decision) do
    case canonical_decision do
      "do_not_post" -> "For content refinement: " <> base_advice
      "revise_content" -> "To enhance engagement: " <> base_advice
      "post" -> "To maximize reach: " <> base_advice
      _ -> "Consider: " <> base_advice
    end
  end

  # Map content signals to neutral proxy names (NO PSYCHOMETRIC LANGUAGE)
  defp map_trait_to_neutral_proxy(trait_key) do
    # Clean the trait key first to remove any psychometric language
    clean_key = sanitize_trait_key(trait_key)

    # Map to content signal namespaces based on signal type
    {source, key} =
      case clean_key do
        # Content style signals
        k when k in ["originality", "creativity", "creative_elements", "uniqueness"] ->
          {"content_signals.style.#{k}_signal", "#{k}_signal"}

        # Content structure signals
        k when k in ["organization", "structure", "analytical_depth", "clarity"] ->
          {"content_signals.structure.#{k}_signal", "#{k}_signal"}

        # Expression signals
        k when k in ["energy", "enthusiasm", "directness", "tone", "collaboration"] ->
          {"content_signals.expression.#{k}_signal", "#{k}_signal"}

        # Default to style category
        _ ->
          {"content_signals.style.#{clean_key}_signal", "#{clean_key}_signal"}
      end

    {source, key}
  end

  # Remove all psychometric language from trait keys
  defp sanitize_trait_key(trait_key) do
    # Strip trait_profile prefix if present
    key =
      if String.starts_with?(trait_key, "trait_profile.") do
        String.replace(trait_key, "trait_profile.", "")
      else
        trait_key
      end

    # Map psychometric terms to neutral content signals
    case key do
      "openness" -> "originality"
      "conscientiousness" -> "organization"
      "extraversion" -> "energy"
      "neuroticism" -> "stability"
      "agreeableness" -> "collaboration"
      "engagement_style" -> "energy"
      "collaborative_tone" -> "collaboration"
      "consistency_level" -> "stability"
      other -> other
    end
  end

  # Calculate improvement potential based on current value
  defp calculate_improvement_potential(current_value) when is_number(current_value) do
    case current_value do
      v when v < 0.3 -> 0.4
      v when v < 0.5 -> 0.25
      v when v < 0.7 -> 0.15
      _ -> 0.0
    end
  end

  defp calculate_improvement_potential(_), do: 0.0

  # ==========================================
  # ENGINE v1.6.0 BEHAVIORAL IMPROVEMENTS
  # ==========================================

  # ENGINE v1.6.0 BEHAVIORAL FIX: DELTA SQUAD - Genre-aware filtering
  # Enhanced suppression engine with content genre detection
  defp should_suppress_advice?(analysis, trait_key, trait_value, _content_type) do
    # Detect content genre from analysis
    content_genre = detect_content_genre(analysis)

    cond do
      # Trigger 1: Content-type mismatch
      content_type_mismatch?(analysis, trait_key) ->
        {:suppress, :content_mismatch}

      # Trigger 2: Insufficient evidence
      insufficient_trait_evidence?(trait_value) ->
        {:suppress, :insufficient_evidence}

      # Trigger 3: Platform contamination risk
      platform_contamination_risk?(trait_key) ->
        {:suppress, :platform_contamination}

      # Trigger 4: Generic fallback detection
      is_generic_fallback?(trait_key, trait_value) ->
        {:suppress, :generic_fallback}

      # ENGINE v1.6.0: Genre-specific suppression
      # Suppress viral tricks for educational/professional content
      genre_inappropriate_advice?(content_genre, trait_key) ->
        {:suppress, :genre_inappropriate}

      true ->
        # Allow relevant advice
        {:allow, :relevant}
    end
  end

  # ENGINE v1.6.0: Detect content genre from analysis signals
  defp detect_content_genre(%{input_content: content}) when is_binary(content) do
    cond do
      # Educational content indicators
      String.contains?(content, ["learn", "tutorial", "guide", "how to", "explain", "understand"]) ->
        :educational

      # Professional/business content
      String.contains?(content, ["strategy", "ROI", "implementation", "analysis", "framework"]) ->
        :professional

      # News/informational content
      String.contains?(content, ["announced", "report", "study", "research", "findings"]) ->
        :informational

      # Entertainment/lifestyle content
      String.contains?(content, ["fun", "amazing", "incredible", "lifestyle", "trending"]) ->
        :entertainment

      # Default to general
      true ->
        :general
    end
  end

  defp detect_content_genre(_), do: :general

  # ENGINE v1.6.0: Check if advice is inappropriate for genre
  defp genre_inappropriate_advice?(genre, trait_key) do
    case {genre, trait_key} do
      # Don't suggest viral tricks for educational content
      {:educational, key}
      when key in ["clickbait_potential", "viral_hooks", "controversial_angle"] ->
        true

      # Don't suggest entertainment tactics for professional content
      {:professional, key} when key in ["humor_injection", "meme_potential", "casual_tone"] ->
        true

      # Don't suggest formal tactics for entertainment
      {:entertainment, key}
      when key in ["formal_structure", "citation_depth", "technical_accuracy"] ->
        true

      # Default: advice is appropriate
      _ ->
        false
    end
  end

  # Check if trait advice mismatches content type
  defp content_type_mismatch?(analysis, trait_key) do
    input_type = analysis.input_type || "text"

    case {input_type, trait_key} do
      # Visual traits don't apply to pure text
      {"text", key} when key in ["visual_appeal", "image_quality", "color_usage"] ->
        true

      # Audio traits don't apply to text/image
      {type, key} when type in ["text", "image"] and key in ["voice_tone", "audio_clarity"] ->
        true

      # Video-specific traits don't apply to static content
      {type, key} when type != "video" and key in ["pacing", "transitions", "motion_graphics"] ->
        true

      _ ->
        false
    end
  end

  # Check if trait evidence is too weak
  defp insufficient_trait_evidence?(trait_value) when is_number(trait_value) do
    # Suppress if trait signal is too weak (below 0.3) or too strong (above 0.9)
    trait_value < 0.3 or trait_value > 0.9
  end

  defp insufficient_trait_evidence?(_), do: true

  # Check for platform vocabulary contamination
  defp platform_contamination_risk?(trait_key) do
    contaminated_terms = [
      "psychometric",
      "personality",
      "neuroticism",
      "extraversion",
      "big_five",
      "mbti",
      "enneagram",
      "disc",
      "ocean"
    ]

    key_str = to_string(trait_key) |> String.downcase()
    Enum.any?(contaminated_terms, &String.contains?(key_str, &1))
  end

  # Check if this is generic fallback content
  defp is_generic_fallback?(trait_key, trait_value) do
    # Generic traits with mid-range values are likely fallbacks
    generic_traits = ["general", "default", "standard", "basic", "unknown"]
    key_str = to_string(trait_key) |> String.downcase()

    is_generic = Enum.any?(generic_traits, &String.contains?(key_str, &1))
    is_midrange = is_number(trait_value) and trait_value >= 0.45 and trait_value <= 0.55

    is_generic and is_midrange
  end

  # V1.6 CONTENT ANCHORING: Quote user's actual text in advice
  # NOTE: Reserved for future integration - content anchoring to user text
  # defp anchor_advice_to_content(advice, analysis) do
  #   content = analysis.input_content || ""
  #
  #   # Extract first meaningful phrase (10-30 chars)
  #   snippet = extract_content_snippet(content)
  #
  #   if snippet && String.length(snippet) > 0 do
  #     # Anchor the advice to the user's actual content
  #     "For \"#{snippet}...\", #{String.downcase(advice)}"
  #   else
  #     advice
  #   end
  # end

  # Extract a meaningful snippet from user content
  # NOTE: Reserved for future integration
  # defp extract_content_snippet(content) when is_binary(content) do
  #   content
  #   |> String.trim()
  #   |> String.split(~r/[.!?]/, parts: 2)
  #   |> List.first()
  #   |> case do
  #     nil -> nil
  #     text ->
  #       text
  #       |> String.slice(0, 30)
  #       |> String.trim()
  #   end
  # end
  # defp extract_content_snippet(_), do: nil

  # V1.6 PROCEDURAL EXPERIMENTS: Generate 3-step concrete procedures
  defp generate_procedural_experiment(experiment_type, base_content, context) do
    steps =
      case experiment_type do
        "content_modality_test" ->
          generate_content_modality_steps(context)

        "platform_growth" ->
          generate_platform_growth_steps(context)

        _ ->
          generate_generic_experiment_steps(context)
      end

    formatted_steps =
      steps
      |> Enum.with_index(1)
      |> Enum.map(fn {step, idx} -> "Step #{idx}: #{step}" end)
      |> Enum.join(" → ")

    "#{base_content}. PROCEDURE: #{formatted_steps}"
  end

  # Generate content modality experiment steps
  defp generate_content_modality_steps(%{trait_key: trait_key, trait_value: value}) do
    case {trait_key, value < 0.5} do
      {"headline_attention", true} ->
        ["Write 5 headline variants", "Test with 10 readers", "Pick top performer"]

      {"emotional_hooks", _} ->
        [
          "Add personal story opener",
          "Include emotion word in first line",
          "Measure engagement delta"
        ]

      {"social_proof", true} ->
        ["Collect 3 testimonials", "Add to content intro", "Track click-through rate"]

      _ ->
        ["Create baseline version", "Make single targeted change", "Compare engagement metrics"]
    end
  end

  defp generate_content_modality_steps(_), do: generate_generic_experiment_steps(%{})

  # Generate platform growth experiment steps
  defp generate_platform_growth_steps(%{platform: platform}) do
    case platform do
      "x" ->
        ["Post at 3 different times", "Track impressions for each", "Identify optimal window"]

      "linkedin" ->
        ["Add industry hashtags", "Tag 3 relevant connections", "Monitor reach expansion"]

      "instagram" ->
        ["Create carousel version", "Add location tag", "Check discovery percentage"]

      _ ->
        ["Identify platform best practice", "Implement for 1 week", "Measure baseline change"]
    end
  end

  defp generate_platform_growth_steps(_), do: generate_generic_experiment_steps(%{})

  # Generate generic experiment steps
  defp generate_generic_experiment_steps(_context) do
    [
      "Document current performance",
      "Apply targeted optimization",
      "Measure improvement after 48h"
    ]
  end

  # V1.6 INTELLIGENT TRAIT SELECTION: Filter traits by relevance and evidence
  # NOTE: Reserved for future integration - filtering based on suppression engine
  # defp filter_relevant_traits(traits, analysis) when is_map(traits) do
  #   traits
  #   |> Enum.filter(fn {key, value} ->
  #     case should_suppress_advice?(analysis, key, value, analysis.input_type) do
  #       {:suppress, _reason} -> false
  #       {:allow, _} -> true
  #     end
  #   end)
  #   |> Enum.into(%{})
  # end
  # defp filter_relevant_traits(traits, _analysis), do: traits

  # ENGINE v1.6.1 LLM JUDGE: Check if LLM Judge is enabled
  defp llm_judge_enabled? do
    Application.get_env(:sparkline, :llm_judge_enabled, false) ||
      System.get_env("LLM_JUDGE_V1") == "1"
  end

  # ENGINE v1.6.1 LLM JUDGE: Apply genre-aware filtering to Tier 2 items
  defp apply_llm_genre_filtering(response, tier_2_items) do
    # Get content for genre detection
    content = response["content"] || ""

    case Sparkline.Analysis.LLMJudgeV1.judge(content) do
      {:ok, %{genre: genre}} when genre in ["insight", "reflection"] ->
        # For insight/reflection content, suppress headline hacks and viral tricks
        tier_2_items
        |> Enum.reject(fn item ->
          content_text = item["content"] || ""

          String.contains?(String.downcase(content_text), [
            "headline",
            "number",
            "emoji",
            "viral",
            "hack",
            "5 ways",
            "3 tips",
            "clickbait",
            "hook"
          ])
        end)

      {:ok, %{genre: genre}} when genre in ["how_to", "announcement"] ->
        # For how-to/announcement, keep practical advice
        tier_2_items

      _ ->
        # Default or on error, keep all items
        tier_2_items
    end
  end
end
