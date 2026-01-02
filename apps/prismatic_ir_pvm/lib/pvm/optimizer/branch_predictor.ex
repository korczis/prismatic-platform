defmodule PVM.Optimizer.BranchPredictor do
  @moduledoc """
  Branch prediction for PVM execution optimization.

  PVM 3.0 Core Component - Phase 4.1

  ## Purpose

  Predicts execution branch outcomes to enable:
  - Speculative execution of likely branches
  - Early termination of unlikely paths
  - Resource preloading for predicted branches
  - Execution time optimization

  ## Prediction Strategies

  - `:static` - Uses instruction metadata hints
  - `:history` - Uses historical execution patterns
  - `:adaptive` - Machine learning-style adaptive prediction
  - `:combined` - Weighted combination of all strategies

  ## Architecture

  ```
  BranchPredictor
  ├── History Store (ETS)
  │   ├── Branch outcomes
  │   ├── Pattern frequencies
  │   └── Confidence scores
  ├── Pattern Matcher
  │   ├── Sequence patterns
  │   └── Context patterns
  └── Prediction Engine
      ├── Static prediction
      ├── Historical prediction
      └── Combined prediction
  ```

  ## Example

      # Start predictor
      {:ok, predictor} = BranchPredictor.start_link(strategy: :adaptive)

      # Predict branch outcome
      {:ok, prediction} = BranchPredictor.predict(predictor, branch_instruction, context)

      # Record actual outcome
      :ok = BranchPredictor.record_outcome(predictor, branch_id, :taken)

  """

  use GenServer
  require Logger

  alias PVM.Instruction

  # ============================================================================
  # Types
  # ============================================================================

  @type strategy :: :static | :history | :adaptive | :combined
  @type outcome :: :taken | :not_taken | :unknown
  @type confidence :: float()

  @type prediction :: %{
          outcome: outcome(),
          confidence: confidence(),
          strategy_used: strategy(),
          alternatives: [outcome()],
          metadata: map()
        }

  @type branch_stats :: %{
          branch_id: String.t(),
          total_executions: non_neg_integer(),
          taken_count: non_neg_integer(),
          not_taken_count: non_neg_integer(),
          last_outcomes: [outcome()],
          pattern_signature: binary() | nil
        }

  @type config :: %{
          strategy: strategy(),
          history_depth: pos_integer(),
          confidence_threshold: float(),
          pattern_window: pos_integer(),
          decay_factor: float()
        }

  @type state :: %{
          config: config(),
          history_table: :ets.tid(),
          pattern_table: :ets.tid(),
          stats: %{
            total_predictions: non_neg_integer(),
            correct_predictions: non_neg_integer(),
            mispredictions: non_neg_integer()
          }
        }

  # ============================================================================
  # Constants
  # ============================================================================

  @default_config %{
    strategy: :combined,
    history_depth: 16,
    confidence_threshold: 0.7,
    pattern_window: 4,
    decay_factor: 0.95
  }

  # Pattern buffer size for recent outcomes
  @max_recent_outcomes 32

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the branch predictor.

  ## Options

  - `:strategy` - Prediction strategy (default: :combined)
  - `:history_depth` - Number of outcomes to track (default: 16)
  - `:confidence_threshold` - Minimum confidence for predictions (default: 0.7)
  - `:pattern_window` - Window size for pattern detection (default: 4)
  - `:name` - GenServer name (default: __MODULE__)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PVM.Optimizer.BranchPredictor.start_link(arg_1)
    result

    iex> PVM.Optimizer.BranchPredictor.start_link(arg_2)
    result

    iex> PVM.Optimizer.BranchPredictor.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Predicts the outcome of a branch instruction.

  Returns a prediction with confidence score and strategy used.
  """
  @spec predict(GenServer.server(), Instruction.t(), map()) ::
          {:ok, prediction()} | {:error, term()}
  def predict(server, instruction, context \\ %{}) do
    GenServer.call(server, {:predict, instruction, context}, 30_000)
  end

  @doc """
  Records the actual outcome of a branch execution.

  Used to update the prediction model with ground truth data.
  """
  @spec record_outcome(GenServer.server(), String.t(), outcome()) :: :ok
  @doc """
  Executes record outcome.

    iex> PVM.Optimizer.BranchPredictor.record_outcome(arg_1, "id_1", arg_1)
    result

    iex> PVM.Optimizer.BranchPredictor.record_outcome(arg_2, "id_2", arg_2)
    result

    iex> PVM.Optimizer.BranchPredictor.record_outcome(arg_3, "id_3", arg_3)
    result
  """
  def record_outcome(server, branch_id, outcome) when outcome in [:taken, :not_taken] do
    GenServer.cast(server, {:record_outcome, branch_id, outcome})
  end

  @doc """
  Gets statistics for a specific branch.
  """
  @spec get_branch_stats(GenServer.server(), String.t()) ::
          {:ok, branch_stats()} | {:error, :not_found}
  def get_branch_stats(server, branch_id) do
    GenServer.call(server, {:get_branch_stats, branch_id}, 30_000)
  end

  @doc """
  Gets overall predictor statistics.
  """
  @spec get_stats(GenServer.server()) :: map()
  @doc """
  Gets stats given server.

    iex> PVM.Optimizer.BranchPredictor.get_stats(arg_1)
    {:ok, result}

    iex> PVM.Optimizer.BranchPredictor.get_stats(arg_2)
    {:ok, result}

    iex> PVM.Optimizer.BranchPredictor.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(server) do
    GenServer.call(server, :get_stats, 30_000)
  end

  @doc """
  Resets all prediction history and statistics.
  """
  @spec reset(GenServer.server()) :: :ok
  @doc """
  Executes reset.

    iex> PVM.Optimizer.BranchPredictor.reset(arg_1)
    result

    iex> PVM.Optimizer.BranchPredictor.reset(arg_2)
    result

    iex> PVM.Optimizer.BranchPredictor.reset(arg_3)
    result
  """
  def reset(server) do
    GenServer.call(server, :reset, 30_000)
  end

  @doc """
  Validates a prediction against actual outcome.

  Returns whether the prediction was correct and updates internal stats.
  """
  @spec validate_prediction(GenServer.server(), String.t(), outcome()) ::
          {:ok, :correct | :misprediction}
  def validate_prediction(server, branch_id, actual_outcome) do
    GenServer.call(server, {:validate_prediction, branch_id, actual_outcome}, 30_000)
  end

  @doc """
  Gets prediction accuracy as a percentage.
  """
  @spec accuracy(GenServer.server()) :: float()
  @doc """
  Executes accuracy.

    iex> PVM.Optimizer.BranchPredictor.accuracy(arg_1)
    result

    iex> PVM.Optimizer.BranchPredictor.accuracy(arg_2)
    result

    iex> PVM.Optimizer.BranchPredictor.accuracy(arg_3)
    result
  """
  def accuracy(server) do
    GenServer.call(server, :accuracy, 30_000)
  end

  @doc """
  Exports predictor state for persistence.
  """
  @spec export_state(GenServer.server()) :: {:ok, map()}
  @doc """
  Executes export state.

    iex> PVM.Optimizer.BranchPredictor.export_state(arg_1)
    result

    iex> PVM.Optimizer.BranchPredictor.export_state(arg_2)
    result

    iex> PVM.Optimizer.BranchPredictor.export_state(arg_3)
    result
  """
  def export_state(server) do
    GenServer.call(server, :export_state, 30_000)
  end

  @doc """
  Imports predictor state from persistence.
  """
  @spec import_state(GenServer.server(), map()) :: :ok | {:error, term()}
  @doc """
  Executes import state.

    iex> PVM.Optimizer.BranchPredictor.import_state(arg_1, %{})
    result

    iex> PVM.Optimizer.BranchPredictor.import_state(arg_2, %{})
    result

    iex> PVM.Optimizer.BranchPredictor.import_state(arg_3, %{})
    result
  """
  def import_state(server, state_data) do
    GenServer.call(server, {:import_state, state_data}, 30_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.Optimizer.BranchPredictor.init([])
    result

    iex> PVM.Optimizer.BranchPredictor.init([])
    result

    iex> PVM.Optimizer.BranchPredictor.init([])
    result
  """
  def init(opts) do
    config = build_config(opts)

    # Create ETS tables for history and patterns
    history_table =
      :ets.new(:branch_history, [:set, :public, read_concurrency: true])

    pattern_table =
      :ets.new(:branch_patterns, [:set, :public, read_concurrency: true])

    state = %{
      config: config,
      history_table: history_table,
      pattern_table: pattern_table,
      stats: %{
        total_predictions: 0,
        correct_predictions: 0,
        mispredictions: 0
      }
    }

    Logger.info("[PVM.Optimizer.BranchPredictor] Started with strategy: #{config.strategy}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:predict, instruction, context}, _from, state) do
    prediction = make_prediction(instruction, context, state)
    new_stats = %{state.stats | total_predictions: state.stats.total_predictions + 1}

    # Store prediction for later validation
    store_prediction(instruction.id, prediction, state)

    {:reply, {:ok, prediction}, %{state | stats: new_stats}}
  end

  @impl GenServer
  def handle_call({:get_branch_stats, branch_id}, _from, state) do
    case :ets.lookup(state.history_table, branch_id) do
      [{^branch_id, stats}] ->
        {:reply, {:ok, stats}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PVM.Optimizer.BranchPredictor.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PVM.Optimizer.BranchPredictor.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PVM.Optimizer.BranchPredictor.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        strategy: state.config.strategy,
        history_depth: state.config.history_depth,
        total_branches_tracked: :ets.info(state.history_table, :size),
        patterns_detected: :ets.info(state.pattern_table, :size)
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(state.history_table)
    :ets.delete_all_objects(state.pattern_table)

    new_stats = %{
      total_predictions: 0,
      correct_predictions: 0,
      mispredictions: 0
    }

    Logger.info("[PVM.Optimizer.BranchPredictor] Reset complete")
    {:reply, :ok, %{state | stats: new_stats}}
  end

  @impl GenServer
  def handle_call({:validate_prediction, branch_id, actual_outcome}, _from, state) do
    result =
      case :ets.lookup(state.pattern_table, {:prediction, branch_id}) do
        [{_, prediction}] ->
          if prediction.outcome == actual_outcome do
            :correct
          else
            :misprediction
          end

        [] ->
          # No prediction stored, treat as misprediction for stats
          :misprediction
      end

    new_stats =
      case result do
        :correct ->
          %{state.stats | correct_predictions: state.stats.correct_predictions + 1}

        :misprediction ->
          %{state.stats | mispredictions: state.stats.mispredictions + 1}
      end

    {:reply, {:ok, result}, %{state | stats: new_stats}}
  end

  @impl GenServer
  def handle_call(:accuracy, _from, state) do
    accuracy =
      if state.stats.total_predictions > 0 do
        state.stats.correct_predictions / state.stats.total_predictions * 100.0
      else
        0.0
      end

    {:reply, accuracy, state}
  end

  @impl GenServer
  def handle_call(:export_state, _from, state) do
    history_data = :ets.tab2list(state.history_table)
    pattern_data = :ets.tab2list(state.pattern_table)

    export = %{
      config: state.config,
      stats: state.stats,
      history: history_data,
      patterns: pattern_data,
      exported_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    {:reply, {:ok, export}, state}
  end

  @impl GenServer
  def handle_call({:import_state, state_data}, _from, state) do
    try do
      # Import history
      Enum.each(state_data.history || [], fn entry ->
        :ets.insert(state.history_table, entry)
      end)

      # Import patterns
      Enum.each(state_data.patterns || [], fn entry ->
        :ets.insert(state.pattern_table, entry)
      end)

      new_stats = Map.merge(state.stats, state_data.stats || %{})

      Logger.info("[PVM.Optimizer.BranchPredictor] State imported successfully")
      {:reply, :ok, %{state | stats: new_stats}}
    rescue
      error ->
        {:reply, {:error, {:import_failed, error}}, state}
    end
  end

  @impl GenServer
  def handle_cast({:record_outcome, branch_id, outcome}, state) do
    # Get or create stats for this branch
    stats =
      case :ets.lookup(state.history_table, branch_id) do
        [{^branch_id, existing}] ->
          update_branch_stats(existing, outcome, state.config)

        [] ->
          create_branch_stats(branch_id, outcome)
      end

    :ets.insert(state.history_table, {branch_id, stats})

    # Update pattern recognition
    update_patterns(branch_id, outcome, stats, state)

    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Prediction
  # ============================================================================

  defp build_config(opts) do
    %{
      strategy: Keyword.get(opts, :strategy, @default_config.strategy),
      history_depth: Keyword.get(opts, :history_depth, @default_config.history_depth),
      confidence_threshold:
        Keyword.get(opts, :confidence_threshold, @default_config.confidence_threshold),
      pattern_window: Keyword.get(opts, :pattern_window, @default_config.pattern_window),
      decay_factor: Keyword.get(opts, :decay_factor, @default_config.decay_factor)
    }
  end

  defp make_prediction(instruction, context, state) do
    case state.config.strategy do
      :static ->
        static_prediction(instruction)

      :history ->
        history_prediction(instruction.id, state)

      :adaptive ->
        adaptive_prediction(instruction.id, context, state)

      :combined ->
        combined_prediction(instruction, context, state)
    end
  end

  defp static_prediction(instruction) do
    # Use instruction metadata hints if available
    hint = get_in(instruction.metadata || %{}, [:branch_hint])

    {outcome, confidence} =
      case hint do
        :likely_taken -> {:taken, 0.75}
        :likely_not_taken -> {:not_taken, 0.75}
        :always_taken -> {:taken, 0.99}
        :never_taken -> {:not_taken, 0.99}
        _ -> {:taken, 0.5}
      end

    %{
      outcome: outcome,
      confidence: confidence,
      strategy_used: :static,
      alternatives: if(outcome == :taken, do: [:not_taken], else: [:taken]),
      metadata: %{hint: hint}
    }
  end

  defp history_prediction(branch_id, state) do
    case :ets.lookup(state.history_table, branch_id) do
      [{^branch_id, stats}] ->
        calculate_history_prediction(stats, state.config)

      [] ->
        # No history, use default
        %{
          outcome: :taken,
          confidence: 0.5,
          strategy_used: :history,
          alternatives: [:not_taken],
          metadata: %{history_available: false}
        }
    end
  end

  defp calculate_history_prediction(stats, config) do
    total = stats.taken_count + stats.not_taken_count

    if total > 0 do
      taken_ratio = stats.taken_count / total
      not_taken_ratio = stats.not_taken_count / total

      # Apply decay weighting for recent outcomes
      {weighted_outcome, weighted_confidence} =
        apply_recency_weighting(stats.last_outcomes, config.decay_factor)

      # Combine historical ratio with recency weighting
      {outcome, base_confidence} =
        if taken_ratio >= not_taken_ratio do
          {:taken, taken_ratio}
        else
          {:not_taken, not_taken_ratio}
        end

      # Blend base confidence with recency-weighted confidence
      final_confidence =
        if weighted_confidence > 0 do
          (base_confidence * 0.6 + weighted_confidence * 0.4)
        else
          base_confidence
        end

      %{
        outcome: weighted_outcome || outcome,
        confidence: min(final_confidence, 0.99),
        strategy_used: :history,
        alternatives: if(outcome == :taken, do: [:not_taken], else: [:taken]),
        metadata: %{
          total_observations: total,
          taken_ratio: Float.round(taken_ratio, 3),
          not_taken_ratio: Float.round(not_taken_ratio, 3)
        }
      }
    else
      %{
        outcome: :taken,
        confidence: 0.5,
        strategy_used: :history,
        alternatives: [:not_taken],
        metadata: %{history_available: false}
      }
    end
  end

  defp apply_recency_weighting(recent_outcomes, decay_factor) when is_list(recent_outcomes) do
    if Enum.empty?(recent_outcomes) do
      {nil, 0}
    else
      # Weight recent outcomes more heavily
      {weighted_taken, weighted_not_taken, total_weight} =
        recent_outcomes
        |> Enum.with_index()
        |> Enum.reduce({0.0, 0.0, 0.0}, fn {outcome, idx}, {taken, not_taken, total} ->
          weight = :math.pow(decay_factor, idx)

          case outcome do
            :taken -> {taken + weight, not_taken, total + weight}
            :not_taken -> {taken, not_taken + weight, total + weight}
            _ -> {taken, not_taken, total}
          end
        end)

      if total_weight > 0 do
        taken_score = weighted_taken / total_weight
        not_taken_score = weighted_not_taken / total_weight

        if taken_score >= not_taken_score do
          {:taken, taken_score}
        else
          {:not_taken, not_taken_score}
        end
      else
        {nil, 0}
      end
    end
  end

  defp adaptive_prediction(branch_id, context, state) do
    # Get history prediction as base
    history_pred = history_prediction(branch_id, state)

    # Check for detected patterns
    pattern_pred = pattern_prediction(branch_id, state)

    # Context-based adjustments
    context_adjustment = calculate_context_adjustment(context)

    # Combine predictions
    combine_adaptive_predictions(history_pred, pattern_pred, context_adjustment)
  end

  defp pattern_prediction(branch_id, state) do
    case :ets.lookup(state.pattern_table, {:pattern, branch_id}) do
      [{_, pattern_info}] ->
        %{
          outcome: pattern_info.predicted_outcome,
          confidence: pattern_info.confidence,
          pattern_type: pattern_info.type
        }

      [] ->
        nil
    end
  end

  defp calculate_context_adjustment(context) do
    # Analyze context for prediction adjustments
    adjustments = %{
      confidence_modifier: 1.0,
      outcome_bias: nil
    }

    # Loop depth affects branch prediction
    loop_depth = Map.get(context, :loop_depth, 0)

    adjustments =
      if loop_depth > 0 do
        # Branches in loops tend to be taken more often (loop continuation)
        %{adjustments | outcome_bias: :taken, confidence_modifier: 1.0 + loop_depth * 0.05}
      else
        adjustments
      end

    # Error handling context
    in_error_handler = Map.get(context, :in_error_handler, false)

    if in_error_handler do
      # Error handler branches often not taken (early exit)
      %{adjustments | outcome_bias: :not_taken, confidence_modifier: 0.8}
    else
      adjustments
    end
  end

  defp combine_adaptive_predictions(history_pred, pattern_pred, context_adj) do
    base_outcome = history_pred.outcome
    base_confidence = history_pred.confidence

    # Apply pattern prediction if available
    {outcome, confidence} =
      if pattern_pred && pattern_pred.confidence > base_confidence do
        {pattern_pred.outcome, pattern_pred.confidence}
      else
        {base_outcome, base_confidence}
      end

    # Apply context adjustments
    final_outcome =
      if context_adj.outcome_bias && context_adj.confidence_modifier > 1.0 do
        context_adj.outcome_bias
      else
        outcome
      end

    final_confidence = min(confidence * context_adj.confidence_modifier, 0.99)

    %{
      outcome: final_outcome,
      confidence: final_confidence,
      strategy_used: :adaptive,
      alternatives: if(final_outcome == :taken, do: [:not_taken], else: [:taken]),
      metadata:
        Map.merge(history_pred.metadata, %{
          pattern_used: pattern_pred != nil,
          context_adjusted: context_adj.outcome_bias != nil
        })
    }
  end

  defp combined_prediction(instruction, context, state) do
    # Get all prediction strategies
    static = static_prediction(instruction)
    history = history_prediction(instruction.id, state)
    adaptive = adaptive_prediction(instruction.id, context, state)

    # Weighted combination based on confidence
    predictions = [
      {static, 0.2},
      {history, 0.4},
      {adaptive, 0.4}
    ]

    # Calculate weighted outcome
    {taken_score, not_taken_score} =
      Enum.reduce(predictions, {0.0, 0.0}, fn {pred, weight}, {taken, not_taken} ->
        case pred.outcome do
          :taken -> {taken + pred.confidence * weight, not_taken}
          :not_taken -> {taken, not_taken + pred.confidence * weight}
          _ -> {taken, not_taken}
        end
      end)

    total_score = taken_score + not_taken_score

    {outcome, confidence} =
      if total_score > 0 do
        if taken_score >= not_taken_score do
          {:taken, taken_score / total_score}
        else
          {:not_taken, not_taken_score / total_score}
        end
      else
        {:taken, 0.5}
      end

    %{
      outcome: outcome,
      confidence: Float.round(confidence, 4),
      strategy_used: :combined,
      alternatives: if(outcome == :taken, do: [:not_taken], else: [:taken]),
      metadata: %{
        static_prediction: static.outcome,
        history_prediction: history.outcome,
        adaptive_prediction: adaptive.outcome,
        taken_score: Float.round(taken_score, 4),
        not_taken_score: Float.round(not_taken_score, 4)
      }
    }
  end

  # ============================================================================
  # Private Functions - Statistics & Patterns
  # ============================================================================

  defp create_branch_stats(branch_id, outcome) do
    {taken, not_taken} =
      case outcome do
        :taken -> {1, 0}
        :not_taken -> {0, 1}
      end

    %{
      branch_id: branch_id,
      total_executions: 1,
      taken_count: taken,
      not_taken_count: not_taken,
      last_outcomes: [outcome],
      pattern_signature: nil
    }
  end

  defp update_branch_stats(stats, outcome, config) do
    {taken, not_taken} =
      case outcome do
        :taken -> {stats.taken_count + 1, stats.not_taken_count}
        :not_taken -> {stats.taken_count, stats.not_taken_count + 1}
      end

    # Keep recent outcomes bounded
    recent =
      [outcome | stats.last_outcomes]
      |> Enum.take(min(config.history_depth, @max_recent_outcomes))

    %{
      stats
      | total_executions: stats.total_executions + 1,
        taken_count: taken,
        not_taken_count: not_taken,
        last_outcomes: recent,
        pattern_signature: calculate_pattern_signature(recent, config.pattern_window)
    }
  end

  defp calculate_pattern_signature(outcomes, window_size) when length(outcomes) >= window_size do
    outcomes
    |> Enum.take(window_size)
    |> Enum.map(fn
      :taken -> 1
      :not_taken -> 0
    end)
    |> :erlang.term_to_binary()
  end

  defp calculate_pattern_signature(_outcomes, _window_size), do: nil

  defp update_patterns(branch_id, _outcome, stats, state) do
    # Detect repeating patterns
    if stats.pattern_signature do
      detect_and_store_pattern(branch_id, stats, state)
    end
  end

  defp detect_and_store_pattern(branch_id, stats, state) do
    outcomes = stats.last_outcomes

    cond do
      # All same outcome
      all_same?(outcomes, :taken) ->
        store_pattern(branch_id, :always_taken, :taken, 0.95, state)

      all_same?(outcomes, :not_taken) ->
        store_pattern(branch_id, :always_not_taken, :not_taken, 0.95, state)

      # Alternating pattern
      alternating?(outcomes) ->
        next = if hd(outcomes) == :taken, do: :not_taken, else: :taken
        store_pattern(branch_id, :alternating, next, 0.8, state)

      # Strong bias
      strong_bias?(stats, 0.9) ->
        predicted = if stats.taken_count > stats.not_taken_count, do: :taken, else: :not_taken
        store_pattern(branch_id, :biased, predicted, 0.85, state)

      true ->
        :ok
    end
  end

  defp store_pattern(branch_id, type, predicted_outcome, confidence, state) do
    pattern_info = %{
      type: type,
      predicted_outcome: predicted_outcome,
      confidence: confidence,
      detected_at: DateTime.utc_now()
    }

    :ets.insert(state.pattern_table, {{:pattern, branch_id}, pattern_info})
  end

  defp all_same?(outcomes, value) when length(outcomes) >= 4 do
    outcomes
    |> Enum.take(4)
    |> Enum.all?(&(&1 == value))
  end

  defp all_same?(_, _), do: false

  defp alternating?(outcomes) when length(outcomes) >= 4 do
    outcomes
    |> Enum.take(4)
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.all?(fn [a, b] -> a != b end)
  end

  defp alternating?(_), do: false

  defp strong_bias?(stats, threshold) do
    total = stats.taken_count + stats.not_taken_count

    if total >= 8 do
      max(stats.taken_count, stats.not_taken_count) / total >= threshold
    else
      false
    end
  end

  defp store_prediction(branch_id, prediction, state) do
    :ets.insert(state.pattern_table, {{:prediction, branch_id}, prediction})
  end
end
