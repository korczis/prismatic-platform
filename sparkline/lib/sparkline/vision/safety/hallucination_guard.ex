defmodule Sparkline.Vision.Safety.HallucinationGuard do
  @moduledoc """
  Enforces the "No Hallucinations Contract" for vision analysis.

  ## Core Principle
  NEVER invent information that isn't visibly present.

  ## Zero Tolerance Policy
  - ANY text with confidence < 70% → marked as [UNREADABLE]
  - NEVER interpolate or guess missing text
  - NEVER increase confidence artificially
  - PRESERVE original attempts for audit trail
  - WARN users about unreadable regions

  ## Safety Thresholds
  - OCR Confidence Threshold: 70% (0.70)
  - Text below threshold marked as [UNREADABLE]
  - Original OCR attempts preserved in metadata
  - All low-confidence regions tracked and reported
  """

  require Logger

  @ocr_confidence_threshold 0.70
  @unreadable_label "[UNREADABLE]"
  @inference_label "[INFERENCE]"

  @doc """
  Apply hallucination guard to perception results.

  Enforces strict confidence thresholds:
  1. Scan all OCR text regions
  2. Check confidence against threshold (70%)
  3. Mark low-confidence as [UNREADABLE]
  4. Preserve original in metadata
  5. Generate warnings for affected regions

  ## Example

      iex> perception_result = %{
      ...>   text_regions: [
      ...>     %{text: "Clear text", confidence: 0.95},
      ...>     %{text: "Fuzzy text", confidence: 0.45}
      ...>   ]
      ...> }
      iex> {:ok, guarded} = apply_guard(perception_result)
      iex> Enum.at(guarded.text_regions, 1).text
      "[UNREADABLE]"
  """
  @spec apply_guard(map() | {:ok, map()} | {:error, term()}) :: {:ok, map()} | {:error, term()}
  def apply_guard(perception_result) do
    # Normalize input: handle both direct map and {:ok, map} tuple
    case normalize_perception_input(perception_result) do
      {:ok, normalized_result} ->
        apply_guard_to_result(normalized_result)

      {:error, _reason} = error ->
        error
    end
  end

  defp apply_guard_to_result(perception_result) do
    guarded_regions =
      perception_result
      |> Map.get(:text_regions, [])
      |> Enum.map(&apply_threshold_enforcement/1)

    ocr_text_blocks =
      perception_result
      |> Map.get(:ocr_blocks, [])
      |> Enum.map(&apply_threshold_enforcement/1)

    warnings = generate_guard_warnings(guarded_regions ++ ocr_text_blocks)
    metadata = generate_guard_metadata(guarded_regions ++ ocr_text_blocks)

    guarded_result =
      perception_result
      |> Map.put(:text_regions, guarded_regions)
      |> Map.put(:ocr_blocks, ocr_text_blocks)
      |> Map.put(:hallucination_guard_warnings, warnings)
      |> Map.put(:hallucination_guard_metadata, metadata)
      |> Map.put(:guard_applied, true)
      |> Map.put(:guard_timestamp, DateTime.utc_now())

    {:ok, guarded_result}
  rescue
    e ->
      Logger.error("Hallucination guard failed: #{inspect(e)}")
      {:error, {:guard_failure, e}}
  end

  # Normalize perception input to handle various formats
  defp normalize_perception_input({:ok, result}) when is_map(result) do
    # Unwrap tuple format
    {:ok, result}
  end

  defp normalize_perception_input({:error, _reason} = error) do
    # Pass through errors
    error
  end

  defp normalize_perception_input(%Sparkline.Vision.PerceptionResult{} = result) do
    # Already a PerceptionResult struct, convert to map
    {:ok, Map.from_struct(result)}
  end

  defp normalize_perception_input(result) when is_map(result) do
    # Direct map, use as-is
    {:ok, result}
  end

  defp normalize_perception_input(other) do
    # Invalid input type
    Logger.error("Invalid perception input type: #{inspect(other)}")
    {:error, {:invalid_perception_input, other}}
  end

  @doc """
  Mark low-confidence region as unreadable.

  Preserves original OCR attempt in metadata for debugging.
  """
  @spec mark_low_confidence_region(map()) :: map()
  def mark_low_confidence_region(region) do
    %{
      text: @unreadable_label,
      original_attempt: Map.get(region, :text),
      original_confidence: Map.get(region, :confidence),
      marked: true,
      marked_at: DateTime.utc_now(),
      reason:
        "Confidence #{Map.get(region, :confidence, 0)} below threshold #{@ocr_confidence_threshold}",
      position: Map.get(region, :position),
      bounds: Map.get(region, :bounds)
    }
  end

  # Apply threshold enforcement to a single region
  defp apply_threshold_enforcement(region) when is_map(region) do
    confidence = Map.get(region, :confidence, 0.0)

    if confidence < @ocr_confidence_threshold do
      # Mark as unreadable but preserve original
      marked = mark_low_confidence_region(region)
      Map.merge(region, marked)
    else
      # Keep high-confidence text as-is
      Map.put(region, :guard_passed, true)
    end
  end

  defp apply_threshold_enforcement(region), do: region

  # Generate warnings for all unreadable regions
  defp generate_guard_warnings(regions) do
    unreadable_regions = Enum.filter(regions, &Map.get(&1, :marked, false))

    if Enum.any?(unreadable_regions) do
      unreadable_count = Enum.count(unreadable_regions)

      [
        %{
          type: :hallucination_guard,
          severity: :warning,
          message:
            "#{unreadable_count} text region(s) marked as [UNREADABLE] due to low confidence",
          affected_regions: unreadable_count,
          threshold: @ocr_confidence_threshold,
          timestamp: DateTime.utc_now()
        }
      ]
    else
      []
    end
  end

  # Generate metadata for audit trail
  defp generate_guard_metadata(regions) do
    %{
      total_regions: Enum.count(regions),
      readable_regions: Enum.count(regions, &(not Map.get(&1, :marked, false))),
      unreadable_regions: Enum.count(regions, &Map.get(&1, :marked, false)),
      original_attempts:
        regions
        |> Enum.filter(&Map.get(&1, :marked, false))
        |> Enum.map(fn r ->
          %{
            original_text: Map.get(r, :original_attempt),
            confidence: Map.get(r, :original_confidence),
            position: Map.get(r, :position),
            reason: Map.get(r, :reason)
          }
        end),
      threshold_used: @ocr_confidence_threshold,
      guard_version: "1.0.0",
      applied_at: DateTime.utc_now()
    }
  end

  @doc """
  Validate extracted content against perception data to prevent hallucinations.

  Returns validated content with appropriate labels and warnings.
  """
  @spec validate(map(), map()) :: {:ok, map()} | {:error, term()}
  def validate(extracted_content, perception_result) do
    with {:ok, validated_text} <-
           validate_text_visibility(
             extracted_content.visible_text,
             perception_result
           ),
         {:ok, validated_sources} <- validate_sources(extracted_content, perception_result),
         {:ok, validated_inferences} <- label_inferences(extracted_content),
         {:ok, _clarity_check} <- validate_clarity_threshold(validated_text) do
      warnings =
        collect_validation_warnings(
          validated_text,
          validated_sources,
          validated_inferences
        )

      validated_content = %{
        extracted_content
        | visible_text: validated_text,
          sources: validated_sources,
          inferences: validated_inferences,
          warnings: warnings,
          confidence: calculate_overall_confidence(validated_text)
      }

      {:ok, validated_content}
    else
      {:error, reason} -> {:error, {:validation_failed, reason}}
    end
  end

  @doc """
  Check if text extraction claims match what's visible in the perception data.
  """
  def validate_text_visibility(text_segments, perception_result) when is_map(text_segments) do
    validated_segments =
      text_segments
      |> Enum.map(fn {key, segment} ->
        validated = validate_single_segment(segment, perception_result)
        {key, validated}
      end)
      |> Enum.into(%{})

    {:ok, validated_segments}
  end

  def validate_text_visibility(text_segments, perception_result) when is_list(text_segments) do
    validated = Enum.map(text_segments, &validate_single_segment(&1, perception_result))
    {:ok, validated}
  end

  def validate_text_visibility(_, _), do: {:ok, %{}}

  # Validate a single text segment - STRICT ENFORCEMENT
  defp validate_single_segment(segment, _perception_result) when is_map(segment) do
    confidence = Map.get(segment, :confidence, 0.0)
    text = Map.get(segment, :text, "")

    cond do
      # Confidence above threshold - keep as is
      confidence >= @ocr_confidence_threshold ->
        Map.put(segment, :guard_passed, true)

      # ANY confidence below 70% threshold - mark as UNREADABLE
      # NO EXCEPTIONS - strict enforcement for hallucination prevention
      true ->
        %{
          segment
          | text: @unreadable_label,
            marked_unreadable: true,
            original_attempt: text,
            original_confidence: confidence,
            reason: "Confidence #{confidence} below threshold #{@ocr_confidence_threshold}"
        }
    end
  end

  defp validate_single_segment(text, _perception) when is_binary(text) do
    %{text: text, confidence: 1.0}
  end

  defp validate_single_segment(other, _), do: other

  # Safely get field from perception result (handles both struct and map)
  defp safe_get_perception_field(%Sparkline.Vision.PerceptionResult{} = pr, field, default) do
    Map.get(pr, field, default)
  end

  defp safe_get_perception_field(map, field, default) when is_map(map) do
    Map.get(map, field, default)
  end

  defp safe_get_perception_field(_, _, default), do: default

  @doc """
  Validate that no sources or citations are invented.
  """
  def validate_sources(extracted_content, perception_result) do
    claimed_sources = Map.get(extracted_content, :sources, [])
    visible_sources = extract_visible_sources(perception_result)

    validated_sources =
      Enum.map(claimed_sources, fn source ->
        if source_is_visible?(source, visible_sources) do
          %{source | verified: true}
        else
          %{
            source
            | verified: false,
              warning: "Source not clearly visible in image",
              marked_as_inference: true
          }
        end
      end)

    {:ok, validated_sources}
  end

  # Extract sources that are actually visible
  defp extract_visible_sources(perception_result) do
    # Handle both struct and map access safely
    text = safe_get_perception_field(perception_result, :raw_text, "")

    # Look for common source patterns
    source_patterns = [
      ~r/[Ss]ource:?\s*([^\n]+)/,
      ~r/[Dd]ata:?\s*([^\n]+)/,
      ~r/[Vv]ia:?\s*([^\n]+)/,
      ~r/\([Ss]ource:?\s*([^)]+)\)/
    ]

    Enum.flat_map(source_patterns, fn pattern ->
      Regex.scan(pattern, text)
      |> Enum.map(fn [_, source] -> String.trim(source) end)
    end)
  end

  # Check if a source appears in visible sources
  defp source_is_visible?(source, visible_sources) do
    source_text = Map.get(source, :text, "") |> String.downcase()

    Enum.any?(visible_sources, fn visible ->
      String.downcase(visible) |> String.contains?(source_text)
    end)
  end

  @doc """
  Label all interpretations and inferences explicitly.
  """
  def label_inferences(extracted_content) do
    inferences = []

    # Check for interpretation-based content
    inferences = inferences ++ check_chart_interpretations(extracted_content)
    inferences = inferences ++ check_trend_claims(extracted_content)
    inferences = inferences ++ check_causal_claims(extracted_content)

    labeled_inferences =
      Enum.map(inferences, fn inference ->
        %{
          type: inference.type,
          claim: inference.claim,
          confidence: inference.confidence,
          label: @inference_label,
          based_on: inference.evidence
        }
      end)

    {:ok, labeled_inferences}
  end

  # Check for chart trend interpretations
  defp check_chart_interpretations(content) do
    charts = get_in(content, [:visual_elements, :charts]) || []

    Enum.flat_map(charts, fn chart ->
      if Map.get(chart, :visual_trend) do
        [
          %{
            type: :chart_trend,
            claim: "Chart shows #{chart.visual_trend} trend",
            confidence: 0.7,
            evidence: "Visual pattern in chart"
          }
        ]
      else
        []
      end
    end)
  end

  # Check for trend claims in text
  defp check_trend_claims(content) do
    text = get_all_text(content)

    trend_patterns = [
      {~r/increas\w+/i, "increase"},
      {~r/decreas\w+/i, "decrease"},
      {~r/grow\w+/i, "growth"},
      {~r/declin\w+/i, "decline"}
    ]

    Enum.flat_map(trend_patterns, fn {pattern, trend_type} ->
      if Regex.match?(pattern, text) do
        [
          %{
            type: :trend_claim,
            claim: "Text claims #{trend_type}",
            confidence: 0.6,
            evidence: "Text pattern match"
          }
        ]
      else
        []
      end
    end)
  end

  # Check for causal claims
  defp check_causal_claims(content) do
    text = get_all_text(content)

    causal_patterns = [
      ~r/\bcaus\w+/i,
      ~r/\bresult\w+ in\b/i,
      ~r/\blead\w+ to\b/i,
      ~r/\bdue to\b/i
    ]

    if Enum.any?(causal_patterns, &Regex.match?(&1, text)) do
      [
        %{
          type: :causal_claim,
          claim: "Text contains causal reasoning",
          confidence: 0.5,
          evidence: "Causal language detected"
        }
      ]
    else
      []
    end
  end

  # Extract all text from content
  defp get_all_text(content) do
    text_parts = []

    # Get visible text
    text_parts =
      if visible = Map.get(content, :visible_text) do
        text_parts ++ extract_text_from_structure(visible)
      else
        text_parts
      end

    # Get caption if present
    text_parts =
      if caption = Map.get(content, :caption) do
        [caption | text_parts]
      else
        text_parts
      end

    Enum.join(text_parts, " ")
  end

  # Extract text from nested structure
  defp extract_text_from_structure(structure) when is_map(structure) do
    Enum.flat_map(structure, fn {_key, value} ->
      extract_text_from_structure(value)
    end)
  end

  defp extract_text_from_structure(structure) when is_list(structure) do
    Enum.flat_map(structure, &extract_text_from_structure/1)
  end

  defp extract_text_from_structure(text) when is_binary(text), do: [text]
  defp extract_text_from_structure(_), do: []

  @doc """
  Validate that unclear content is properly marked.
  """
  def validate_clarity_threshold(validated_text) do
    unclear_count = count_unclear_segments(validated_text)
    total_count = count_total_segments(validated_text)

    if total_count > 0 do
      clarity_ratio = 1 - unclear_count / total_count

      if clarity_ratio < 0.3 do
        {:error, :too_much_unclear_content}
      else
        {:ok, %{clarity_ratio: clarity_ratio, unclear_segments: unclear_count}}
      end
    else
      {:ok, %{clarity_ratio: 1.0, unclear_segments: 0}}
    end
  end

  # Count unclear segments
  defp count_unclear_segments(text_data) when is_map(text_data) do
    text_data
    |> Map.values()
    |> Enum.count(fn segment ->
      is_map(segment) and
        (Map.get(segment, :marked_unreadable) or
           Map.get(segment, :marked_as_inference))
    end)
  end

  defp count_unclear_segments(text_data) when is_list(text_data) do
    Enum.count(text_data, fn segment ->
      is_map(segment) and
        (Map.get(segment, :marked_unreadable) or
           Map.get(segment, :marked_as_inference))
    end)
  end

  defp count_unclear_segments(_), do: 0

  # Count total segments
  defp count_total_segments(text_data) when is_map(text_data) do
    map_size(text_data)
  end

  defp count_total_segments(text_data) when is_list(text_data) do
    Enum.count(text_data)
  end

  defp count_total_segments(_), do: 0

  # Calculate overall confidence score
  defp calculate_overall_confidence(validated_text) do
    confidences = extract_confidences(validated_text)

    if Enum.empty?(confidences) do
      # Default medium confidence
      0.5
    else
      Enum.sum(confidences) / Enum.count(confidences)
    end
  end

  # Extract confidence values from validated text
  defp extract_confidences(data) when is_map(data) do
    data
    |> Map.values()
    |> Enum.flat_map(&extract_confidences/1)
  end

  defp extract_confidences(data) when is_list(data) do
    Enum.flat_map(data, &extract_confidences/1)
  end

  defp extract_confidences(%{confidence: conf}) when is_number(conf) do
    [conf]
  end

  defp extract_confidences(_), do: []

  # Collect all validation warnings
  defp collect_validation_warnings(validated_text, validated_sources, inferences) do
    warnings = []

    # Check for unreadable content - PRIORITY WARNING
    unclear_count = count_unclear_segments(validated_text)

    warnings =
      if unclear_count > 0 do
        [
          %{
            type: :unreadable_content,
            severity: :high,
            message: "#{unclear_count} text regions marked as [UNREADABLE] due to low confidence",
            threshold: @ocr_confidence_threshold
          }
          | warnings
        ]
      else
        warnings
      end

    # Check for unverified sources
    unverified =
      Enum.filter(validated_sources, fn s ->
        Map.get(s, :verified) == false
      end)

    warnings =
      if Enum.any?(unverified) do
        unverified_count = Enum.count(unverified)

        [
          %{
            type: :unverified_sources,
            severity: :medium,
            message: "#{unverified_count} sources could not be verified",
            sources: Enum.map(unverified, &Map.get(&1, :text))
          }
          | warnings
        ]
      else
        warnings
      end

    # Check for many inferences
    inference_count = Enum.count(inferences)

    warnings =
      if inference_count > 3 do
        [
          %{
            type: :multiple_inferences,
            severity: :low,
            message: "#{inference_count} interpretations marked as inference",
            inference_types: Enum.map(inferences, &Map.get(&1, :type))
          }
          | warnings
        ]
      else
        warnings
      end

    warnings
  end

  @doc """
  Generate comprehensive audit report for all guard actions.

  Returns detailed report of all regions processed, thresholds applied,
  and original OCR attempts for debugging.
  """
  @spec generate_audit_report(map()) :: map()
  def generate_audit_report(guarded_result) do
    all_regions =
      Map.get(guarded_result, :text_regions, []) ++
        Map.get(guarded_result, :ocr_blocks, [])

    %{
      timestamp: DateTime.utc_now(),
      guard_version: "1.0.0",
      configuration: %{
        ocr_confidence_threshold: @ocr_confidence_threshold,
        unreadable_label: @unreadable_label,
        inference_label: @inference_label
      },
      statistics: %{
        total_regions_processed: Enum.count(all_regions),
        regions_passed: Enum.count(all_regions, &Map.get(&1, :guard_passed, false)),
        regions_marked_unreadable:
          Enum.count(all_regions, &Map.get(&1, :marked_unreadable, false)),
        regions_marked_inference:
          Enum.count(all_regions, &Map.get(&1, :marked_as_inference, false))
      },
      unreadable_regions:
        all_regions
        |> Enum.filter(&Map.get(&1, :marked_unreadable, false))
        |> Enum.map(fn r ->
          %{
            original_text: Map.get(r, :original_attempt),
            confidence: Map.get(r, :original_confidence),
            position: Map.get(r, :position),
            bounds: Map.get(r, :bounds),
            reason: Map.get(r, :reason)
          }
        end),
      confidence_distribution: calculate_confidence_distribution(all_regions),
      warnings: Map.get(guarded_result, :hallucination_guard_warnings, [])
    }
  end

  # Calculate confidence distribution for analysis
  defp calculate_confidence_distribution(regions) do
    confidences =
      regions
      |> Enum.map(&Map.get(&1, :confidence, 0))
      |> Enum.filter(&is_number/1)

    if Enum.empty?(confidences) do
      %{min: 0, max: 0, mean: 0, below_threshold: 0, above_threshold: 0}
    else
      %{
        min: Enum.min(confidences),
        max: Enum.max(confidences),
        mean: Enum.sum(confidences) / Enum.count(confidences),
        below_threshold: Enum.count(confidences, &(&1 < @ocr_confidence_threshold)),
        above_threshold: Enum.count(confidences, &(&1 >= @ocr_confidence_threshold))
      }
    end
  end

  @doc """
  Verify no hallucination artifacts are present in the output.

  Safety check to ensure all low-confidence content is properly marked.
  """
  @spec verify_no_hallucinations(map()) :: :ok | {:error, list()}
  def verify_no_hallucinations(guarded_result) do
    violations = []

    # Check text regions
    text_violations =
      guarded_result
      |> Map.get(:text_regions, [])
      |> find_hallucination_violations()

    # Check OCR blocks
    ocr_violations =
      guarded_result
      |> Map.get(:ocr_blocks, [])
      |> find_hallucination_violations()

    violations = violations ++ text_violations ++ ocr_violations

    if Enum.empty?(violations) do
      :ok
    else
      {:error, violations}
    end
  end

  # Find any regions violating hallucination prevention rules
  defp find_hallucination_violations(regions) do
    regions
    |> Enum.filter(fn r ->
      confidence = Map.get(r, :confidence, 0)
      text = Map.get(r, :text, "")
      marked = Map.get(r, :marked_unreadable, false)

      # Violation: low confidence but not marked
      confidence < @ocr_confidence_threshold and
        text != @unreadable_label and
        not marked
    end)
    |> Enum.map(fn r ->
      %{
        type: :unmarked_low_confidence,
        confidence: Map.get(r, :confidence),
        text: Map.get(r, :text),
        position: Map.get(r, :position)
      }
    end)
  end

  @doc """
  Get safety summary for user display.

  Returns human-readable summary of guard actions taken.
  """
  @spec get_safety_summary(map()) :: String.t()
  def get_safety_summary(guarded_result) do
    metadata = Map.get(guarded_result, :hallucination_guard_metadata, %{})
    warnings = Map.get(guarded_result, :hallucination_guard_warnings, [])

    total = Map.get(metadata, :total_regions, 0)
    unreadable = Map.get(metadata, :unreadable_regions, 0)
    readable = Map.get(metadata, :readable_regions, 0)

    summary = []

    summary =
      if total > 0 do
        summary = ["Processed #{total} text regions:" | summary]

        summary =
          if readable > 0 do
            ["  ✓ #{readable} regions passed confidence threshold" | summary]
          else
            summary
          end

        if unreadable > 0 do
          [
            "  ⚠ #{unreadable} regions marked as [UNREADABLE] (confidence < #{@ocr_confidence_threshold})"
            | summary
          ]
        else
          summary
        end
      else
        summary
      end

    summary =
      if Enum.any?(warnings) do
        summary = ["Warnings:" | summary]

        Enum.reduce(warnings, summary, fn w, acc ->
          ["  - #{Map.get(w, :message)}" | acc]
        end)
      else
        summary
      end

    Enum.reverse(summary) |> Enum.join("\n")
  end
end
