defmodule PVM.Scheduler.StrategySelector do
  @moduledoc """
  Dynamic strategy selection and optimization for PVM Adaptive Scheduler.

  PVM 3.0 Core Component - Phase 2.2

  ## Purpose

  Provides intelligent strategy selection based on:
  - Current system conditions (load, memory, network)
  - Historical performance metrics
  - Queue characteristics
  - Deadline constraints
  - Cost optimization targets

  ## Hysteresis

  Implements hysteresis to prevent rapid strategy switching (thrashing):
  - Minimum time between strategy changes: 5 seconds
  - Required improvement threshold: 10% better expected performance

  ## Learning

  Tracks strategy effectiveness over time to improve selection:
  - Records performance metrics per strategy
  - Calculates moving averages
  - Adjusts selection weights based on observed outcomes

  ## Example

      # Get optimal strategy for current conditions
      {:ok, strategy} = StrategySelector.select_strategy(conditions, metrics, history)

      # Update learning data with execution outcome
      :ok = StrategySelector.record_outcome(strategy, outcome_metrics)

  """

  require Logger

  # Note: PVM.CostModel.Estimate is available if needed for cost estimation

  # ============================================================================
  # Types
  # ============================================================================

  @type strategy ::
    :cost_optimized
    | :time_optimized
    | :balanced
    | :deadline_driven
    | :resource_aware
    | :adaptive

  @type conditions :: %{
    system_load: float(),
    memory_usage: float(),
    cpu_usage: float(),
    network_latency: float(),
    queue_depth: non_neg_integer(),
    active_workers: non_neg_integer()
  }

  @type performance_metrics :: %{
    queue_efficiency: float(),
    cost_accuracy: float(),
    throughput: float(),
    resource_utilization: float(),
    average_latency_ms: float()
  }

  @type strategy_history :: %{
    last_change: DateTime.t() | nil,
    recent_strategies: [strategy()],
    performance_by_strategy: %{strategy() => [float()]}
  }

  @type selection_result :: %{
    strategy: strategy(),
    confidence: float(),
    reason: atom(),
    expected_improvement: float()
  }

  # ============================================================================
  # Constants
  # ============================================================================

  # Minimum time between strategy changes (prevents thrashing)
  @min_change_interval_ms 5_000

  # Required improvement to justify strategy change
  @improvement_threshold 0.10

  # Maximum history entries per strategy
  @max_history_entries 100

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Selects the optimal strategy based on current conditions and history.

  Returns a selection result with strategy, confidence, and reasoning.
  """
  @spec select_strategy(conditions(), performance_metrics(), strategy_history()) ::
    {:ok, selection_result()} | {:error, :no_viable_strategy}
  def select_strategy(conditions, metrics, history) do
    # Check hysteresis first
    if should_block_change?(history) do
      current = List.first(history.recent_strategies) || :balanced
      {:ok, %{
        strategy: current,
        confidence: 0.9,
        reason: :hysteresis_block,
        expected_improvement: 0.0
      }}
    else
      # Evaluate all strategies
      evaluations = evaluate_all_strategies(conditions, metrics, history)

      # Select best strategy (always returns a tuple)
      {strategy, score} = select_best(evaluations, history)
      current = List.first(history.recent_strategies) || :balanced
      {:ok, %{
        strategy: strategy,
        confidence: score.confidence,
        reason: score.reason,
        expected_improvement: calculate_improvement(current, strategy, evaluations)
      }}
    end
  end

  @doc """
  Evaluates how well each strategy would perform under current conditions.

  Returns a map of strategy -> evaluation score.
  """
  @spec evaluate_all_strategies(conditions(), performance_metrics(), strategy_history()) ::
    %{strategy() => %{score: float(), confidence: float(), reason: atom()}}
  def evaluate_all_strategies(conditions, metrics, history) do
    strategies = [:cost_optimized, :time_optimized, :balanced,
                  :deadline_driven, :resource_aware, :adaptive]

    strategies
    |> Enum.map(fn strategy ->
      {strategy, evaluate_strategy(strategy, conditions, metrics, history)}
    end)
    |> Map.new()
  end

  @doc """
  Records the outcome of using a strategy to improve future selection.
  """
  @spec record_outcome(strategy(), map(), strategy_history()) :: {:ok, strategy_history()}
  @doc """
  Executes record outcome.

    iex> PVM.Scheduler.StrategySelector.record_outcome(arg_1, arg_1, arg_1)
    result

    iex> PVM.Scheduler.StrategySelector.record_outcome(arg_2, arg_2, arg_2)
    result

    iex> PVM.Scheduler.StrategySelector.record_outcome(arg_3, arg_3, arg_3)
    result
  """
  def record_outcome(strategy, outcome_metrics, history) do
    performance_score = calculate_performance_score(outcome_metrics)

    # Update performance history for this strategy
    current_history = Map.get(history.performance_by_strategy, strategy, [])
    updated_history = [performance_score | current_history]
                      |> Enum.take(@max_history_entries)

    new_performance_by_strategy = Map.put(
      history.performance_by_strategy,
      strategy,
      updated_history
    )

    {:ok, %{history | performance_by_strategy: new_performance_by_strategy}}
  end

  @doc """
  Gets strategy recommendations for given conditions.

  Returns top 3 strategies with reasoning.
  """
  @spec get_recommendations(conditions(), performance_metrics(), strategy_history()) ::
    [selection_result()]
  def get_recommendations(conditions, metrics, history) do
    evaluations = evaluate_all_strategies(conditions, metrics, history)

    evaluations
    |> Enum.sort_by(fn {_strategy, eval} -> -eval.score end)
    |> Enum.take(3)
    |> Enum.map(fn {strategy, eval} ->
      %{
        strategy: strategy,
        confidence: eval.confidence,
        reason: eval.reason,
        expected_improvement: eval.score
      }
    end)
  end

  @doc """
  Creates empty strategy history for initialization.
  """
  @spec new_history() :: strategy_history()
  def new_history do
    %{
      last_change: nil,
      recent_strategies: [:balanced],
      performance_by_strategy: %{}
    }
  end

  @doc """
  Updates history after a strategy change.
  """
  @spec record_strategy_change(strategy(), strategy_history()) :: strategy_history()
  @doc """
  Executes record strategy change.

    iex> PVM.Scheduler.StrategySelector.record_strategy_change(arg_1, arg_1)
    result

    iex> PVM.Scheduler.StrategySelector.record_strategy_change(arg_2, arg_2)
    result

    iex> PVM.Scheduler.StrategySelector.record_strategy_change(arg_3, arg_3)
    result
  """
  def record_strategy_change(new_strategy, history) do
    recent = [new_strategy | history.recent_strategies] |> Enum.take(10)

    %{
      history |
      last_change: DateTime.utc_now(),
      recent_strategies: recent
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp should_block_change?(history) do
    case history.last_change do
      nil -> false
      last_change ->
        elapsed_ms = DateTime.diff(DateTime.utc_now(), last_change, :millisecond)
        elapsed_ms < @min_change_interval_ms
    end
  end

  defp evaluate_strategy(strategy, conditions, metrics, history) do
    base_score = calculate_base_score(strategy, conditions, metrics, history)
    historical_adjustment = calculate_historical_adjustment(strategy, history)
    confidence = calculate_confidence(strategy, metrics, history)
    reason = determine_reason(strategy, conditions, metrics)

    final_score = base_score * historical_adjustment

    %{
      score: final_score,
      confidence: confidence,
      reason: reason
    }
  end

  defp calculate_base_score(strategy, conditions, metrics, history) do
    case strategy do
      :cost_optimized ->
        # Good when: low load, cost accuracy is high
        cost_factor = 1.0 - conditions.system_load
        accuracy_factor = metrics.cost_accuracy
        0.3 + (cost_factor * 0.4) + (accuracy_factor * 0.3)

      :time_optimized ->
        # Good when: need speed, any conditions
        latency_factor = 1.0 - min(metrics.average_latency_ms / 1000.0, 1.0)
        throughput_factor = min(metrics.throughput / 100.0, 1.0)
        0.4 + (latency_factor * 0.3) + (throughput_factor * 0.3)

      :balanced ->
        # Good as default, moderate in all conditions
        efficiency_factor = metrics.queue_efficiency
        utilization_factor = 1.0 - abs(0.5 - metrics.resource_utilization)
        0.5 + (efficiency_factor * 0.25) + (utilization_factor * 0.25)

      :deadline_driven ->
        # Good when: queue has deadline pressure
        queue_factor = min(conditions.queue_depth / 50.0, 1.0)
        urgency_factor = if conditions.queue_depth > 10, do: 0.3, else: 0.0
        0.2 + (queue_factor * 0.4) + urgency_factor

      :resource_aware ->
        # Good when: high system load or memory pressure
        load_factor = conditions.system_load
        memory_factor = conditions.memory_usage
        pressure_factor = (load_factor + memory_factor) / 2.0
        0.2 + (pressure_factor * 0.6)

      :adaptive ->
        # Good when: sufficient learning history exists
        learning_factor = calculate_learning_completeness(history)
        0.3 + (learning_factor * 0.5)
    end
  end

  defp calculate_historical_adjustment(strategy, history) do
    case Map.get(history.performance_by_strategy, strategy) do
      nil -> 1.0  # No history, neutral
      [] -> 1.0
      performance_history ->
        # Calculate moving average with recent bias
        avg = weighted_average(performance_history)
        # Normalize to adjustment factor (0.8 - 1.2 range)
        0.8 + (avg * 0.4)
    end
  end

  defp weighted_average([]), do: 0.5
  defp weighted_average(values) do
    # More recent values have higher weight
    {sum, weight_sum} =
      values
      |> Enum.with_index()
      |> Enum.reduce({0.0, 0.0}, fn {value, index}, {sum, weight_sum} ->
        weight = 1.0 / (index + 1)
        {sum + (value * weight), weight_sum + weight}
      end)

    sum / max(weight_sum, 1.0)
  end

  defp calculate_confidence(strategy, metrics, history) do
    base_confidence = case strategy do
      :balanced -> 0.85  # High confidence in default
      :cost_optimized -> 0.7 + (metrics.cost_accuracy * 0.2)
      :time_optimized -> 0.8
      :deadline_driven -> 0.75
      :resource_aware -> 0.7
      :adaptive -> 0.5 + (calculate_learning_completeness(history) * 0.3)
    end

    # Boost confidence if strategy has good history
    history_entries = Map.get(history.performance_by_strategy, strategy, [])
    history_boost = min(length(history_entries) / 50.0, 0.1)

    min(base_confidence + history_boost, 0.99)
  end

  defp determine_reason(strategy, conditions, _metrics) do
    case strategy do
      :cost_optimized ->
        if conditions.system_load < 0.5, do: :low_load_cost_focus, else: :cost_priority

      :time_optimized ->
        if conditions.queue_depth > 50, do: :high_queue_speed_needed, else: :speed_priority

      :balanced ->
        :default_balanced_approach

      :deadline_driven ->
        if conditions.queue_depth > 10, do: :deadline_pressure, else: :deadline_awareness

      :resource_aware ->
        cond do
          conditions.system_load > 0.8 -> :high_system_load
          conditions.memory_usage > 0.7 -> :high_memory_usage
          true -> :resource_monitoring
        end

      :adaptive ->
        :learning_based_optimization
    end
  end

  defp calculate_learning_completeness(history) do
    # Check how much learning data exists across strategies
    total_entries = history.performance_by_strategy
                    |> Map.values()
                    |> Enum.map(&length/1)
                    |> Enum.sum()

    min(total_entries / 300.0, 1.0)  # 300 entries = full completeness
  end

  defp calculate_performance_score(outcome_metrics) do
    # Combine various outcome metrics into a single performance score
    cost_score = Map.get(outcome_metrics, :cost_accuracy, 0.5)
    time_score = 1.0 - min(Map.get(outcome_metrics, :latency_ratio, 1.0), 2.0) / 2.0
    success_score = if Map.get(outcome_metrics, :success, true), do: 1.0, else: 0.0

    (cost_score * 0.3 + time_score * 0.4 + success_score * 0.3)
  end

  defp select_best(evaluations, history) do
    current = List.first(history.recent_strategies) || :balanced
    current_score = get_in(evaluations, [current, :score]) || 0.0

    # Find best alternative
    best = evaluations
           |> Enum.reject(fn {s, _} -> s == current end)
           |> Enum.max_by(fn {_, eval} -> eval.score end, fn -> nil end)

    case best do
      nil ->
        # No alternative, stick with current
        {current, Map.get(evaluations, current)}

      {best_strategy, best_eval} ->
        improvement = (best_eval.score - current_score) / max(current_score, 0.001)

        if improvement > @improvement_threshold do
          {best_strategy, best_eval}
        else
          # Not enough improvement, keep current
          {current, Map.get(evaluations, current)}
        end
    end
  end

  defp calculate_improvement(current, new_strategy, evaluations) do
    current_score = get_in(evaluations, [current, :score]) || 0.0
    new_score = get_in(evaluations, [new_strategy, :score]) || 0.0

    if current_score > 0 do
      (new_score - current_score) / current_score
    else
      0.0
    end
  end
end
