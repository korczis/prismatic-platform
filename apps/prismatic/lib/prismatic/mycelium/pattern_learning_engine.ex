defmodule Prismatic.Mycelium.PatternLearningEngine do
  @moduledoc """
  Adaptive Pattern Learning Engine for Mycelial Networks.

  Implements machine learning-driven pattern optimization through success tracking,
  outcome analysis, and adaptive weight adjustment based on cross-domain propagation
  effectiveness.

  ## Architecture

  ```
  Pattern Outcomes → Success Tracking → Learning Algorithm → Weight Adjustment
        ↓                    ↓                  ↓                    ↓
  Event Stream       ETS Storage    Reinforcement     PatternEncoder
                                   Learning           Integration
  ```

  ## Learning Algorithm

  Uses reinforcement learning with epsilon-greedy exploration:

  1. **Success Tracking**: Monitor pattern outcomes across domains
  2. **Weight Calculation**: Adjust weights based on success rates
  3. **Exploration**: Maintain exploration vs exploitation balance
  4. **Feedback Loops**: Continuous learning from user validation

  ## Features

  - **Real-time Learning**: Continuous adaptation based on outcomes
  - **Domain-Specific**: Separate learning models per domain
  - **Confidence Scoring**: Track confidence in pattern effectiveness
  - **User Feedback**: Incorporate human validation scores
  - **Performance Metrics**: Track learning effectiveness over time

  ## Usage

      # Track pattern outcome
      :ok = PatternLearningEngine.track_pattern_outcome(
        "pattern-fingerprint-123",
        :success,
        %{domain: :osint, confidence: 0.92, user_validation: :positive}
      )

      # Get adaptive weights for domain
      weights = PatternLearningEngine.get_pattern_weights(:osint)

      # Get learning statistics
      stats = PatternLearningEngine.get_learning_stats()

  """

  use GenServer

  alias PrismaticCore.Utils.EtsInfo

  require Logger

  # ETS table for storing pattern outcomes and learning data
  @ets_table :pattern_learning_data
  @weight_table :pattern_weights

  # Learning algorithm parameters
  @default_learning_rate 0.1
  @default_exploration_rate 0.1
  @default_decay_factor 0.995
  @confidence_threshold 0.75

  defmodule LearningState do
    @moduledoc "Internal state for pattern learning engine"

    @enforce_keys [:learning_rate, :exploration_rate, :decay_factor]
    defstruct [
      :learning_rate,
      :exploration_rate,
      :decay_factor,
      patterns_tracked: 0,
      learning_cycles: 0,
      last_update: nil
    ]

    @type t :: %__MODULE__{
            learning_rate: float(),
            exploration_rate: float(),
            decay_factor: float(),
            patterns_tracked: non_neg_integer(),
            learning_cycles: non_neg_integer(),
            last_update: DateTime.t() | nil
          }
  end

  defmodule PatternOutcome do
    @moduledoc "Structure for tracking pattern outcomes"

    @enforce_keys [:pattern_fingerprint, :outcome, :timestamp, :domain]
    defstruct [
      :pattern_fingerprint,
      :outcome,
      :timestamp,
      :domain,
      :confidence,
      :user_validation,
      :context,
      :processing_time_ms
    ]

    @type outcome :: :success | :partial_success | :failure | :timeout | :rejected
    @type validation :: :positive | :neutral | :negative | :unknown

    @type t :: %__MODULE__{
            pattern_fingerprint: String.t(),
            outcome: outcome(),
            timestamp: DateTime.t(),
            domain: atom(),
            confidence: float() | nil,
            user_validation: validation() | nil,
            context: map() | nil,
            processing_time_ms: non_neg_integer() | nil
          }
  end

  # Client API

  @doc """
  Starts the Pattern Learning Engine.

  ## Options

    * `:learning_rate` - Learning rate for weight updates (default: 0.1)
    * `:exploration_rate` - Exploration vs exploitation rate (default: 0.1)
    * `:decay_factor` - Decay factor for exploration rate (default: 0.995)

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Track the outcome of a pattern application.

  ## Parameters

    * `pattern_fingerprint` - Unique identifier for the pattern
    * `outcome` - Result of pattern application (:success, :partial_success, :failure, :timeout, :rejected)
    * `context` - Additional context (domain, confidence, user_validation, etc.)

  ## Examples

      :ok = PatternLearningEngine.track_pattern_outcome(
        "pattern-abc123",
        :success,
        %{
          domain: :osint,
          confidence: 0.95,
          user_validation: :positive,
          processing_time_ms: 150
        }
      )

  """
  @spec track_pattern_outcome(String.t(), PatternOutcome.outcome(), map()) :: :ok
  def track_pattern_outcome(pattern_fingerprint, outcome, context \\ %{}) do
    GenServer.cast(__MODULE__, {:track_outcome, pattern_fingerprint, outcome, context})
  end

  @doc """
  Get adaptive weights for patterns in a specific domain.

  Returns a map of pattern fingerprints to their current weights.

  ## Examples

      weights = PatternLearningEngine.get_pattern_weights(:osint)
      # => %{"pattern-abc123" => 0.92, "pattern-def456" => 0.78, ...}

  """
  @spec get_pattern_weights(atom()) :: map()
  def get_pattern_weights(domain) do
    GenServer.call(__MODULE__, {:get_weights, domain}, 30_000)
  end

  @doc """
  Get comprehensive learning statistics.

  ## Examples

      stats = PatternLearningEngine.get_learning_stats()
      # => %{
      #   patterns_tracked: 5000,
      #   learning_cycles: 1250,
      #   success_rate: 0.85,
      #   domain_performance: %{osint: 0.92, nabla: 0.78, ...},
      #   exploration_rate: 0.08
      # }

  """
  @spec get_learning_stats() :: map()
  def get_learning_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc """
  Force a learning cycle update for all tracked patterns.

  Useful for batch processing or manual learning updates.
  """
  @spec update_learning_cycle() :: :ok
  def update_learning_cycle do
    GenServer.cast(__MODULE__, :update_learning_cycle)
  end

  @doc """
  Reset learning data for a specific domain or all domains.

  ## Examples

      :ok = PatternLearningEngine.reset_learning_data(:osint)
      :ok = PatternLearningEngine.reset_learning_data(:all)

  """
  @spec reset_learning_data(atom()) :: :ok
  def reset_learning_data(domain_or_all) do
    GenServer.cast(__MODULE__, {:reset_learning_data, domain_or_all})
  end

  # GenServer Callbacks

  @impl true
  @spec init(keyword()) :: {:ok, LearningState.t()}
  def init(opts) do
    Logger.info("[PatternLearningEngine] Starting pattern learning engine")

    # Initialize ETS tables for storing learning data
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(@weight_table, [:set, :named_table, :public, read_concurrency: true])

    # Initialize learning state
    state = %LearningState{
      learning_rate: Keyword.get(opts, :learning_rate, @default_learning_rate),
      exploration_rate: Keyword.get(opts, :exploration_rate, @default_exploration_rate),
      decay_factor: Keyword.get(opts, :decay_factor, @default_decay_factor),
      patterns_tracked: 0,
      learning_cycles: 0,
      last_update: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info(
      "[PatternLearningEngine] Initialized with learning_rate=#{state.learning_rate}, exploration_rate=#{state.exploration_rate}"
    )

    {:ok, state}
  end

  @impl true
  @spec handle_cast(term(), LearningState.t()) :: {:noreply, LearningState.t()}
  def handle_cast({:track_outcome, pattern_fingerprint, outcome, context}, state) do
    # Create PatternOutcome record
    outcome_record = %PatternOutcome{
      pattern_fingerprint: pattern_fingerprint,
      outcome: outcome,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      domain: Map.get(context, :domain, :unknown),
      confidence: Map.get(context, :confidence),
      user_validation: Map.get(context, :user_validation),
      context: context,
      processing_time_ms: Map.get(context, :processing_time_ms)
    }

    # Store outcome in ETS
    outcome_key = {pattern_fingerprint, outcome_record.timestamp}
    :ets.insert(@ets_table, {outcome_key, outcome_record})

    # Update pattern weight based on outcome
    updated_state = update_pattern_weight(pattern_fingerprint, outcome_record, state)

    Logger.debug("[PatternLearningEngine] Tracked outcome for #{pattern_fingerprint}: #{outcome}")

    {:noreply, %{updated_state | patterns_tracked: state.patterns_tracked + 1}}
  end

  @impl true
  def handle_cast(:update_learning_cycle, state) do
    Logger.info("[PatternLearningEngine] Executing learning cycle #{state.learning_cycles + 1}")

    # Get all patterns and their recent outcomes
    all_patterns = get_all_tracked_patterns()

    # Update weights for all patterns
    Enum.each(all_patterns, &update_pattern_weights_from_history/1)

    # Decay exploration rate
    new_exploration_rate = state.exploration_rate * state.decay_factor

    updated_state = %{
      state
      | learning_cycles: state.learning_cycles + 1,
        exploration_rate: max(new_exploration_rate, 0.01),
        last_update: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info(
      "[PatternLearningEngine] Learning cycle complete. New exploration rate: #{updated_state.exploration_rate}"
    )

    {:noreply, updated_state}
  end

  @impl true
  def handle_cast({:reset_learning_data, domain_or_all}, state) do
    case domain_or_all do
      :all ->
        Logger.warning("[PatternLearningEngine] Resetting all learning data")
        :ets.delete_all_objects(@ets_table)
        :ets.delete_all_objects(@weight_table)

      domain when is_atom(domain) ->
        Logger.warning("[PatternLearningEngine] Resetting learning data for domain: #{domain}")
        reset_domain_data(domain)
    end

    {:noreply, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, LearningState.t()) ::
          {:reply, term(), LearningState.t()}
  def handle_call({:get_weights, domain}, _from, state) do
    weights = get_domain_pattern_weights(domain)
    {:reply, weights, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      patterns_tracked: state.patterns_tracked,
      learning_cycles: state.learning_cycles,
      learning_rate: state.learning_rate,
      exploration_rate: state.exploration_rate,
      success_rate: calculate_overall_success_rate(),
      domain_performance: calculate_domain_performance(),
      last_update: state.last_update,
      top_patterns: get_top_performing_patterns(10),
      pattern_count: count_tracked_patterns()
    }

    {:reply, stats, state}
  end

  # Private helper functions

  @spec update_pattern_weight(String.t(), PatternOutcome.t(), LearningState.t()) ::
          LearningState.t()
  defp update_pattern_weight(pattern_fingerprint, outcome_record, state) do
    # Get current weight (default to 0.5 for new patterns)
    current_weight = get_pattern_weight(pattern_fingerprint, outcome_record.domain)

    # Calculate reward based on outcome
    reward = calculate_outcome_reward(outcome_record)

    # Update weight using reinforcement learning formula
    # new_weight = current_weight + learning_rate * (reward - current_weight)
    new_weight = current_weight + state.learning_rate * (reward - current_weight)

    # Clamp weight between 0.0 and 1.0
    clamped_weight = max(0.0, min(1.0, new_weight))

    # Store updated weight
    weight_key = {pattern_fingerprint, outcome_record.domain}

    weight_record = %{
      pattern_fingerprint: pattern_fingerprint,
      domain: outcome_record.domain,
      weight: clamped_weight,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
      outcome_count: get_pattern_outcome_count(pattern_fingerprint, outcome_record.domain) + 1
    }

    :ets.insert(@weight_table, {weight_key, weight_record})

    state
  end

  @spec calculate_outcome_reward(PatternOutcome.t()) :: float()
  defp calculate_outcome_reward(%PatternOutcome{
         outcome: outcome,
         confidence: confidence,
         user_validation: validation
       }) do
    # Base reward from outcome
    outcome_reward =
      case outcome do
        :success -> 1.0
        :partial_success -> 0.6
        :failure -> 0.0
        :timeout -> 0.2
        :rejected -> 0.0
      end

    # Confidence modifier
    confidence_modifier =
      case confidence do
        nil -> 1.0
        conf when conf >= @confidence_threshold -> 1.1
        conf when conf >= 0.5 -> 1.0
        _ -> 0.9
      end

    # User validation modifier
    validation_modifier =
      case validation do
        :positive -> 1.2
        :neutral -> 1.0
        :negative -> 0.7
        _ -> 1.0
      end

    outcome_reward * confidence_modifier * validation_modifier
  end

  @spec get_pattern_weight(String.t(), atom()) :: float()
  defp get_pattern_weight(pattern_fingerprint, domain) do
    weight_key = {pattern_fingerprint, domain}

    case :ets.lookup(@weight_table, weight_key) do
      [{^weight_key, %{weight: weight}}] -> weight
      # Default weight for new patterns
      [] -> 0.5
    end
  end

  @spec get_domain_pattern_weights(atom()) :: map()
  defp get_domain_pattern_weights(domain) do
    # Get all patterns for the specified domain
    pattern_weights =
      :ets.foldl(
        fn
          {{pattern_fingerprint, ^domain}, %{weight: weight}}, acc ->
            Map.put(acc, pattern_fingerprint, weight)

          _, acc ->
            acc
        end,
        %{},
        @weight_table
      )

    pattern_weights
  end

  @spec get_pattern_outcome_count(String.t(), atom()) :: non_neg_integer()
  defp get_pattern_outcome_count(pattern_fingerprint, domain) do
    :ets.foldl(
      fn
        {{^pattern_fingerprint, _timestamp}, %PatternOutcome{domain: ^domain}}, acc ->
          acc + 1

        _, acc ->
          acc
      end,
      0,
      @ets_table
    )
  end

  @spec get_all_tracked_patterns() :: [String.t()]
  defp get_all_tracked_patterns do
    :ets.foldl(
      fn
        {{pattern_fingerprint, _}, _}, acc ->
          [pattern_fingerprint | acc]

        _, acc ->
          acc
      end,
      [],
      @weight_table
    )
    |> Enum.uniq()
  end

  @spec update_pattern_weights_from_history(String.t()) :: :ok
  defp update_pattern_weights_from_history(pattern_fingerprint) do
    # Get recent outcomes for this pattern (last 100)
    recent_outcomes = get_recent_pattern_outcomes(pattern_fingerprint, 100)

    # Calculate success rate and update weights accordingly
    # Minimum outcomes for statistical relevance
    if recent_outcomes != [] do
      # Update weights for each domain this pattern appears in
      recent_outcomes
      |> Enum.group_by(& &1.domain)
      |> Enum.each(fn {domain, domain_outcomes} ->
        domain_success_rate = calculate_pattern_success_rate(domain_outcomes)
        adjust_pattern_weight_for_success_rate(pattern_fingerprint, domain, domain_success_rate)
      end)
    end

    :ok
  end

  @spec get_recent_pattern_outcomes(String.t(), non_neg_integer()) :: [PatternOutcome.t()]
  defp get_recent_pattern_outcomes(pattern_fingerprint, limit) do
    :ets.foldl(
      fn
        {{^pattern_fingerprint, _timestamp}, outcome_record}, acc ->
          [outcome_record | acc]

        _, acc ->
          acc
      end,
      [],
      @ets_table
    )
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(limit)
  end

  @spec calculate_pattern_success_rate([PatternOutcome.t()]) :: float()
  defp calculate_pattern_success_rate([]), do: 0.5

  defp calculate_pattern_success_rate(outcomes) do
    success_count =
      Enum.count(outcomes, fn outcome ->
        outcome.outcome in [:success, :partial_success]
      end)

    success_count / Enum.count(outcomes)
  end

  @spec adjust_pattern_weight_for_success_rate(String.t(), atom(), float()) :: :ok
  defp adjust_pattern_weight_for_success_rate(pattern_fingerprint, domain, success_rate) do
    weight_key = {pattern_fingerprint, domain}

    case :ets.lookup(@weight_table, weight_key) do
      [{^weight_key, weight_record}] ->
        # Adjust weight based on success rate
        # Gradual adjustment
        adjustment_factor = (success_rate - 0.5) * 0.1
        new_weight = max(0.0, min(1.0, weight_record.weight + adjustment_factor))

        updated_record = %{
          weight_record
          | weight: new_weight,
            last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@weight_table, {weight_key, updated_record})

      [] ->
        # Create new weight record
        weight_record = %{
          pattern_fingerprint: pattern_fingerprint,
          domain: domain,
          weight: success_rate,
          last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
          outcome_count: 1
        }

        :ets.insert(@weight_table, {weight_key, weight_record})
    end

    :ok
  end

  @spec calculate_overall_success_rate() :: float()
  defp calculate_overall_success_rate do
    all_outcomes =
      :ets.foldl(fn {_, outcome_record}, acc -> [outcome_record | acc] end, [], @ets_table)

    case all_outcomes do
      [] -> 0.0
      outcomes -> calculate_pattern_success_rate(outcomes)
    end
  end

  @spec calculate_domain_performance() :: map()
  defp calculate_domain_performance do
    # Group outcomes by domain and calculate performance
    domain_outcomes =
      :ets.foldl(
        fn
          {_, %PatternOutcome{domain: domain} = outcome}, acc ->
            domain_list = Map.get(acc, domain, [])
            Map.put(acc, domain, [outcome | domain_list])
        end,
        %{},
        @ets_table
      )

    Map.new(domain_outcomes, fn {domain, outcomes} ->
      {domain, calculate_pattern_success_rate(outcomes)}
    end)
  end

  @spec get_top_performing_patterns(non_neg_integer()) :: [map()]
  defp get_top_performing_patterns(limit) do
    :ets.foldl(fn {_, weight_record}, acc -> [weight_record | acc] end, [], @weight_table)
    |> Enum.sort_by(& &1.weight, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn record ->
      %{
        pattern_fingerprint: record.pattern_fingerprint,
        domain: record.domain,
        weight: record.weight,
        outcome_count: record.outcome_count
      }
    end)
  end

  @spec count_tracked_patterns() :: non_neg_integer()
  defp count_tracked_patterns do
    # @weight_table is created in init/1 and read here from handle_call/3.
    EtsInfo.size!(@weight_table)
  end

  @spec reset_domain_data(atom()) :: :ok
  defp reset_domain_data(domain) do
    # Delete outcomes for the domain
    :ets.foldl(
      fn
        {key, %PatternOutcome{domain: ^domain}}, acc ->
          :ets.delete(@ets_table, key)
          acc

        _, acc ->
          acc
      end,
      :ok,
      @ets_table
    )

    # Delete weights for the domain
    :ets.foldl(
      fn
        {{_pattern, ^domain} = key, _}, acc ->
          :ets.delete(@weight_table, key)
          acc

        _, acc ->
          acc
      end,
      :ok,
      @weight_table
    )

    :ok
  end
end
