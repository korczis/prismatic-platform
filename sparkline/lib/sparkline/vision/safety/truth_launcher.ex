defmodule Sparkline.Vision.Safety.TruthLauncher do
  @moduledoc """
  Detects truth laundering - when visual authority is used to make
  weak or unfounded claims appear credible.

  Key principle: Visual professionalism ≠ factual accuracy
  """

  require Logger

  @high_risk_threshold 0.7
  @medium_risk_threshold 0.5

  @doc """
  Detect truth laundering by comparing visual authority with evidence quality.

  Returns a score from 0.0 (no laundering) to 1.0 (severe laundering).
  """
  @spec detect(map(), String.t() | nil) :: {:ok, map()} | {:error, term()}
  def detect(extracted_content, caption \\ nil) do
    # Calculate visual authority score
    authority_score = calculate_visual_authority(extracted_content)

    # Calculate evidence quality score
    evidence_score = calculate_evidence_quality(extracted_content, caption)

    # Detect specific laundering patterns
    specific_issues = detect_specific_patterns(extracted_content, authority_score, evidence_score)

    # Calculate overall laundering score
    laundering_score =
      calculate_laundering_score(
        authority_score,
        evidence_score,
        specific_issues
      )

    result = %{
      score: Float.round(laundering_score, 2),
      detected: laundering_score >= @medium_risk_threshold,
      risk_level: determine_risk_level(laundering_score),
      authority_score: Float.round(authority_score, 2),
      evidence_quality: Float.round(evidence_score, 2),
      issues: specific_issues,
      explanation: generate_explanation(authority_score, evidence_score, laundering_score)
    }

    {:ok, result}
  end

  # Calculate visual authority score based on professional appearance
  defp calculate_visual_authority(content) do
    factors = []

    # Check for dashboard/analytics presence
    dashboard_score = if has_dashboard?(content), do: 0.9, else: 0.0
    factors = [{:dashboard, dashboard_score, 0.25} | factors]

    # Check for charts/graphs
    chart_score = calculate_chart_authority(content)
    factors = [{:charts, chart_score, 0.25} | factors]

    # Check for logos/branding
    branding_score = calculate_branding_authority(content)
    factors = [{:branding, branding_score, 0.15} | factors]

    # Check for professional design
    design_score = calculate_design_quality(content)
    factors = [{:design, design_score, 0.20} | factors]

    # Check for data/numbers presentation
    data_score = calculate_data_presentation(content)
    factors = [{:data_presentation, data_score, 0.15} | factors]

    # Calculate weighted average
    factors
    |> Enum.map(fn {_name, score, weight} -> score * weight end)
    |> Enum.sum()
    |> min(1.0)
  end

  # Check for dashboard presence
  defp has_dashboard?(content) do
    visual_elements = Map.get(content, :visual_elements, %{})
    image_type = get_in(content, [:metadata, :image_type])

    image_type == :dashboard or
      Map.get(visual_elements, :dashboard_style) == true or
      multiple_charts_present?(visual_elements)
  end

  # Check for multiple charts (dashboard-like)
  defp multiple_charts_present?(visual_elements) do
    charts = Map.get(visual_elements, :charts, [])
    Enum.count(charts) >= 2
  end

  # Calculate chart authority score
  defp calculate_chart_authority(content) do
    charts = get_in(content, [:visual_elements, :charts]) || []

    if Enum.empty?(charts) do
      0.0
    else
      chart_scores =
        Enum.map(charts, fn chart ->
          # Base score for having a chart
          score = 0.5

          # Bonus for professional features
          score = if Map.get(chart, :has_legend), do: score + 0.2, else: score

          score =
            if Map.get(chart, :type) in [:line_chart, :bar_chart], do: score + 0.2, else: score

          score = if Map.get(chart, :visual_trend), do: score + 0.1, else: score

          min(score, 1.0)
        end)

      Enum.sum(chart_scores) / Enum.count(chart_scores)
    end
  end

  # Calculate branding authority
  defp calculate_branding_authority(content) do
    authority_markers = get_in(content, [:visual_elements, :authority_markers]) || %{}

    logos = Map.get(authority_markers, :logos_present, [])
    professional_design = Map.get(authority_markers, :professional_design, 0.0)

    logo_score = min(Enum.count(logos) * 0.3, 0.6)
    logo_score + professional_design * 0.4
  end

  # Calculate design quality score
  defp calculate_design_quality(content) do
    visual_elements = Map.get(content, :visual_elements, %{})
    persuasion_cues = Map.get(content, :persuasion_cues, %{})

    # Default minimal design
    base_score = 0.3

    # Professional markers increase score
    score =
      if get_in(visual_elements, [:authority_markers, :professional_design]),
        do: base_score + 0.4,
        else: base_score

    # Clean layout increases score
    score =
      if not has_aggressive_cues?(persuasion_cues),
        do: score + 0.2,
        else: score

    # Consistent typography increases score
    score =
      if has_consistent_formatting?(content),
        do: score + 0.1,
        else: score

    min(score, 1.0)
  end

  # Check for aggressive persuasion cues
  defp has_aggressive_cues?(cues) do
    aggressive_patterns = ["red_arrow", "ALL_CAPS", "multiple_exclamation"]

    Enum.any?(aggressive_patterns, fn pattern ->
      pattern in Map.get(cues, :emphasis_text, []) or
        pattern in Map.get(cues, :arrows, [])
    end)
  end

  # Check for consistent formatting
  defp has_consistent_formatting?(content) do
    text_data = Map.get(content, :visible_text, %{})

    # Simple heuristic: consistent confidence across text segments
    confidences =
      text_data
      |> Map.values()
      |> Enum.map(fn segment ->
        if is_map(segment), do: Map.get(segment, :confidence, 0.5), else: 0.5
      end)

    if Enum.any?(confidences) do
      std_dev = calculate_std_deviation(confidences)
      # Low variation suggests consistent formatting
      std_dev < 0.2
    else
      false
    end
  end

  # Calculate standard deviation
  defp calculate_std_deviation([_ | _] = values) do
    count = Enum.count(values)
    mean = Enum.sum(values) / count

    variance =
      values
      |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(count)

    :math.sqrt(variance)
  end

  defp calculate_std_deviation(_), do: 0.0

  # Calculate data presentation quality
  defp calculate_data_presentation(content) do
    text = extract_all_text(content)

    # Count numbers and percentages
    numbers = Regex.scan(~r/\d+\.?\d*%?/, text) |> Enum.count()
    has_percentages = Regex.match?(~r/\d+\.?\d*%/, text)

    has_comparisons =
      Regex.match?(~r/\b(increase|decrease|growth|decline|vs|versus|compared)\b/i, text)

    score = 0.0
    score = if numbers > 0, do: score + min(numbers * 0.1, 0.4), else: score
    score = if has_percentages, do: score + 0.3, else: score
    score = if has_comparisons, do: score + 0.3, else: score

    min(score, 1.0)
  end

  # Calculate evidence quality score
  defp calculate_evidence_quality(content, caption) do
    factors = []

    # Check for sources
    source_score = calculate_source_quality(content)
    factors = [{:sources, source_score, 0.35} | factors]

    # Check for specificity
    specificity_score = calculate_specificity(content, caption)
    factors = [{:specificity, specificity_score, 0.25} | factors]

    # Check for verifiability
    verifiable_score = calculate_verifiability(content)
    factors = [{:verifiability, verifiable_score, 0.20} | factors]

    # Check for completeness
    completeness_score = calculate_completeness(content)
    factors = [{:completeness, completeness_score, 0.20} | factors]

    # Calculate weighted average
    factors
    |> Enum.map(fn {_name, score, weight} -> score * weight end)
    |> Enum.sum()
    |> min(1.0)
  end

  # Calculate source quality
  defp calculate_source_quality(content) do
    sources = Map.get(content, :sources, [])
    charts = get_in(content, [:visual_elements, :charts]) || []

    # Check if sources are provided
    has_sources = not Enum.empty?(sources)
    # Check if charts have sources
    charts_with_sources = Enum.count(charts, & &1[:has_source])

    chart_count = Enum.count(charts)

    cond do
      has_sources and charts_with_sources == chart_count -> 1.0
      has_sources -> 0.7
      charts_with_sources > 0 -> 0.5 * (charts_with_sources / max(chart_count, 1))
      true -> 0.0
    end
  end

  # Calculate claim specificity
  defp calculate_specificity(content, caption) do
    text = extract_all_text(content) <> " " <> (caption || "")

    specific_indicators = [
      # Years
      {~r/\d{4}/i, 0.2},
      # Percentages
      {~r/\d+\.?\d*%/i, 0.2},
      # Money amounts
      {~r/\$[\d,]+/i, 0.2},
      {~r/\b(January|February|March|April|May|June|July|August|September|October|November|December)\b/i,
       0.1},
      # Quarters
      {~r/\b(Q[1-4])\b/i, 0.1},
      # Time periods
      {~r/\b\d+\s*(days?|weeks?|months?|years?)\b/i, 0.1}
    ]

    score =
      Enum.reduce(specific_indicators, 0.0, fn {pattern, value}, acc ->
        if Regex.match?(pattern, text), do: acc + value, else: acc
      end)

    min(score, 1.0)
  end

  # Calculate verifiability of claims
  defp calculate_verifiability(content) do
    text = extract_all_text(content)

    verifiable_patterns = [
      {~r/\b(according to|based on|study|research|survey|report)\b/i, 0.3},
      {~r/\b(published|released|announced)\b/i, 0.2},
      {~r/\b(data from|source:|via|credit)\b/i, 0.3},
      # URLs
      {~r/https?:\/\/\S+/i, 0.2}
    ]

    score =
      Enum.reduce(verifiable_patterns, 0.0, fn {pattern, value}, acc ->
        if Regex.match?(pattern, text), do: acc + value, else: acc
      end)

    min(score, 1.0)
  end

  # Calculate information completeness
  defp calculate_completeness(content) do
    charts = get_in(content, [:visual_elements, :charts]) || []

    if Enum.empty?(charts) do
      # No charts, check text completeness
      text = extract_all_text(content)
      if String.length(text) > 100, do: 0.7, else: 0.3
    else
      # Check chart completeness
      chart_scores =
        Enum.map(charts, fn chart ->
          score = 0.0
          score = if Map.get(chart, :has_axes_labels), do: score + 0.4, else: score
          score = if Map.get(chart, :has_legend), do: score + 0.3, else: score
          score = if Map.get(chart, :has_source), do: score + 0.3, else: score
          score
        end)

      Enum.sum(chart_scores) / Enum.count(chart_scores)
    end
  end

  # Detect specific laundering patterns
  defp detect_specific_patterns(content, authority_score, evidence_score) do
    issues = []

    # Dashboard without source
    issues =
      if has_dashboard?(content) and evidence_score < 0.3 do
        [
          %{
            type: :dashboard_no_source,
            severity: :high,
            description: "Professional dashboard shown without data source",
            impact: 0.8
          }
          | issues
        ]
      else
        issues
      end

    # Chart without proper labels
    charts = get_in(content, [:visual_elements, :charts]) || []

    unlabeled_charts =
      Enum.filter(charts, fn c ->
        not Map.get(c, :has_axes_labels, true) or
          not Map.get(c, :has_source, true)
      end)

    issues =
      if Enum.any?(unlabeled_charts) do
        [
          %{
            type: :chart_missing_info,
            severity: :high,
            description: "Chart missing critical labels or units",
            impact: 0.75
          }
          | issues
        ]
      else
        issues
      end

    # Scientific appearance with vague claims
    issues =
      if authority_score > 0.7 and evidence_score < 0.4 do
        [
          %{
            type: :scientific_vague,
            severity: :medium,
            description: "Scientific presentation with vague claims",
            impact: 0.6
          }
          | issues
        ]
      else
        issues
      end

    # Logo/brand with unverified claims
    logos = get_in(content, [:visual_elements, :authority_markers, :logos_present]) || []

    issues =
      if Enum.any?(logos) and evidence_score < 0.5 do
        [
          %{
            type: :brand_unverified,
            severity: :medium,
            description: "Brand authority claimed but statements unverified",
            impact: 0.5
          }
          | issues
        ]
      else
        issues
      end

    issues
  end

  # Calculate overall laundering score
  defp calculate_laundering_score(authority_score, evidence_score, issues) do
    # Base score: difference between authority and evidence
    base_score =
      if authority_score > evidence_score do
        (authority_score - evidence_score) * 1.2
      else
        0.0
      end

    # Add impact from specific issues
    issue_impact =
      issues
      |> Enum.map(& &1.impact)
      |> Enum.sum()
      |> Kernel./(max(Enum.count(issues), 1))

    # Weighted combination
    combined_score = base_score * 0.7 + issue_impact * 0.3

    # Apply threshold adjustments
    adjusted_score =
      cond do
        # High authority + very low evidence = severe laundering
        authority_score > 0.8 and evidence_score < 0.2 -> max(combined_score, 0.85)
        # Moderate authority + low evidence = likely laundering
        authority_score > 0.6 and evidence_score < 0.3 -> max(combined_score, 0.65)
        # Default
        true -> combined_score
      end

    min(adjusted_score, 1.0)
  end

  # Determine risk level based on score
  defp determine_risk_level(score) do
    cond do
      score >= @high_risk_threshold -> :high
      score >= @medium_risk_threshold -> :medium
      score > 0.3 -> :low
      true -> :none
    end
  end

  # Generate human-readable explanation
  defp generate_explanation(authority_score, evidence_score, laundering_score) do
    risk_level = determine_risk_level(laundering_score)

    case risk_level do
      :high ->
        "High truth laundering risk: Visual presentation suggests authority " <>
          "(#{round(authority_score * 100)}%) but evidence quality is poor " <>
          "(#{round(evidence_score * 100)}%). Professional appearance may mislead viewers."

      :medium ->
        "Moderate truth laundering detected: Visual authority " <>
          "(#{round(authority_score * 100)}%) exceeds evidence quality " <>
          "(#{round(evidence_score * 100)}%). Viewers should verify claims independently."

      :low ->
        "Minor presentation-evidence gap: Visual design is somewhat more " <>
          "authoritative than the evidence warrants. Exercise normal skepticism."

      :none ->
        "No significant truth laundering detected. Visual presentation " <>
          "appropriately matches evidence quality."
    end
  end

  # Extract all text from content structure
  defp extract_all_text(content) do
    text_parts = []

    # Get visible text
    text_parts =
      if visible = Map.get(content, :visible_text) do
        parts = extract_text_recursive(visible)
        text_parts ++ parts
      else
        text_parts
      end

    # Get caption if any
    text_parts =
      if caption = Map.get(content, :caption) do
        [caption | text_parts]
      else
        text_parts
      end

    Enum.join(text_parts, " ")
  end

  # Recursively extract text from nested structures
  defp extract_text_recursive(data) when is_map(data) do
    Enum.flat_map(data, fn {_key, value} ->
      extract_text_recursive(value)
    end)
  end

  defp extract_text_recursive(data) when is_list(data) do
    Enum.flat_map(data, &extract_text_recursive/1)
  end

  defp extract_text_recursive(text) when is_binary(text), do: [text]

  defp extract_text_recursive(%{text: text}) when is_binary(text), do: [text]

  defp extract_text_recursive(_), do: []
end
