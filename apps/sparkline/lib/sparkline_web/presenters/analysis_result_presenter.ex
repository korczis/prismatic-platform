defmodule SparklineWeb.Presenters.AnalysisResultPresenter do
  @moduledoc """
  Presenter for normalizing analysis results for consistent UI display.

  Handles both nested vision_analysis schema and any legacy flat schemas
  to provide a consistent interface for templates.
  """

  @doc """
  Normalizes an analysis result into a consistent format for UI display.

  Extracts data from nested vision_analysis structure and provides
  safe defaults for missing or invalid data.

  ## Examples

      iex> result_data = %{
      ...>   "vision_analysis" => %{
      ...>     "perception" => %{"scene_description" => "A professional image"},
      ...>     "confidence" => %{"base" => 0.75, "final" => 0.70},
      ...>     "truth_laundering" => %{"risk_level" => :low}
      ...>   }
      ...> }
      iex> normalize_analysis_result(result_data)
      %{
        scene_description: "A professional image",
        vision_confidence_base: 0.75,
        vision_confidence_final: 0.70,
        truth_laundering_risk: :low,
        # ... other fields
      }
  """
  @spec normalize_analysis_result(map()) :: map()
  def normalize_analysis_result(result_data) when is_map(result_data) do
    vision_analysis = Map.get(result_data, "vision_analysis", %{})
    analysis = Map.get(result_data, "analysis", %{})

    # Extract vision confidence values
    vision_final_confidence = safe_get_in(vision_analysis, ["confidence", "final"])
    analysis_total_confidence = safe_get_in(analysis, ["confidence", "total"])

    # Calculate epistemic confidence - prioritize vision confidence when available
    epistemic_confidence =
      case {vision_final_confidence, analysis_total_confidence} do
        # Vision confidence is more direct/epistemic
        {vc, _} when is_number(vc) -> vc
        # Fall back to analysis confidence
        {_, ac} when is_number(ac) -> ac
        _ -> nil
      end

    # Performance score is always from analysis
    performance_score = analysis["score"]

    # Calculate epistemic status based on epistemic confidence
    epistemic_status_calculated = calculate_epistemic_status(epistemic_confidence)

    # Confidence fallback logic for backward compatibility
    {summary_confidence, confidence_source} =
      determine_summary_confidence_semantic(analysis, vision_analysis)

    %{
      # Vision Analysis Fields
      scene_description: safe_get_in(vision_analysis, ["perception", "scene_description"]),
      extracted_text: safe_get_in(vision_analysis, ["perception", "extracted_text"]),

      # Vision Confidence
      vision_confidence_base: safe_get_in(vision_analysis, ["confidence", "base"]),
      vision_confidence_final: safe_get_in(vision_analysis, ["confidence", "final"]),

      # Truth Laundering
      truth_laundering_risk: safe_get_in(vision_analysis, ["truth_laundering", "risk_level"]),
      truth_laundering_message:
        safe_get_in(vision_analysis, ["truth_laundering", "warning_message"]),

      # Warnings
      warnings: normalize_warnings(vision_analysis["warnings"]),

      # Semantic Analysis Fields
      epistemic_confidence: epistemic_confidence,
      performance_score: performance_score,

      # Legacy fields for backward compatibility
      overall_confidence: analysis["confidence"],
      summary_confidence: summary_confidence,
      summary_confidence_source: confidence_source,
      # Performance score (not epistemic confidence)
      score: performance_score,
      decision: analysis["decision"],
      # Use calculated epistemic status
      epistemic_status: epistemic_status_calculated,

      # Vision Status (vision_analysis is always a map, check if non-empty)
      has_vision: map_size(vision_analysis) > 0,
      vision_status: vision_analysis["status"]
    }
  end

  def normalize_analysis_result(_), do: %{}

  @doc """
  Formats a numeric score for display, handling nil and avoiding misleading zeros.

  Returns "—" for nil values to distinguish from actual 0.0 scores.
  """
  @spec format_score_safe(any()) :: String.t()
  def format_score_safe(nil), do: "—"
  def format_score_safe(score) when is_float(score), do: "#{Float.round(score, 2)}"
  def format_score_safe(score) when is_integer(score), do: "#{score}"
  def format_score_safe(score), do: "#{score}"

  @doc """
  Formats credits used, avoiding negative zero display.

  Ensures -0.0 is displayed as 0.00.
  """
  @spec format_credits_used(any()) :: String.t()
  def format_credits_used(credits) when is_number(credits) do
    normalized = max(0, credits)

    if normalized == 0 do
      "0.00"
    else
      # Convert to float if needed to avoid Float.round error on integers
      float_val = normalized * 1.0
      "#{Float.round(float_val, 2)}"
    end
  end

  def format_credits_used(_), do: "0.00"

  @doc """
  Formats truth laundering risk level for display.

  Converts atoms to human-readable strings.
  """
  @spec format_truth_laundering_risk(any()) :: String.t()
  def format_truth_laundering_risk(nil), do: "none"
  def format_truth_laundering_risk(risk) when is_atom(risk), do: Atom.to_string(risk)
  def format_truth_laundering_risk(risk) when is_binary(risk), do: risk
  def format_truth_laundering_risk(_), do: "unknown"

  # Private helper functions

  # Determines the summary confidence with semantic priority.
  # Prioritizes epistemic confidence over generic confidence values.
  # Returns {confidence, source} where source is :epistemic, :analysis, :vision, or nil.
  @spec determine_summary_confidence_semantic(map(), map()) :: {float() | nil, atom() | nil}
  defp determine_summary_confidence_semantic(analysis, vision_analysis) do
    cond do
      # Prioritize epistemic confidence (most semantically clear)
      is_number(analysis["epistemic_confidence"]) ->
        {analysis["epistemic_confidence"], :epistemic}

      # Fall back to generic analysis confidence
      is_number(analysis["confidence"]) ->
        {analysis["confidence"], :analysis}

      # Fall back to vision confidence final
      is_number(safe_get_in(vision_analysis, ["confidence", "final"])) ->
        {safe_get_in(vision_analysis, ["confidence", "final"]), :vision}

      # No confidence available
      true ->
        {nil, nil}
    end
  end

  defp safe_get_in(data, keys, default \\ nil)
  defp safe_get_in(nil, _keys, default), do: default
  defp safe_get_in(data, [], _default), do: data

  defp safe_get_in(data, [key | rest], default) when is_map(data) do
    case Map.get(data, key) do
      nil -> default
      value -> safe_get_in(value, rest, default)
    end
  end

  defp safe_get_in(_, _, default), do: default

  defp normalize_warnings(nil), do: []

  defp normalize_warnings(warnings) when is_list(warnings) do
    warnings
    |> Enum.map(&normalize_single_warning/1)
    |> Enum.reject(&is_nil/1)
  end

  defp normalize_warnings(_), do: []

  defp normalize_single_warning(warning) when is_binary(warning), do: warning
  defp normalize_single_warning(%{message: message}) when is_binary(message), do: message
  defp normalize_single_warning(%{"message" => message}) when is_binary(message), do: message

  defp normalize_single_warning(warning) when is_map(warning) do
    # Fallback: JSON encode complex warning structures
    case Jason.encode(warning) do
      {:ok, json} -> json
      _ -> nil
    end
  end

  defp normalize_single_warning(_), do: nil

  # Public helper functions for semantic clarity testing

  @doc """
  Maps decision strings to semantically clear user-facing labels.
  "Do not post" is reserved for safety violations only.
  """
  @spec map_decision(String.t() | nil) :: String.t()
  def map_decision(nil), do: "Review needed"
  def map_decision("safety_violation"), do: "Do not post"
  def map_decision("low_quality"), do: "Skip - focus on higher impact"
  def map_decision("needs_improvement"), do: "Improve before posting"
  def map_decision("high_quality"), do: "Post immediately"
  def map_decision(decision), do: decision

  @doc """
  Calculates epistemic status based on epistemic confidence level.
  This is separate from performance score.
  """
  @spec calculate_epistemic_status(float() | nil) :: String.t()
  def calculate_epistemic_status(nil), do: "unknown"
  def calculate_epistemic_status(confidence) when confidence >= 0.7, do: "high_confidence"
  def calculate_epistemic_status(confidence) when confidence >= 0.5, do: "moderate_confidence"
  def calculate_epistemic_status(confidence) when confidence >= 0.3, do: "low_confidence"
  def calculate_epistemic_status(_), do: "insufficient_signal"
end
