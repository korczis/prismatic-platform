defmodule Sparkline.Analysis.AlgorithmicLensThresholds do
  @moduledoc """
  Centralized threshold definitions for Platform Algorithm Lens analysis.

  This module provides a single source of truth for all analytical thresholds
  used in platform divergence detection, controversy assessment, and evidence
  evaluation across the Sparkline analysis system.

  All thresholds are normalized to a 0.0-1.0 scale where:
  - 0.0 represents the minimum/lowest value
  - 1.0 represents the maximum/highest value
  """

  # Platform Quality Thresholds
  # Threshold below which a platform is considered to have poor quality.
  # Used for filtering out unreliable sources in multi-platform analysis.
  @poor_platform_threshold 0.35

  # Divergence Thresholds
  # Lower bound for significant divergence detection.
  # Values below this indicate minimal divergence between platforms.
  @divergence_low 0.30

  # Upper bound for divergence detection.
  # Values above this indicate high divergence requiring investigation.
  @divergence_high 0.60

  # Controversy and Claim Assessment
  # Threshold above which a topic/claim is considered highly controversial.
  # Triggers enhanced verification and multi-source validation requirements.
  @high_controversy 0.70

  # Minimum strength required for a claim to be considered strongly asserted.
  # Used in epistemic validation and claim verification workflows.
  @high_claim_strength 0.80

  # Evidence Quality Thresholds
  # Threshold below which evidence is considered insufficient.
  # Triggers requirements for additional source verification.
  @low_evidence_backing 0.30

  # Confidence level below which results require additional validation.
  # Used in uncertainty quantification and risk assessment.
  @low_confidence 0.40

  # Public API - Getter Functions

  @doc """
  Returns the threshold for identifying poor quality platforms.

  ## Examples

      iex> AlgorithmicLensThresholds.poor_platform_threshold()
      0.35
  """
  @spec poor_platform_threshold() :: float()
  def poor_platform_threshold, do: @poor_platform_threshold

  @doc """
  Returns the lower bound threshold for divergence detection.

  ## Examples

      iex> AlgorithmicLensThresholds.divergence_low()
      0.30
  """
  @spec divergence_low() :: float()
  def divergence_low, do: @divergence_low

  @doc """
  Returns the upper bound threshold for divergence detection.

  ## Examples

      iex> AlgorithmicLensThresholds.divergence_high()
      0.60
  """
  @spec divergence_high() :: float()
  def divergence_high, do: @divergence_high

  @doc """
  Returns the threshold for identifying high controversy.

  ## Examples

      iex> AlgorithmicLensThresholds.high_controversy()
      0.70
  """
  @spec high_controversy() :: float()
  def high_controversy, do: @high_controversy

  @doc """
  Returns the threshold for high claim strength.

  ## Examples

      iex> AlgorithmicLensThresholds.high_claim_strength()
      0.80
  """
  @spec high_claim_strength() :: float()
  def high_claim_strength, do: @high_claim_strength

  @doc """
  Returns the threshold for low evidence backing.

  ## Examples

      iex> AlgorithmicLensThresholds.low_evidence_backing()
      0.30
  """
  @spec low_evidence_backing() :: float()
  def low_evidence_backing, do: @low_evidence_backing

  @doc """
  Returns the threshold for low confidence levels.

  ## Examples

      iex> AlgorithmicLensThresholds.low_confidence()
      0.40
  """
  @spec low_confidence() :: float()
  def low_confidence, do: @low_confidence

  @doc """
  Evaluates if a platform quality score indicates poor quality.

  ## Parameters

    - `score` - Platform quality score (0.0-1.0)

  ## Examples

      iex> AlgorithmicLensThresholds.is_poor_platform?(0.25)
      true

      iex> AlgorithmicLensThresholds.is_poor_platform?(0.50)
      false
  """
  @spec is_poor_platform?(float()) :: boolean()
  def is_poor_platform?(score) when is_number(score) do
    score < @poor_platform_threshold
  end

  @doc """
  Evaluates the divergence level between platforms.

  ## Parameters

    - `divergence` - Divergence score (0.0-1.0)

  ## Returns

    - `:low` - Below low threshold
    - `:medium` - Between low and high thresholds
    - `:high` - Above high threshold

  ## Examples

      iex> AlgorithmicLensThresholds.divergence_level(0.25)
      :low

      iex> AlgorithmicLensThresholds.divergence_level(0.45)
      :medium

      iex> AlgorithmicLensThresholds.divergence_level(0.75)
      :high
  """
  @spec divergence_level(float()) :: :low | :medium | :high
  def divergence_level(divergence) when is_number(divergence) do
    cond do
      divergence < @divergence_low -> :low
      divergence > @divergence_high -> :high
      true -> :medium
    end
  end

  @doc """
  Evaluates if a controversy score indicates high controversy.

  ## Parameters

    - `score` - Controversy score (0.0-1.0)

  ## Examples

      iex> AlgorithmicLensThresholds.is_highly_controversial?(0.65)
      false

      iex> AlgorithmicLensThresholds.is_highly_controversial?(0.85)
      true
  """
  @spec is_highly_controversial?(float()) :: boolean()
  def is_highly_controversial?(score) when is_number(score) do
    score >= @high_controversy
  end

  @doc """
  Evaluates if a claim has strong assertion strength.

  ## Parameters

    - `strength` - Claim strength score (0.0-1.0)

  ## Examples

      iex> AlgorithmicLensThresholds.is_strong_claim?(0.75)
      false

      iex> AlgorithmicLensThresholds.is_strong_claim?(0.85)
      true
  """
  @spec is_strong_claim?(float()) :: boolean()
  def is_strong_claim?(strength) when is_number(strength) do
    strength >= @high_claim_strength
  end

  @doc """
  Evaluates if evidence backing is sufficient.

  ## Parameters

    - `backing` - Evidence backing score (0.0-1.0)

  ## Examples

      iex> AlgorithmicLensThresholds.has_sufficient_evidence?(0.25)
      false

      iex> AlgorithmicLensThresholds.has_sufficient_evidence?(0.50)
      true
  """
  @spec has_sufficient_evidence?(float()) :: boolean()
  def has_sufficient_evidence?(backing) when is_number(backing) do
    backing > @low_evidence_backing
  end

  @doc """
  Evaluates if confidence level is acceptable.

  ## Parameters

    - `confidence` - Confidence score (0.0-1.0)

  ## Examples

      iex> AlgorithmicLensThresholds.has_acceptable_confidence?(0.35)
      false

      iex> AlgorithmicLensThresholds.has_acceptable_confidence?(0.60)
      true
  """
  @spec has_acceptable_confidence?(float()) :: boolean()
  def has_acceptable_confidence?(confidence) when is_number(confidence) do
    confidence > @low_confidence
  end

  @doc """
  Returns all thresholds as a map for debugging and configuration review.

  ## Examples

      iex> AlgorithmicLensThresholds.all_thresholds()
      %{
        poor_platform_threshold: 0.35,
        divergence_low: 0.30,
        divergence_high: 0.60,
        high_controversy: 0.70,
        high_claim_strength: 0.80,
        low_evidence_backing: 0.30,
        low_confidence: 0.40
      }
  """
  @spec all_thresholds() :: map()
  def all_thresholds do
    %{
      poor_platform_threshold: @poor_platform_threshold,
      divergence_low: @divergence_low,
      divergence_high: @divergence_high,
      high_controversy: @high_controversy,
      high_claim_strength: @high_claim_strength,
      low_evidence_backing: @low_evidence_backing,
      low_confidence: @low_confidence
    }
  end

  @doc """
  Validates that a value is within the normalized range [0.0, 1.0].

  ## Parameters

    - `value` - Value to validate
    - `name` - Name of the value for error messages (optional)

  ## Returns

    - `{:ok, value}` if valid
    - `{:error, reason}` if invalid

  ## Examples

      iex> AlgorithmicLensThresholds.validate_normalized(0.5)
      {:ok, 0.5}

      iex> AlgorithmicLensThresholds.validate_normalized(1.5, "score")
      {:error, "score must be between 0.0 and 1.0, got: 1.5"}
  """
  @spec validate_normalized(number(), String.t()) :: {:ok, float()} | {:error, String.t()}
  def validate_normalized(value, name \\ "value") when is_number(value) do
    if value >= 0.0 and value <= 1.0 do
      {:ok, value}
    else
      {:error, "#{name} must be between 0.0 and 1.0, got: #{value}"}
    end
  end
end
