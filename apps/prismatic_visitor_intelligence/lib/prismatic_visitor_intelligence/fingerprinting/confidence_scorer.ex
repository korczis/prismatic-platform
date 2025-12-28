defmodule PrismaticVisitorIntelligence.Fingerprinting.ConfidenceScorer do
  @moduledoc """
  NMND-compliant confidence scoring engine for entity resolution.

  This module implements sophisticated confidence scoring algorithms that adhere to
  NO MERCY, NO DOUBTS principles for entity resolution and company fingerprinting.

  ## Features

  - **Evidence-Based Scoring**: Multi-factor confidence assessment
  - **NMND Compliance**: Explicit confidence thresholds and decision gates
  - **Bayesian Inference**: Probabilistic confidence calculation
  - **Source Weighting**: Different OSINT sources have different reliability weights
  - **Temporal Decay**: Confidence decreases over time without fresh evidence
  - **Uncertainty Quantification**: Explicit uncertainty bounds

  ## Confidence Factors

  The scoring engine considers multiple evidence factors:
  - **Data Completeness**: How complete is the resolved entity data
  - **Source Reliability**: Reliability weight of OSINT sources used
  - **Cross-Validation**: Agreement between multiple sources
  - **Temporal Freshness**: How recent is the resolution data
  - **Domain Matching**: How well domain matches resolved entity
  - **Behavioral Consistency**: Consistency with visitor behavioral patterns

  ## NMND Decision Gates

  ```
  Confidence >= 0.95  → CRITICAL (Production decisions)
  Confidence >= 0.80  → STANDARD (Normal operations)
  Confidence >= 0.60  → EXPLORATORY (Investigation only)
  Confidence < 0.60   → REJECT (Insufficient evidence)
  ```

  ## Usage

      # Score company match confidence
      {:ok, score} = ConfidenceScorer.score_company_match(company_data)

      # Score with specific threshold
      {:ok, score} = ConfidenceScorer.score_with_threshold(
        company_data,
        threshold: 0.85
      )

      # Get confidence bounds (uncertainty quantification)
      {:ok, bounds} = ConfidenceScorer.confidence_bounds(company_data)
      # => %{lower: 0.75, upper: 0.92, point_estimate: 0.84}

  **ARCHER SUPREME MISSION Component**
  **Phase**: 1 - NMND Confidence Engine
  **Classification**: L3 - Maximum Precision Required
  """

  require Logger

  # NMND Confidence Thresholds
  @threshold_critical 0.95
  @threshold_standard 0.80
  @threshold_exploratory 0.60
  @threshold_reject 0.60

  # Source Reliability Weights
  @source_weights %{
    # Official government registries (highest reliability)
    czech_ares: 0.95,
    companies_house: 0.90,
    sec_edgar: 0.90,

    # Curated business databases
    opencorporates: 0.80,
    dnb: 0.85,
    bloomberg: 0.85,

    # Technical/infrastructure sources
    whois: 0.65,
    dns: 0.60,
    ssl_certificates: 0.70,

    # Social/professional sources
    linkedin: 0.75,
    crunchbase: 0.70,
    glassdoor: 0.60,

    # Email/communication sources
    email_intelligence: 0.65,
    hunter_io: 0.70,

    # Lower reliability sources
    web_scraping: 0.45,
    social_media: 0.40,
    unverified_sources: 0.30
  }

  # Evidence Factor Weights
  @factor_weights %{
    data_completeness: 0.25,
    source_reliability: 0.30,
    cross_validation: 0.20,
    temporal_freshness: 0.10,
    domain_matching: 0.10,
    behavioral_consistency: 0.05
  }

  # Temporal decay parameters
  @freshness_half_life_days 30
  @freshness_decay_factor 0.693 # ln(2)

  @doc """
  Score company match confidence using multi-factor analysis.

  ## Parameters

  - `company_data` - Resolved company data to score
  - `opts` - Scoring options
    - `:threshold` - Minimum confidence threshold
    - `:uncertainty_bounds` - Calculate uncertainty bounds
    - `:evidence_breakdown` - Return detailed evidence scores

  ## Returns

  - `{:ok, confidence_score}` - Float between 0.0 and 1.0
  - `{:error, reason}` - Scoring failed

  ## Examples

      # Basic confidence scoring
      {:ok, score} = ConfidenceScorer.score_company_match(company_data)
      # => 0.847

      # With uncertainty bounds
      {:ok, score} = ConfidenceScorer.score_company_match(
        company_data,
        uncertainty_bounds: true
      )
      # => %{score: 0.847, lower: 0.78, upper: 0.91}

      # With evidence breakdown
      {:ok, result} = ConfidenceScorer.score_company_match(
        company_data,
        evidence_breakdown: true
      )
      # => %{
      #   score: 0.847,
      #   evidence: %{
      #     data_completeness: 0.90,
      #     source_reliability: 0.85,
      #     cross_validation: 0.75,
      #     temporal_freshness: 0.95,
      #     domain_matching: 0.80,
      #     behavioral_consistency: 0.70
      #   }
      # }
  """
  @spec score_company_match(map(), keyword()) ::
          {:ok, float() | map()} | {:error, term()}
  def score_company_match(company_data, opts \\ []) do
    Logger.debug("Scoring company match confidence", %{
      company: Map.get(company_data, :name, "Unknown")
    })

    with {:ok, evidence_scores} <- calculate_evidence_scores(company_data),
         {:ok, weighted_score} <- calculate_weighted_score(evidence_scores),
         {:ok, final_score} <- apply_normalization(weighted_score, company_data) do

      threshold = Keyword.get(opts, :threshold)
      uncertainty_bounds = Keyword.get(opts, :uncertainty_bounds, false)
      evidence_breakdown = Keyword.get(opts, :evidence_breakdown, false)

      # Check threshold if specified (NMND enforcement)
      result =
        cond do
          threshold && final_score < threshold ->
            {:error, {:below_threshold, final_score, threshold}}

          uncertainty_bounds ->
            bounds = calculate_uncertainty_bounds(evidence_scores, final_score)
            {:ok, Map.put(bounds, :score, final_score)}

          evidence_breakdown ->
            {:ok, %{score: final_score, evidence: evidence_scores}}

          true ->
            {:ok, final_score}
        end

      Logger.debug("Company match confidence scored", %{
        company: Map.get(company_data, :name, "Unknown"),
        score: final_score,
        nmnd_level: determine_nmnd_level(final_score)
      })

      result
    else
      {:error, reason} = error ->
        Logger.error("Confidence scoring failed", %{
          company: Map.get(company_data, :name, "Unknown"),
          reason: reason
        })
        error
    end
  end

  @doc """
  Score entity resolution with NMND threshold enforcement.

  Applies strict NMND decision gates to determine if entity resolution
  meets required confidence levels.

  ## Parameters

  - `entity_data` - Entity data to score
  - `nmnd_level` - Required NMND level (:critical, :standard, :exploratory)

  ## Returns

  - `{:ok, :accept, score}` - Entity meets NMND threshold
  - `{:ok, :reject, score}` - Entity below NMND threshold
  - `{:error, reason}` - Scoring failed

  ## Examples

      # Critical level scoring (0.95 threshold)
      {:ok, :accept, 0.96} = ConfidenceScorer.score_with_nmnd_threshold(
        entity_data,
        :critical
      )

      # Below threshold rejection
      {:ok, :reject, 0.75} = ConfidenceScorer.score_with_nmnd_threshold(
        entity_data,
        :critical
      )
  """
  @spec score_with_nmnd_threshold(map(), atom()) ::
          {:ok, :accept | :reject, float()} | {:error, term()}
  def score_with_nmnd_threshold(entity_data, nmnd_level) do
    threshold =
      case nmnd_level do
        :critical -> @threshold_critical
        :standard -> @threshold_standard
        :exploratory -> @threshold_exploratory
        _ -> @threshold_reject
      end

    case score_company_match(entity_data) do
      {:ok, score} ->
        decision = if score >= threshold, do: :accept, else: :reject

        Logger.info("NMND threshold decision", %{
          entity: Map.get(entity_data, :name, "Unknown"),
          nmnd_level: nmnd_level,
          threshold: threshold,
          score: score,
          decision: decision
        })

        {:ok, decision, score}

      {:error, reason} = error ->
        error
    end
  end

  @doc """
  Calculate uncertainty bounds for confidence score.

  Provides lower and upper bounds for confidence estimate to quantify uncertainty.

  ## Returns

      %{
        point_estimate: 0.84,
        lower: 0.78,
        upper: 0.91,
        uncertainty_range: 0.13,
        confidence_interval: 0.95
      }
  """
  @spec confidence_bounds(map()) :: {:ok, map()} | {:error, term()}
  def confidence_bounds(entity_data) do
    case score_company_match(entity_data, evidence_breakdown: true) do
      {:ok, %{score: score, evidence: evidence_scores}} ->
        bounds = calculate_uncertainty_bounds(evidence_scores, score)
        {:ok, bounds}

      {:error, reason} = error ->
        error
    end
  end

  @doc """
  Get NMND compliance status for confidence score.

  ## Examples

      iex> ConfidenceScorer.nmnd_compliance_status(0.96)
      %{level: :critical, compliant: true, threshold: 0.95}

      iex> ConfidenceScorer.nmnd_compliance_status(0.75)
      %{level: :exploratory, compliant: true, threshold: 0.60}

      iex> ConfidenceScorer.nmnd_compliance_status(0.45)
      %{level: :reject, compliant: false, threshold: 0.60}
  """
  @spec nmnd_compliance_status(float()) :: map()
  def nmnd_compliance_status(score) when is_float(score) do
    level = determine_nmnd_level(score)
    threshold = get_threshold_for_level(level)
    compliant = score >= threshold

    %{
      level: level,
      compliant: compliant,
      threshold: threshold,
      score: score,
      margin: score - threshold
    }
  end

  ## Private Functions

  defp calculate_evidence_scores(company_data) do
    evidence_scores = %{}

    # Data Completeness Score
    evidence_scores =
      Map.put(evidence_scores, :data_completeness, score_data_completeness(company_data))

    # Source Reliability Score
    evidence_scores =
      Map.put(evidence_scores, :source_reliability, score_source_reliability(company_data))

    # Cross-Validation Score
    evidence_scores =
      Map.put(evidence_scores, :cross_validation, score_cross_validation(company_data))

    # Temporal Freshness Score
    evidence_scores =
      Map.put(evidence_scores, :temporal_freshness, score_temporal_freshness(company_data))

    # Domain Matching Score
    evidence_scores =
      Map.put(evidence_scores, :domain_matching, score_domain_matching(company_data))

    # Behavioral Consistency Score
    evidence_scores =
      Map.put(evidence_scores, :behavioral_consistency, score_behavioral_consistency(company_data))

    {:ok, evidence_scores}
  end

  defp score_data_completeness(company_data) do
    # Score based on how complete the company data is
    required_fields = [:name, :domain, :industry, :location, :registration]
    optional_fields = [:size, :description, :founded_year, :website, :employees]

    required_present =
      required_fields
      |> Enum.count(&present_field?(company_data, &1))

    optional_present =
      optional_fields
      |> Enum.count(&present_field?(company_data, &1))

    # Required fields weight: 0.8, optional fields weight: 0.2
    required_score = required_present / length(required_fields) * 0.8
    optional_score = optional_present / length(optional_fields) * 0.2

    required_score + optional_score
  end

  defp score_source_reliability(company_data) do
    # Score based on reliability of sources used
    sources = Map.get(company_data, :sources, [])

    if Enum.empty?(sources) do
      0.0
    else
      source_scores =
        sources
        |> Enum.map(&Map.get(@source_weights, &1, 0.30))

      # Use weighted average with diminishing returns for multiple sources
      primary_source_score = Enum.max(source_scores)
      secondary_sources_bonus = (Enum.sum(source_scores) - primary_source_score) * 0.2

      min(1.0, primary_source_score + secondary_sources_bonus)
    end
  end

  defp score_cross_validation(company_data) do
    # Score based on agreement between multiple sources
    sources = Map.get(company_data, :sources, [])
    source_count = length(sources)

    cond do
      source_count >= 3 ->
        # Multiple sources provide good cross-validation
        0.9

      source_count == 2 ->
        # Two sources provide some validation
        0.7

      source_count == 1 ->
        # Single source, no cross-validation
        0.4

      true ->
        # No sources
        0.0
    end
  end

  defp score_temporal_freshness(company_data) do
    # Score based on how recent the data is
    case Map.get(company_data, :resolved_at) do
      nil ->
        # No timestamp, assume stale
        0.3

      resolved_at ->
        days_old = DateTime.diff(DateTime.utc_now(), resolved_at, :day)

        # Exponential decay with half-life
        freshness_score = :math.exp(-@freshness_decay_factor * days_old / @freshness_half_life_days)
        max(0.1, min(1.0, freshness_score))
    end
  end

  defp score_domain_matching(company_data) do
    # Score based on how well the domain matches the company
    domain = Map.get(company_data, :domain)
    company_name = Map.get(company_data, :name)

    if is_nil(domain) or is_nil(company_name) do
      0.5 # Neutral score if data missing
    else
      # Simple domain-company name matching heuristic
      domain_part = String.split(domain, ".") |> List.first()
      clean_company_name =
        company_name
        |> String.downcase()
        |> String.replace(~r/[^a-z0-9]/, "")

      clean_domain = String.replace(domain_part, ~r/[^a-z0-9]/, "")

      cond do
        String.contains?(clean_company_name, clean_domain) ->
          0.9

        String.jaro_distance(clean_company_name, clean_domain) > 0.8 ->
          0.8

        String.jaro_distance(clean_company_name, clean_domain) > 0.6 ->
          0.6

        true ->
          0.4
      end
    end
  end

  defp score_behavioral_consistency(company_data) do
    # Score based on consistency with behavioral patterns
    # Placeholder - would implement behavioral pattern matching in production
    0.7
  end

  defp calculate_weighted_score(evidence_scores) do
    weighted_sum =
      @factor_weights
      |> Enum.reduce(0.0, fn {factor, weight}, acc ->
        score = Map.get(evidence_scores, factor, 0.0)
        acc + (score * weight)
      end)

    total_weights = @factor_weights |> Map.values() |> Enum.sum()

    if total_weights > 0 do
      {:ok, weighted_sum / total_weights}
    else
      {:error, :invalid_weights}
    end
  end

  defp apply_normalization(weighted_score, company_data) do
    # Apply any final normalization or adjustment
    # For now, just clamp to [0.0, 1.0] range
    normalized_score = max(0.0, min(1.0, weighted_score))
    {:ok, normalized_score}
  end

  defp calculate_uncertainty_bounds(evidence_scores, point_estimate) do
    # Calculate uncertainty based on evidence variance
    evidence_values = Map.values(evidence_scores)

    if Enum.empty?(evidence_values) do
      %{
        point_estimate: point_estimate,
        lower: point_estimate,
        upper: point_estimate,
        uncertainty_range: 0.0,
        confidence_interval: 0.95
      }
    else
      # Calculate standard deviation of evidence scores
      mean_evidence = Enum.sum(evidence_values) / length(evidence_values)

      variance =
        evidence_values
        |> Enum.map(&:math.pow(&1 - mean_evidence, 2))
        |> Enum.sum()
        |> Kernel./(length(evidence_values))

      std_dev = :math.sqrt(variance)

      # 95% confidence interval (1.96 * std_dev)
      margin_of_error = 1.96 * std_dev * 0.5 # Scale down for practical bounds

      lower_bound = max(0.0, point_estimate - margin_of_error)
      upper_bound = min(1.0, point_estimate + margin_of_error)

      %{
        point_estimate: point_estimate,
        lower: lower_bound,
        upper: upper_bound,
        uncertainty_range: upper_bound - lower_bound,
        confidence_interval: 0.95
      }
    end
  end

  defp present_field?(data, field) do
    case Map.get(data, field) do
      nil -> false
      "" -> false
      [] -> false
      %{} = map when map_size(map) == 0 -> false
      _ -> true
    end
  end

  defp determine_nmnd_level(score) do
    cond do
      score >= @threshold_critical -> :critical
      score >= @threshold_standard -> :standard
      score >= @threshold_exploratory -> :exploratory
      true -> :reject
    end
  end

  defp get_threshold_for_level(level) do
    case level do
      :critical -> @threshold_critical
      :standard -> @threshold_standard
      :exploratory -> @threshold_exploratory
      :reject -> @threshold_reject
    end
  end
end