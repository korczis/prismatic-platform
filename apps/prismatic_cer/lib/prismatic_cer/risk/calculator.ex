defmodule PrismaticCer.Risk.Calculator do
  @moduledoc """
  Risk calculation engine for CER compliance.

  Provides standardized risk scoring and level classification used by both
  employee screening and supplier vetting modules.

  ## Risk Levels

  | Level | Score Range | Description |
  |-------|-------------|-------------|
  | `:minimal` | 0.0-0.1 | No issues found, fully compliant |
  | `:low` | 0.1-0.3 | Minor issues, acceptable for most purposes |
  | `:medium` | 0.3-0.5 | Some concerns, review recommended |
  | `:high` | 0.5-0.7 | Significant concerns, requires approval |
  | `:critical` | 0.7-1.0 | Major issues, not recommended |

  ## Risk Factors

  The calculator considers multiple risk dimensions:
  - **Legal Risk** - Insolvency, court cases, executions
  - **Financial Risk** - Capital adequacy, payment history
  - **Ownership Risk** - Complex structures, UBO verification
  - **Operational Risk** - Business continuity, compliance history
  - **Reputational Risk** - Media mentions, sanctions

  ## Example

      # Convert score to level
      Calculator.score_to_level(0.35)
      # => :medium

      # Calculate weighted risk
      factors = [
        %{name: :legal, score: 0.4, weight: 0.3},
        %{name: :financial, score: 0.2, weight: 0.2}
      ]
      Calculator.weighted_score(factors)
      # => 0.16
  """

  @type risk_level :: :minimal | :low | :medium | :high | :critical

  @type risk_factor :: %{
          name: atom(),
          score: float(),
          weight: float()
        }

  @type assessment :: %{
          score: float(),
          level: risk_level(),
          compliant: boolean(),
          factors: [risk_factor()],
          recommendations: [String.t()]
        }

  # Risk level thresholds
  @minimal_threshold 0.1
  @low_threshold 0.3
  @medium_threshold 0.5
  @high_threshold 0.7

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Converts a numeric risk score (0.0-1.0) to a risk level.

  ## Examples

      iex> Calculator.score_to_level(0.05)
      :minimal

      iex> Calculator.score_to_level(0.25)
      :low

      iex> Calculator.score_to_level(0.45)
      :medium

      iex> Calculator.score_to_level(0.65)
      :high

      iex> Calculator.score_to_level(0.85)
      :critical
  """
  @spec score_to_level(float()) :: risk_level()
  def score_to_level(score) when is_number(score) do
    cond do
      score < @minimal_threshold -> :minimal
      score < @low_threshold -> :low
      score < @medium_threshold -> :medium
      score < @high_threshold -> :high
      true -> :critical
    end
  end

  @doc """
  Converts a risk level to its score range midpoint.

  ## Examples

      iex> Calculator.level_to_score(:minimal)
      0.05

      iex> Calculator.level_to_score(:medium)
      0.4
  """
  @spec level_to_score(risk_level()) :: float()
  def level_to_score(:minimal), do: 0.05
  def level_to_score(:low), do: 0.2
  def level_to_score(:medium), do: 0.4
  def level_to_score(:high), do: 0.6
  def level_to_score(:critical), do: 0.85

  @doc """
  Calculates a weighted risk score from multiple factors.

  ## Parameters

  - `factors` - List of risk factors with scores and weights

  ## Example

      factors = [
        %{name: :legal, score: 0.4, weight: 0.3},
        %{name: :financial, score: 0.2, weight: 0.2},
        %{name: :ownership, score: 0.1, weight: 0.5}
      ]

      Calculator.weighted_score(factors)
      # => 0.21
  """
  @spec weighted_score([risk_factor()]) :: float()
  def weighted_score(factors) when is_list(factors) do
    total_weight = factors |> Enum.map(& &1.weight) |> Enum.sum()

    if total_weight > 0 do
      factors
      |> Enum.map(fn %{score: score, weight: weight} -> score * weight end)
      |> Enum.sum()
      |> Kernel./(total_weight)
      |> Kernel./(1)
      |> Float.round(3)
    else
      0.0
    end
  end

  @doc """
  Determines if an entity is compliant based on risk level.

  Entities with `:minimal`, `:low`, or `:medium` risk are considered compliant.
  Entities with `:high` or `:critical` risk require additional review.
  """
  @spec compliant?(risk_level()) :: boolean()
  def compliant?(:minimal), do: true
  def compliant?(:low), do: true
  def compliant?(:medium), do: true
  def compliant?(:high), do: false
  def compliant?(:critical), do: false

  @doc """
  Generates recommendations based on risk level and factors.
  """
  @spec generate_recommendations(risk_level(), [risk_factor()]) :: [String.t()]
  def generate_recommendations(level, factors) do
    base_recommendations = level_recommendations(level)

    factor_recommendations =
      factors
      |> Enum.filter(&(&1.score > 0.3))
      |> Enum.flat_map(&factor_recommendations/1)

    Enum.uniq(base_recommendations ++ factor_recommendations)
  end

  defp level_recommendations(:minimal), do: ["Continue regular monitoring"]
  defp level_recommendations(:low), do: ["Continue regular monitoring", "Review annually"]

  defp level_recommendations(:medium),
    do: ["Increase monitoring frequency", "Review within 6 months", "Document risk acceptance"]

  defp level_recommendations(:high),
    do: [
      "Escalate for management review",
      "Implement additional controls",
      "Consider relationship termination"
    ]

  defp level_recommendations(:critical),
    do: [
      "Immediate management escalation required",
      "Suspend relationship pending review",
      "Document compliance decision"
    ]

  defp factor_recommendations(%{name: :legal, score: score}) when score > 0.5 do
    ["Review legal proceedings in detail", "Obtain legal opinion"]
  end

  defp factor_recommendations(%{name: :financial, score: score}) when score > 0.5 do
    ["Request recent financial statements", "Consider payment terms adjustment"]
  end

  defp factor_recommendations(%{name: :ownership, score: score}) when score > 0.5 do
    ["Verify beneficial owners", "Consider enhanced due diligence"]
  end

  defp factor_recommendations(_), do: []

  @doc """
  Calculates aggregate risk from multiple entities.

  Useful for portfolio-level risk assessment.
  """
  @spec aggregate_risk([%{risk_score: float()}]) :: %{
          average: float(),
          max: float(),
          min: float(),
          distribution: map()
        }
  def aggregate_risk(entities) when is_list(entities) do
    scores = Enum.map(entities, & &1.risk_score)

    case scores do
      [] ->
        %{
          average: 0.0,
          max: 0.0,
          min: 0.0,
          distribution: calculate_distribution([])
        }

      [_ | _] = non_empty_scores ->
        count = length(non_empty_scores)
        %{
          average: Enum.sum(non_empty_scores) / count,
          max: Enum.max(non_empty_scores),
          min: Enum.min(non_empty_scores),
          distribution: calculate_distribution(non_empty_scores)
        }
    end
  end

  defp calculate_distribution(scores) do
    levels = Enum.map(scores, &score_to_level/1)

    %{
      minimal: Enum.count(levels, &(&1 == :minimal)),
      low: Enum.count(levels, &(&1 == :low)),
      medium: Enum.count(levels, &(&1 == :medium)),
      high: Enum.count(levels, &(&1 == :high)),
      critical: Enum.count(levels, &(&1 == :critical))
    }
  end

  @doc """
  Returns the risk level color for UI display.
  """
  @spec level_color(risk_level()) :: String.t()
  def level_color(:minimal), do: "green"
  def level_color(:low), do: "blue"
  def level_color(:medium), do: "yellow"
  def level_color(:high), do: "orange"
  def level_color(:critical), do: "red"

  @doc """
  Returns human-readable description for a risk level.
  """
  @spec level_description(risk_level()) :: String.t()
  def level_description(:minimal), do: "No significant risks identified"
  def level_description(:low), do: "Minor risks present, acceptable for most purposes"
  def level_description(:medium), do: "Moderate risks requiring attention"
  def level_description(:high), do: "Significant risks requiring management approval"
  def level_description(:critical), do: "Critical risks - relationship not recommended"
end
