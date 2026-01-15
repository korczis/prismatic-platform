defmodule SparklineWeb.Api.V1.AnalysisJSON do
  @moduledoc """
  JSON view for Analysis API responses.
  """

  alias Sparkline.Analysis.Analysis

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

    # CANONICAL RESTORATION: Return FULL engine output with proper extraction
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

      # CANONICAL FIELDS RESTORATION - Direct from engine output
      # These were missing causing the regression
      counterfactuals: result["counterfactuals"],
      counterfactuals_total: get_in(result, ["counterfactuals", "scenario_count"]),
      counterfactuals_all: get_in(result, ["counterfactuals", "scenarios"]),
      distribution_simulation: result["distribution_simulation"],
      audience_resonance: result["audience_resonance"],

      # Meta information
      meta: extract_canonical_meta(result, analysis),

      # Interpretation layer
      interpretation: extract_canonical_interpretation(result, analysis),

      # Final analysis summary
      analysis: %{
        decision: result["verdict"] || get_in(result, ["decision_brief", "verdict"]) || false,
        score: analysis.confidence_score || result["confidence_score"],
        confidence: result["confidence_metrics"] || %{},
        epistemic_status: get_in(result, ["epistemic", "status"]),
        decision_label: determine_decision_label(result)
      }
    }

    # Add vision analysis if present
    if result["has_vision"] || result["vision_analysis"] do
      Map.put(base_result, :vision_analysis, render_vision_analysis(result["vision_analysis"]))
    else
      base_result
    end
  end

  defp render_result(_), do: nil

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
                type: s["type"] || s[:type],
                confidence: s["confidence"] || s[:confidence],
                description: s["description"] || s[:description] || s["reason"] || s[:reason]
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

  defp render_epistemic(nil), do: nil

  defp render_epistemic(epistemic) when is_map(epistemic) do
    %{
      confidence: epistemic["confidence"],
      uncertainty: epistemic["uncertainty"],
      signal_strength: epistemic["signals_strength"],
      evidence_count: length(epistemic["evidence"] || []),
      recommendation: epistemic["recommendation"]
    }
  end

  defp render_epistemic(_), do: nil

  defp render_epistemic_split(nil), do: nil

  defp render_epistemic_split(epistemic_split) when is_map(epistemic_split) do
    %{
      content_confidence:
        epistemic_split["content_confidence"] || epistemic_split[:content_confidence],
      model_confidence: epistemic_split["model_confidence"] || epistemic_split[:model_confidence],
      total_confidence: epistemic_split["total_confidence"] || epistemic_split[:total_confidence],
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
    if emoji_signal["detected"] || emoji_signal[:detected] do
      %{
        detected: true,
        count: emoji_signal["count"] || emoji_signal[:count],
        density: emoji_signal["density"] || emoji_signal[:density],
        emojis: emoji_signal["emojis"] || emoji_signal[:emojis] || [],
        effect_summary: emoji_signal["effect_summary"] || emoji_signal[:effect_summary],
        platform_impact: emoji_signal["platform_impact"] || emoji_signal[:platform_impact]
      }
    else
      nil
    end
  end

  defp render_emoji_signal(_), do: nil

  defp render_decision_brief(nil), do: nil

  defp render_decision_brief(brief) when is_map(brief) do
    %{
      confidence: brief["confidence"] || brief[:confidence],
      verdict: brief["verdict"] || brief[:verdict],
      platform: brief["platform"] || brief[:platform],
      strengths: brief["strengths"] || brief[:strengths] || [],
      limitations: brief["limitations"] || brief[:limitations] || [],
      improvements: brief["improvements"] || brief[:improvements] || [],
      viral_odds: brief["viral_odds"] || brief[:viral_odds],
      emoji_note: brief["emoji_note"] || brief[:emoji_note]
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
            gate_prob = data["gate_pass_probability"] || data[:gate_pass_probability]
            prob = data["probability"] || data[:probability]
            score = data["score"] || data[:score]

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
    if length(valid_gates) > 0 do
      valid_gates
      |> Enum.max_by(fn {_platform, gate_data} ->
        cond do
          is_map(gate_data) ->
            gate_data["gate_pass_probability"] || gate_data[:gate_pass_probability] ||
              gate_data["probability"] || gate_data[:probability] ||
              gate_data["score"] || gate_data[:score] || 0.0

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
          normalize_platform_value(summary["best_platform"] || summary[:best_platform]),
        best_platform_probability:
          summary["best_platform_probability"] || summary[:best_platform_probability] || 0.0,
        average_gate_probability:
          summary["average_gate_probability"] || summary[:average_gate_probability],
        viral_potential_detected:
          summary["viral_potential_detected"] || summary[:viral_potential_detected] || false,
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
                gate_data["probability"] || gate_data[:probability] || 0.0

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
                data["gate_pass_probability"] || data[:gate_pass_probability],
              "gate_type" => normalize_gate_type(data["gate_type"] || data[:gate_type]),
              "threshold" => data["threshold"] || data[:threshold],
              "measured_value" => data["measured_value"] || data[:measured_value],
              "passes_gate" => get_bool.("passes_gate", :passes_gate),
              "expected_reach_multiplier" =>
                data["expected_reach_multiplier"] || data[:expected_reach_multiplier],
              "notes" => data["notes"] || data[:notes],
              # Legacy field mapping for backward compatibility
              "probability" =>
                data["gate_pass_probability"] || data[:gate_pass_probability] ||
                  data["probability"] || data[:probability],
              "score" => data["score"] || data[:score],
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
    trait_data = result["trait_analysis"] || result["trait_profile"] || result[:trait_analysis]

    if trait_data && is_map(trait_data) do
      # Extract virality scores properly from the virality_scores nested structure
      virality_scores = trait_data["virality_scores"] || trait_data[:virality_scores] || %{}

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
        personality_traits:
          extract_trait_category(trait_data, [
            "openness",
            "conscientiousness",
            "extraversion",
            "agreeableness",
            "neuroticism"
          ]),
        communication_traits:
          extract_trait_category(trait_data, [
            "assertiveness",
            "enthusiasm",
            "warmth"
          ]),
        cognitive_traits:
          extract_trait_category(trait_data, [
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
      # Try both string and atom keys
      value = trait_data[trait_name] || trait_data[String.to_atom(trait_name)]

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

    if length(all_traits) > 0, do: all_traits, else: nil
  end

  defp categorize_trait_name(trait_name) when is_binary(trait_name) do
    cond do
      trait_name in [
        "openness",
        "conscientiousness",
        "extraversion",
        "agreeableness",
        "neuroticism"
      ] ->
        "personality"

      trait_name in ["assertiveness", "enthusiasm", "warmth"] ->
        "communication"

      trait_name in ["analytical_thinking", "creativity", "curiosity"] ->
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

    if length(numeric_values) >= 3 do
      mean = Enum.sum(numeric_values) / length(numeric_values)

      variance =
        Enum.reduce(numeric_values, 0, fn v, acc ->
          acc + :math.pow(v - mean, 2)
        end) / length(numeric_values)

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
    # Normalize the complete virality scores structure
    %{
      viral_potential:
        normalize_trait_score(
          virality_scores["viral_potential"] || virality_scores[:viral_potential]
        ),
      subscores: normalize_subscores(virality_scores["subscores"] || virality_scores[:subscores]),
      reach_score:
        normalize_trait_score(virality_scores["reach_score"] || virality_scores[:reach_score]),
      share_score:
        normalize_trait_score(virality_scores["share_score"] || virality_scores[:share_score]),
      comment_score:
        normalize_trait_score(virality_scores["comment_score"] || virality_scores[:comment_score]),
      risk_score:
        normalize_trait_score(virality_scores["risk_score"] || virality_scores[:risk_score]),
      confidence:
        normalize_trait_score(virality_scores["confidence"] || virality_scores[:confidence]),
      dominant_category:
        virality_scores["dominant_category"] || virality_scores[:dominant_category]
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp normalize_virality_scores(_), do: nil

  defp normalize_subscores(nil), do: nil

  defp normalize_subscores(subscores) when is_map(subscores) do
    %{
      emotional_contagion:
        normalize_trait_score(subscores["emotional_contagion"] || subscores[:emotional_contagion]),
      social_amplification:
        normalize_trait_score(
          subscores["social_amplification"] || subscores[:social_amplification]
        ),
      content_shareability:
        normalize_trait_score(
          subscores["content_shareability"] || subscores[:content_shareability]
        ),
      engagement_triggers:
        normalize_trait_score(subscores["engagement_triggers"] || subscores[:engagement_triggers])
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp normalize_subscores(_), do: nil

  # Extract canonical meta information from engine output
  defp extract_canonical_meta(result, analysis) do
    %{
      deterministic: result["deterministic_seed"] != nil,
      timestamp: result["timestamp"] || analysis.inserted_at,
      warnings: result["epistemic_warnings"] || [],
      request_id: analysis.id,
      processing_time_ms: analysis.processing_time_ms || result["processing_time_ms"],
      engine_version: result["api_version"] || "1.0.0",
      vision_info: extract_vision_meta(result)
    }
  end

  defp extract_vision_meta(result) do
    if result["has_vision"] || result["vision_analysis"] do
      %{
        has_vision: true,
        vision_status: get_in(result, ["vision_analysis", "status"]) || "completed",
        vision_confidence: get_in(result, ["vision_analysis", "confidence"])
      }
    else
      nil
    end
  end

  # Extract canonical interpretation layer from engine output
  defp extract_canonical_interpretation(result, analysis) do
    %{
      summary: analysis.result_summary || generate_summary_from_result(result),
      headline: get_in(result, ["decision_brief", "verdict"]) || generate_headline(result),
      what_is_happening: extract_what_is_happening(result),
      why_this_limits: extract_why_this_limits(result)
    }
  end

  defp generate_summary_from_result(result) do
    confidence = result["confidence_score"] || 0.5
    viral_potential = result["viral_potential"] || 0.3

    cond do
      confidence >= 0.8 && viral_potential >= 0.7 ->
        "High-confidence analysis indicates strong viral potential with excellent engagement indicators."

      confidence >= 0.6 ->
        "Moderate confidence analysis with identified optimization opportunities."

      true ->
        "Analysis complete with actionable insights for content improvement."
    end
  end

  defp generate_headline(result) do
    verdict = get_in(result, ["decision_brief", "verdict"])

    cond do
      verdict == true || verdict == "post" ->
        "Ready to Post - Strong Engagement Expected"

      verdict == "optimize" ->
        "Optimize Before Posting - Clear Improvements Available"

      true ->
        "Content Analyzed - Review Recommendations"
    end
  end

  defp extract_what_is_happening(result) do
    # Extract key patterns and signals from the analysis
    signals = result["weak_signals"] || []
    epistemic = result["epistemic"] || %{}

    if length(signals) > 0 do
      "Analysis detected #{length(signals)} signals affecting content performance. " <>
        "Epistemic confidence: #{epistemic["confidence"] || "unknown"}."
    else
      "Standard content pattern detected with typical engagement characteristics."
    end
  end

  defp extract_why_this_limits(result) do
    # Extract limiting factors from counterfactuals and recommendations
    counterfactuals = result["counterfactuals"] || %{}
    scenarios = counterfactuals["scenarios"] || []

    if length(scenarios) > 0 do
      top_scenario = List.first(scenarios) || %{}

      "Primary limitation: #{top_scenario["description"] || "suboptimal timing/format"}. " <>
        "Potential improvement: #{format_percentage(top_scenario["predicted_improvement"])}."
    else
      "No significant limitations detected. Content is well-optimized for the platform."
    end
  end

  defp determine_decision_label(result) do
    verdict = get_in(result, ["decision_brief", "verdict"])
    confidence = result["confidence_score"] || 0.5

    cond do
      verdict == true || verdict == "post" -> "RECOMMENDED"
      verdict == "optimize" -> "OPTIMIZE_FIRST"
      confidence < 0.4 -> "NOT_RECOMMENDED"
      true -> "REVIEW_NEEDED"
    end
  end

  defp format_percentage(nil), do: "N/A"

  defp format_percentage(value) when is_number(value) do
    "#{Float.round(value * 100, 1)}%"
  end

  defp format_percentage(_), do: "N/A"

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
end
