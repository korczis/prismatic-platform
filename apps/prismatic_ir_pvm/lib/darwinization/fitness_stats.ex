defmodule Darwinization.FitnessStats do
  @moduledoc """
  Aggregated fitness statistics for lineages.

  Tracks performance metrics, success rates, and quality indicators
  for lineage fitness evaluation and selection.

  ## Metrics Tracked

  ### Performance Metrics
  - `success_count`, `failure_count` - Basic success/failure tracking
  - `average_latency_ms`, `p95_latency_ms` - Latency distribution
  - `average_cost_units` - Resource consumption (tokens, API calls)

  ### Quality Metrics
  - `ir_lint_error_count`, `ir_lint_warning_count` - IR quality indicators
  - `epistemic_quality_score` - Derived quality assessment

  ### Derived Metrics
  - `fitness_score` - Overall fitness (0.0 to 1.0, higher is better)
  - `sample_count` - Total samples contributing to stats
  - `last_updated` - Timestamp of last update

  ## Fitness Scoring

  The fitness score is computed using weighted factors:

  - **Success Rate** (40% weight): success_count / (success_count + failure_count)
  - **Performance** (30% weight): Inverse of normalized latency
  - **Cost Efficiency** (20% weight): Inverse of normalized cost
  - **Epistemic Quality** (10% weight): Derived from IR lint results

  Penalties apply for IR lint errors (strong) and warnings (mild).

  ## Examples

      stats = %FitnessStats{
        success_count: 95,
        failure_count: 5,
        average_latency_ms: 250.0,
        p95_latency_ms: 400.0,
        average_cost_units: 1200.0,
        ir_lint_error_count: 0,
        ir_lint_warning_count: 2,
        sample_count: 100,
        fitness_score: 0.87,
        last_updated: DateTime.utc_now()
      }
  """

  @enforce_keys [:sample_count, :last_updated]
  defstruct [
    # Success/failure tracking
    success_count: 0,
    failure_count: 0,

    # Performance metrics
    average_latency_ms: 0.0,
    p95_latency_ms: 0.0,
    min_latency_ms: nil,
    max_latency_ms: nil,

    # Cost metrics
    average_cost_units: 0.0,
    total_cost_units: 0.0,

    # Quality metrics
    ir_lint_error_count: 0,
    ir_lint_warning_count: 0,
    epistemic_quality_score: 0.0,

    # Derived metrics
    fitness_score: 0.0,
    sample_count: 0,
    last_updated: nil,

    # Additional metadata
    metadata: %{}
  ]

  @type t :: %__MODULE__{
    success_count: non_neg_integer(),
    failure_count: non_neg_integer(),
    average_latency_ms: float(),
    p95_latency_ms: float(),
    min_latency_ms: float() | nil,
    max_latency_ms: float() | nil,
    average_cost_units: float(),
    total_cost_units: float(),
    ir_lint_error_count: non_neg_integer(),
    ir_lint_warning_count: non_neg_integer(),
    epistemic_quality_score: float(),
    fitness_score: float(),
    sample_count: non_neg_integer(),
    last_updated: DateTime.t(),
    metadata: map()
  }

  @doc """
  Creates empty fitness stats.

  ## Examples

      stats = FitnessStats.empty()
      # => %FitnessStats{sample_count: 0, fitness_score: 0.0, ...}
  """
  @spec empty() :: t()
  def empty do
    %__MODULE__{
      sample_count: 0,
      last_updated: DateTime.utc_now(),
      metadata: %{}
    }
  end

  @doc """
  Updates fitness stats with a new sample.

  Recalculates all metrics including the derived fitness score.

  ## Parameters

  - `stats` - Current fitness stats
  - `sample` - New FitnessSample to incorporate

  ## Returns

  - `{:ok, updated_stats}` - Successfully updated
  - `{:error, reason}` - Invalid sample

  ## Examples

      {:ok, updated} = FitnessStats.update_with_sample(stats, sample)
  """
  @spec update_with_sample(t(), Darwinization.FitnessSample.t()) :: {:ok, t()} | {:error, term()}
  @doc """
  Updates with sample.

    iex> Darwinization.FitnessStats.update_with_sample(match_1, match_1)
    {:ok, updated}

    iex> Darwinization.FitnessStats.update_with_sample(match_2, match_2)
    {:ok, updated}

    iex> Darwinization.FitnessStats.update_with_sample(match_3, match_3)
    {:ok, updated}
  """
  def update_with_sample(%__MODULE__{} = stats, %Darwinization.FitnessSample{} = sample) do
    updated_stats = stats
    |> update_success_failure_counts(sample)
    |> update_latency_metrics(sample)
    |> update_cost_metrics(sample)
    |> update_quality_metrics(sample)
    |> increment_sample_count()
    |> update_timestamp()
    |> recalculate_fitness_score()

    {:ok, updated_stats}
  end

  @doc """
  Computes fitness score from current stats.

  Uses weighted scoring model:
  - Success rate: 40%
  - Performance (latency): 30%
  - Cost efficiency: 20%
  - Epistemic quality: 10%

  ## Examples

      score = FitnessStats.compute_fitness_score(stats)
      # => 0.87
  """
  @spec compute_fitness_score(t()) :: float()
  @doc """
  Computes fitness score.

    iex> Darwinization.FitnessStats.compute_fitness_score(match_1)
    result

    iex> Darwinization.FitnessStats.compute_fitness_score(match_2)
    result

    iex> Darwinization.FitnessStats.compute_fitness_score(match_3)
    result
  """
  def compute_fitness_score(%__MODULE__{} = stats) do
    if stats.sample_count == 0 do
      0.0
    else
      success_rate_score = compute_success_rate_score(stats)
      performance_score = compute_performance_score(stats)
      cost_score = compute_cost_score(stats)
      quality_score = compute_quality_score(stats)

      # Weighted average
      (success_rate_score * 0.4) +
      (performance_score * 0.3) +
      (cost_score * 0.2) +
      (quality_score * 0.1)
    end
  end

  @doc """
  Returns success rate as percentage.

  ## Examples

      rate = FitnessStats.success_rate(stats)
      # => 0.95
  """
  @spec success_rate(t()) :: float()
  @doc """
  Executes success rate.

    iex> Darwinization.FitnessStats.success_rate(match_1)
    result

    iex> Darwinization.FitnessStats.success_rate(match_2)
    result

    iex> Darwinization.FitnessStats.success_rate(match_3)
    result
  """
  def success_rate(%__MODULE__{} = stats) do
    total = stats.success_count + stats.failure_count
    if total > 0 do
      stats.success_count / total
    else
      0.0
    end
  end

  @doc """
  Returns failure rate as percentage.

  ## Examples

      rate = FitnessStats.failure_rate(stats)
      # => 0.05
  """
  @spec failure_rate(t()) :: float()
  @doc """
  Executes failure rate.

    iex> Darwinization.FitnessStats.failure_rate(match_1)
    result

    iex> Darwinization.FitnessStats.failure_rate(match_2)
    result

    iex> Darwinization.FitnessStats.failure_rate(match_3)
    result
  """
  def failure_rate(%__MODULE__{} = stats) do
    1.0 - success_rate(stats)
  end

  @doc """
  Checks if stats have sufficient samples for reliable fitness scoring.

  ## Parameters

  - `stats` - Fitness stats to check
  - `min_samples` - Minimum required samples (default: 10)

  ## Examples

      FitnessStats.sufficient_samples?(stats)
      # => true

      FitnessStats.sufficient_samples?(stats, 100)
      # => false
  """
  @spec sufficient_samples?(t(), non_neg_integer()) :: boolean()
  def sufficient_samples?(%__MODULE__{} = stats, min_samples \\ 10) do
    stats.sample_count >= min_samples
  end

  # Private helper functions

  defp update_success_failure_counts(stats, %{success?: true}) do
    %{stats | success_count: stats.success_count + 1}
  end
  defp update_success_failure_counts(stats, %{success?: false}) do
    %{stats | failure_count: stats.failure_count + 1}
  end

  defp update_latency_metrics(stats, %{latency_ms: latency}) when is_number(latency) do
    # Update average using exponential moving average
    alpha = 0.1  # Smoothing factor
    new_avg = if stats.sample_count == 0 do
      latency
    else
      stats.average_latency_ms * (1 - alpha) + latency * alpha
    end

    # Update min/max
    new_min = case stats.min_latency_ms do
      nil -> latency
      current -> min(current, latency)
    end

    new_max = case stats.max_latency_ms do
      nil -> latency
      current -> max(current, latency)
    end

    # Estimate P95 (simplified approximation)
    new_p95 = if stats.sample_count == 0 do
      latency
    else
      # Simple approximation: use exponential moving average with more weight on high values
      max(stats.p95_latency_ms * 0.95 + latency * 0.05, new_avg * 1.2)
    end

    %{stats |
      average_latency_ms: new_avg,
      p95_latency_ms: new_p95,
      min_latency_ms: new_min,
      max_latency_ms: new_max
    }
  end
  defp update_latency_metrics(stats, _sample), do: stats

  defp update_cost_metrics(stats, %{cost_units: cost}) when is_number(cost) do
    # Update average cost using exponential moving average
    alpha = 0.1
    new_avg = if stats.sample_count == 0 do
      cost
    else
      stats.average_cost_units * (1 - alpha) + cost * alpha
    end

    %{stats |
      average_cost_units: new_avg,
      total_cost_units: stats.total_cost_units + cost
    }
  end
  defp update_cost_metrics(stats, _sample), do: stats

  defp update_quality_metrics(stats, sample) do
    ir_errors = Map.get(sample, :ir_lint_errors, 0)
    ir_warnings = Map.get(sample, :ir_lint_warnings, 0)

    %{stats |
      ir_lint_error_count: stats.ir_lint_error_count + ir_errors,
      ir_lint_warning_count: stats.ir_lint_warning_count + ir_warnings
    }
  end

  defp increment_sample_count(stats) do
    %{stats | sample_count: stats.sample_count + 1}
  end

  defp update_timestamp(stats) do
    %{stats | last_updated: DateTime.utc_now()}
  end

  defp recalculate_fitness_score(stats) do
    new_score = compute_fitness_score(stats)
    %{stats | fitness_score: new_score}
  end

  # Fitness score component calculations

  defp compute_success_rate_score(stats) do
    success_rate(stats)
  end

  defp compute_performance_score(stats) do
    # Normalize latency to 0-1 score (lower latency = higher score)
    # Using exponential decay: score = e^(-latency/1000)
    if stats.average_latency_ms > 0 do
      :math.exp(-stats.average_latency_ms / 1000.0)
    else
      1.0
    end
  end

  defp compute_cost_score(stats) do
    # Normalize cost to 0-1 score (lower cost = higher score)
    # Using exponential decay: score = e^(-cost/10000)
    if stats.average_cost_units > 0 do
      :math.exp(-stats.average_cost_units / 10000.0)
    else
      1.0
    end
  end

  defp compute_quality_score(stats) do
    # Start with base score of 1.0, apply penalties
    base_score = 1.0

    # Strong penalty for errors (-0.1 per error)
    error_penalty = stats.ir_lint_error_count * 0.1

    # Mild penalty for warnings (-0.02 per warning)
    warning_penalty = stats.ir_lint_warning_count * 0.02

    # Ensure score doesn't go below 0
    max(0.0, base_score - error_penalty - warning_penalty)
  end
end
