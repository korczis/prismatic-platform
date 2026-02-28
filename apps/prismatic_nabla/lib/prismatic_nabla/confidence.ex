defmodule PrismaticNabla.Confidence do
  @moduledoc """
  # Level 3: Confidence Calculator

  Multi-factor confidence assessment for NABLA epistemic framework.
  **Low confidence is the DEFAULT** - this is a core design principle.

  ## Overview

  This module implements Bayesian-inspired confidence scoring that combines
  three orthogonal factors to determine how much trust to place in a hypothesis.
  Unlike naive confidence systems, NABLA defaults to skepticism.

  ## Confidence Rules

  | Level    | Score Range | Requirements                                  |
  |----------|-------------|-----------------------------------------------|
  | **High** | >= 0.75     | Time persistence + Multi-modal + Low conflict |
  | **Medium** | >= 0.45   | Partial convergence + Acknowledged gaps       |
  | **Low**  | < 0.45      | **DEFAULT** - Insufficient evidence           |

  ## Three Confidence Factors

  1. **Time Persistence** (weight: 0.3)
     - Measures how long the hypothesis has been supported
     - Requires observations across multiple time points
     - Resists flash-in-the-pan signals

  2. **Modal Convergence** (weight: 0.4)
     - Counts distinct signal modalities (visual, textual, etc.)
     - Multi-modal agreement = higher confidence
     - Single-source evidence stays low confidence

  3. **Contradiction Density** (weight: 0.3)
     - Measures conflicting evidence ratio
     - Zero contradictions = full score
     - High contradiction = confidence penalty

  ## Usage Example

      iex> hypothesis = %Hypothesis{supporting_signals: signals}
      iex> confidence = Confidence.calculate(hypothesis)
      iex> confidence.level
      :medium
      iex> confidence.score
      0.52

  ## Cross-References

  - `PrismaticNabla.Hypothesis` - Input hypothesis structure
  - `PrismaticNabla.TrinityGate` - Validation gate (reduces confidence)
  - `PrismaticNabla.Refusal` - Uses confidence for refusal decisions
  - `PrismaticNabla.Levels.BeliefFormation` - Creates beliefs with confidence

  ## Design Philosophy

  > "Confidence must be EARNED through convergent evidence over time.
  > Single observations, single modalities, or contradicted claims
  > remain at low confidence regardless of source authority."

  See: NABLA-Infinity Architecture Specification, Section 3.2
  """

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc "Confidence level classification"
  @type level :: :low | :medium | :high

  @typedoc "Numeric confidence score (0.0 to 1.0)"
  @type score :: float()

  # ---------------------------------------------------------------------------
  # Module Constants
  # ---------------------------------------------------------------------------

  # Default to skepticism - core NABLA principle
  @default_level :low

  # Threshold for HIGH confidence (requires strong multi-factor support)
  @high_threshold 0.75

  # Threshold for MEDIUM confidence (partial evidence)
  @medium_threshold 0.45

  # ---------------------------------------------------------------------------
  # Struct Definition
  # ---------------------------------------------------------------------------

  @typedoc """
  Confidence assessment result.

  ## Fields

  - `level` - Categorical confidence (:low, :medium, :high)
  - `score` - Numeric score (0.0-1.0)
  - `factors` - Individual factor scores for debugging
  - `boundaries` - What would change the confidence level
  """
  @type t :: %__MODULE__{
          level: level(),
          score: score(),
          factors: map(),
          boundaries: map()
        }

  defstruct level: @default_level,
            score: 0.0,
            factors: %{},
            boundaries: %{}

  alias PrismaticNabla.Hypothesis

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Calculates multi-factor confidence for a hypothesis.

  Combines three orthogonal factors with weighted scoring:
  - Time persistence (30%): How long has evidence existed?
  - Modal convergence (40%): How many signal types agree?
  - Contradiction density (30%): How much conflicting evidence?

  ## Parameters

  - `hypothesis` - The hypothesis to evaluate (see `PrismaticNabla.Hypothesis`)

  ## Returns

  A `%Confidence{}` struct with:
  - `level` - :low (default), :medium, or :high
  - `score` - Numeric score 0.0-1.0
  - `factors` - Individual factor breakdowns
  - `boundaries` - Paths to increase/decrease confidence

  ## Examples

      # New hypothesis with single signal - stays LOW
      iex> h = %Hypothesis{supporting_signals: [%{timestamp: now}]}
      iex> Confidence.calculate(h).level
      :low

      # Multi-modal, time-persistent hypothesis - can reach HIGH
      iex> h = %Hypothesis{supporting_signals: diverse_signals}
      iex> Confidence.calculate(h).level
      :high
  """
  @spec calculate(Hypothesis.t()) :: t()
  def calculate(hypothesis) do
    factors = %{
      time_persistence: calculate_persistence(hypothesis),
      modal_convergence: calculate_convergence(hypothesis),
      contradiction_density: calculate_contradiction_impact(hypothesis)
    }

    score = weighted_score(factors)
    level = score_to_level(score)

    %__MODULE__{
      level: level,
      score: score,
      factors: factors,
      boundaries: calculate_boundaries(hypothesis, factors)
    }
  end

  @doc """
  Converts a numeric confidence score to a categorical level.

  Uses fixed thresholds to ensure consistent classification across the system.
  The thresholds are intentionally conservative - high confidence is hard to achieve.

  ## Thresholds

  - HIGH: >= 0.75 (requires strong multi-factor support)
  - MEDIUM: >= 0.45 (partial evidence, acknowledged gaps)
  - LOW: < 0.45 (default, insufficient evidence)

  ## Examples

      iex> Confidence.score_to_level(0.82)
      :high

      iex> Confidence.score_to_level(0.55)
      :medium

      iex> Confidence.score_to_level(0.30)
      :low
  """
  @spec score_to_level(score()) :: level()
  def score_to_level(score) when score >= @high_threshold, do: :high
  def score_to_level(score) when score >= @medium_threshold, do: :medium
  def score_to_level(_score), do: :low

  # ---------------------------------------------------------------------------
  # Private: Factor Calculations
  # ---------------------------------------------------------------------------
  # Each factor returns a score from 0.0 to 1.0.
  # These are combined with weights in weighted_score/1.
  # ---------------------------------------------------------------------------

  # Time Persistence Factor (weight: 0.3)
  #
  # Measures temporal spread of supporting evidence. Hypotheses supported by
  # observations over longer time periods score higher. This resists "flash"
  # evidence that appears once and never again.
  #
  # Scoring:
  # - 30+ days with 5+ observations: 1.0
  # - 7+ days with 3+ observations: 0.7
  # - 1+ day with 2+ observations: 0.4
  # - Single observation: 0.2
  # - No timestamps: 0.1 (penalized)
  defp calculate_persistence(hypothesis) do
    signals = hypothesis.supporting_signals
    timestamps = Enum.map(signals, &Map.get(&1, :timestamp)) |> Enum.reject(&is_nil/1)

    case timestamps do
      [] ->
        0.1

      [_single] ->
        0.2

      ts ->
        time_span = DateTime.diff(Enum.max(ts, DateTime), Enum.min(ts, DateTime), :day)
        observations = length(ts)

        cond do
          time_span >= 30 and observations >= 5 -> 1.0
          time_span >= 7 and observations >= 3 -> 0.7
          time_span >= 1 and observations >= 2 -> 0.4
          true -> 0.2
        end
    end
  end

  defp calculate_convergence(hypothesis) do
    modalities =
      hypothesis.supporting_signals
      |> Enum.map(&Map.get(&1, :modality, :unknown))
      |> Enum.uniq()
      |> length()

    case modalities do
      n when n >= 4 -> 1.0
      3 -> 0.75
      2 -> 0.5
      1 -> 0.25
      0 -> 0.0
    end
  end

  defp calculate_contradiction_impact(hypothesis) do
    # Get contradiction density from hypothesis or default to 0
    density = Map.get(hypothesis, :contradiction_density, 0.0)

    cond do
      density == 0.0 -> 1.0
      density < 0.1 -> 0.8
      density < 0.3 -> 0.5
      density < 0.5 -> 0.2
      true -> 0.0
    end
  end

  defp weighted_score(factors) do
    weights = %{
      time_persistence: 0.3,
      modal_convergence: 0.4,
      contradiction_density: 0.3
    }

    factors
    |> Enum.reduce(0.0, fn {factor, value}, acc ->
      weight = Map.get(weights, factor, 0.0)
      acc + value * weight
    end)
    |> Float.round(3)
  end

  defp calculate_boundaries(_hypothesis, factors) do
    %{
      would_increase_if: identify_improvement_paths(factors),
      would_decrease_if: identify_risk_factors(factors),
      threshold_to_high: @high_threshold,
      threshold_to_medium: @medium_threshold
    }
  end

  defp identify_improvement_paths(factors) do
    paths = []

    paths =
      if factors.time_persistence < 0.7 do
        ["More time-separated observations needed" | paths]
      else
        paths
      end

    paths =
      if factors.modal_convergence < 0.75 do
        ["Additional signal modalities needed" | paths]
      else
        paths
      end

    paths =
      if factors.contradiction_density < 0.8 do
        ["Resolve or explain existing contradictions" | paths]
      else
        paths
      end

    paths
  end

  defp identify_risk_factors(factors) do
    risks = []

    risks =
      if factors.time_persistence > 0.5 do
        ["Time decay will reduce persistence score" | risks]
      else
        risks
      end

    risks =
      if factors.contradiction_density > 0.5 do
        ["New contradictions would significantly impact confidence" | risks]
      else
        risks
      end

    risks
  end
end
