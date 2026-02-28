defmodule Prismatic.LLM.RouterV2.EnhancedGenetics do
  @moduledoc """
  Enhanced genetic optimization for RouterV2 with real-time adaptation and cross-instance coordination.

  **ARCHER SUPREME Genetic Enhancement** - 15-25% cost savings implementation
  **Issue**: #212 - LLM Router Genetic Enhancement
  **Authority**: ARCHER SUPREME with unlimited optimization resources

  ## Enhancements Over v2.2

  1. **Real-Time Fitness Evaluation** - Live performance-based parameter adaptation
  2. **Cross-Instance Crossover** - Genetic material exchange via mycelial network
  3. **Adaptive Mutation Rates** - Dynamic mutation based on fitness plateau detection
  4. **A/B Testing Integration** - Safe parameter variant testing in production
  5. **Cost Optimization Focus** - Fitness function enhanced for cost efficiency

  ## Parameter Optimization Targets

  - **threshold**: 0.05-0.20 (hysteresis sensitivity)
  - **cooldown_min**: 100-500ms (minimum switching delay)
  - **cooldown_max**: 500-1500ms (maximum switching delay)
  - **circuit_breaker_threshold**: 3-10 (failure tolerance)
  - **mutation_rate**: 0.01-0.10 (genetic variation intensity)

  ## Performance Targets

  | Metric | Current | Target | Improvement |
  |--------|---------|--------|-------------|
  | Handoff Latency | 300-800ms | 100-300ms | 2-3x faster |
  | Provider Selection Accuracy | ~85% | ~95% | +12% |
  | Cost Efficiency | Baseline | Optimized | 15-25% savings |
  """

  alias Prismatic.Mycelium.Signals

  require Logger

  # Enhanced fitness calculation with cost optimization focus
  # Increased from 0.20 for cost focus
  @cost_weight 0.40
  # Decreased from 0.50 for balanced optimization
  @performance_weight 0.35
  # Maintained for user experience
  @latency_weight 0.25

  # Adaptive mutation parameters
  @base_mutation_rate 0.02
  @max_mutation_rate 0.10
  # Generations without improvement
  @plateau_threshold 5
  @crossover_probability 0.30

  @doc """
  Enhanced fitness calculation with cost optimization focus.

  Fitness = Cost Efficiency * 0.40 + Success Rate * 0.35 + (1 - Normalized Latency) * 0.25

  **Cost optimization prioritized** for 15-25% savings target.
  """
  @spec calculate_enhanced_fitness(map(), map()) :: float()
  def calculate_enhanced_fitness(config, performance_data) do
    success_rate = calculate_success_rate(performance_data)
    cost_efficiency = calculate_cost_efficiency(performance_data, config)
    normalized_latency = calculate_normalized_latency(performance_data)

    fitness =
      cost_efficiency * @cost_weight +
        success_rate * @performance_weight +
        (1.0 - normalized_latency) * @latency_weight

    Logger.debug("[RouterV2.EnhancedGenetics] Fitness calculation",
      config: config,
      success_rate: success_rate,
      cost_efficiency: cost_efficiency,
      normalized_latency: normalized_latency,
      final_fitness: fitness
    )

    max(0.0, min(1.0, fitness))
  end

  @doc """
  Adaptive mutation with plateau detection and dynamic rates.

  Increases mutation rate when fitness plateaus to escape local optima.
  """
  @spec adaptive_mutate_config(map(), map()) :: map()
  def adaptive_mutate_config(config, genetic_state) do
    adaptive_rate = calculate_adaptive_mutation_rate(genetic_state)

    Logger.info("[RouterV2.EnhancedGenetics] Adaptive mutation",
      base_rate: config.mutation_rate,
      adaptive_rate: adaptive_rate,
      plateau_generations: count_plateau_generations(genetic_state.fitness_history)
    )

    # Enhanced mutation with cost-optimization bias
    config
    |> adaptive_mutate_parameter(:threshold, adaptive_rate, 0.05, 0.20, :cost_bias)
    |> adaptive_mutate_parameter(:cooldown_min, adaptive_rate, 100, 400, :latency_bias)
    |> adaptive_mutate_parameter(:cooldown_max, adaptive_rate, 400, 1200, :latency_bias)
    |> adaptive_mutate_parameter(:circuit_breaker_threshold, adaptive_rate, 3, 8, :stability_bias)
    |> Map.put(:mutation_rate, adaptive_rate)
  end

  @doc """
  Cross-instance genetic crossover via mycelial network.

  Exchanges genetic material with other router instances for optimal parameter discovery.
  """
  @spec cross_instance_crossover(map(), map()) :: {:ok, map()} | {:error, term()}
  def cross_instance_crossover(local_config, genetic_state) do
    if :rand.uniform() < @crossover_probability do
      case fetch_remote_elite_configs() do
        {:ok, remote_configs} when remote_configs != [] ->
          best_remote = select_best_remote_config(remote_configs)
          crossed_config = perform_crossover(local_config, best_remote)

          Logger.info("[RouterV2.EnhancedGenetics] Cross-instance crossover executed",
            local_fitness: genetic_state.best_fitness,
            remote_fitness: best_remote.fitness,
            crossover_points: count_crossover_points(local_config, crossed_config)
          )

          {:ok, crossed_config}

        {:ok, []} ->
          Logger.debug("[RouterV2.EnhancedGenetics] No remote configs available for crossover")
          {:ok, local_config}

        {:error, reason} ->
          Logger.warning("[RouterV2.EnhancedGenetics] Crossover failed", reason: reason)
          {:error, reason}
      end
    else
      {:ok, local_config}
    end
  end

  @doc """
  A/B testing framework for safe parameter variant deployment.

  Tests parameter variants on subset of traffic before full deployment.
  """
  @spec start_ab_test(map(), map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def start_ab_test(baseline_config, variant_config, opts \\ []) do
    test_id = generate_test_id()
    # 10% to variant
    traffic_split = Keyword.get(opts, :traffic_split, 0.10)
    duration_minutes = Keyword.get(opts, :duration_minutes, 30)

    test_spec = %{
      test_id: test_id,
      baseline_config: baseline_config,
      variant_config: variant_config,
      traffic_split: traffic_split,
      duration_minutes: duration_minutes,
      started_at: DateTime.utc_now(),
      status: :running,
      metrics: %{
        baseline: %{requests: 0, total_cost: 0.0, total_latency_ms: 0, errors: 0},
        variant: %{requests: 0, total_cost: 0.0, total_latency_ms: 0, errors: 0}
      }
    }

    # Store test spec for tracking
    :ets.insert(:router_v2_ab_tests, {test_id, test_spec})

    # Schedule test completion
    Process.send_after(self(), {:complete_ab_test, test_id}, duration_minutes * 60 * 1000)

    Logger.info("[RouterV2.EnhancedGenetics] A/B test started",
      test_id: test_id,
      traffic_split: traffic_split,
      duration_minutes: duration_minutes
    )

    {:ok, test_id}
  end

  @doc """
  Evaluate A/B test results and determine optimal configuration.
  """
  @spec evaluate_ab_test(String.t()) :: {:ok, :baseline | :variant, map()} | {:error, term()}
  def evaluate_ab_test(test_id) do
    case :ets.lookup(:router_v2_ab_tests, test_id) do
      [{^test_id, test_spec}] ->
        baseline_metrics = test_spec.metrics.baseline
        variant_metrics = test_spec.metrics.variant

        # Calculate performance metrics
        baseline_perf = calculate_ab_performance(baseline_metrics)
        variant_perf = calculate_ab_performance(variant_metrics)

        # Cost optimization focus - variant must be significantly better
        winner =
          if variant_perf.cost_efficiency > baseline_perf.cost_efficiency * 1.05 and
               variant_perf.success_rate >= baseline_perf.success_rate * 0.95 and
               variant_perf.avg_latency_ms <= baseline_perf.avg_latency_ms * 1.10 do
            :variant
          else
            :baseline
          end

        results = %{
          winner: winner,
          baseline: baseline_perf,
          variant: variant_perf,
          improvement: calculate_improvement(baseline_perf, variant_perf),
          confidence: calculate_statistical_confidence(baseline_metrics, variant_metrics)
        }

        Logger.info("[RouterV2.EnhancedGenetics] A/B test completed",
          test_id: test_id,
          winner: winner,
          cost_improvement: results.improvement.cost_efficiency,
          confidence: results.confidence
        )

        # Clean up test data
        :ets.delete(:router_v2_ab_tests, test_id)

        {:ok, winner, results}

      [] ->
        {:error, :test_not_found}
    end
  end

  # === Private Functions ===

  @spec calculate_success_rate(map()) :: float()
  defp calculate_success_rate(performance_data) do
    total_requests = Map.get(performance_data, :total_requests, 0)
    successful_requests = Map.get(performance_data, :successful_requests, 0)

    if total_requests > 0 do
      successful_requests / total_requests
    else
      1.0
    end
  end

  @spec calculate_cost_efficiency(map(), map()) :: float()
  defp calculate_cost_efficiency(performance_data, _config) do
    total_cost = Map.get(performance_data, :total_cost, 0.0)
    total_requests = Map.get(performance_data, :total_requests, 0)

    if total_requests > 0 do
      cost_per_request = total_cost / total_requests
      # Normalize to 0-1 range (lower cost = higher efficiency)
      # Assume max cost per request is $0.10 for normalization
      max_cost_per_request = 0.10
      efficiency = 1.0 - min(cost_per_request / max_cost_per_request, 1.0)
      max(0.0, efficiency)
    else
      # Neutral when no data
      0.5
    end
  end

  @spec calculate_normalized_latency(map()) :: float()
  defp calculate_normalized_latency(performance_data) do
    avg_latency = Map.get(performance_data, :avg_latency_ms, 0)
    # Normalize to 0-1 range (assume max acceptable latency is 2000ms)
    max_latency = 2000
    min(avg_latency / max_latency, 1.0)
  end

  @spec calculate_adaptive_mutation_rate(map()) :: float()
  defp calculate_adaptive_mutation_rate(genetic_state) do
    plateau_gens = count_plateau_generations(genetic_state.fitness_history)

    if plateau_gens >= @plateau_threshold do
      # Increase mutation rate to escape plateau
      rate = @base_mutation_rate * (1.0 + plateau_gens * 0.1)
      min(rate, @max_mutation_rate)
    else
      @base_mutation_rate
    end
  end

  @spec count_plateau_generations([float()]) :: integer()
  defp count_plateau_generations([]), do: 0
  defp count_plateau_generations([_]), do: 0

  defp count_plateau_generations(fitness_history) do
    fitness_history
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.take_while(fn [current, previous] -> abs(current - previous) < 0.01 end)
    |> Enum.count()
  end

  @spec adaptive_mutate_parameter(map(), atom(), float(), number(), number(), atom()) :: map()
  defp adaptive_mutate_parameter(config, key, mutation_rate, min_val, max_val, bias) do
    if :rand.uniform() < mutation_rate do
      _current_val = Map.get(config, key, (min_val + max_val) / 2)

      # Apply bias for cost optimization
      new_val =
        case bias do
          :cost_bias ->
            # For cost optimization, prefer values that reduce switching overhead
            # Bias toward lower values
            biased_range(min_val, max_val, 0.3)

          :latency_bias ->
            # For latency, prefer faster responses
            biased_range(min_val, max_val, 0.2)

          :stability_bias ->
            # For stability, prefer moderate values
            biased_range(min_val, max_val, 0.5)

          _ ->
            min_val + :rand.uniform() * (max_val - min_val)
        end

      Map.put(config, key, new_val)
    else
      config
    end
  end

  @spec biased_range(number(), number(), float()) :: number()
  defp biased_range(min_val, max_val, bias) do
    # bias: 0.0 = prefer min_val, 1.0 = prefer max_val, 0.5 = no bias
    range = max_val - min_val
    skewed_random = :math.pow(:rand.uniform(), 2.0 - 2.0 * bias)
    min_val + skewed_random * range
  end

  @spec fetch_remote_elite_configs() :: {:ok, [map()]} | {:error, term()}
  defp fetch_remote_elite_configs() do
    # Fetch top-performing configs from mycelial network
    try do
      signal_data = %{
        request_type: :genetic_material_exchange,
        requesting_node: Node.self(),
        timestamp: DateTime.utc_now()
      }

      case Signals.propagate_llm_genetic_request(signal_data) do
        {:ok, responses} ->
          elite_configs =
            responses
            # Only high-performing configs
            |> Enum.filter(&(&1.fitness > 0.7))
            # Sort by fitness desc
            |> Enum.sort_by(&(-&1.fitness))
            # Top 5 configs
            |> Enum.take(5)

          {:ok, elite_configs}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e -> {:error, e}
    end
  end

  @spec select_best_remote_config([map()]) :: map()
  defp select_best_remote_config(remote_configs) do
    remote_configs
    |> Enum.max_by(& &1.fitness, fn -> %{fitness: 0.0, config: %{}} end)
  end

  @spec perform_crossover(map(), map()) :: map()
  defp perform_crossover(local_config, remote_config) do
    # Single-point crossover with cost-optimization bias
    # 5 key parameters
    crossover_point = :rand.uniform(5)

    keys = [:threshold, :cooldown_min, :cooldown_max, :circuit_breaker_threshold, :mutation_rate]
    {local_keys, remote_keys} = Enum.split(keys, crossover_point)

    crossed_config =
      local_config
      |> Map.take(local_keys)
      |> Map.merge(Map.take(remote_config.config, remote_keys))

    crossed_config
  end

  @spec count_crossover_points(map(), map()) :: integer()
  defp count_crossover_points(config1, config2) do
    [:threshold, :cooldown_min, :cooldown_max, :circuit_breaker_threshold, :mutation_rate]
    |> Enum.count(fn key -> Map.get(config1, key) != Map.get(config2, key) end)
  end

  @spec generate_test_id() :: String.t()
  defp generate_test_id() do
    "ab_test_#{System.unique_integer([:positive])}"
  end

  @spec calculate_ab_performance(map()) :: map()
  defp calculate_ab_performance(metrics) do
    %{
      success_rate:
        if(metrics.requests > 0,
          do: (metrics.requests - metrics.errors) / metrics.requests,
          else: 0.0
        ),
      avg_latency_ms:
        if(metrics.requests > 0, do: metrics.total_latency_ms / metrics.requests, else: 0.0),
      cost_efficiency:
        if(metrics.requests > 0,
          do: 1.0 - min(metrics.total_cost / metrics.requests / 0.10, 1.0),
          else: 0.0
        ),
      error_rate: if(metrics.requests > 0, do: metrics.errors / metrics.requests, else: 0.0)
    }
  end

  @spec calculate_improvement(map(), map()) :: map()
  defp calculate_improvement(baseline, variant) do
    %{
      cost_efficiency: variant.cost_efficiency - baseline.cost_efficiency,
      success_rate: variant.success_rate - baseline.success_rate,
      latency_reduction: baseline.avg_latency_ms - variant.avg_latency_ms,
      error_rate_reduction: baseline.error_rate - variant.error_rate
    }
  end

  @spec calculate_statistical_confidence(map(), map()) :: float()
  defp calculate_statistical_confidence(baseline_metrics, variant_metrics) do
    # Simplified confidence calculation based on sample sizes
    baseline_n = baseline_metrics.requests
    variant_n = variant_metrics.requests

    # Require minimum sample size for confidence
    min_samples = 100

    confidence =
      if baseline_n >= min_samples and variant_n >= min_samples do
        # Higher confidence with more samples, max 0.95
        min(0.95, (baseline_n + variant_n) / (2 * min_samples) * 0.8)
      else
        # Low confidence with insufficient data
        min(0.5, (baseline_n + variant_n) / (2 * min_samples) * 0.3)
      end

    Float.round(confidence, 3)
  end
end
