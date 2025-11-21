defmodule PrismaticDetectionEngine do
  @moduledoc """
  Unified entry point for Detection Engine analysis.

  Coordinates all detection capabilities:
  - Pattern detection (UniversalDetector)
  - Threat analysis (ThreatAnalyzer)
  - Entity correlation (EntityCorrelator)
  - Quality validation (QualityValidator)

  Provides a single `analyze_findings/2` function that orchestrates
  all detection modules and returns enhanced findings with intelligence.
  """

  alias PrismaticDetectionEngine.{
    UniversalDetector,
    ThreatAnalyzer,
    EntityCorrelator,
    QualityValidator
  }

  require Logger

  @doc """
  Analyze OSINT findings with full detection pipeline.

  Takes raw findings from OSINT collection and enhances them with:
  - Detected patterns and anomalies
  - Threat scores and risk assessment
  - Entity correlations across sources
  - Data quality metrics
  - Overall confidence scores

  ## Parameters
    - `findings` - List of raw OSINT finding maps
    - `opts` - Options:
      - `:identifier` - Investigation target identifier
      - `:identifier_type` - Type of identifier (:email, :ico, :url, etc.)

  ## Returns
    - `{:ok, enhanced_findings}` - Findings with detection metadata
    - `{:error, reason}` - Error if analysis fails

  ## Examples

      iex> PrismaticDetectionEngine.analyze_findings([
      ...>   %{source: "email_intel", data: %{email: "test@example.com"}},
      ...>   %{source: "social_intel", data: %{profiles: [...]}}
      ...> ], identifier: "test@example.com", identifier_type: :email)
      {:ok, %{
        findings: [...],  # Enhanced findings with scores
        patterns: [...],  # Detected patterns
        threats: %{...},  # Threat assessment
        correlations: [...],  # Entity correlations
        quality: %{...},  # Quality metrics
        overall_confidence: 0.85
      }}
  """
  @spec analyze_findings(list(map()), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_findings(findings, opts \\ []) when is_list(findings) do
    identifier = Keyword.get(opts, :identifier)
    identifier_type = Keyword.get(opts, :identifier_type)

    Logger.info(
      "Starting detection analysis on #{length(findings)} findings for #{identifier_type}: #{identifier}"
    )

    try do
      # 1. Pattern Detection - identify patterns across findings
      patterns =
        case detect_patterns(findings) do
          {:ok, detected} ->
            detected

          {:error, reason} ->
            Logger.warning("Pattern detection failed: #{inspect(reason)}")
            []
        end

      # 2. Threat Analysis - assess security risks
      threat_assessment =
        case analyze_threats(findings, patterns) do
          {:ok, threats} ->
            threats

          {:error, reason} ->
            Logger.warning("Threat analysis failed: #{inspect(reason)}")
            %{overall_risk: :unknown, factors: []}
        end

      # 3. Entity Correlation - link related entities
      correlations =
        case correlate_entities(findings) do
          {:ok, correlated} ->
            correlated

          {:error, reason} ->
            Logger.warning("Entity correlation failed: #{inspect(reason)}")
            []
        end

      # 4. Quality Validation - assess data quality
      quality_metrics =
        case validate_quality(findings) do
          {:ok, quality} ->
            quality

          {:error, reason} ->
            Logger.warning("Quality validation failed: #{inspect(reason)}")
            %{overall_score: 0.5, issues: []}
        end

      # 5. Enhance findings with detection metadata
      enhanced_findings =
        findings
        |> Enum.map(fn finding ->
          Map.merge(finding, %{
            detection_metadata: %{
              patterns_matched: find_matching_patterns(finding, patterns),
              threat_indicators: find_threat_indicators(finding, threat_assessment),
              correlations: find_correlations(finding, correlations),
              quality_score: calculate_quality_score(finding, quality_metrics)
            }
          })
        end)

      # 6. Calculate overall confidence
      overall_confidence = calculate_overall_confidence(enhanced_findings, quality_metrics)

      result = %{
        findings: enhanced_findings,
        patterns: patterns,
        threats: threat_assessment,
        correlations: correlations,
        quality: quality_metrics,
        overall_confidence: overall_confidence
      }

      Logger.info(
        "Detection analysis complete: #{length(patterns)} patterns, confidence=#{overall_confidence}"
      )

      {:ok, result}
    rescue
      error ->
        Logger.error("Detection analysis failed: #{inspect(error)}")
        {:error, {:detection_failed, error}}
    end
  end

  # Private helper functions

  defp detect_patterns(findings) do
    # Call UniversalDetector or PatternDetector
    # For now, return simple pattern detection
    patterns =
      findings
      |> Enum.flat_map(fn finding ->
        data = Map.get(finding, :data, %{})
        detect_simple_patterns(data)
      end)
      |> Enum.uniq()

    {:ok, patterns}
  end

  defp analyze_threats(_findings, patterns) do
    # Call ThreatAnalyzer
    # For now, return basic threat assessment
    risk_score =
      if Enum.any?(patterns, &String.contains?(to_string(&1), "suspicious")) do
        0.7
      else
        0.2
      end

    {:ok, %{overall_risk: risk_score, factors: patterns, level: risk_level(risk_score)}}
  end

  defp correlate_entities(_findings) do
    # Call EntityCorrelator
    # For now, return empty correlations
    {:ok, []}
  end

  defp validate_quality(findings) do
    # Call QualityValidator
    # Calculate completeness and consistency
    total_fields = length(findings) * 5

    filled_fields =
      Enum.reduce(findings, 0, fn f, acc -> acc + map_size(Map.get(f, :data, %{})) end)

    completeness = if total_fields > 0, do: filled_fields / total_fields, else: 0.0

    {:ok, %{overall_score: completeness, completeness: completeness, issues: []}}
  end

  defp detect_simple_patterns(data) when is_map(data) do
    # Simple pattern detection based on data content
    patterns = []

    patterns =
      if Map.has_key?(data, :breaches) || Map.has_key?(data, "breaches") do
        ["data_breach_exposure" | patterns]
      else
        patterns
      end

    patterns =
      if Map.has_key?(data, :social_profiles) || Map.has_key?(data, "social_profiles") do
        ["social_media_presence" | patterns]
      else
        patterns
      end

    patterns
  end

  defp detect_simple_patterns(_), do: []

  defp find_matching_patterns(finding, patterns) do
    # Find patterns that apply to this finding
    data_str = inspect(Map.get(finding, :data, %{}))
    Enum.filter(patterns, &String.contains?(data_str, to_string(&1)))
  end

  defp find_threat_indicators(_finding, threat_assessment) do
    # Extract threat indicators relevant to this finding
    threat_assessment.factors
  end

  defp find_correlations(finding, correlations) do
    # Find correlations related to this finding
    source = Map.get(finding, :source)
    Enum.filter(correlations, fn corr -> Map.get(corr, :source) == source end)
  end

  defp calculate_quality_score(finding, quality_metrics) do
    # Calculate quality score for individual finding
    base_score = quality_metrics.overall_score
    data = Map.get(finding, :data, %{})
    field_count = map_size(data)

    # Boost score if finding has more fields
    boost = min(field_count / 10, 0.2)
    min(base_score + boost, 1.0)
  end

  defp calculate_overall_confidence(findings, quality_metrics) do
    # Calculate overall confidence based on findings and quality
    if Enum.empty?(findings) do
      0.0
    else
      avg_confidence =
        findings
        |> Enum.map(&Map.get(&1, :confidence, 0.5))
        |> Enum.sum()
        |> Kernel./(length(findings))

      # Blend with quality score
      (avg_confidence * 0.7 + quality_metrics.overall_score * 0.3)
      |> Float.round(2)
    end
  end

  defp risk_level(score) when score >= 0.7, do: :high
  defp risk_level(score) when score >= 0.4, do: :medium
  defp risk_level(_score), do: :low
end
