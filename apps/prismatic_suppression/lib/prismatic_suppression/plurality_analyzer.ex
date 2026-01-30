defmodule PrismaticSuppression.PluralityAnalyzer do
  @moduledoc """
  Epistemic Plurality Analysis Engine.

  Analyzes the health of epistemic plurality within systems, detecting
  trends toward monopolization, diversity loss, and plurality collapse.

  ## Analysis Capabilities

  - **Plurality Health Scoring**: Overall health metrics for epistemic diversity
  - **Diversity Index Calculation**: Quantitative diversity measurements
  - **Monopoly Risk Assessment**: Risk of single-interpretation dominance
  - **Trend Analysis**: Historical plurality trend detection
  - **Recommendation Generation**: Actionable diversity improvement suggestions

  ## Metrics

  - **Simpson's Diversity Index**: Measures probability of different interpretations
  - **Shannon Entropy**: Information-theoretic diversity measure
  - **Gini Coefficient**: Inequality in interpretation distribution
  - **Herfindahl-Hirschman Index**: Concentration measurement

  ## Integration

  Integrates with:
  - `PrismaticBifurcation` for bifurcation diversity analysis
  - `PrismaticBlackboard` for shared epistemic state
  - `PrismaticSuppression.Detector` for suppression correlation

  """

  require Logger

  @type system :: map()
  @type analysis_opts :: keyword()
  @type plurality_health :: PrismaticSuppression.plurality_health()
  @type trend :: PrismaticSuppression.trend()
  @type recommendation :: PrismaticSuppression.recommendation()

  # Healthy thresholds for plurality metrics
  @healthy_diversity_threshold 0.6
  @monopoly_risk_threshold 0.3
  @critical_diversity_threshold 0.3

  @doc """
  Analyzes plurality health of an epistemic system.

  Computes comprehensive plurality metrics and identifies trends
  toward or away from healthy epistemic diversity.

  ## Parameters
  - `system` - The epistemic system to analyze
  - `opts` - Analysis options:
    - `:historical` - Include historical trend analysis (default: true)
    - `:metrics` - Specific metrics to compute (default: all)
    - `:recommendations` - Generate recommendations (default: true)

  ## Returns
  Plurality health assessment with scores, trends, and recommendations.

  ## Examples

      {:ok, health} = PluralityAnalyzer.analyze(system)
      IO.puts("Diversity score: \#{health.score}")

  """
  @spec analyze(system(), analysis_opts()) ::
          {:ok, plurality_health()} | {:error, term()}
  def analyze(system, opts \\ []) do
    include_historical = Keyword.get(opts, :historical, true)
    include_recommendations = Keyword.get(opts, :recommendations, true)

    with {:ok, normalized} <- normalize_system(system),
         {:ok, diversity_metrics} <- compute_diversity_metrics(normalized),
         {:ok, monopoly_metrics} <- compute_monopoly_metrics(normalized),
         {:ok, trends} <- maybe_compute_trends(normalized, include_historical),
         {:ok, recommendations} <- maybe_generate_recommendations(diversity_metrics, monopoly_metrics, include_recommendations) do
      health = %{
        score: compute_overall_score(diversity_metrics, monopoly_metrics),
        diversity_index: diversity_metrics.simpson_index,
        monopoly_risk: monopoly_metrics.monopoly_risk,
        plurality_trends: trends,
        recommendations: recommendations,
        metrics: %{
          diversity: diversity_metrics,
          monopoly: monopoly_metrics
        },
        status: determine_health_status(diversity_metrics, monopoly_metrics),
        analyzed_at: DateTime.utc_now()
      }

      {:ok, health}
    end
  end

  @doc """
  Computes diversity metrics for the system.

  Calculates multiple diversity indices to provide comprehensive
  understanding of epistemic diversity.

  ## Metrics Computed

  - Simpson's Diversity Index (1 - sum of squared proportions)
  - Shannon Entropy (information-theoretic diversity)
  - Richness (number of distinct interpretations)
  - Evenness (distribution uniformity)

  """
  @spec compute_diversity_metrics(system()) :: {:ok, map()} | {:error, term()}
  def compute_diversity_metrics(system) do
    interpretations = Map.get(system, :interpretations, [])

    if length(interpretations) == 0 do
      {:ok,
       %{
         simpson_index: 0.0,
         shannon_entropy: 0.0,
         richness: 0,
         evenness: 0.0,
         effective_diversity: 0.0
       }}
    else
      proportions = compute_proportions(interpretations)

      simpson = compute_simpson_index(proportions)
      shannon = compute_shannon_entropy(proportions)
      richness = length(interpretations)
      evenness = compute_evenness(shannon, richness)
      effective = compute_effective_diversity(shannon)

      {:ok,
       %{
         simpson_index: simpson,
         shannon_entropy: shannon,
         richness: richness,
         evenness: evenness,
         effective_diversity: effective
       }}
    end
  end

  @doc """
  Computes monopoly risk metrics.

  Analyzes the risk of epistemic monopoly using concentration
  and dominance measures.

  ## Metrics Computed

  - Monopoly Risk Score (0-1)
  - Herfindahl-Hirschman Index
  - Dominance Ratio (top interpretation share)
  - Concentration Ratio (top-3 share)

  """
  @spec compute_monopoly_metrics(system()) :: {:ok, map()} | {:error, term()}
  def compute_monopoly_metrics(system) do
    interpretations = Map.get(system, :interpretations, [])

    if length(interpretations) == 0 do
      {:ok,
       %{
         monopoly_risk: 0.0,
         hhi: 0.0,
         dominance_ratio: 0.0,
         concentration_ratio_3: 0.0
       }}
    else
      proportions = compute_proportions(interpretations)
      sorted = Enum.sort(proportions, :desc)

      hhi = compute_hhi(proportions)
      dominance = List.first(sorted, 0.0)
      cr3 = sorted |> Enum.take(3) |> Enum.sum()

      monopoly_risk =
        cond do
          dominance > 0.8 -> 0.9
          dominance > 0.6 -> 0.7
          hhi > 0.5 -> 0.6
          cr3 > 0.8 -> 0.5
          true -> max(hhi, dominance) * 0.8
        end

      {:ok,
       %{
         monopoly_risk: min(monopoly_risk, 1.0),
         hhi: hhi,
         dominance_ratio: dominance,
         concentration_ratio_3: cr3
       }}
    end
  end

  @doc """
  Detects plurality loss patterns in the system.

  Identifies specific patterns indicating loss of epistemic diversity.

  """
  @spec detect_plurality_loss(system(), analysis_opts()) ::
          {:ok, [map()]} | {:error, term()}
  def detect_plurality_loss(system, _opts \\ []) do
    with {:ok, normalized} <- normalize_system(system),
         {:ok, diversity} <- compute_diversity_metrics(normalized),
         {:ok, monopoly} <- compute_monopoly_metrics(normalized) do
      patterns = []

      patterns =
        if diversity.simpson_index < @critical_diversity_threshold do
          [
            %{
              type: :critical_diversity_loss,
              severity: :critical,
              metric: :simpson_index,
              value: diversity.simpson_index,
              threshold: @critical_diversity_threshold,
              description: "Simpson's diversity index below critical threshold"
            }
            | patterns
          ]
        else
          patterns
        end

      patterns =
        if monopoly.monopoly_risk > 0.7 do
          [
            %{
              type: :high_monopoly_risk,
              severity: :high,
              metric: :monopoly_risk,
              value: monopoly.monopoly_risk,
              threshold: 0.7,
              description: "High risk of epistemic monopoly"
            }
            | patterns
          ]
        else
          patterns
        end

      patterns =
        if diversity.evenness < 0.3 do
          [
            %{
              type: :uneven_distribution,
              severity: :moderate,
              metric: :evenness,
              value: diversity.evenness,
              threshold: 0.3,
              description: "Highly uneven interpretation distribution"
            }
            | patterns
          ]
        else
          patterns
        end

      {:ok, patterns}
    end
  end

  @doc """
  Identifies epistemic monopoly indicators.

  Detects patterns suggesting single-interpretation dominance.

  """
  @spec identify_monopoly(system(), analysis_opts()) ::
          {:ok, map()} | {:error, term()}
  def identify_monopoly(system, opts \\ []) do
    monopoly_threshold = Keyword.get(opts, :threshold, 0.7)

    with {:ok, normalized} <- normalize_system(system),
         {:ok, monopoly} <- compute_monopoly_metrics(normalized) do
      result = %{
        monopoly_detected: monopoly.monopoly_risk > monopoly_threshold,
        monopoly_risk: monopoly.monopoly_risk,
        dominant_interpretation: find_dominant_interpretation(normalized),
        suppressed_alternatives: find_suppressed_alternatives(normalized, monopoly_threshold),
        hhi: monopoly.hhi,
        recommendations:
          if monopoly.monopoly_risk > monopoly_threshold do
            [
              %{
                action: :diversify_interpretations,
                priority: :high,
                description: "Actively promote alternative interpretations"
              },
              %{
                action: :reduce_dominance,
                priority: :medium,
                description: "Reduce prominence of dominant interpretation"
              }
            ]
          else
            []
          end
      }

      {:ok, result}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp normalize_system(system) when is_map(system) do
    normalized = %{
      id: Map.get(system, :id, generate_id()),
      interpretations: Map.get(system, :interpretations, []),
      historical_data: Map.get(system, :historical_data, []),
      metadata: Map.get(system, :metadata, %{})
    }

    {:ok, normalized}
  end

  defp normalize_system(_), do: {:error, :invalid_system}

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp compute_proportions(interpretations) when length(interpretations) == 0, do: []

  defp compute_proportions(interpretations) do
    weights = Enum.map(interpretations, fn i -> Map.get(i, :weight, 1.0) end)
    total = Enum.sum(weights)

    if total > 0 do
      Enum.map(weights, fn w -> w / total end)
    else
      equal = 1.0 / length(interpretations)
      List.duplicate(equal, length(interpretations))
    end
  end

  defp compute_simpson_index(proportions) when length(proportions) == 0, do: 0.0

  defp compute_simpson_index(proportions) do
    sum_squared = proportions |> Enum.map(fn p -> p * p end) |> Enum.sum()
    1.0 - sum_squared
  end

  defp compute_shannon_entropy(proportions) when length(proportions) == 0, do: 0.0

  defp compute_shannon_entropy(proportions) do
    proportions
    |> Enum.filter(fn p -> p > 0 end)
    |> Enum.map(fn p -> -p * :math.log(p) end)
    |> Enum.sum()
  end

  defp compute_evenness(_shannon, richness) when richness <= 1, do: 0.0

  defp compute_evenness(shannon, richness) do
    max_entropy = :math.log(richness)

    if max_entropy > 0 do
      shannon / max_entropy
    else
      0.0
    end
  end

  defp compute_effective_diversity(shannon) do
    :math.exp(shannon)
  end

  defp compute_hhi(proportions) when length(proportions) == 0, do: 0.0

  defp compute_hhi(proportions) do
    proportions
    |> Enum.map(fn p -> p * p end)
    |> Enum.sum()
  end

  defp maybe_compute_trends(_system, false), do: {:ok, []}

  defp maybe_compute_trends(system, true) do
    historical = Map.get(system, :historical_data, [])

    if length(historical) < 2 do
      {:ok, []}
    else
      trends = analyze_historical_trends(historical)
      {:ok, trends}
    end
  end

  defp analyze_historical_trends(historical) do
    sorted = Enum.sort_by(historical, & &1.timestamp, DateTime)

    if length(sorted) >= 2 do
      first = List.first(sorted)
      last = List.last(sorted)

      diversity_trend = compute_trend(:diversity_index, first, last)
      monopoly_trend = compute_trend(:monopoly_risk, first, last)

      [diversity_trend, monopoly_trend]
      |> Enum.filter(fn t -> t != nil end)
    else
      []
    end
  end

  defp compute_trend(metric, first, last) do
    first_value = Map.get(first, metric, 0.5)
    last_value = Map.get(last, metric, 0.5)
    diff = last_value - first_value

    direction =
      cond do
        diff > 0.05 -> :improving
        diff < -0.05 -> :declining
        true -> :stable
      end

    %{
      direction: direction,
      metric: metric,
      magnitude: abs(diff),
      period: {first.timestamp, last.timestamp}
    }
  end

  defp maybe_generate_recommendations(_diversity, _monopoly, false), do: {:ok, []}

  defp maybe_generate_recommendations(diversity, monopoly, true) do
    recommendations = []

    recommendations =
      if diversity.simpson_index < @healthy_diversity_threshold do
        [
          %{
            action: :increase_diversity,
            priority: priority_from_diversity(diversity.simpson_index),
            description: "Increase epistemic diversity through active promotion of alternatives",
            implementation: PrismaticSuppression.Countermeasures.DiversityPromoter
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if monopoly.monopoly_risk > @monopoly_risk_threshold do
        [
          %{
            action: :reduce_monopoly_risk,
            priority: priority_from_monopoly(monopoly.monopoly_risk),
            description: "Reduce monopoly risk by balancing interpretation prominence",
            implementation: PrismaticSuppression.Countermeasures.MonopolyReducer
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if diversity.evenness < 0.5 do
        [
          %{
            action: :balance_distribution,
            priority: :medium,
            description: "Improve evenness of interpretation distribution",
            implementation: PrismaticSuppression.Countermeasures.DistributionBalancer
          }
          | recommendations
        ]
      else
        recommendations
      end

    {:ok, recommendations}
  end

  defp priority_from_diversity(index) when index < @critical_diversity_threshold, do: :critical
  defp priority_from_diversity(index) when index < 0.4, do: :high
  defp priority_from_diversity(index) when index < @healthy_diversity_threshold, do: :medium
  defp priority_from_diversity(_), do: :low

  defp priority_from_monopoly(risk) when risk > 0.8, do: :critical
  defp priority_from_monopoly(risk) when risk > 0.6, do: :high
  defp priority_from_monopoly(risk) when risk > @monopoly_risk_threshold, do: :medium
  defp priority_from_monopoly(_), do: :low

  defp compute_overall_score(diversity, monopoly) do
    # Weighted combination of diversity (positive) and monopoly risk (negative)
    diversity_weight = 0.6
    monopoly_weight = 0.4

    diversity_component = diversity.simpson_index * diversity_weight
    monopoly_component = (1.0 - monopoly.monopoly_risk) * monopoly_weight

    min(max(diversity_component + monopoly_component, 0.0), 1.0)
  end

  defp determine_health_status(diversity, monopoly) do
    score = compute_overall_score(diversity, monopoly)

    cond do
      score >= 0.8 -> :excellent
      score >= 0.6 -> :healthy
      score >= 0.4 -> :concerning
      score >= 0.2 -> :unhealthy
      true -> :critical
    end
  end

  defp find_dominant_interpretation(system) do
    interpretations = Map.get(system, :interpretations, [])

    if length(interpretations) > 0 do
      Enum.max_by(interpretations, fn i -> Map.get(i, :weight, 0.0) end)
    else
      nil
    end
  end

  defp find_suppressed_alternatives(system, threshold) do
    interpretations = Map.get(system, :interpretations, [])

    if length(interpretations) > 1 do
      proportions = compute_proportions(interpretations)
      max_proportion = Enum.max(proportions)

      interpretations
      |> Enum.zip(proportions)
      |> Enum.filter(fn {_i, p} -> p < max_proportion * (1 - threshold) end)
      |> Enum.map(fn {i, _p} -> i end)
    else
      []
    end
  end
end
