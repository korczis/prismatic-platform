defmodule Darwinization.Fitness do
  @moduledoc """
  Fitness scoring engine for lineage evaluation and selection.

  Provides deterministic fitness calculation based on weighted metrics:
  - Success rate (configurable, default 40% weight)
  - Performance/latency (configurable, default 30% weight)
  - Cost efficiency (configurable, default 20% weight)
  - Epistemic quality/lint penalty (configurable, default 10% weight)

  ## Configuration

  Configure weights and scoring parameters via application config:

      config :prismatic, Prismatic.Darwin.Fitness,
        weights: %{
          success_rate: 0.4,
          performance: 0.3,
          cost: 0.2,
          quality: 0.1
        },
        decay_factors: %{
          latency: 1000.0,
          cost: 10000.0
        },
        penalties: %{
          error: 0.1,
          warning: 0.02
        },
        confidence: %{
          min_samples: 10,
          full_confidence_samples: 100
        }

  ## Scoring Model

  The fitness score is a float from 0.0 to 1.0, where higher values indicate
  better lineage performance. Each component is normalized to [0.0, 1.0] and
  combined using weighted averages.

  ### Effective Fitness with Confidence Factor

  The effective fitness is the raw fitness score multiplied by a confidence
  factor based on sample count:

      effective_fitness = raw_fitness * confidence_factor

  Where confidence_factor = min(sample_count / full_confidence_samples, 1.0)

  This ensures lineages with few samples are not over-favored in selection.

  ### Success Rate Component (default 40% weight)
  - Calculated as: success_count / (success_count + failure_count)
  - Perfect score (1.0) for 100% success rate
  - Linear degradation for failures

  ### Performance Component (default 30% weight)
  - Based on average latency with exponential decay
  - Formula: e^(-latency_ms / latency_decay_factor)
  - Scores <100ms latency as excellent (>0.9)
  - Scores >5000ms latency as poor (<0.01)

  ### Cost Component (default 20% weight)
  - Based on average cost with exponential decay
  - Formula: e^(-cost_units / cost_decay_factor)
  - Lower costs yield higher scores
  - Scales for different cost magnitudes

  ### Quality Component (default 10% weight)
  - Starts with base score 1.0
  - Strong penalty for IR lint errors (default -0.1 per error)
  - Mild penalty for IR lint warnings (default -0.02 per warning)
  - Minimum score of 0.0

  ## Test Scenarios

  **Low success + high latency = low fitness:**

      stats = %FitnessStats{success_count: 30, failure_count: 70,
                            average_latency_ms: 5000.0, ...}
      # Low success rate (0.3) + poor latency = score ~0.15

  **Lint errors strongly penalize fitness:**

      stats = %FitnessStats{success_count: 100, failure_count: 0,
                            ir_lint_error_count: 5, ...}
      # Quality score = 1.0 - (5 * 0.1) = 0.5 (half penalty)

  ## Examples

      stats = %FitnessStats{
        success_count: 95,
        failure_count: 5,
        average_latency_ms: 250.0,
        average_cost_units: 1200.0,
        ir_lint_error_count: 0,
        ir_lint_warning_count: 2,
        sample_count: 100
      }

      score = Fitness.compute_score(stats)
      # => 0.87

      # Component breakdown
      components = Fitness.score_components(stats)
      # => %{
      #   success_rate: 0.95,
      #   performance: 0.78,
      #   cost: 0.89,
      #   quality: 0.96,
      #   weighted_total: 0.87
      # }

      # Effective fitness with confidence
      effective = Fitness.compute_effective_fitness(stats)
      # => %{raw_fitness: 0.87, confidence: 1.0, effective_fitness: 0.87}
  """

  alias Darwinization.FitnessStats

  # Default scoring weights (must sum to 1.0)
  @default_success_rate_weight 0.4
  @default_performance_weight 0.3
  @default_cost_weight 0.2
  @default_quality_weight 0.1

  # Default performance scoring constants
  @default_latency_decay_factor 1000.0
  @default_cost_decay_factor 10000.0

  # Default quality scoring penalties
  @default_error_penalty_per_violation 0.1
  @default_warning_penalty_per_violation 0.02

  # Default confidence calculation
  @default_min_samples 10
  @default_full_confidence_samples 100

  @type score :: float()
  @type score_components :: %{
          success_rate: score(),
          performance: score(),
          cost: score(),
          quality: score(),
          weighted_total: score()
        }
  @type effective_fitness :: %{
          raw_fitness: score(),
          confidence: score(),
          effective_fitness: score()
        }

  @doc """
  Computes overall fitness score for given statistics.

  Returns a value from 0.0 to 1.0, where higher values indicate
  better lineage fitness. Uses configurable weights from application config.

  ## Parameters

  - `stats` - FitnessStats struct with aggregated metrics

  ## Returns

  - `score` - Float from 0.0 to 1.0, clamped to valid range

  ## Examples

      score = Fitness.compute_score(stats)
      # => 0.87
  """
  @spec compute_score(FitnessStats.t()) :: score()
  @doc """
  Computes score.

    iex> Darwinization.Fitness.compute_score(match_1)
    result

    iex> Darwinization.Fitness.compute_score(match_2)
    result

    iex> Darwinization.Fitness.compute_score(match_3)
    result
  """
  def compute_score(%FitnessStats{} = stats) do
    if stats.sample_count == 0 do
      0.0
    else
      config = get_config()
      weights = config.weights

      success_score = compute_success_rate_score(stats)
      performance_score = compute_performance_score(stats)
      cost_score = compute_cost_score(stats)
      quality_score = compute_quality_score(stats)

      # Weighted combination with clamping
      raw_score =
        success_score * weights.success_rate +
          performance_score * weights.performance +
          cost_score * weights.cost +
          quality_score * weights.quality

      # Clamp to valid range [0.0, 1.0]
      clamp(raw_score, 0.0, 1.0)
    end
  end

  @doc """
  Computes detailed score breakdown for analysis.

  Returns individual component scores and weighted total.

  ## Parameters

  - `stats` - FitnessStats struct

  ## Returns

  - `components` - Map with individual and total scores

  ## Examples

      components = Fitness.score_components(stats)
      # => %{
      #   success_rate: 0.95,
      #   performance: 0.78,
      #   cost: 0.89,
      #   quality: 0.96,
      #   weighted_total: 0.87
      # }
  """
  @spec score_components(FitnessStats.t()) :: score_components()
  @doc """
  Executes score components.

    iex> Darwinization.Fitness.score_components(match_1)
    result

    iex> Darwinization.Fitness.score_components(match_2)
    result

    iex> Darwinization.Fitness.score_components(match_3)
    result
  """
  def score_components(%FitnessStats{} = stats) do
    if stats.sample_count == 0 do
      %{
        success_rate: 0.0,
        performance: 0.0,
        cost: 0.0,
        quality: 0.0,
        weighted_total: 0.0
      }
    else
      config = get_config()
      weights = config.weights

      success_score = compute_success_rate_score(stats)
      performance_score = compute_performance_score(stats)
      cost_score = compute_cost_score(stats)
      quality_score = compute_quality_score(stats)

      weighted_total =
        success_score * weights.success_rate +
          performance_score * weights.performance +
          cost_score * weights.cost +
          quality_score * weights.quality

      %{
        success_rate: success_score,
        performance: performance_score,
        cost: cost_score,
        quality: quality_score,
        weighted_total: clamp(weighted_total, 0.0, 1.0)
      }
    end
  end

  @doc """
  Computes success rate score (0.0 to 1.0).

  Formula: success_count / (success_count + failure_count)

  ## Examples

      score = Fitness.compute_success_rate_score(stats)
      # => 0.95
  """
  @spec compute_success_rate_score(FitnessStats.t()) :: score()
  @doc """
  Computes success rate score.

    iex> Darwinization.Fitness.compute_success_rate_score(match_1)
    result

    iex> Darwinization.Fitness.compute_success_rate_score(match_2)
    result

    iex> Darwinization.Fitness.compute_success_rate_score(match_3)
    result
  """
  def compute_success_rate_score(%FitnessStats{} = stats) do
    total_executions = stats.success_count + stats.failure_count

    if total_executions > 0 do
      stats.success_count / total_executions
    else
      0.0
    end
  end

  @doc """
  Computes performance score based on latency (0.0 to 1.0).

  Uses exponential decay: e^(-latency / decay_factor)
  Lower latency yields higher scores. Decay factor is configurable.

  ## Examples

      score = Fitness.compute_performance_score(stats)
      # => 0.78
  """
  @spec compute_performance_score(FitnessStats.t()) :: score()
  @doc """
  Computes performance score.

    iex> Darwinization.Fitness.compute_performance_score(match_1)
    result

    iex> Darwinization.Fitness.compute_performance_score(match_2)
    result

    iex> Darwinization.Fitness.compute_performance_score(match_3)
    result
  """
  def compute_performance_score(%FitnessStats{} = stats) do
    config = get_config()
    decay_factor = config.decay_factors.latency

    cond do
      stats.average_latency_ms <= 0 ->
        1.0

      # Prevent overflow for extremely large latency values
      stats.average_latency_ms > decay_factor * 20 ->
        0.0

      true ->
        clamp(:math.exp(-stats.average_latency_ms / decay_factor), 0.0, 1.0)
    end
  end

  @doc """
  Computes cost efficiency score (0.0 to 1.0).

  Uses exponential decay: e^(-cost / decay_factor)
  Lower costs yield higher scores. Decay factor is configurable.

  ## Examples

      score = Fitness.compute_cost_score(stats)
      # => 0.89
  """
  @spec compute_cost_score(FitnessStats.t()) :: score()
  @doc """
  Computes cost score.

    iex> Darwinization.Fitness.compute_cost_score(match_1)
    result

    iex> Darwinization.Fitness.compute_cost_score(match_2)
    result

    iex> Darwinization.Fitness.compute_cost_score(match_3)
    result
  """
  def compute_cost_score(%FitnessStats{} = stats) do
    config = get_config()
    decay_factor = config.decay_factors.cost

    cond do
      stats.average_cost_units <= 0 ->
        1.0

      # Prevent overflow for extremely large cost values
      stats.average_cost_units > decay_factor * 20 ->
        0.0

      true ->
        clamp(:math.exp(-stats.average_cost_units / decay_factor), 0.0, 1.0)
    end
  end

  @doc """
  Computes epistemic quality score (0.0 to 1.0).

  Starts with 1.0 and applies configurable penalties:
  - IR lint errors: strong penalty (default -0.1 per error)
  - IR lint warnings: mild penalty (default -0.02 per warning)

  Lint errors strongly penalize fitness to ensure code quality.

  ## Examples

      score = Fitness.compute_quality_score(stats)
      # => 0.96

      # With 5 errors: 1.0 - (5 * 0.1) = 0.5
      # With 10 errors: 1.0 - (10 * 0.1) = 0.0 (clamped)
  """
  @spec compute_quality_score(FitnessStats.t()) :: score()
  @doc """
  Computes quality score.

    iex> Darwinization.Fitness.compute_quality_score(match_1)
    result

    iex> Darwinization.Fitness.compute_quality_score(match_2)
    result

    iex> Darwinization.Fitness.compute_quality_score(match_3)
    result
  """
  def compute_quality_score(%FitnessStats{} = stats) do
    config = get_config()
    penalties = config.penalties

    base_score = 1.0
    error_penalty = stats.ir_lint_error_count * penalties.error
    warning_penalty = stats.ir_lint_warning_count * penalties.warning

    # Ensure minimum score of 0.0 (clamped)
    clamp(base_score - error_penalty - warning_penalty, 0.0, 1.0)
  end

  @doc """
  Ranks lineages by fitness score in descending order.

  ## Parameters

  - `lineage_stats_pairs` - List of {lineage, stats} tuples

  ## Returns

  - `ranked_pairs` - Same tuples sorted by fitness score (highest first)

  ## Examples

      pairs = [{lineage1, stats1}, {lineage2, stats2}]
      ranked = Fitness.rank_lineages(pairs)
      # => [{best_lineage, best_stats}, {second_lineage, second_stats}]
  """
  @spec rank_lineages([{any(), FitnessStats.t()}]) :: [{any(), FitnessStats.t()}]
  @doc """
  Executes rank lineages.

    iex> Darwinization.Fitness.rank_lineages(arg_1)
    result

    iex> Darwinization.Fitness.rank_lineages(arg_2)
    result

    iex> Darwinization.Fitness.rank_lineages(arg_3)
    result
  """
  def rank_lineages(lineage_stats_pairs) when is_list(lineage_stats_pairs) do
    lineage_stats_pairs
    |> Enum.map(fn {lineage, stats} ->
      score = compute_score(stats)
      {lineage, stats, score}
    end)
    |> Enum.sort_by(fn {_lineage, _stats, score} -> score end, :desc)
    |> Enum.map(fn {lineage, stats, _score} -> {lineage, stats} end)
  end

  @doc """
  Determines if a lineage has sufficient samples for reliable scoring.

  ## Parameters

  - `stats` - FitnessStats to evaluate
  - `min_samples` - Minimum sample count (default: 10)

  ## Returns

  - `reliable?` - Boolean indicating sufficient sample size

  ## Examples

      Fitness.reliable_score?(stats)
      # => true

      Fitness.reliable_score?(stats, 100)
      # => false
  """
  @spec reliable_score?(FitnessStats.t(), non_neg_integer()) :: boolean()
  def reliable_score?(%FitnessStats{} = stats, min_samples \\ 10) do
    stats.sample_count >= min_samples
  end

  @doc """
  Compares two lineages and returns the fitter one.

  Uses fitness score comparison with tie-breaking by sample count
  (more samples preferred for equal scores).

  ## Parameters

  - `lineage1` - First {lineage, stats} tuple
  - `lineage2` - Second {lineage, stats} tuple

  ## Returns

  - `fitter_lineage` - The {lineage, stats} tuple with higher fitness

  ## Examples

      fitter = Fitness.compare_lineages({lin1, stats1}, {lin2, stats2})
      # => {better_lineage, better_stats}
  """
  @spec compare_lineages({any(), FitnessStats.t()}, {any(), FitnessStats.t()}) :: {any(), FitnessStats.t()}
  def compare_lineages({lineage1, stats1}, {lineage2, stats2}) do
    score1 = compute_score(stats1)
    score2 = compute_score(stats2)

    cond do
      score1 > score2 -> {lineage1, stats1}
      score2 > score1 -> {lineage2, stats2}
      # Tie-breaker: prefer more samples
      stats1.sample_count >= stats2.sample_count -> {lineage1, stats1}
      true -> {lineage2, stats2}
    end
  end

  @doc """
  Computes effective fitness with confidence factor.

  The effective fitness is the raw fitness score multiplied by a confidence
  factor based on sample count. This prevents over-weighting lineages with
  few samples in selection.

  ## Parameters

  - `stats` - FitnessStats struct with aggregated metrics

  ## Returns

  - `%{raw_fitness: float, confidence: float, effective_fitness: float}`

  ## Examples

      result = Fitness.compute_effective_fitness(stats)
      # => %{raw_fitness: 0.87, confidence: 1.0, effective_fitness: 0.87}

      # With few samples (sample_count: 20, full_confidence_samples: 100)
      # => %{raw_fitness: 0.87, confidence: 0.2, effective_fitness: 0.174}
  """
  @spec compute_effective_fitness(FitnessStats.t()) :: effective_fitness()
  @doc """
  Computes effective fitness.

    iex> Darwinization.Fitness.compute_effective_fitness(match_1)
    result

    iex> Darwinization.Fitness.compute_effective_fitness(match_2)
    result

    iex> Darwinization.Fitness.compute_effective_fitness(match_3)
    result
  """
  def compute_effective_fitness(%FitnessStats{} = stats) do
    raw_fitness = compute_score(stats)
    confidence = compute_confidence_factor(stats)

    %{
      raw_fitness: raw_fitness,
      confidence: confidence,
      effective_fitness: raw_fitness * confidence
    }
  end

  @doc """
  Computes confidence factor based on sample count.

  Returns a value from 0.0 to 1.0 representing confidence in the fitness score.
  Reaches full confidence (1.0) when sample count >= full_confidence_samples.

  ## Parameters

  - `stats` - FitnessStats struct with sample_count

  ## Returns

  - `confidence` - Float from 0.0 to 1.0

  ## Examples

      confidence = Fitness.compute_confidence_factor(stats)
      # => 1.0 (when sample_count >= 100)
      # => 0.5 (when sample_count = 50, full_confidence_samples = 100)
  """
  @spec compute_confidence_factor(FitnessStats.t()) :: score()
  @doc """
  Computes confidence factor.

    iex> Darwinization.Fitness.compute_confidence_factor(match_1)
    result

    iex> Darwinization.Fitness.compute_confidence_factor(match_2)
    result

    iex> Darwinization.Fitness.compute_confidence_factor(match_3)
    result
  """
  def compute_confidence_factor(%FitnessStats{} = stats) do
    config = get_config()
    full_confidence_samples = config.confidence.full_confidence_samples

    if full_confidence_samples <= 0 do
      1.0
    else
      clamp(stats.sample_count / full_confidence_samples, 0.0, 1.0)
    end
  end

  @doc """
  Validates scoring configuration and constants.

  Ensures weights sum to 1.0 and penalties are reasonable.

  ## Returns

  - `:ok` - Configuration valid
  - `{:error, reason}` - Configuration issue

  ## Examples

      :ok = Fitness.validate_config()
  """
  @spec validate_config() :: :ok | {:error, term()}
  def validate_config do
    config = get_config()
    weights = config.weights
    total_weight = weights.success_rate + weights.performance + weights.cost + weights.quality

    # Allow small floating point precision differences (epsilon comparison)
    if abs(total_weight - 1.0) < 0.0001 do
      :ok
    else
      {:error, {:invalid_weight_sum, total_weight}}
    end
  end

  @doc """
  Returns current scoring configuration.

  Reads from application config at `:prismatic, Prismatic.Darwin.Fitness`,
  falling back to defaults if not configured.

  ## Examples

      config = Fitness.get_config()
      # => %{
      #   weights: %{success_rate: 0.4, performance: 0.3, cost: 0.2, quality: 0.1},
      #   decay_factors: %{latency: 1000.0, cost: 10000.0},
      #   penalties: %{error: 0.1, warning: 0.02},
      #   confidence: %{min_samples: 10, full_confidence_samples: 100}
      # }
  """
  @spec get_config() :: map()
  def get_config do
    app_config = Application.get_env(:prismatic, Prismatic.Darwin.Fitness, [])

    %{
      weights: Map.merge(default_weights(), get_in(app_config, [:weights]) || %{}),
      decay_factors: Map.merge(default_decay_factors(), get_in(app_config, [:decay_factors]) || %{}),
      penalties: Map.merge(default_penalties(), get_in(app_config, [:penalties]) || %{}),
      confidence: Map.merge(default_confidence(), get_in(app_config, [:confidence]) || %{})
    }
  end

  @doc """
  Normalizes a value to the range [0.0, 1.0].

  ## Parameters

  - `value` - Value to normalize
  - `max_value` - Maximum expected value (maps to 1.0)

  ## Returns

  - `normalized` - Float from 0.0 to 1.0

  ## Examples

      normalize(500, 1000)
      # => 0.5
  """
  @spec normalize(number(), number()) :: score()
  @doc """
  Executes normalize.

    iex> Darwinization.Fitness.normalize(arg_1, arg_1)
    result

    iex> Darwinization.Fitness.normalize(arg_2, arg_2)
    result

    iex> Darwinization.Fitness.normalize(arg_3, arg_3)
    result
  """
  def normalize(value, max_value) when is_number(value) and is_number(max_value) do
    cond do
      max_value <= 0 -> 0.0
      value <= 0 -> 0.0
      value >= max_value -> 1.0
      true -> value / max_value
    end
  end

  @doc """
  Normalizes latency to a score (lower is better).

  ## Parameters

  - `latency_ms` - Latency in milliseconds
  - `max_latency_ms` - Maximum expected latency (maps to 0.0)

  ## Returns

  - `score` - Float from 0.0 to 1.0

  ## Examples

      normalize_latency(100, 1000)
      # => 0.9
  """
  @spec normalize_latency(number(), number()) :: score()
  @doc """
  Executes normalize latency.

    iex> Darwinization.Fitness.normalize_latency(arg_1, arg_1)
    result

    iex> Darwinization.Fitness.normalize_latency(arg_2, arg_2)
    result

    iex> Darwinization.Fitness.normalize_latency(arg_3, arg_3)
    result
  """
  def normalize_latency(latency_ms, max_latency_ms) when is_number(latency_ms) do
    1.0 - normalize(latency_ms, max_latency_ms)
  end

  @doc """
  Normalizes cost to a score (lower is better).

  ## Parameters

  - `cost` - Cost value
  - `max_cost` - Maximum expected cost (maps to 0.0)

  ## Returns

  - `score` - Float from 0.0 to 1.0

  ## Examples

      normalize_cost(1000, 10000)
      # => 0.9
  """
  @spec normalize_cost(number(), number()) :: score()
  @doc """
  Executes normalize cost.

    iex> Darwinization.Fitness.normalize_cost(arg_1, arg_1)
    result

    iex> Darwinization.Fitness.normalize_cost(arg_2, arg_2)
    result

    iex> Darwinization.Fitness.normalize_cost(arg_3, arg_3)
    result
  """
  def normalize_cost(cost, max_cost) when is_number(cost) do
    1.0 - normalize(cost, max_cost)
  end

  # Private helper functions

  @spec default_weights() :: map()
  defp default_weights do
    %{
      success_rate: @default_success_rate_weight,
      performance: @default_performance_weight,
      cost: @default_cost_weight,
      quality: @default_quality_weight
    }
  end

  @spec default_decay_factors() :: map()
  defp default_decay_factors do
    %{
      latency: @default_latency_decay_factor,
      cost: @default_cost_decay_factor
    }
  end

  @spec default_penalties() :: map()
  defp default_penalties do
    %{
      error: @default_error_penalty_per_violation,
      warning: @default_warning_penalty_per_violation
    }
  end

  @spec default_confidence() :: map()
  defp default_confidence do
    %{
      min_samples: @default_min_samples,
      full_confidence_samples: @default_full_confidence_samples
    }
  end

  @spec clamp(number(), number(), number()) :: float()
  defp clamp(value, min_val, max_val) when is_number(value) do
    value
    |> max(min_val)
    |> min(max_val)
    |> to_float()
  end

  @spec to_float(number()) :: float()
  defp to_float(value) when is_integer(value), do: value / 1
  defp to_float(value) when is_float(value), do: value
end
