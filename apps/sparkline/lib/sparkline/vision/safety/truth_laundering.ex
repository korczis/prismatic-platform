defmodule Sparkline.Vision.Safety.TruthLaundering do
  @moduledoc """
  Detects truth laundering - when visual authority masks weak evidence.

  Truth laundering occurs when professional visual design (charts, logos,
  authoritative formatting) creates false credibility that disguises weak
  or unsubstantiated claims. This module calculates the gap between
  visual authority and underlying evidence strength.

  Visual authority gap = visual_authority_score - underlying_evidence_strength

  Risk Levels:
  - Low: gap < 0.15
  - Medium: gap 0.15-0.30
  - High: gap 0.30-0.50
  - Critical: gap > 0.50

  ## Examples

      iex> perception_result = %{
      ...>   visual_elements: %{
      ...>     charts: [%{type: :line_chart, has_legend: true}],
      ...>     authority_markers: %{logos_present: ["Brand A"], professional_design: 0.85}
      ...>   }
      ...> }
      iex> epistemic_context = %{sources: [], methodology: nil}
      iex> {:ok, result} = TruthLaundering.detect_laundering(perception_result, epistemic_context)
      iex> result.risk_level
      :high
  """

  require Logger

  @critical_gap_threshold 0.50
  @high_gap_threshold 0.30
  @medium_gap_threshold 0.15

  # Visual authority component weights
  @chart_weight 0.25
  @branding_weight 0.20
  @formatting_weight 0.20
  @statistical_weight 0.20
  @official_weight 0.15

  # Evidence strength component weights
  @source_weight 0.30
  @peer_review_weight 0.25
  @methodology_weight 0.20
  @provenance_weight 0.15
  @reproducibility_weight 0.10

  @type risk_level :: :low | :medium | :high | :critical

  @type detection_result :: %{
          visual_authority_score: float(),
          evidence_strength_score: float(),
          authority_gap: float(),
          risk_level: risk_level(),
          warning_message: String.t(),
          educational_context: String.t(),
          visual_authority_signals: map(),
          evidence_strength_signals: map(),
          specific_concerns: [String.t()],
          timestamp: DateTime.t()
        }

  # Safely get field from perception result (handles both struct and map)
  defp safe_get_field(%Sparkline.Vision.PerceptionResult{} = pr, field, default) do
    Map.get(pr, field, default)
  end

  defp safe_get_field(map, field, default) when is_map(map) do
    Map.get(map, field, default)
  end

  defp safe_get_field(_, _, default), do: default

  @doc """
  Detects truth laundering by analyzing the gap between visual authority
  and underlying evidence strength.

  ## Parameters
  - `perception_result`: Visual perception analysis from image processing
  - `epistemic_context`: Context about evidence quality and sources

  ## Returns
  - `{:ok, detection_result}` with risk assessment
  - `{:error, reason}` if analysis fails
  """
  @spec detect_laundering(map(), map()) :: {:ok, detection_result()} | {:error, term()}
  def detect_laundering(perception_result, epistemic_context) do
    with {:ok, visual_authority} <- calculate_visual_authority(perception_result),
         {:ok, evidence_strength} <-
           calculate_evidence_strength(epistemic_context, perception_result),
         {:ok, gap} <- compute_authority_gap(visual_authority, evidence_strength),
         risk_level <- determine_risk_level(gap),
         warning <- generate_warning(visual_authority, evidence_strength, gap, risk_level),
         education <-
           generate_educational_context(risk_level, visual_authority, evidence_strength) do
      result = %{
        visual_authority_score: Float.round(visual_authority.score, 3),
        evidence_strength_score: Float.round(evidence_strength.score, 3),
        authority_gap: Float.round(gap, 3),
        risk_level: risk_level,
        warning_message: warning,
        educational_context: education,
        visual_authority_signals: visual_authority.signals,
        evidence_strength_signals: evidence_strength.signals,
        specific_concerns: identify_specific_concerns(visual_authority, evidence_strength),
        timestamp: DateTime.utc_now()
      }

      log_detection(result)
      {:ok, result}
    end
  end

  @doc """
  Calculate visual authority score based on professional appearance indicators.
  Higher scores indicate more authoritative visual presentation.
  """
  @spec calculate_visual_authority(map()) :: {:ok, map()} | {:error, term()}
  def calculate_visual_authority(perception_result) do
    signals = %{
      charts_present: detect_charts(perception_result),
      branding_present: detect_branding(perception_result),
      professional_formatting: detect_professional_formatting(perception_result),
      statistical_visualizations: detect_statistical_visuals(perception_result),
      official_indicators: detect_official_indicators(perception_result)
    }

    # Calculate weighted scores
    scores = %{
      charts: score_charts(signals.charts_present) * @chart_weight,
      branding: score_branding(signals.branding_present) * @branding_weight,
      formatting: score_formatting(signals.professional_formatting) * @formatting_weight,
      statistics: score_statistics(signals.statistical_visualizations) * @statistical_weight,
      official: score_official(signals.official_indicators) * @official_weight
    }

    total_score = Enum.sum(Map.values(scores))

    {:ok,
     %{
       score: min(total_score, 1.0),
       signals: signals,
       component_scores: scores
     }}
  end

  @doc """
  Calculate evidence strength based on sources, methodology, and transparency.
  Higher scores indicate stronger evidentiary support.
  """
  @spec calculate_evidence_strength(map(), map()) :: {:ok, map()} | {:error, term()}
  def calculate_evidence_strength(epistemic_context, perception_result) do
    signals = %{
      independent_sources: count_independent_sources(epistemic_context),
      peer_review_indicators: detect_peer_review(epistemic_context, perception_result),
      methodology_transparency: assess_methodology(epistemic_context),
      data_provenance: assess_provenance(epistemic_context),
      reproducibility_info: assess_reproducibility(epistemic_context)
    }

    # Calculate weighted scores
    scores = %{
      sources: score_sources(signals.independent_sources) * @source_weight,
      peer_review: score_peer_review(signals.peer_review_indicators) * @peer_review_weight,
      methodology: score_methodology(signals.methodology_transparency) * @methodology_weight,
      provenance: score_provenance(signals.data_provenance) * @provenance_weight,
      reproducibility:
        score_reproducibility(signals.reproducibility_info) * @reproducibility_weight
    }

    total_score = Enum.sum(Map.values(scores))

    {:ok,
     %{
       score: min(total_score, 1.0),
       signals: signals,
       component_scores: scores
     }}
  end

  # Visual Authority Detection Functions

  defp detect_charts(perception_result) do
    # Handle both struct and map access safely
    visual_elements = safe_get_field(perception_result, :visual_elements, %{})
    charts = Map.get(visual_elements, :charts, [])

    Enum.map(charts, fn chart ->
      %{
        type: Map.get(chart, :type),
        has_legend: Map.get(chart, :has_legend, false),
        has_axes_labels: Map.get(chart, :has_axes_labels, false),
        appears_professional:
          Map.get(chart, :visual_trend, false) or Map.get(chart, :has_legend, false)
      }
    end)
  end

  defp detect_branding(perception_result) do
    # Handle both struct and map access safely
    visual_elements = safe_get_field(perception_result, :visual_elements, %{})
    authority_markers = Map.get(visual_elements, :authority_markers, %{})
    logos = Map.get(authority_markers, :logos_present, [])
    design_score = Map.get(authority_markers, :professional_design, 0.0)

    %{
      logos: logos,
      professional_design_score: design_score,
      has_corporate_identity: Enum.any?(logos) and design_score > 0.6
    }
  end

  defp detect_professional_formatting(perception_result) do
    visual_elements = safe_get_field(perception_result, :visual_elements, %{})

    %{
      consistent_typography: check_typography_consistency(perception_result),
      clean_layout: not has_cluttered_design?(visual_elements),
      grid_alignment: Map.get(visual_elements, :grid_aligned, false),
      color_scheme_professional: check_professional_colors(visual_elements)
    }
  end

  defp detect_statistical_visuals(perception_result) do
    text = extract_all_text(perception_result)
    visual_elements = safe_get_field(perception_result, :visual_elements, %{})
    charts = Map.get(visual_elements, :charts, [])

    %{
      percentages_shown: Regex.scan(~r/\d+\.?\d*%/, text) |> Enum.count(),
      trend_indicators: count_trend_indicators(charts),
      comparison_metrics: Regex.match?(~r/\b(vs|versus|compared|relative|against)\b/i, text),
      confidence_intervals: Regex.match?(~r/\b(±|confidence|margin|error|CI)\b/i, text)
    }
  end

  defp detect_official_indicators(perception_result) do
    text = extract_all_text(perception_result)
    visual_elements = safe_get_field(perception_result, :visual_elements, %{})

    %{
      has_headers_footers:
        Map.get(visual_elements, :has_headers, false) or
          Map.get(visual_elements, :has_footers, false),
      copyright_notice: Regex.match?(~r/©|copyright|all rights reserved/i, text),
      official_terminology: detect_official_language(text),
      report_style_formatting: Map.get(visual_elements, :report_style, false)
    }
  end

  # Evidence Strength Assessment Functions

  defp count_independent_sources(epistemic_context) do
    sources = Map.get(epistemic_context, :sources, [])

    # Count unique sources
    unique_sources =
      sources
      |> Enum.map(&normalize_source/1)
      |> Enum.uniq()
      |> Enum.count()

    %{
      total_count: Enum.count(sources),
      unique_count: unique_sources,
      has_primary_sources: Enum.any?(sources, &is_primary_source?/1)
    }
  end

  defp detect_peer_review(epistemic_context, perception_result) do
    text = extract_all_text(perception_result) <> " " <> extract_epistemic_text(epistemic_context)

    %{
      journal_mentioned: Regex.match?(~r/\b(journal|publication|proceedings)\b/i, text),
      peer_review_claimed: Regex.match?(~r/\b(peer[\s-]?reviewed?|reviewed|vetted)\b/i, text),
      doi_present: Regex.match?(~r/\b(doi|DOI):?\s*10\.\d+/i, text),
      academic_citations: Regex.match?(~r/\bet al\.|^\[\d+\]|\(\d{4}\)/m, text)
    }
  end

  defp assess_methodology(epistemic_context) do
    methodology = Map.get(epistemic_context, :methodology, %{})

    if is_map(methodology) do
      %{
        described: methodology != %{},
        sample_size_given: Map.has_key?(methodology, :sample_size),
        limitations_acknowledged: Map.get(methodology, :limitations_noted, false),
        statistical_methods_specified: Map.get(methodology, :statistical_methods, false)
      }
    else
      %{
        described: false,
        sample_size_given: false,
        limitations_acknowledged: false,
        statistical_methods_specified: false
      }
    end
  end

  defp assess_provenance(epistemic_context) do
    %{
      data_source_specified: Map.has_key?(epistemic_context, :data_source),
      collection_date_given: Map.has_key?(epistemic_context, :collection_date),
      chain_of_custody: Map.get(epistemic_context, :provenance_chain, []) |> Enum.any?(),
      original_context_preserved: Map.get(epistemic_context, :original_context, false)
    }
  end

  defp assess_reproducibility(epistemic_context) do
    %{
      code_available: Map.get(epistemic_context, :code_available, false),
      data_available: Map.get(epistemic_context, :data_available, false),
      steps_documented: Map.get(epistemic_context, :analysis_steps, []) |> Enum.any?(),
      parameters_specified: Map.has_key?(epistemic_context, :parameters)
    }
  end

  # Scoring Functions

  defp score_charts(charts) when is_list(charts) do
    if Enum.empty?(charts) do
      0.0
    else
      chart_scores =
        Enum.map(charts, fn chart ->
          base_score = 0.4
          score = if chart.has_legend, do: base_score + 0.2, else: base_score
          score = if chart.has_axes_labels, do: score + 0.2, else: score
          score = if chart.appears_professional, do: score + 0.2, else: score
          min(score, 1.0)
        end)

      Enum.sum(chart_scores) / Enum.count(chart_scores)
    end
  end

  defp score_charts(_), do: 0.0

  defp score_branding(branding) do
    logo_score = min(Enum.count(branding.logos) * 0.3, 0.6)
    design_score = branding.professional_design_score * 0.4

    logo_score + design_score
  end

  defp score_formatting(formatting) do
    components = [
      {formatting.consistent_typography, 0.3},
      {formatting.clean_layout, 0.3},
      {formatting.grid_alignment, 0.2},
      {formatting.color_scheme_professional, 0.2}
    ]

    Enum.reduce(components, 0.0, fn {condition, weight}, acc ->
      if condition, do: acc + weight, else: acc
    end)
  end

  defp score_statistics(stats) do
    base_score = 0.0

    score =
      if stats.percentages_shown > 0,
        do: base_score + min(stats.percentages_shown * 0.15, 0.4),
        else: base_score

    score = if stats.trend_indicators > 0, do: score + 0.2, else: score
    score = if stats.comparison_metrics, do: score + 0.2, else: score
    score = if stats.confidence_intervals, do: score + 0.2, else: score

    min(score, 1.0)
  end

  defp score_official(official) do
    components = [
      {official.has_headers_footers, 0.25},
      {official.copyright_notice, 0.25},
      {official.official_terminology, 0.25},
      {official.report_style_formatting, 0.25}
    ]

    Enum.reduce(components, 0.0, fn {condition, weight}, acc ->
      if condition, do: acc + weight, else: acc
    end)
  end

  defp score_sources(sources) do
    unique_count = sources.unique_count

    cond do
      unique_count >= 5 and sources.has_primary_sources -> 1.0
      unique_count >= 3 and sources.has_primary_sources -> 0.8
      unique_count >= 2 -> 0.6
      unique_count == 1 -> 0.3
      true -> 0.0
    end
  end

  defp score_peer_review(indicators) do
    components = [
      {indicators.peer_review_claimed, 0.3},
      {indicators.doi_present, 0.3},
      {indicators.journal_mentioned, 0.2},
      {indicators.academic_citations, 0.2}
    ]

    Enum.reduce(components, 0.0, fn {condition, weight}, acc ->
      if condition, do: acc + weight, else: acc
    end)
  end

  defp score_methodology(methodology) do
    components = [
      {methodology.described, 0.4},
      {methodology.sample_size_given, 0.2},
      {methodology.limitations_acknowledged, 0.2},
      {methodology.statistical_methods_specified, 0.2}
    ]

    Enum.reduce(components, 0.0, fn {condition, weight}, acc ->
      if condition, do: acc + weight, else: acc
    end)
  end

  defp score_provenance(provenance) do
    components = [
      {provenance.data_source_specified, 0.3},
      {provenance.collection_date_given, 0.2},
      {provenance.chain_of_custody, 0.3},
      {provenance.original_context_preserved, 0.2}
    ]

    Enum.reduce(components, 0.0, fn {condition, weight}, acc ->
      if condition, do: acc + weight, else: acc
    end)
  end

  defp score_reproducibility(repro) do
    components = [
      {repro.code_available, 0.3},
      {repro.data_available, 0.3},
      {repro.steps_documented, 0.2},
      {repro.parameters_specified, 0.2}
    ]

    Enum.reduce(components, 0.0, fn {condition, weight}, acc ->
      if condition, do: acc + weight, else: acc
    end)
  end

  # Gap Analysis Functions

  @spec compute_authority_gap(map(), map()) :: {:ok, float()}
  defp compute_authority_gap(visual_authority, evidence_strength) do
    gap = visual_authority.score - evidence_strength.score
    # Only positive gaps indicate truth laundering
    {:ok, max(gap, 0.0)}
  end

  @spec determine_risk_level(float()) :: risk_level()
  defp determine_risk_level(gap) do
    cond do
      gap > @critical_gap_threshold -> :critical
      gap > @high_gap_threshold -> :high
      gap > @medium_gap_threshold -> :medium
      true -> :low
    end
  end

  # Warning Generation Functions

  defp generate_warning(visual_authority, evidence_strength, gap, risk_level) do
    authority_percent = round(visual_authority.score * 100)
    evidence_percent = round(evidence_strength.score * 100)
    gap_percent = round(gap * 100)

    case risk_level do
      :critical ->
        """
        ⚠️ CRITICAL: Truth Laundering Detected

        This content displays extremely high visual authority (#{authority_percent}%)
        but has very weak evidentiary support (#{evidence_percent}%).

        Visual authority gap: #{gap_percent}%

        ⚠️ EXTREME CAUTION: The professional appearance strongly contradicts
        the lack of verifiable evidence. This presentation style may be
        intentionally misleading. Verify ALL claims independently.
        """

      :high ->
        """
        ⚠️ Truth Laundering Detected (High Risk)

        This content appears highly authoritative visually (#{authority_percent}%)
        but underlying evidence strength is moderate (#{evidence_percent}%).

        Visual authority gap: #{gap_percent}%

        Be cautious: Professional presentation does not guarantee accuracy.
        Verify claims independently before relying on this analysis.
        """

      :medium ->
        """
        ⚠️ Moderate Truth Laundering Risk

        Visual presentation (#{authority_percent}%) moderately exceeds
        evidence quality (#{evidence_percent}%).

        Visual authority gap: #{gap_percent}%

        Recommendation: Apply healthy skepticism and cross-check
        important claims with independent sources.
        """

      :low ->
        """
        ℹ️ Minor Presentation-Evidence Gap

        Visual authority (#{authority_percent}%) slightly exceeds
        evidence strength (#{evidence_percent}%).

        Visual authority gap: #{gap_percent}%

        This is within acceptable ranges but maintain normal
        critical thinking when evaluating claims.
        """
    end
  end

  defp generate_educational_context(risk_level, visual_authority, evidence_strength) do
    case risk_level do
      :critical ->
        """
        📚 Educational Context: Understanding Critical Truth Laundering

        This content exhibits classic truth laundering patterns:
        #{describe_visual_authority_factors(visual_authority)}

        However, the evidence shows:
        #{describe_evidence_weaknesses(evidence_strength)}

        Why this matters:
        • Professional graphics can bypass critical thinking
        • Our brains often equate visual quality with truthfulness
        • Charts and statistics feel objective even when unsourced
        • Brand authority can transfer false credibility to claims

        Questions to ask:
        1. Where did the data come from?
        2. Can I verify these claims independently?
        3. Are methodologies transparent?
        4. Who benefits from this presentation?
        """

      :high ->
        """
        📚 Educational Context: Recognizing High-Risk Presentations

        Visual authority signals detected:
        #{describe_visual_authority_factors(visual_authority)}

        Missing evidence indicators:
        #{describe_evidence_weaknesses(evidence_strength)}

        Red flags to watch for:
        • Impressive charts without data sources
        • Professional design masking vague claims
        • Statistics without context or methodology
        • Appeals to authority without verification
        """

      :medium ->
        """
        📚 Educational Context: Evaluating Visual Credibility

        This content shows moderate truth laundering risk.

        Positive indicators:
        #{describe_evidence_strengths(evidence_strength)}

        Areas of concern:
        #{describe_visual_inflation(visual_authority, evidence_strength)}

        Best practice: Always look beyond presentation quality
        to evaluate the underlying evidence and methodology.
        """

      :low ->
        """
        📚 Educational Context: Good Presentation-Evidence Balance

        This content maintains reasonable alignment between
        visual presentation and evidence quality.

        Continue applying standard critical thinking:
        • Verify important claims
        • Check sources when available
        • Consider potential biases
        • Seek corroborating evidence
        """
    end
  end

  defp identify_specific_concerns(visual_authority, evidence_strength) do
    concerns = []

    # Check for dashboard without sources
    concerns =
      if Enum.count(visual_authority.signals.charts_present) >= 2 and
           evidence_strength.signals.independent_sources.unique_count == 0 do
        ["Dashboard presentation without data sources" | concerns]
      else
        concerns
      end

    # Check for logos without verification
    concerns =
      if Enum.any?(visual_authority.signals.branding_present.logos) and
           not evidence_strength.signals.peer_review_indicators.peer_review_claimed do
        ["Brand authority claimed without peer review" | concerns]
      else
        concerns
      end

    # Check for statistics without methodology
    concerns =
      if visual_authority.signals.statistical_visualizations.percentages_shown > 2 and
           not evidence_strength.signals.methodology_transparency.described do
        ["Statistical claims without methodology" | concerns]
      else
        concerns
      end

    # Check for professional format with no provenance
    concerns =
      if visual_authority.component_scores.formatting > 0.15 and
           not evidence_strength.signals.data_provenance.data_source_specified do
        ["Professional formatting masks unknown data provenance" | concerns]
      else
        concerns
      end

    concerns
  end

  # Helper Functions

  defp extract_all_text(perception_result) do
    text_parts = []

    # Get visible text
    text_parts =
      if visible = Map.get(perception_result, :visible_text) do
        parts = extract_text_recursive(visible)
        text_parts ++ parts
      else
        text_parts
      end

    # Get caption if any
    text_parts =
      if caption = Map.get(perception_result, :caption) do
        [caption | text_parts]
      else
        text_parts
      end

    Enum.join(text_parts, " ")
  end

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

  defp extract_epistemic_text(epistemic_context) do
    sources = Map.get(epistemic_context, :sources, [])
    methodology = Map.get(epistemic_context, :methodology, %{})

    source_text = Enum.join(sources, " ")
    method_text = if is_map(methodology), do: Map.values(methodology) |> Enum.join(" "), else: ""

    source_text <> " " <> method_text
  end

  defp check_typography_consistency(perception_result) do
    text_data = Map.get(perception_result, :visible_text, %{})

    confidences =
      text_data
      |> Map.values()
      |> Enum.map(fn segment ->
        if is_map(segment), do: Map.get(segment, :confidence, 0.5), else: 0.5
      end)

    if Enum.any?(confidences) do
      std_dev = calculate_std_deviation(confidences)
      std_dev < 0.2
    else
      false
    end
  end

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

  defp has_cluttered_design?(visual_elements) do
    emphasis = Map.get(visual_elements, :emphasis_markers, [])
    Enum.count(emphasis) > 5
  end

  defp check_professional_colors(visual_elements) do
    # Simple heuristic - could be enhanced with actual color analysis
    not Map.get(visual_elements, :has_rainbow_colors, false) and
      not Map.get(visual_elements, :has_neon_colors, false)
  end

  defp count_trend_indicators(charts) do
    Enum.count(charts, fn chart ->
      Map.get(chart, :visual_trend, false) or
        Map.get(chart, :type) in [:line_chart, :area_chart]
    end)
  end

  defp detect_official_language(text) do
    official_terms =
      ~r/\b(report|analysis|study|findings|conclusion|recommendation|executive summary)\b/i

    Regex.match?(official_terms, text)
  end

  defp normalize_source(source) when is_binary(source) do
    source
    |> String.downcase()
    |> String.replace(~r/https?:\/\//, "")
    |> String.replace(~r/www\./, "")
    |> String.split("/")
    |> List.first()
  end

  defp normalize_source(_), do: ""

  defp is_primary_source?(source) when is_binary(source) do
    primary_indicators = ~r/\b(study|research|survey|experiment|trial|data|dataset)\b/i
    Regex.match?(primary_indicators, source)
  end

  defp is_primary_source?(_), do: false

  defp describe_visual_authority_factors(visual_authority) do
    factors = []

    factors =
      if visual_authority.component_scores.charts > 0.15 do
        ["• Professional charts and graphs present" | factors]
      else
        factors
      end

    factors =
      if visual_authority.component_scores.branding > 0.15 do
        ["• Authoritative branding/logos displayed" | factors]
      else
        factors
      end

    factors =
      if visual_authority.component_scores.formatting > 0.15 do
        ["• Clean, professional formatting" | factors]
      else
        factors
      end

    factors =
      if visual_authority.component_scores.statistics > 0.15 do
        ["• Statistical visualizations prominent" | factors]
      else
        factors
      end

    factors =
      if visual_authority.component_scores.official > 0.15 do
        ["• Official report-style presentation" | factors]
      else
        factors
      end

    Enum.join(factors, "\n")
  end

  defp describe_evidence_weaknesses(evidence_strength) do
    weaknesses = []

    weaknesses =
      if evidence_strength.component_scores.sources < 0.3 do
        ["• No independent sources cited" | weaknesses]
      else
        weaknesses
      end

    weaknesses =
      if evidence_strength.component_scores.peer_review < 0.2 do
        ["• No peer review indicators" | weaknesses]
      else
        weaknesses
      end

    weaknesses =
      if evidence_strength.component_scores.methodology < 0.2 do
        ["• Methodology not transparent" | weaknesses]
      else
        weaknesses
      end

    weaknesses =
      if evidence_strength.component_scores.provenance < 0.2 do
        ["• Data provenance unclear" | weaknesses]
      else
        weaknesses
      end

    weaknesses =
      if evidence_strength.component_scores.reproducibility < 0.2 do
        ["• Cannot be independently reproduced" | weaknesses]
      else
        weaknesses
      end

    Enum.join(weaknesses, "\n")
  end

  defp describe_evidence_strengths(evidence_strength) do
    strengths = []

    strengths =
      if evidence_strength.component_scores.sources > 0.5 do
        ["• Multiple sources referenced" | strengths]
      else
        strengths
      end

    strengths =
      if evidence_strength.component_scores.methodology > 0.5 do
        ["• Methodology described" | strengths]
      else
        strengths
      end

    strengths =
      if evidence_strength.component_scores.provenance > 0.3 do
        ["• Some data provenance provided" | strengths]
      else
        strengths
      end

    Enum.join(strengths, "\n")
  end

  defp describe_visual_inflation(visual_authority, evidence_strength) do
    inflation_points = []

    charts_gap =
      visual_authority.component_scores.charts - evidence_strength.component_scores.sources

    inflation_points =
      if charts_gap > 0.2 do
        ["• Charts appear more authoritative than sources warrant" | inflation_points]
      else
        inflation_points
      end

    branding_gap =
      visual_authority.component_scores.branding - evidence_strength.component_scores.peer_review

    inflation_points =
      if branding_gap > 0.2 do
        ["• Brand authority exceeds verification level" | inflation_points]
      else
        inflation_points
      end

    Enum.join(inflation_points, "\n")
  end

  defp log_detection(result) do
    Logger.info("Truth laundering detection completed",
      risk_level: result.risk_level,
      authority_gap: result.authority_gap,
      visual_authority: result.visual_authority_score,
      evidence_strength: result.evidence_strength_score
    )
  end
end
