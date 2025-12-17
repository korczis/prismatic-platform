defmodule PrismaticNabla.Confidence do
  @moduledoc """
  # Level 3: Confidence Calculator

  Multi-factor confidence assessment. **Low confidence is the DEFAULT.**

  ## Confidence Rules

  **High confidence** requires:
  - Persistence over time
  - Multi-modal convergence
  - Minimal contradiction

  **Medium confidence** requires:
  - Partial convergence
  - Acknowledged gaps

  **Low confidence** is the **DEFAULT**
  """

  @type level :: :low | :medium | :high
  @type score :: float()

  @default_level :low
  @high_threshold 0.75
  @medium_threshold 0.45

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

  @doc """
  Calculates confidence for a hypothesis. Low is the default.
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
  Converts a score to a confidence level.
  """
  @spec score_to_level(score()) :: level()
  def score_to_level(score) when score >= @high_threshold, do: :high
  def score_to_level(score) when score >= @medium_threshold, do: :medium
  def score_to_level(_score), do: :low

  # Factor calculations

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
