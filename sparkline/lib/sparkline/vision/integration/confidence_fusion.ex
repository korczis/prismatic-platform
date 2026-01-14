defmodule Sparkline.Vision.Integration.ConfidenceFusion do
  @moduledoc """
  Integrates visual analysis with epistemic confidence.

  CRITICAL RULE: Visual analysis can only maintain or decrease confidence.
  NEVER allow visuals to increase confidence above base epistemic level.

  This module enforces the fundamental principle that visual evidence should
  never be used to artificially inflate confidence. Visual analysis can:
  - Reveal inconsistencies (decreasing confidence)
  - Expose truth laundering (decreasing confidence)
  - Confirm existing analysis (maintaining confidence)
  - But NEVER increase confidence above the base epistemic assessment

  ## Confidence Adjustment Rules

  1. Truth laundering risk decreases confidence:
     - Critical risk: -0.20
     - High risk: -0.15
     - Medium risk: -0.10
     - Low risk: -0.05

  2. Low OCR confidence decreases overall confidence:
     - If OCR < 0.70: decrease by (0.70 - ocr_conf) * 0.5

  3. Visual inconsistencies decrease confidence:
     - Major inconsistency: -0.15
     - Minor inconsistency: -0.05

  4. Final enforcement: final_confidence = min(base, adjusted)
  """

  require Logger
  alias Sparkline.Vision.PerceptionResult

  @type confidence_result :: %{
          base_confidence: float(),
          visual_adjusted_confidence: float(),
          final_confidence: float(),
          adjustments: list(adjustment()),
          provenance: String.t(),
          transparency_report: String.t()
        }

  @type adjustment :: %{
          reason: String.t(),
          impact: float(),
          source: :truth_laundering | :ocr | :inconsistency | :enforcement
        }

  @doc """
  Fuse visual analysis results with base epistemic confidence.

  ## Parameters
  - base_epistemic_confidence: The original confidence from epistemic analysis (0.0-1.0)
  - vision_result: Complete vision analysis result including OCR
  - truth_laundering_result: Truth laundering detection result

  ## Returns
  A map containing:
  - base_confidence: Original epistemic confidence
  - visual_adjusted_confidence: Confidence after visual adjustments
  - final_confidence: Enforced final confidence (never > base)
  - adjustments: List of all adjustments applied
  - provenance: Explanation of confidence changes
  - transparency_report: Human-readable report
  """
  @spec fuse_confidence(float(), map(), map()) :: {:ok, confidence_result()} | {:error, term()}
  def fuse_confidence(base_epistemic_confidence, vision_result, truth_laundering_result)
      when is_number(base_epistemic_confidence) and
             base_epistemic_confidence >= 0.0 and
             base_epistemic_confidence <= 1.0 do
    # Start tracking adjustments
    adjustments = []
    current_confidence = base_epistemic_confidence

    # 1. Apply truth laundering risk adjustments (decrease only)
    {current_confidence, adjustments} =
      apply_truth_laundering_adjustment(
        current_confidence,
        truth_laundering_result,
        adjustments
      )

    # 2. Apply OCR confidence adjustments (decrease only)
    {current_confidence, adjustments} =
      apply_ocr_confidence_adjustment(
        current_confidence,
        vision_result,
        adjustments
      )

    # 3. Apply visual inconsistency adjustments (decrease only)
    {current_confidence, adjustments} =
      apply_inconsistency_adjustment(
        current_confidence,
        vision_result,
        adjustments
      )

    # 4. CRITICAL ENFORCEMENT: Never exceed base confidence
    {final_confidence, adjustments} =
      enforce_never_increase_rule(
        base_epistemic_confidence,
        current_confidence,
        adjustments
      )

    # 5. Generate provenance and transparency report
    provenance = generate_provenance(adjustments)

    transparency_report =
      generate_transparency_report(
        base_epistemic_confidence,
        final_confidence,
        adjustments
      )

    result = %{
      base_confidence: Float.round(base_epistemic_confidence, 3),
      visual_adjusted_confidence: Float.round(current_confidence, 3),
      final_confidence: Float.round(final_confidence, 3),
      adjustments: adjustments,
      provenance: provenance,
      transparency_report: transparency_report
    }

    {:ok, result}
  rescue
    error ->
      Logger.error("Confidence fusion failed: #{inspect(error)}")
      {:error, error}
  end

  def fuse_confidence(_, _, _) do
    {:error, :invalid_base_confidence}
  end

  # Apply truth laundering risk adjustments
  defp apply_truth_laundering_adjustment(confidence, truth_laundering_result, adjustments) do
    risk_level = Map.get(truth_laundering_result, :risk_level, :none)
    laundering_score = Map.get(truth_laundering_result, :score, 0.0)

    {decrease, reason} =
      case risk_level do
        :critical ->
          {0.20, "Critical truth laundering risk detected (score: #{laundering_score})"}

        :high ->
          {0.15, "High truth laundering risk: visual authority exceeds evidence quality"}

        :medium ->
          {0.10, "Medium truth laundering risk: presentation-evidence mismatch"}

        :low ->
          {0.05, "Low truth laundering risk: minor presentation concerns"}

        _ ->
          {0.0, nil}
      end

    if decrease > 0 do
      new_confidence = max(confidence - decrease, 0.0)

      adjustment = %{
        reason: reason,
        impact: -decrease,
        source: :truth_laundering
      }

      {new_confidence, [adjustment | adjustments]}
    else
      {confidence, adjustments}
    end
  end

  # Apply OCR confidence adjustments
  defp apply_ocr_confidence_adjustment(confidence, vision_result, adjustments) do
    ocr_confidence = safe_get_in(vision_result, [:ocr_result, :confidence], 1.0)

    if ocr_confidence < 0.70 do
      # Decrease proportionally to how bad the OCR confidence is
      decrease = (0.70 - ocr_confidence) * 0.5
      new_confidence = max(confidence - decrease, 0.0)

      adjustment = %{
        reason:
          "Low OCR confidence (#{Float.round(ocr_confidence * 100, 1)}%) reduces reliability",
        impact: -decrease,
        source: :ocr
      }

      {new_confidence, [adjustment | adjustments]}
    else
      {confidence, adjustments}
    end
  end

  # Apply visual inconsistency adjustments
  defp apply_inconsistency_adjustment(confidence, vision_result, adjustments) do
    # Check for various inconsistencies
    inconsistencies = detect_visual_inconsistencies(vision_result)

    if length(inconsistencies) > 0 do
      # Calculate total decrease based on inconsistencies
      total_decrease =
        Enum.reduce(inconsistencies, 0.0, fn inconsistency, acc ->
          case inconsistency.severity do
            :major -> acc + 0.15
            :minor -> acc + 0.05
            _ -> acc
          end
        end)

      # Cap maximum decrease from inconsistencies
      total_decrease = min(total_decrease, 0.30)
      new_confidence = max(confidence - total_decrease, 0.0)

      reasons = Enum.map(inconsistencies, & &1.description) |> Enum.join("; ")

      adjustment = %{
        reason: "Visual inconsistencies detected: #{reasons}",
        impact: -total_decrease,
        source: :inconsistency
      }

      {new_confidence, [adjustment | adjustments]}
    else
      {confidence, adjustments}
    end
  end

  # Detect visual inconsistencies in the analysis
  defp detect_visual_inconsistencies(vision_result) do
    inconsistencies = []

    # Check for hallucination warnings
    inconsistencies =
      if safe_get_in(vision_result, [:hallucination_check, :detected], false) do
        [
          %{
            severity: :major,
            description: "Potential hallucination detected in visual content"
          }
          | inconsistencies
        ]
      else
        inconsistencies
      end

    # Check for chart-data mismatches
    charts = safe_get_in(vision_result, [:visual_elements, :charts], [])

    mismatched_charts =
      Enum.filter(charts, fn chart ->
        Map.get(chart, :data_mismatch, false)
      end)

    inconsistencies =
      if length(mismatched_charts) > 0 do
        [
          %{
            severity: :major,
            description: "Chart data does not match displayed values"
          }
          | inconsistencies
        ]
      else
        inconsistencies
      end

    # Check for missing critical information
    inconsistencies =
      if missing_critical_info?(vision_result) do
        [
          %{
            severity: :minor,
            description: "Critical contextual information missing from visual"
          }
          | inconsistencies
        ]
      else
        inconsistencies
      end

    inconsistencies
  end

  # Check if critical information is missing
  defp missing_critical_info?(vision_result) do
    charts = safe_get_in(vision_result, [:visual_elements, :charts], [])

    # Charts without sources or labels are missing critical info
    # If there are charts and at least one is missing info, return true
    length(charts) > 0 and
      Enum.any?(charts, fn chart ->
        not Map.get(chart, :has_source, true) or
          not Map.get(chart, :has_axes_labels, true)
      end)
  end

  # CRITICAL: Enforce the never-increase rule
  defp enforce_never_increase_rule(base_confidence, current_confidence, adjustments) do
    if current_confidence > base_confidence do
      # This should never happen, but if it does, enforce the rule
      Logger.warning("""
      CRITICAL: Visual analysis attempted to increase confidence above base!
      Base: #{base_confidence}, Attempted: #{current_confidence}
      Enforcing never-increase rule.
      """)

      adjustment = %{
        reason: "Never-increase rule enforced: visual analysis cannot increase confidence",
        impact: base_confidence - current_confidence,
        source: :enforcement
      }

      {base_confidence, [adjustment | adjustments]}
    else
      {current_confidence, adjustments}
    end
  end

  # Generate provenance explanation
  defp generate_provenance(adjustments) do
    if Enum.empty?(adjustments) do
      "No visual adjustments applied. Confidence maintained at base level."
    else
      adjustment_descriptions =
        adjustments
        # Show in chronological order
        |> Enum.reverse()
        |> Enum.map(fn adj ->
          impact_str =
            if adj.impact < 0,
              do: "decreased by #{Float.round(abs(adj.impact), 3)}",
              else: "maintained"

          "#{adj.source}: #{impact_str} - #{adj.reason}"
        end)
        |> Enum.join("\n")

      "Visual analysis adjustments:\n#{adjustment_descriptions}"
    end
  end

  # Generate human-readable transparency report
  defp generate_transparency_report(base_confidence, final_confidence, adjustments) do
    base_pct = Float.round(base_confidence * 100, 1)
    final_pct = Float.round(final_confidence * 100, 1)

    if base_confidence == final_confidence do
      """
      Confidence Analysis:
      - Base epistemic confidence: #{base_pct}%
      - Visual analysis: No concerning patterns detected
      - Final confidence: #{final_pct}% (unchanged)

      Conclusion: Visual evidence supports the epistemic assessment.
      """
    else
      total_impact =
        adjustments
        |> Enum.map(& &1.impact)
        |> Enum.sum()
        |> abs()
        |> Float.round(3)

      decrease_pct = Float.round(total_impact * 100, 1)

      # Build adjustment summary
      adjustment_summary =
        adjustments
        |> Enum.reverse()
        |> Enum.map(fn adj ->
          impact_pct = Float.round(abs(adj.impact) * 100, 1)
          "- #{format_source(adj.source)}: -#{impact_pct}% (#{adj.reason})"
        end)
        |> Enum.join("\n")

      """
      Confidence Analysis:
      - Base epistemic confidence: #{base_pct}%
      - Visual analysis revealed concerning patterns:
      #{adjustment_summary}
      - Total confidence reduction: #{decrease_pct}%
      - Final confidence: #{final_pct}% (decreased from #{base_pct}%)

      Reason: Visual analysis revealed #{describe_concerns(adjustments)} reducing overall reliability.

      Recommendation: #{generate_recommendation(base_confidence, final_confidence, adjustments)}
      """
    end
  end

  # Format source for display
  defp format_source(:truth_laundering), do: "Truth laundering risk"
  defp format_source(:ocr), do: "OCR quality"
  defp format_source(:inconsistency), do: "Visual inconsistencies"
  defp format_source(:enforcement), do: "Rule enforcement"
  defp format_source(source), do: to_string(source)

  # Describe the main concerns found
  defp describe_concerns(adjustments) do
    sources =
      adjustments
      |> Enum.map(& &1.source)
      |> Enum.uniq()

    cond do
      :truth_laundering in sources and :ocr in sources ->
        "truth laundering risk and low text recognition confidence"

      :truth_laundering in sources ->
        "potential truth laundering through misleading visuals"

      :ocr in sources ->
        "poor text recognition quality"

      :inconsistency in sources ->
        "visual inconsistencies and missing information"

      true ->
        "quality concerns"
    end
  end

  # Generate actionable recommendation
  defp generate_recommendation(base_confidence, final_confidence, _adjustments) do
    decrease = base_confidence - final_confidence
    # Round to avoid floating point precision issues
    decrease_rounded = Float.round(decrease, 3)

    cond do
      decrease_rounded >= 0.20 ->
        "Exercise significant caution. Visual analysis revealed major concerns. Verify all claims independently."

      decrease_rounded >= 0.10 ->
        "Be skeptical of visual claims. Cross-reference with textual evidence and external sources."

      decrease_rounded >= 0.05 ->
        "Minor visual concerns detected. Standard verification recommended."

      true ->
        "Visual evidence aligns with epistemic assessment. Standard confidence applies."
    end
  end

  @doc """
  Quick validation to check if confidence fusion would decrease the score.
  Useful for pre-screening before full analysis.
  """
  @spec would_decrease_confidence?(map(), map()) :: boolean()
  def would_decrease_confidence?(vision_result, truth_laundering_result) do
    risk_level = Map.get(truth_laundering_result, :risk_level, :none)
    ocr_confidence = safe_get_in(vision_result, [:ocr_result, :confidence], 1.0)
    has_hallucination = safe_get_in(vision_result, [:hallucination_check, :detected], false)

    risk_level != :none or ocr_confidence < 0.70 or has_hallucination
  end

  # Safe nested access that works with both structs and maps
  # PerceptionResult is a struct and doesn't implement Access behaviour
  defp safe_get_in(%PerceptionResult{} = struct, keys, default) do
    # Convert struct to map for nested access
    map = Map.from_struct(struct)
    do_safe_get_in(map, keys, default)
  end

  defp safe_get_in(map, keys, default) when is_map(map) do
    do_safe_get_in(map, keys, default)
  end

  defp safe_get_in(_, _, default), do: default

  defp do_safe_get_in(nil, _, default), do: default
  defp do_safe_get_in(value, [], _default), do: value

  defp do_safe_get_in(map, [key | rest], default) when is_map(map) do
    case Map.get(map, key) do
      nil -> default
      value -> do_safe_get_in(value, rest, default)
    end
  end

  defp do_safe_get_in(_, _, default), do: default
end
