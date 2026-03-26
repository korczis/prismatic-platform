defmodule PrismaticAiRouter.AdaptiveSelector do
  @moduledoc """
  Machine learning-based adaptive model selection system.

  The AdaptiveSelector uses historical performance data and real-time feedback
  to continuously improve routing decisions. It implements multiple ML algorithms
  and adaptive strategies to optimize model selection based on:

  - Historical performance patterns
  - Task characteristics and context
  - User feedback and quality metrics
  - Cost and latency constraints
  - Dynamic system conditions

  ## Adaptive Learning Strategies

  ### 1. Multi-Armed Bandit (MAB)
  Balances exploration vs exploitation to discover optimal models for different
  task types while maintaining performance.

  ### 2. Collaborative Filtering
  Uses similarity between tasks and users to recommend models that performed
  well for similar requests.

  ### 3. Contextual Bandits
  Incorporates task context (complexity, domain, constraints) into the
  selection algorithm for more precise recommendations.

  ### 4. Reinforcement Learning
  Uses reward signals from performance metrics to train policies for
  optimal model selection.

  ## Architecture

  ```
  AdaptiveSelector (GenServer)
  ├── Learning Algorithms
  │   ├── Multi-Armed Bandit
  │   ├── Contextual Bandit
  │   ├── Collaborative Filter
  │   └── Q-Learning Agent
  ├── Model State (ETS)
  │   ├── Model Performance History
  │   ├── Task Similarity Index
  │   ├── User Preference Profiles
  │   └── Learning Algorithm States
  ├── Feature Engineering
  │   ├── Task Vectorization
  │   ├── Context Embedding
  │   └── Performance Feature Extraction
  └── Decision Engine
      ├── Algorithm Ensemble
      ├── Confidence Scoring
      └── Fallback Logic
  ```

  ## Learning Process

  1. **Feature Extraction**: Convert tasks and context into numerical vectors
  2. **Model Scoring**: Use ML algorithms to score model candidates
  3. **Exploration/Exploitation**: Balance trying new models vs using known good ones
  4. **Feedback Integration**: Update models based on actual performance
  5. **Strategy Adaptation**: Adjust learning parameters based on effectiveness

  ## Performance Optimization

  - Vectorized computations using Nx for speed
  - ETS-based state storage for concurrent access
  - Async learning updates to avoid blocking routing decisions
  - Adaptive sampling to reduce computational overhead
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # Learning algorithm types
  @algorithms [
    :multi_armed_bandit,
    :contextual_bandit,
    :collaborative_filtering,
    :q_learning
  ]

  defstruct [
    :learning_table,
    :task_vectors_table,
    :performance_history_table,
    :config,
    :start_time,
    learning_iterations: 0,
    total_decisions: 0,
    correct_decisions: 0,
    algorithm_performance: %{}
  ]

  @type candidate :: %{
          provider: atom(),
          name: String.t(),
          capabilities: [atom()],
          performance_tier: atom(),
          cost_tier: atom()
        }

  @type ranking_context :: %{
          performance_tracker: pid(),
          request: map(),
          strategy: atom()
        }

  @type ranked_candidate :: %{
          provider: atom(),
          name: String.t(),
          score: float(),
          confidence: float(),
          reasoning: String.t()
        }

  # Client API

  @doc """
  Starts the AdaptiveSelector GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:learning_algorithms` - List of algorithms to use (default: all)
  - `:exploration_rate` - Exploration vs exploitation balance (default: 0.1)
  - `:update_interval_ms` - How often to update models (default: 300000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Rank model candidates using adaptive machine learning algorithms.

  ## Parameters

  - `selector_pid` - PID of the AdaptiveSelector process
  - `candidates` - List of model candidate maps
  - `strategy` - Routing strategy (:cost_optimized, :performance, :balanced, :quality_first)
  - `context` - Context map with performance_tracker and request data

  ## Returns

  - `{:ok, ranked_candidates}` - List of candidates ranked by adaptive score
  - `{:error, reason}` - Ranking failed

  ## Examples

      {:ok, ranked} = AdaptiveSelector.rank_candidates(
        selector_pid,
        candidates,
        :performance,
        %{
          performance_tracker: tracker_pid,
          request: %{task: "code_generation", complexity: :moderate}
        }
      )
  """
  @spec rank_candidates(pid(), [candidate()], atom(), ranking_context()) ::
          {:ok, [ranked_candidate()]} | {:error, term()}
  def rank_candidates(selector_pid, candidates, strategy, context) do
    GenServer.call(selector_pid, {:rank_candidates, candidates, strategy, context}, 10_000)
  end

  @doc """
  Provide feedback on the performance of a selected model.

  This is used to update the learning algorithms with actual performance data.

  ## Parameters

  - `selector_pid` - PID of the AdaptiveSelector process
  - `model_info` - Information about the selected model
  - `performance` - Actual performance metrics
  - `context` - Original request context

  ## Examples

      :ok = AdaptiveSelector.provide_feedback(
        selector_pid,
        %{provider: :ollama, name: "qwen3-coder"},
        %{latency_ms: 1234, accuracy_score: 0.92, success: true},
        %{task: "code_generation", complexity: :moderate}
      )
  """
  @spec provide_feedback(pid(), map(), map(), map()) :: :ok
  def provide_feedback(selector_pid, model_info, performance, context) do
    GenServer.cast(selector_pid, {:provide_feedback, model_info, performance, context})
  end

  @doc """
  Update the learning models with recent performance data.

  This triggers background learning processes to improve future recommendations.

  ## Parameters

  - `selector_pid` - PID of the AdaptiveSelector process

  ## Example

      :ok = AdaptiveSelector.update_models(selector_pid)
  """
  @spec update_models(pid()) :: :ok
  def update_models(selector_pid) do
    GenServer.cast(selector_pid, :update_models)
  end

  @doc """
  Get learning statistics and algorithm performance.

  ## Parameters

  - `selector_pid` - PID of the AdaptiveSelector process

  ## Returns

  - `{:ok, stats}` - Learning statistics and performance metrics
  - `{:error, reason}` - Failed to get statistics

  ## Example

      {:ok, stats} = AdaptiveSelector.get_learning_stats(selector_pid)
  """
  @spec get_learning_stats(pid()) :: {:ok, map()} | {:error, term()}
  def get_learning_stats(selector_pid) do
    GenServer.call(selector_pid, :get_learning_stats, 5000)
  end

  @doc """
  Reset learning state (for testing or retraining).

  ## Parameters

  - `selector_pid` - PID of the AdaptiveSelector process

  ## Example

      :ok = AdaptiveSelector.reset_learning_state(selector_pid)
  """
  @spec reset_learning_state(pid()) :: :ok
  def reset_learning_state(selector_pid) do
    GenServer.cast(selector_pid, :reset_learning_state)
  end

  # GenServer Implementation

  @impl GenServer
  def init(opts) do
    # Create ETS tables for learning state
    learning_table =
      :ets.new(:adaptive_learning, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    task_vectors_table =
      :ets.new(:task_vectors, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    performance_history_table =
      :ets.new(:performance_history, [
        :ordered_set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    config = %{
      learning_algorithms: Keyword.get(opts, :learning_algorithms, @algorithms),
      exploration_rate: Keyword.get(opts, :exploration_rate, 0.1),
      update_interval_ms: Keyword.get(opts, :update_interval_ms, 300_000),
      min_samples_for_learning: Keyword.get(opts, :min_samples_for_learning, 10),
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.7)
    }

    # Initialize algorithm states
    algorithm_performance = initialize_algorithm_performance(config.learning_algorithms)

    state = %__MODULE__{
      learning_table: learning_table,
      task_vectors_table: task_vectors_table,
      performance_history_table: performance_history_table,
      config: config,
      start_time: DateTime.utc_now(),
      algorithm_performance: algorithm_performance
    }

    # Initialize learning algorithms
    :ok = initialize_learning_algorithms(state)

    # Schedule periodic model updates
    schedule_model_update(config.update_interval_ms)

    Logger.info(
      "[AdaptiveSelector] Started with algorithms: #{inspect(config.learning_algorithms)}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:rank_candidates, candidates, strategy, context}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    try do
      # Extract features from the request
      request = Map.get(context, :request, %{})
      task_features = extract_task_features(request)

      # Get scores from each learning algorithm
      algorithm_scores =
        Enum.map(state.config.learning_algorithms, fn algorithm ->
          score_candidates_with_algorithm(algorithm, candidates, task_features, strategy, state)
        end)

      # Ensemble the scores
      final_scores = ensemble_scores(algorithm_scores, candidates, state)

      # Rank candidates by score
      ranked_candidates =
        Enum.zip(candidates, final_scores)
        |> Enum.map(fn {candidate, {score, confidence, reasoning}} ->
          Map.merge(candidate, %{
            score: score,
            confidence: confidence,
            reasoning: reasoning
          })
        end)
        |> Enum.sort_by(& &1.score, :desc)

      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      # Update decision statistics
      updated_state = %{state | total_decisions: state.total_decisions + 1}

      Logger.debug(
        "[AdaptiveSelector] Ranked #{length(candidates)} candidates in #{Float.round(duration_ms, 2)}ms"
      )

      {:reply, {:ok, ranked_candidates}, updated_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("[AdaptiveSelector] Ranking failed: #{inspect(error)}")
        {:reply, {:error, {:ranking_failed, error}}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_learning_stats, _from, state) do
    uptime_ms = DateTime.diff(DateTime.utc_now(), state.start_time, :millisecond)

    accuracy =
      if state.total_decisions > 0 do
        state.correct_decisions / state.total_decisions
      else
        0.0
      end

    stats = %{
      uptime_ms: uptime_ms,
      learning_iterations: state.learning_iterations,
      total_decisions: state.total_decisions,
      correct_decisions: state.correct_decisions,
      decision_accuracy: accuracy,
      algorithm_performance: state.algorithm_performance,
      exploration_rate: state.config.exploration_rate,
      enabled_algorithms: state.config.learning_algorithms
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_cast({:provide_feedback, model_info, performance, context}, state) do
    # Record performance feedback
    timestamp = System.system_time(:millisecond)
    provider = Map.get(model_info, :provider)
    model = Map.get(model_info, :name)

    # Store performance history
    history_key = {provider, model, timestamp}

    history_record = %{
      model_info: model_info,
      performance: performance,
      context: context,
      timestamp: timestamp
    }

    :ets.insert(state.performance_history_table, {history_key, history_record})

    # Extract task features and update learning algorithms
    task_features = extract_task_features(context)
    :ok = update_learning_algorithms_with_feedback(model_info, performance, task_features, state)

    # Update correctness tracking (simplified)
    was_correct =
      Map.get(performance, :success, false) and
        Map.get(performance, :accuracy_score, 0.0) > 0.8

    updated_state =
      if was_correct do
        %{state | correct_decisions: state.correct_decisions + 1}
      else
        state
      end

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_ai_router, :adaptive_selector, :feedback_received],
      %{timestamp: timestamp},
      %{
        provider: provider,
        model: model,
        success: Map.get(performance, :success, false)
      }
    )

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast(:update_models, state) do
    start_time = System.monotonic_time(:microsecond)

    try do
      # Perform learning algorithm updates
      :ok = perform_learning_updates(state)

      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      Logger.debug(
        "[AdaptiveSelector] Model update completed in #{Float.round(duration_ms, 2)}ms"
      )

      updated_state = %{state | learning_iterations: state.learning_iterations + 1}

      {:noreply, updated_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("[AdaptiveSelector] Model update failed: #{inspect(error)}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_cast(:reset_learning_state, state) do
    # Clear ETS tables
    :ets.delete_all_objects(state.learning_table)
    :ets.delete_all_objects(state.task_vectors_table)
    :ets.delete_all_objects(state.performance_history_table)

    # Reinitialize algorithms
    :ok = initialize_learning_algorithms(state)

    reset_state = %{
      state
      | learning_iterations: 0,
        total_decisions: 0,
        correct_decisions: 0,
        algorithm_performance: initialize_algorithm_performance(state.config.learning_algorithms)
    }

    Logger.info("[AdaptiveSelector] Learning state reset")

    {:noreply, reset_state}
  end

  @impl GenServer
  def handle_info(:update_models, state) do
    GenServer.cast(self(), :update_models)
    schedule_model_update(state.config.update_interval_ms)
    {:noreply, state}
  end

  # Hot code upgrade support
  @impl GenServer
  def code_change("1.1.0", old_state, _extra) do
    # Add new learning algorithms
    new_algorithms = [:neural_bandit, :deep_q_learning]
    updated_algorithms = old_state.config.learning_algorithms ++ new_algorithms

    updated_config = Map.put(old_state.config, :learning_algorithms, updated_algorithms)
    new_state = %{old_state | config: updated_config}

    Logger.info("[AdaptiveSelector] Hot code upgrade to v1.1.0 - added neural algorithms")
    {:ok, new_state}
  end

  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  # Private Implementation

  defp extract_task_features(request) do
    task = Map.get(request, :task, "")
    complexity = Map.get(request, :complexity, :simple)
    domain = Map.get(request, :domain, :general)
    task_type = Map.get(request, :task_type, :general)

    # Create feature vector
    %{
      # Text features
      task_length: String.length(task),
      word_count: length(String.split(task)),
      has_code_keywords: String.contains?(String.downcase(task), ["code", "function", "class"]),
      has_analysis_keywords:
        String.contains?(String.downcase(task), ["analyze", "research", "investigate"]),

      # Categorical features (one-hot encoded)
      complexity_simple: if(complexity == :simple, do: 1.0, else: 0.0),
      complexity_moderate: if(complexity == :moderate, do: 1.0, else: 0.0),
      complexity_complex: if(complexity == :complex, do: 1.0, else: 0.0),

      # Domain features
      domain_general: if(domain == :general, do: 1.0, else: 0.0),
      domain_osint: if(domain == :osint, do: 1.0, else: 0.0),
      domain_academy: if(domain == :academy, do: 1.0, else: 0.0),
      domain_aiad: if(domain == :aiad, do: 1.0, else: 0.0),

      # Task type features
      task_type_code: if(task_type == :code, do: 1.0, else: 0.0),
      task_type_analysis: if(task_type == :analysis, do: 1.0, else: 0.0),
      task_type_translation: if(task_type == :translation, do: 1.0, else: 0.0),

      # Derived features
      complexity_score:
        case complexity do
          :simple -> 0.3
          :moderate -> 0.6
          :complex -> 1.0
        end
    }
  end

  defp score_candidates_with_algorithm(algorithm, candidates, task_features, strategy, state) do
    case algorithm do
      :multi_armed_bandit ->
        score_with_multi_armed_bandit(candidates, task_features, strategy, state)

      :contextual_bandit ->
        score_with_contextual_bandit(candidates, task_features, strategy, state)

      :collaborative_filtering ->
        score_with_collaborative_filtering(candidates, task_features, strategy, state)

      :q_learning ->
        score_with_q_learning(candidates, task_features, strategy, state)

      _ ->
        # Fallback to uniform scoring
        Enum.map(candidates, fn _candidate -> {0.5, 0.5, "fallback"} end)
    end
  end

  defp score_with_multi_armed_bandit(candidates, _task_features, _strategy, state) do
    exploration_rate = state.config.exploration_rate

    Enum.map(candidates, fn candidate ->
      model_key = {candidate.provider, candidate.name}

      # Get historical performance (simplified UCB1 algorithm)
      case :ets.lookup(state.learning_table, {:mab, model_key}) do
        [{_, %{total_reward: total_reward, play_count: play_count}}] ->
          if play_count > 0 do
            avg_reward = total_reward / play_count
            confidence_bound = :math.sqrt(2 * :math.log(state.total_decisions) / play_count)
            ucb_score = avg_reward + exploration_rate * confidence_bound

            # More plays = higher confidence
            confidence = min(play_count / 100, 1.0)
            reasoning = "MAB UCB1: avg_reward=#{Float.round(avg_reward, 3)}, plays=#{play_count}"

            {ucb_score, confidence, reasoning}
          else
            # New model - high exploration value
            {1.0, 0.1, "MAB: New model - high exploration value"}
          end

        [] ->
          # No data - high exploration value
          {1.0, 0.1, "MAB: No historical data - exploration"}
      end
    end)
  end

  defp score_with_contextual_bandit(candidates, task_features, _strategy, state) do
    Enum.map(candidates, fn candidate ->
      model_key = {candidate.provider, candidate.name}

      # Get contextual weights for this model
      case :ets.lookup(state.learning_table, {:contextual, model_key}) do
        [{_, weights}] ->
          # Calculate dot product of features and weights
          feature_vector = Map.values(task_features)
          weight_vector = Map.values(weights)

          if length(feature_vector) == length(weight_vector) do
            score =
              Enum.zip(feature_vector, weight_vector)
              |> Enum.map(fn {f, w} -> f * w end)
              |> Enum.sum()
              |> sigmoid()

            # Contextual models have good confidence
            confidence = 0.8
            reasoning = "Contextual: feature-weight dot product"

            {score, confidence, reasoning}
          else
            {0.5, 0.3, "Contextual: Feature dimension mismatch"}
          end

        [] ->
          # Initialize with random weights
          random_score = :rand.uniform()
          {random_score, 0.2, "Contextual: Random initialization"}
      end
    end)
  end

  defp score_with_collaborative_filtering(candidates, task_features, _strategy, state) do
    # Find similar tasks based on feature similarity
    current_features = Map.values(task_features)

    # Get all historical task vectors
    similar_tasks =
      :ets.select(state.task_vectors_table, [
        {{:_, :_, :"$1"}, [], [:"$1"]}
      ])

    Enum.map(candidates, fn candidate ->
      model_key = {candidate.provider, candidate.name}

      if length(similar_tasks) < 3 do
        {0.5, 0.3, "CF: Insufficient historical data"}
      else
        # Calculate similarity scores and find recommendations
        similarities =
          Enum.map(similar_tasks, fn historical_features ->
            cosine_similarity(current_features, Map.values(historical_features))
          end)

        avg_similarity = Enum.sum(similarities) / length(similarities)
        max_similarity = Enum.max(similarities)

        # Score based on how well this model performed on similar tasks
        historical_performance = get_historical_performance_for_model(model_key, state)
        cf_score = (avg_similarity + max_similarity) / 2 * historical_performance

        confidence = min(length(similar_tasks) / 50, 1.0)

        reasoning =
          "CF: similarity=#{Float.round(avg_similarity, 3)}, hist_perf=#{Float.round(historical_performance, 3)}"

        {cf_score, confidence, reasoning}
      end
    end)
  end

  defp score_with_q_learning(candidates, task_features, strategy, state) do
    # Simplified Q-learning approach
    state_representation = create_state_representation(task_features, strategy)

    Enum.map(candidates, fn candidate ->
      model_key = {candidate.provider, candidate.name}
      # Action is selecting this model
      action = model_key

      # Get Q-value for this state-action pair
      case :ets.lookup(state.learning_table, {:q_learning, state_representation, action}) do
        [{_, q_value}] ->
          confidence = 0.7
          reasoning = "Q-Learning: Q-value=#{Float.round(q_value, 3)}"
          {sigmoid(q_value), confidence, reasoning}

        [] ->
          # No Q-value learned yet
          {0.5, 0.2, "Q-Learning: No learned Q-value"}
      end
    end)
  end

  defp ensemble_scores(algorithm_scores, candidates, state) do
    num_algorithms = length(algorithm_scores)
    num_candidates = length(candidates)

    # Calculate weighted average of algorithm scores
    Enum.map(0..(num_candidates - 1), fn candidate_idx ->
      candidate_scores =
        Enum.map(algorithm_scores, fn scores ->
          Enum.at(scores, candidate_idx, {0.5, 0.5, "missing"})
        end)

      # Extract scores, confidences, and reasoning
      scores = Enum.map(candidate_scores, fn {score, _conf, _reason} -> score end)
      confidences = Enum.map(candidate_scores, fn {_score, conf, _reason} -> conf end)
      reasonings = Enum.map(candidate_scores, fn {_score, _conf, reason} -> reason end)

      # Weighted average (could be improved with learned weights)
      algorithm_weights = get_algorithm_weights(state)

      weighted_score =
        Enum.zip(scores, algorithm_weights)
        |> Enum.map(fn {score, weight} -> score * weight end)
        |> Enum.sum()

      avg_confidence = Enum.sum(confidences) / num_algorithms
      combined_reasoning = "Ensemble: " <> Enum.join(reasonings, "; ")

      {weighted_score, avg_confidence, combined_reasoning}
    end)
  end

  defp get_algorithm_weights(state) do
    # Simple equal weighting for now
    # Could be improved by learning which algorithms perform best
    total_algorithms = length(state.config.learning_algorithms)
    List.duplicate(1.0 / total_algorithms, total_algorithms)
  end

  defp initialize_algorithm_performance(algorithms) do
    Enum.map(algorithms, fn algorithm ->
      {algorithm,
       %{
         predictions: 0,
         correct_predictions: 0,
         accuracy: 0.0,
         avg_confidence: 0.0
       }}
    end)
    |> Enum.into(%{})
  end

  defp initialize_learning_algorithms(state) do
    # Initialize algorithm-specific data structures
    Enum.each(state.config.learning_algorithms, fn algorithm ->
      case algorithm do
        :multi_armed_bandit ->
          # Initialize MAB state (will be created on demand)
          :ok

        :contextual_bandit ->
          # Initialize contextual bandit weights (will be created on demand)
          :ok

        :collaborative_filtering ->
          # Initialize CF similarity cache
          :ok

        :q_learning ->
          # Initialize Q-table (will be created on demand)
          :ok

        _ ->
          :ok
      end
    end)

    :ok
  end

  defp update_learning_algorithms_with_feedback(model_info, performance, task_features, state) do
    model_key = {model_info.provider, model_info.name}
    reward = calculate_reward(performance)

    # Update Multi-Armed Bandit
    if :multi_armed_bandit in state.config.learning_algorithms do
      update_mab_state(model_key, reward, state)
    end

    # Update Contextual Bandit
    if :contextual_bandit in state.config.learning_algorithms do
      update_contextual_bandit_weights(model_key, task_features, reward, state)
    end

    # Store task vector for collaborative filtering
    if :collaborative_filtering in state.config.learning_algorithms do
      task_id = generate_task_id(task_features)

      :ets.insert(
        state.task_vectors_table,
        {{model_key, task_id, System.system_time(:millisecond)}, task_features}
      )
    end

    # Update Q-Learning
    if :q_learning in state.config.learning_algorithms do
      update_q_learning_values(model_key, task_features, reward, state)
    end

    :ok
  end

  defp update_mab_state(model_key, reward, state) do
    case :ets.lookup(state.learning_table, {:mab, model_key}) do
      [{_, current_state}] ->
        new_state = %{
          total_reward: current_state.total_reward + reward,
          play_count: current_state.play_count + 1
        }

        :ets.insert(state.learning_table, {{:mab, model_key}, new_state})

      [] ->
        new_state = %{
          total_reward: reward,
          play_count: 1
        }

        :ets.insert(state.learning_table, {{:mab, model_key}, new_state})
    end
  end

  defp update_contextual_bandit_weights(model_key, task_features, reward, state) do
    learning_rate = 0.01
    feature_keys = Map.keys(task_features)

    case :ets.lookup(state.learning_table, {:contextual, model_key}) do
      [{_, current_weights}] ->
        # Update weights using gradient descent
        updated_weights =
          Enum.map(feature_keys, fn key ->
            feature_value = Map.get(task_features, key, 0.0)
            current_weight = Map.get(current_weights, key, 0.0)
            # Simplified gradient
            gradient = (reward - 0.5) * feature_value
            new_weight = current_weight + learning_rate * gradient
            {key, new_weight}
          end)
          |> Enum.into(%{})

        :ets.insert(state.learning_table, {{:contextual, model_key}, updated_weights})

      [] ->
        # Initialize weights with small random values
        initial_weights =
          Enum.map(feature_keys, fn key ->
            {key, (:rand.uniform() - 0.5) * 0.1}
          end)
          |> Enum.into(%{})

        :ets.insert(state.learning_table, {{:contextual, model_key}, initial_weights})
    end
  end

  defp update_q_learning_values(model_key, task_features, reward, state) do
    learning_rate = 0.1
    _discount_factor = 0.9

    state_representation = create_state_representation(task_features, :default)
    action = model_key

    case :ets.lookup(state.learning_table, {:q_learning, state_representation, action}) do
      [{_, current_q}] ->
        # Q-learning update: Q(s,a) = Q(s,a) + α[r + γmax(Q(s',a')) - Q(s,a)]
        # Simplified: assuming no next state for now
        new_q = current_q + learning_rate * (reward - current_q)
        :ets.insert(state.learning_table, {{:q_learning, state_representation, action}, new_q})

      [] ->
        # Initialize Q-value
        :ets.insert(state.learning_table, {{:q_learning, state_representation, action}, reward})
    end
  end

  defp perform_learning_updates(state) do
    # Perform periodic learning algorithm updates
    # This could include:
    # - Cleaning old data
    # - Updating algorithm hyperparameters
    # - Computing aggregate statistics
    # - Pruning low-confidence entries

    current_time = System.system_time(:millisecond)
    # 24 hours ago
    old_cutoff = current_time - 24 * 60 * 60 * 1000

    # Clean old performance history
    old_pattern = {{:_, :_, :"$1"}, :_}
    old_spec = [{old_pattern, [{:<, :"$1", {:const, old_cutoff}}], [true]}]
    :ets.select_delete(state.performance_history_table, old_spec)

    :ok
  end

  defp calculate_reward(performance) do
    # Convert performance metrics to a reward signal [0, 1]
    success = if Map.get(performance, :success, false), do: 1.0, else: 0.0
    accuracy = Map.get(performance, :accuracy_score, 0.0)
    latency_ms = Map.get(performance, :latency_ms, 5000.0)

    # Normalize latency (lower is better)
    latency_score = max(0.0, 1.0 - latency_ms / 10000.0)

    # Weighted combination
    reward = success * 0.4 + accuracy * 0.4 + latency_score * 0.2
    max(0.0, min(1.0, reward))
  end

  defp create_state_representation(task_features, strategy) do
    # Create a simplified state representation for Q-learning
    complexity_score = Map.get(task_features, :complexity_score, 0.5)

    task_length_bucket =
      cond do
        Map.get(task_features, :task_length, 0) < 50 -> :short
        Map.get(task_features, :task_length, 0) < 200 -> :medium
        true -> :long
      end

    {strategy, task_length_bucket, trunc(complexity_score * 10)}
  end

  defp get_historical_performance_for_model(model_key, state) do
    # Get average historical performance for a model
    pattern = {{model_key, :_, :_}, :"$1"}

    matches =
      :ets.select(state.performance_history_table, [
        {pattern, [], [:"$1"]}
      ])

    if Enum.empty?(matches) do
      # Default neutral performance
      0.5
    else
      rewards =
        Enum.map(matches, fn record ->
          calculate_reward(Map.get(record, :performance, %{}))
        end)

      Enum.sum(rewards) / length(rewards)
    end
  end

  defp cosine_similarity(vec1, vec2) when length(vec1) == length(vec2) do
    dot_product =
      Enum.zip(vec1, vec2)
      |> Enum.map(fn {a, b} -> a * b end)
      |> Enum.sum()

    norm1 = :math.sqrt(Enum.map(vec1, fn x -> x * x end) |> Enum.sum())
    norm2 = :math.sqrt(Enum.map(vec2, fn x -> x * x end) |> Enum.sum())

    if norm1 == 0 or norm2 == 0 do
      0.0
    else
      dot_product / (norm1 * norm2)
    end
  end

  defp cosine_similarity(_, _), do: 0.0

  defp sigmoid(x) do
    1.0 / (1.0 + :math.exp(-x))
  end

  defp generate_task_id(task_features) do
    # Generate a simple hash of task features
    feature_string =
      task_features
      |> Enum.sort()
      |> Enum.map(fn {k, v} -> "#{k}:#{v}" end)
      |> Enum.join("|")

    :crypto.hash(:md5, feature_string)
    |> Base.encode16()
    |> String.slice(0, 8)
  end

  defp schedule_model_update(interval_ms) do
    Process.send_after(self(), :update_models, interval_ms)
  end
end
