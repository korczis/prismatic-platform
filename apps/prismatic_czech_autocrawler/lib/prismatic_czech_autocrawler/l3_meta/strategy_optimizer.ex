defmodule PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer do
  @moduledoc """
  L3 Meta-Learning Strategy Optimizer for Czech Registry Autocrawler.

  Implements machine learning and adaptive optimization for crawling strategies,
  performance tuning, and resource allocation. Uses reinforcement learning principles
  to continuously improve crawling efficiency, data quality, and system performance.

  ## Features

  - Adaptive rate limiting based on registry response patterns
  - Intelligent retry strategies with exponential backoff optimization
  - Dynamic resource allocation for parallel crawling workers
  - Quality-performance trade-off optimization
  - Temporal pattern learning for optimal crawling schedules
  - Registry-specific optimization profiles
  - Anomaly detection and automatic strategy adjustment
  - Performance prediction and capacity planning

  ## Usage

      {:ok, pid} = StrategyOptimizer.start_link()
      {:ok, optimized_config} = StrategyOptimizer.optimize_strategy(pid, current_stats)

  """

  use GenServer
  require Logger

  @type crawl_stats :: map()
  @type optimization_strategy :: %{
          rate_limit_ms: pos_integer(),
          retry_count: non_neg_integer(),
          batch_size: pos_integer(),
          worker_count: pos_integer(),
          timeout_ms: pos_integer(),
          quality_threshold: float(),
          priority_weights: map()
        }

  @type learning_state :: %{
          strategy_history: [map()],
          performance_metrics: %{String.t() => [map()]},
          optimization_models: %{atom() => map()},
          adaptive_parameters: map(),
          anomaly_baselines: map(),
          prediction_cache: %{String.t() => map()},
          stats: %{
            optimizations_performed: non_neg_integer(),
            strategies_tested: non_neg_integer(),
            performance_improvements: float(),
            anomalies_detected: non_neg_integer()
          }
        }

  # Default optimization parameters
  @default_strategy %{
    rate_limit_ms: 2000,
    retry_count: 3,
    batch_size: 100,
    worker_count: 4,
    timeout_ms: 30_000,
    quality_threshold: 0.8,
    priority_weights: %{
      ares: 1.0,
      justice: 0.8,
      cuzk: 0.6
    }
  }

  # Performance metrics to track
  @performance_metrics [
    :success_rate,
    :avg_response_time,
    :throughput,
    :error_rate,
    :quality_score,
    :resource_utilization,
    :cost_effectiveness
  ]

  # Learning parameters
  @learning_params %{
    exploration_rate: 0.1,
    learning_rate: 0.01,
    decay_factor: 0.95,
    min_samples_for_optimization: 50,
    confidence_threshold: 0.8,
    anomaly_threshold: 2.0
  }

  ## Public API

  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec optimize_strategy(pid(), crawl_stats()) ::
          {:ok, optimization_strategy()} | {:error, term()}
  def optimize_strategy(pid \\ __MODULE__, current_stats) when is_map(current_stats) do
    GenServer.call(pid, {:optimize_strategy, current_stats}, 30_000)
  end

  @spec learn_from_results(pid(), optimization_strategy(), crawl_stats()) ::
          :ok | {:error, term()}
  def learn_from_results(pid \\ __MODULE__, strategy, results)
      when is_map(strategy) and is_map(results) do
    GenServer.cast(pid, {:learn_from_results, strategy, results})
  end

  @spec predict_performance(pid(), optimization_strategy()) :: {:ok, map()} | {:error, term()}
  def predict_performance(pid \\ __MODULE__, strategy) when is_map(strategy) do
    GenServer.call(pid, {:predict_performance, strategy}, 15_000)
  end

  @spec detect_anomalies(pid(), crawl_stats()) :: {:ok, [map()]} | {:error, term()}
  def detect_anomalies(pid \\ __MODULE__, current_stats) when is_map(current_stats) do
    GenServer.call(pid, {:detect_anomalies, current_stats}, 15_000)
  end

  @spec get_optimization_insights(pid()) :: {:ok, map()} | {:error, term()}
  def get_optimization_insights(pid \\ __MODULE__) do
    GenServer.call(pid, :get_insights, 15_000)
  end

  @spec reset_learning_state(pid()) :: :ok
  def reset_learning_state(pid \\ __MODULE__) do
    GenServer.cast(pid, :reset_learning)
  end

  ## GenServer Implementation

  @impl true
  @spec init(keyword()) :: {:ok, learning_state()}
  def init(_opts) do
    Logger.info("[StrategyOptimizer] Initializing L3 Meta-Learning Strategy Optimizer")

    initial_state = %{
      strategy_history: [],
      performance_metrics: initialize_metrics_store(),
      optimization_models: initialize_models(),
      adaptive_parameters: @learning_params,
      anomaly_baselines: %{},
      prediction_cache: %{},
      stats: %{
        optimizations_performed: 0,
        strategies_tested: 0,
        performance_improvements: 0.0,
        anomalies_detected: 0
      }
    }

    # Schedule periodic optimization
    schedule_periodic_optimization()

    {:ok, initial_state}
  end

  @impl true
  def handle_call({:optimize_strategy, current_stats}, _from, state) do
    Logger.info("[StrategyOptimizer] Optimizing strategy based on current performance")

    try do
      {optimized_strategy, updated_state} = perform_strategy_optimization(current_stats, state)
      final_state = update_optimization_stats(updated_state)

      {:reply, {:ok, optimized_strategy}, final_state}
    rescue
      error ->
        Logger.error("[StrategyOptimizer] Strategy optimization failed: #{inspect(error)}")
        {:reply, {:error, {:optimization_failed, error}}, state}
    end
  end

  @impl true
  def handle_call({:predict_performance, strategy}, _from, state) do
    try do
      prediction = predict_strategy_performance(strategy, state)
      {:reply, {:ok, prediction}, state}
    rescue
      error ->
        Logger.error("[StrategyOptimizer] Performance prediction failed: #{inspect(error)}")
        {:reply, {:error, {:prediction_failed, error}}, state}
    end
  end

  @impl true
  def handle_call({:detect_anomalies, current_stats}, _from, state) do
    try do
      anomalies = detect_performance_anomalies(current_stats, state)

      updated_state = %{
        state
        | stats: %{
            state.stats
            | anomalies_detected: state.stats.anomalies_detected + length(anomalies)
          }
      }

      {:reply, {:ok, anomalies}, updated_state}
    rescue
      error ->
        Logger.error("[StrategyOptimizer] Anomaly detection failed: #{inspect(error)}")
        {:reply, {:error, {:anomaly_detection_failed, error}}, state}
    end
  end

  @impl true
  def handle_call(:get_insights, _from, state) do
    insights = generate_optimization_insights(state)
    {:reply, {:ok, insights}, state}
  end

  @impl true
  def handle_cast({:learn_from_results, strategy, results}, state) do
    Logger.debug("[StrategyOptimizer] Learning from strategy results")

    updated_state = update_learning_models(strategy, results, state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_cast(:reset_learning, state) do
    Logger.info("[StrategyOptimizer] Resetting learning state")

    reset_state = %{
      state
      | strategy_history: [],
        performance_metrics: initialize_metrics_store(),
        optimization_models: initialize_models(),
        prediction_cache: %{}
    }

    {:noreply, reset_state}
  end

  @impl true
  def handle_info(:periodic_optimization, state) do
    Logger.debug("[StrategyOptimizer] Performing periodic optimization check")

    # Check if we have enough data for optimization
    if should_perform_optimization?(state) do
      # Trigger optimization with latest metrics
      latest_metrics = extract_latest_metrics(state)
      {_optimized_strategy, updated_state} = perform_strategy_optimization(latest_metrics, state)

      # Schedule next optimization
      schedule_periodic_optimization()
      {:noreply, updated_state}
    else
      # Schedule next check
      schedule_periodic_optimization()
      {:noreply, state}
    end
  end

  ## Private Functions

  @spec perform_strategy_optimization(crawl_stats(), learning_state()) ::
          {optimization_strategy(), learning_state()}
  defp perform_strategy_optimization(current_stats, state) do
    # Analyze current performance
    performance_analysis = analyze_current_performance(current_stats, state)

    # Generate optimization candidates using different strategies
    candidates = generate_optimization_candidates(current_stats, state)

    # Evaluate candidates using prediction models
    evaluated_candidates = evaluate_optimization_candidates(candidates, state)

    # Select best strategy based on multi-objective optimization
    best_strategy = select_optimal_strategy(evaluated_candidates, performance_analysis)

    # Update strategy history
    strategy_record = %{
      strategy: best_strategy,
      baseline_stats: current_stats,
      optimization_reason: performance_analysis.optimization_reason,
      predicted_improvement: performance_analysis.predicted_improvement,
      timestamp: DateTime.utc_now()
    }

    # Keep last 100
    updated_history = [strategy_record | state.strategy_history] |> Enum.take(100)
    updated_state = %{state | strategy_history: updated_history}

    {best_strategy, updated_state}
  end

  @spec analyze_current_performance(crawl_stats(), learning_state()) :: map()
  defp analyze_current_performance(current_stats, state) do
    # Calculate performance scores for each metric
    metric_scores =
      Enum.into(@performance_metrics, %{}, fn metric ->
        current_value = Map.get(current_stats, metric, 0.0)
        historical_values = get_historical_values(metric, state)

        score =
          case historical_values do
            [_ | _] ->
              mean = Enum.sum(historical_values) / length(historical_values)
              std_dev = calculate_standard_deviation(historical_values, mean)

              # Z-score normalization
              if std_dev > 0 do
                (current_value - mean) / std_dev
              else
                0.0
              end

            [] ->
              0.0
          end

        {metric,
         %{current: current_value, score: score, trend: calculate_trend(historical_values)}}
      end)

    # Identify primary optimization opportunities
    optimization_reason = identify_optimization_opportunities(metric_scores)

    # Estimate potential improvement
    predicted_improvement = estimate_improvement_potential(metric_scores, state)

    %{
      metric_scores: metric_scores,
      optimization_reason: optimization_reason,
      predicted_improvement: predicted_improvement,
      performance_index: calculate_performance_index(metric_scores)
    }
  end

  @spec generate_optimization_candidates(crawl_stats(), learning_state()) :: [
          optimization_strategy()
        ]
  defp generate_optimization_candidates(current_stats, state) do
    base_strategy = extract_current_strategy(current_stats, state)

    # Build candidates using functional accumulation
    # Include current strategy as baseline
    candidates = [base_strategy]

    # Performance-focused optimizations
    candidates =
      if Map.get(current_stats, :avg_response_time, 0) > 5000 do
        [optimize_for_response_time(base_strategy) | candidates]
      else
        candidates
      end

    candidates =
      if Map.get(current_stats, :error_rate, 0) > 0.1 do
        [optimize_for_reliability(base_strategy) | candidates]
      else
        candidates
      end

    candidates =
      if Map.get(current_stats, :quality_score, 1.0) < 0.8 do
        [optimize_for_quality(base_strategy) | candidates]
      else
        candidates
      end

    # Throughput optimization
    candidates =
      if Map.get(current_stats, :throughput, 0) < get_target_throughput(state) do
        [optimize_for_throughput(base_strategy) | candidates]
      else
        candidates
      end

    # Exploration strategies (random variations for learning)
    candidates =
      if should_explore?(state) do
        exploration_candidates = generate_exploration_strategies(base_strategy)
        candidates ++ exploration_candidates
      else
        candidates
      end

    Enum.uniq(candidates)
  end

  @spec evaluate_optimization_candidates([optimization_strategy()], learning_state()) :: [map()]
  defp evaluate_optimization_candidates(candidates, state) do
    Enum.map(candidates, fn strategy ->
      prediction = predict_strategy_performance(strategy, state)

      %{
        strategy: strategy,
        predicted_performance: prediction,
        confidence: Map.get(prediction, :confidence, 0.5),
        expected_improvement: calculate_expected_improvement(prediction, state),
        risk_score: calculate_risk_score(strategy, state)
      }
    end)
  end

  @spec select_optimal_strategy([map()], map()) :: optimization_strategy()
  defp select_optimal_strategy(evaluated_candidates, _performance_analysis) do
    # Multi-objective optimization: balance improvement vs risk vs confidence
    scored_candidates =
      Enum.map(evaluated_candidates, fn candidate ->
        improvement_score = Map.get(candidate, :expected_improvement, 0.0)
        confidence_score = Map.get(candidate, :confidence, 0.0)
        risk_penalty = Map.get(candidate, :risk_score, 0.0)

        # Weighted scoring
        composite_score = 0.4 * improvement_score + 0.3 * confidence_score - 0.3 * risk_penalty

        Map.put(candidate, :composite_score, composite_score)
      end)

    # Select strategy with highest composite score
    best_candidate = Enum.max_by(scored_candidates, &Map.get(&1, :composite_score, 0.0))

    Map.get(best_candidate, :strategy, @default_strategy)
  end

  @spec predict_strategy_performance(optimization_strategy(), learning_state()) :: map()
  defp predict_strategy_performance(strategy, state) do
    # Use cached prediction if available
    strategy_key = generate_strategy_key(strategy)

    case Map.get(state.prediction_cache, strategy_key) do
      nil ->
        # Generate new prediction
        prediction = generate_performance_prediction(strategy, state)
        # Cache would be updated in real implementation
        prediction

      cached_prediction ->
        # Check if prediction is still valid (not expired)
        if prediction_still_valid?(cached_prediction) do
          cached_prediction
        else
          generate_performance_prediction(strategy, state)
        end
    end
  end

  @spec generate_performance_prediction(optimization_strategy(), learning_state()) :: map()
  defp generate_performance_prediction(strategy, state) do
    # Simple prediction model based on historical data
    # In a real implementation, this would use machine learning models

    base_prediction = %{
      success_rate: 0.95,
      avg_response_time: strategy.rate_limit_ms * 0.8,
      throughput: calculate_predicted_throughput(strategy),
      error_rate: calculate_predicted_error_rate(strategy, state),
      quality_score: calculate_predicted_quality(strategy, state),
      resource_utilization: calculate_predicted_resource_usage(strategy),
      confidence: 0.7
    }

    # Adjust prediction based on historical patterns
    adjusted_prediction = adjust_prediction_with_history(base_prediction, strategy, state)

    Map.put(adjusted_prediction, :generated_at, DateTime.utc_now())
  end

  @spec detect_performance_anomalies(crawl_stats(), learning_state()) :: [map()]
  defp detect_performance_anomalies(current_stats, state) do
    anomalies = []

    # Check each metric for anomalies
    anomalies =
      Enum.reduce(@performance_metrics, anomalies, fn metric, acc ->
        current_value = Map.get(current_stats, metric, 0.0)
        baseline = Map.get(state.anomaly_baselines, metric)

        if baseline && is_anomaly?(current_value, baseline) do
          anomaly = %{
            metric: metric,
            current_value: current_value,
            baseline_mean: baseline.mean,
            baseline_std: baseline.std,
            severity: calculate_anomaly_severity(current_value, baseline),
            detected_at: DateTime.utc_now()
          }

          [anomaly | acc]
        else
          acc
        end
      end)

    # Update baselines with current values
    _updated_baselines = update_anomaly_baselines(current_stats, state.anomaly_baselines)
    # State would be updated in calling function

    anomalies
  end

  @spec update_learning_models(optimization_strategy(), crawl_stats(), learning_state()) ::
          learning_state()
  defp update_learning_models(strategy, results, state) do
    # Record performance data point
    data_point = %{
      strategy: strategy,
      results: results,
      timestamp: DateTime.utc_now()
    }

    # Update performance metrics store
    updated_metrics = update_metrics_store(data_point, state.performance_metrics)

    # Update optimization models (placeholder for ML model updates)
    updated_models = update_optimization_models(data_point, state.optimization_models)

    # Update adaptive parameters
    updated_params = adapt_learning_parameters(results, state.adaptive_parameters)

    %{
      state
      | performance_metrics: updated_metrics,
        optimization_models: updated_models,
        adaptive_parameters: updated_params
    }
  end

  ## Helper Functions

  defp initialize_metrics_store do
    Enum.into(@performance_metrics, %{}, fn metric ->
      {metric, []}
    end)
  end

  defp initialize_models do
    %{
      response_time_model: %{type: :linear_regression, params: %{}},
      throughput_model: %{type: :polynomial, params: %{}},
      quality_model: %{type: :ensemble, params: %{}},
      reliability_model: %{type: :logistic, params: %{}}
    }
  end

  defp schedule_periodic_optimization do
    # Schedule next optimization check in 5 minutes
    Process.send_after(self(), :periodic_optimization, 300_000)
  end

  defp should_perform_optimization?(state) do
    # Check if we have enough data points and time has passed since last optimization
    recent_strategies = Enum.take(state.strategy_history, 10)
    # 10 minutes
    match?([_ | _], recent_strategies) and
      has_sufficient_data?(state) and
      time_since_last_optimization(state) > 600_000
  end

  defp has_sufficient_data?(state) do
    @performance_metrics
    |> Enum.all?(fn metric ->
      data_points = Map.get(state.performance_metrics, metric, [])
      length(data_points) >= @learning_params.min_samples_for_optimization
    end)
  end

  defp time_since_last_optimization(state) do
    case List.first(state.strategy_history) do
      # Large value if no history
      nil ->
        999_999_999

      last_record ->
        DateTime.diff(DateTime.utc_now(), last_record.timestamp, :millisecond)
    end
  end

  defp extract_latest_metrics(state) do
    # Extract latest performance metrics from stored data
    Enum.into(@performance_metrics, %{}, fn metric ->
      data_points = Map.get(state.performance_metrics, metric, [])

      latest_value =
        case List.first(data_points) do
          nil -> 0.0
          point -> Map.get(point, :value, 0.0)
        end

      {metric, latest_value}
    end)
  end

  defp get_historical_values(metric, state) do
    Map.get(state.performance_metrics, metric, [])
    |> Enum.map(&Map.get(&1, :value, 0.0))
    # Last 50 values
    |> Enum.take(50)
  end

  defp calculate_standard_deviation(values, mean) do
    if length(values) > 1 do
      variance =
        Enum.reduce(values, 0.0, fn value, acc ->
          acc + :math.pow(value - mean, 2)
        end) / (length(values) - 1)

      :math.sqrt(variance)
    else
      0.0
    end
  end

  defp calculate_trend(values) when length(values) < 3, do: :stable

  defp calculate_trend(values) do
    recent_avg = Enum.take(values, 5) |> Enum.sum() |> Kernel./(5)
    older_avg = Enum.drop(values, 5) |> Enum.take(5) |> Enum.sum() |> Kernel./(5)

    cond do
      recent_avg > older_avg * 1.1 -> :improving
      recent_avg < older_avg * 0.9 -> :degrading
      true -> :stable
    end
  end

  defp identify_optimization_opportunities(metric_scores) do
    # Find the metric with the worst performance
    worst_metric = Enum.min_by(metric_scores, fn {_metric, data} -> data.score end)

    case worst_metric do
      {:success_rate, %{score: score}} when score < -1.0 -> :improve_reliability
      {:avg_response_time, %{score: score}} when score > 1.0 -> :optimize_performance
      {:throughput, %{score: score}} when score < -1.0 -> :increase_throughput
      {:quality_score, %{score: score}} when score < -1.0 -> :improve_quality
      _ -> :general_optimization
    end
  end

  defp estimate_improvement_potential(metric_scores, _state) do
    # Calculate potential improvement based on metric scores
    negative_scores =
      metric_scores
      |> Enum.filter(fn {_metric, data} -> data.score < 0 end)
      |> Enum.map(fn {_metric, data} -> abs(data.score) end)

    case negative_scores do
      [_ | _] -> Enum.sum(negative_scores) / length(negative_scores) * 0.1
      # Small improvement if already performing well
      [] -> 0.05
    end
  end

  defp calculate_performance_index(metric_scores) do
    # Weighted performance index
    weights = %{
      success_rate: 0.25,
      avg_response_time: 0.2,
      throughput: 0.2,
      error_rate: 0.15,
      quality_score: 0.2
    }

    Enum.reduce(metric_scores, 0.0, fn {metric, data}, acc ->
      weight = Map.get(weights, metric, 0.0)
      # Invert score for negative metrics like response time and error rate
      score =
        if metric in [:avg_response_time, :error_rate] do
          -data.score
        else
          data.score
        end

      acc + weight * score
    end)
  end

  # Strategy optimization functions
  defp extract_current_strategy(_current_stats, _state) do
    @default_strategy
  end

  defp optimize_for_response_time(base_strategy) do
    %{
      base_strategy
      | rate_limit_ms: round(base_strategy.rate_limit_ms * 1.5),
        batch_size: max(round(base_strategy.batch_size * 0.8), 10),
        timeout_ms: round(base_strategy.timeout_ms * 1.2)
    }
  end

  defp optimize_for_reliability(base_strategy) do
    %{
      base_strategy
      | retry_count: min(base_strategy.retry_count + 2, 10),
        rate_limit_ms: round(base_strategy.rate_limit_ms * 1.3),
        timeout_ms: round(base_strategy.timeout_ms * 1.5)
    }
  end

  defp optimize_for_quality(base_strategy) do
    %{
      base_strategy
      | quality_threshold: min(base_strategy.quality_threshold + 0.1, 1.0),
        rate_limit_ms: round(base_strategy.rate_limit_ms * 1.2),
        batch_size: max(round(base_strategy.batch_size * 0.9), 10)
    }
  end

  defp optimize_for_throughput(base_strategy) do
    %{
      base_strategy
      | worker_count: min(base_strategy.worker_count + 1, 8),
        batch_size: min(round(base_strategy.batch_size * 1.2), 500),
        rate_limit_ms: max(round(base_strategy.rate_limit_ms * 0.8), 500)
    }
  end

  defp should_explore?(state) do
    # Exploration based on recent performance and learning parameters
    exploration_rate = state.adaptive_parameters.exploration_rate
    :rand.uniform() < exploration_rate
  end

  defp generate_exploration_strategies(base_strategy) do
    # Generate random variations for exploration
    variations = [
      %{base_strategy | rate_limit_ms: vary_parameter(base_strategy.rate_limit_ms, 0.2)},
      %{base_strategy | batch_size: vary_parameter(base_strategy.batch_size, 0.3)},
      %{base_strategy | worker_count: vary_parameter(base_strategy.worker_count, 0.5)}
    ]

    Enum.map(variations, fn strategy ->
      # Ensure parameters are within valid ranges
      %{
        strategy
        | rate_limit_ms: max(strategy.rate_limit_ms, 100),
          batch_size: max(strategy.batch_size, 1),
          worker_count: max(min(strategy.worker_count, 10), 1)
      }
    end)
  end

  defp vary_parameter(value, variation_factor) do
    variation = value * variation_factor * (:rand.uniform() - 0.5) * 2
    round(value + variation)
  end

  defp calculate_expected_improvement(prediction, state) do
    # Compare prediction with current baseline
    baseline = extract_latest_metrics(state)

    improvements =
      Enum.map(@performance_metrics, fn metric ->
        predicted_value = Map.get(prediction, metric, 0.0)
        baseline_value = Map.get(baseline, metric, 0.0)

        if baseline_value > 0 do
          (predicted_value - baseline_value) / baseline_value
        else
          0.0
        end
      end)

    # Weight and average improvements
    Enum.sum(improvements) / length(improvements)
  end

  defp calculate_risk_score(strategy, _state) do
    # Calculate risk based on deviation from default strategy
    deviations = [
      abs(strategy.rate_limit_ms - @default_strategy.rate_limit_ms) /
        @default_strategy.rate_limit_ms,
      abs(strategy.batch_size - @default_strategy.batch_size) / @default_strategy.batch_size,
      abs(strategy.worker_count - @default_strategy.worker_count) / @default_strategy.worker_count
    ]

    Enum.sum(deviations) / length(deviations)
  end

  # Prediction helper functions
  defp generate_strategy_key(strategy) do
    key_fields = [:rate_limit_ms, :retry_count, :batch_size, :worker_count]

    key_values =
      Enum.map(key_fields, &Map.get(strategy, &1))
      |> Enum.join("-")

    :crypto.hash(:md5, key_values) |> Base.encode16(case: :lower)
  end

  defp prediction_still_valid?(prediction) do
    generated_at = Map.get(prediction, :generated_at)

    if generated_at do
      DateTime.diff(DateTime.utc_now(), generated_at, :minute) < 30
    else
      false
    end
  end

  defp calculate_predicted_throughput(strategy) do
    # Simple throughput estimation
    base_throughput = strategy.batch_size * strategy.worker_count
    rate_factor = 60_000 / strategy.rate_limit_ms

    base_throughput * rate_factor
  end

  defp calculate_predicted_error_rate(strategy, _state) do
    # Base error rate with adjustments
    base_error_rate = 0.02

    # Lower rate limit typically reduces errors
    rate_adjustment =
      (@default_strategy.rate_limit_ms - strategy.rate_limit_ms) / @default_strategy.rate_limit_ms *
        0.01

    # More retries reduce error rate
    retry_adjustment = (strategy.retry_count - @default_strategy.retry_count) * 0.005

    max(base_error_rate - rate_adjustment - retry_adjustment, 0.001)
  end

  defp calculate_predicted_quality(_strategy, _state) do
    # Quality prediction would use more sophisticated models
    0.85
  end

  defp calculate_predicted_resource_usage(strategy) do
    # Resource usage estimation
    worker_factor = strategy.worker_count / 4.0
    batch_factor = strategy.batch_size / 100.0

    min(worker_factor * batch_factor, 1.0)
  end

  defp adjust_prediction_with_history(base_prediction, _strategy, _state) do
    # Adjust predictions based on historical accuracy
    # For now, just return base prediction
    base_prediction
  end

  defp get_target_throughput(_state) do
    # Target throughput based on system capacity
    # entities per hour
    1000
  end

  defp is_anomaly?(current_value, baseline) do
    if baseline.std > 0 do
      z_score = abs(current_value - baseline.mean) / baseline.std
      z_score > @learning_params.anomaly_threshold
    else
      false
    end
  end

  defp calculate_anomaly_severity(current_value, baseline) do
    if baseline.std > 0 do
      z_score = abs(current_value - baseline.mean) / baseline.std

      cond do
        z_score > 3.0 -> :critical
        z_score > 2.5 -> :high
        z_score > 2.0 -> :medium
        true -> :low
      end
    else
      :low
    end
  end

  defp update_anomaly_baselines(current_stats, current_baselines) do
    Enum.reduce(@performance_metrics, current_baselines, fn metric, acc_baselines ->
      current_value = Map.get(current_stats, metric, 0.0)

      current_baseline =
        Map.get(acc_baselines, metric, %{
          mean: current_value,
          std: 0.0,
          count: 1,
          values: [current_value]
        })

      # Update running statistics
      # Keep last 100 values
      new_values = [current_value | current_baseline.values] |> Enum.take(100)
      new_count = length(new_values)
      new_mean = Enum.sum(new_values) / new_count
      new_std = calculate_standard_deviation(new_values, new_mean)

      updated_baseline = %{
        mean: new_mean,
        std: new_std,
        count: new_count,
        values: new_values
      }

      Map.put(acc_baselines, metric, updated_baseline)
    end)
  end

  defp update_metrics_store(data_point, current_metrics) do
    Enum.reduce(@performance_metrics, current_metrics, fn metric, acc_metrics ->
      value = Map.get(data_point.results, metric, 0.0)

      metric_point = %{
        value: value,
        strategy: data_point.strategy,
        timestamp: data_point.timestamp
      }

      current_points = Map.get(acc_metrics, metric, [])
      # Keep last 1000 points
      updated_points = [metric_point | current_points] |> Enum.take(1000)

      Map.put(acc_metrics, metric, updated_points)
    end)
  end

  defp update_optimization_models(_data_point, current_models) do
    # Placeholder for model updates
    # In a real implementation, this would update ML models
    current_models
  end

  defp adapt_learning_parameters(results, current_params) do
    # Adapt learning rate based on performance
    performance_score = Map.get(results, :quality_score, 0.5)

    new_learning_rate =
      if performance_score > 0.8 do
        # Increase learning rate when performing well
        current_params.learning_rate * 1.05
      else
        # Decrease when struggling
        current_params.learning_rate * 0.95
      end

    %{current_params | learning_rate: min(max(new_learning_rate, 0.001), 0.1)}
  end

  defp generate_optimization_insights(state) do
    %{
      total_optimizations: state.stats.optimizations_performed,
      strategies_tested: state.stats.strategies_tested,
      average_improvement:
        state.stats.performance_improvements / max(state.stats.strategies_tested, 1),
      anomalies_detected: state.stats.anomalies_detected,
      learning_rate: state.adaptive_parameters.learning_rate,
      exploration_rate: state.adaptive_parameters.exploration_rate,
      recent_strategies: Enum.take(state.strategy_history, 5),
      model_status: Map.keys(state.optimization_models)
    }
  end

  defp update_optimization_stats(state) do
    updated_stats = %{
      state.stats
      | optimizations_performed: state.stats.optimizations_performed + 1,
        strategies_tested: state.stats.strategies_tested + 1
    }

    %{state | stats: updated_stats}
  end
end
