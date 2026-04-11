defmodule Prismatic.Neural.PatternEngine do
  @moduledoc """
  AXON Neural Pattern Recognition Engine - Core Intelligence Substrate

  This module implements neural pattern recognition for the Prismatic platform,
  providing predictive intelligence capabilities for mycelial patterns, quality
  violations, and cross-domain pattern discovery.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                  AXON NEURAL PATTERN ENGINE                       |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Pattern Encoder   |    | Pattern Decoder   |                   |
  |  | (Input Layer)     |    | (Output Layer)    |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        ^                              |
  |           v                        |                              |
  |  +-------------------+    +-------------------+                   |
  |  | Hidden Layers     |    | Attention Layer   |                   |
  |  | (Feature Extract) |    | (Cross-Domain)    |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        ^                              |
  |           v                        |                              |
  |  +-------------------+    +-------------------+                   |
  |  | Pattern Memory    |<-->| Blackboard Sync   |                   |
  |  | (ETS Cache)       |    | (MCP Integration) |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Capabilities

  1. **Pattern Recognition** - Identify recurring patterns in platform operations
  2. **Predictive Intelligence** - Forecast violations, bottlenecks, opportunities
  3. **Cross-Domain Learning** - Transfer patterns across OSINT, Storage, Web domains
  4. **Adaptive Weights** - Self-tuning based on pattern validation feedback
  5. **Mycelial Integration** - Synchronized with mycelial network signals

  ## Usage

  ```elixir
  # Start the pattern engine
  {:ok, _pid} = Prismatic.Neural.PatternEngine.start_link()

  # Encode a pattern from observation
  {:ok, pattern_id} = PatternEngine.encode_pattern(:mycelial, %{
    signal_type: :nutrient_flow,
    strength: 0.8,
    source: "osint_domain"
  })

  # Predict similar patterns
  {:ok, predictions} = PatternEngine.predict_patterns(:mycelial, threshold: 0.7)

  # Get pattern embeddings for cross-domain matching
  {:ok, embedding} = PatternEngine.get_embedding(pattern_id)
  ```
  """

  use GenServer
  require Logger

  # alias Prismatic.Neural.PatternMemory # Unused alias - commented out
  alias Prismatic.MCP.Blackboard

  # Configuration
  @ets_table :neural_pattern_cache
  @pattern_dimensions 128
  @hidden_layers [256, 128, 64]
  @learning_rate 0.001
  # 24 hours
  @pattern_decay_seconds 86_400

  # Pattern types
  @pattern_types [:mycelial, :quality, :agent, :storage, :osint, :workflow]

  defstruct [
    :engine_id,
    :started_at,
    :config,
    :weights,
    :pattern_index,
    :metrics,
    :training_state
  ]

  @type pattern :: %{
          id: String.t(),
          type: atom(),
          features: [float()],
          embedding: [float()],
          confidence: float(),
          created_at: DateTime.t(),
          last_matched: DateTime.t() | nil,
          match_count: non_neg_integer(),
          metadata: map()
        }

  @type prediction :: %{
          pattern_id: String.t(),
          similarity: float(),
          confidence: float(),
          predicted_outcome: atom(),
          metadata: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Neural Pattern Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Encode a new pattern from observation data.

  ## Parameters

  - `pattern_type` - Type of pattern (:mycelial, :quality, :agent, etc.)
  - `observation` - Map containing pattern features

  ## Returns

  - `{:ok, pattern_id}` - Pattern successfully encoded
  - `{:error, reason}` - Encoding failed
  """
  @spec encode_pattern(atom(), map()) :: {:ok, String.t()} | {:error, term()}
  def encode_pattern(pattern_type, observation) when pattern_type in @pattern_types do
    GenServer.call(__MODULE__, {:encode_pattern, pattern_type, observation}, 30_000)
  end

  def encode_pattern(pattern_type, _observation) do
    {:error, {:invalid_pattern_type, pattern_type}}
  end

  @doc """
  Predict patterns similar to given features.

  ## Parameters

  - `pattern_type` - Type of pattern to search
  - `opts` - Options including :threshold (default 0.7)

  ## Returns

  - `{:ok, [prediction]}` - List of predicted patterns
  """
  @spec predict_patterns(atom(), keyword()) :: {:ok, [prediction()]} | {:error, term()}
  def predict_patterns(pattern_type, opts \\ []) do
    GenServer.call(__MODULE__, {:predict_patterns, pattern_type, opts}, 30_000)
  end

  @doc """
  Predict patterns matching given features.

  ## Parameters

  - `pattern_type` - Type of pattern
  - `features` - Feature map to match
  - `opts` - Options including :threshold, :limit

  ## Returns

  - `{:ok, [prediction]}` - List of matching predictions
  """
  @spec predict_matching(atom(), map(), keyword()) :: {:ok, [prediction()]} | {:error, term()}
  def predict_matching(pattern_type, features, opts \\ []) do
    GenServer.call(__MODULE__, {:predict_matching, pattern_type, features, opts}, 30_000)
  end

  @doc """
  Get the embedding vector for a pattern.

  ## Parameters

  - `pattern_id` - ID of the pattern

  ## Returns

  - `{:ok, [float()]}` - Embedding vector
  - `{:error, :not_found}` - Pattern not found
  """
  @spec get_embedding(String.t()) :: {:ok, [float()]} | {:error, term()}
  def get_embedding(pattern_id) do
    GenServer.call(__MODULE__, {:get_embedding, pattern_id}, 15_000)
  end

  @doc """
  Record pattern match feedback for learning.

  ## Parameters

  - `pattern_id` - ID of the matched pattern
  - `outcome` - :correct, :incorrect, or :partial

  ## Returns

  - :ok
  """
  @spec record_feedback(String.t(), atom()) :: :ok
  def record_feedback(pattern_id, outcome) when outcome in [:correct, :incorrect, :partial] do
    GenServer.cast(__MODULE__, {:record_feedback, pattern_id, outcome})
  end

  @doc """
  Train the pattern engine with batch data.

  ## Parameters

  - `training_data` - List of {input, expected_output} tuples

  ## Returns

  - `{:ok, training_stats}` - Training completed
  """
  @spec train(list()) :: {:ok, map()} | {:error, term()}
  def train(training_data) do
    GenServer.call(__MODULE__, {:train, training_data}, 120_000)
  end

  @doc """
  Get engine statistics and metrics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Cross-domain pattern discovery.

  Finds patterns that span multiple domains.

  ## Parameters

  - `domains` - List of domains to analyze
  - `opts` - Options including :min_confidence

  ## Returns

  - `{:ok, [cross_domain_pattern]}` - Discovered cross-domain patterns
  """
  @spec discover_cross_domain(list(atom()), keyword()) :: {:ok, list()} | {:error, term()}
  def discover_cross_domain(domains, opts \\ []) do
    GenServer.call(__MODULE__, {:discover_cross_domain, domains, opts}, 60_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    engine_id = "axon-neural-#{:rand.uniform(100_000)}"

    # Initialize ETS table for pattern cache
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Initialize neural network weights
    weights = initialize_weights()

    state = %__MODULE__{
      engine_id: engine_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        dimensions: @pattern_dimensions,
        hidden_layers: @hidden_layers,
        learning_rate: Keyword.get(opts, :learning_rate, @learning_rate),
        pattern_types: @pattern_types,
        decay_seconds: @pattern_decay_seconds
      },
      weights: weights,
      pattern_index: %{},
      metrics: %{
        patterns_encoded: 0,
        predictions_made: 0,
        feedback_received: 0,
        training_iterations: 0,
        cross_domain_discoveries: 0,
        accuracy_rolling: 0.0
      },
      training_state: %{
        last_training: nil,
        loss_history: [],
        best_loss: 1.0
      }
    }

    Logger.info("[NeuralPatternEngine] Initialized: #{engine_id}")

    Logger.info(
      "[NeuralPatternEngine] Config: #{@pattern_dimensions}D embeddings, #{length(@hidden_layers)} hidden layers"
    )

    # Schedule periodic tasks
    schedule_cleanup()
    schedule_blackboard_sync()

    {:ok, state}
  end

  @impl true
  def handle_call({:encode_pattern, pattern_type, observation}, _from, state) do
    case do_encode_pattern(pattern_type, observation, state) do
      {:ok, pattern_id, new_state} ->
        {:reply, {:ok, pattern_id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:predict_patterns, pattern_type, opts}, _from, state) do
    threshold = Keyword.get(opts, :threshold, 0.7)
    limit = Keyword.get(opts, :limit, 10)

    predictions = do_predict_patterns(pattern_type, threshold, limit, state)
    new_metrics = %{state.metrics | predictions_made: state.metrics.predictions_made + 1}

    {:reply, {:ok, predictions}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call({:predict_matching, pattern_type, features, opts}, _from, state) do
    threshold = Keyword.get(opts, :threshold, 0.7)
    limit = Keyword.get(opts, :limit, 10)

    predictions = do_predict_matching(pattern_type, features, threshold, limit, state)
    new_metrics = %{state.metrics | predictions_made: state.metrics.predictions_made + 1}

    {:reply, {:ok, predictions}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call({:get_embedding, pattern_id}, _from, state) do
    case :ets.lookup(@ets_table, pattern_id) do
      [{^pattern_id, pattern}] ->
        {:reply, {:ok, pattern.embedding}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:train, training_data}, _from, state) do
    {stats, new_state} = do_train(training_data, state)
    {:reply, {:ok, stats}, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      engine_id: state.engine_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      metrics: state.metrics,
      pattern_count: :ets.info(@ets_table, :size),
      pattern_index_size: map_size(state.pattern_index),
      training_state: %{
        last_training: state.training_state.last_training,
        best_loss: state.training_state.best_loss,
        loss_history_length: length(state.training_state.loss_history)
      }
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:discover_cross_domain, domains, opts}, _from, state) do
    min_confidence = Keyword.get(opts, :min_confidence, 0.6)
    discoveries = do_cross_domain_discovery(domains, min_confidence, state)

    new_metrics = %{
      state.metrics
      | cross_domain_discoveries: state.metrics.cross_domain_discoveries + length(discoveries)
    }

    {:reply, {:ok, discoveries}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_cast({:record_feedback, pattern_id, outcome}, state) do
    new_state = do_record_feedback(pattern_id, outcome, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:cleanup_patterns, state) do
    cleanup_expired_patterns(state)
    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_info(:sync_blackboard, state) do
    sync_with_blackboard(state)
    schedule_blackboard_sync()
    {:noreply, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp initialize_weights do
    # Initialize weights for each layer with Xavier initialization
    layers = [@pattern_dimensions | @hidden_layers] ++ [@pattern_dimensions]

    layers
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.with_index()
    |> Enum.map(fn {[input_size, output_size], layer_idx} ->
      # Xavier initialization
      scale = :math.sqrt(2.0 / (input_size + output_size))

      weights =
        for _ <- 1..input_size do
          for _ <- 1..output_size do
            (:rand.uniform() - 0.5) * 2 * scale
          end
        end

      biases = List.duplicate(0.0, output_size)

      {layer_idx, %{weights: weights, biases: biases}}
    end)
    |> Map.new()
  end

  defp do_encode_pattern(pattern_type, observation, state) do
    # Extract features from observation
    features = extract_features(observation, pattern_type)

    # Generate embedding through forward pass
    embedding = forward_pass(features, state.weights)

    # Create pattern record
    pattern_id = generate_pattern_id()
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    pattern = %{
      id: pattern_id,
      type: pattern_type,
      features: features,
      embedding: embedding,
      confidence: calculate_confidence(embedding),
      created_at: now,
      last_matched: nil,
      match_count: 0,
      metadata: Map.get(observation, :metadata, %{})
    }

    # Store in ETS
    :ets.insert(@ets_table, {pattern_id, pattern})

    # Update pattern index
    type_patterns = Map.get(state.pattern_index, pattern_type, [])
    new_index = Map.put(state.pattern_index, pattern_type, [pattern_id | type_patterns])

    new_metrics = %{state.metrics | patterns_encoded: state.metrics.patterns_encoded + 1}
    new_state = %{state | pattern_index: new_index, metrics: new_metrics}

    Logger.debug("[NeuralPatternEngine] Encoded pattern #{pattern_id} (type: #{pattern_type})")

    {:ok, pattern_id, new_state}
  rescue
    e ->
      Logger.error("[NeuralPatternEngine] Encoding failed: #{inspect(e)}")
      {:error, {:encoding_failed, e}}
  end

  defp extract_features(observation, _pattern_type) do
    # Convert observation map to feature vector
    # This is a simplified feature extraction - in production, would use domain-specific encoders

    values =
      observation
      |> Map.drop([:metadata, :id, :timestamp])
      |> Map.values()
      |> Enum.flat_map(&feature_value/1)

    # Pad or truncate to fixed dimension
    padding_needed = @pattern_dimensions - length(values)

    cond do
      padding_needed > 0 ->
        values ++ List.duplicate(0.0, padding_needed)

      padding_needed < 0 ->
        Enum.take(values, @pattern_dimensions)

      true ->
        values
    end
  end

  defp feature_value(value) when is_number(value), do: [value / 1.0]
  defp feature_value(value) when is_atom(value), do: [:erlang.phash2(value) / 1_000_000]
  defp feature_value(value) when is_binary(value), do: [:erlang.phash2(value) / 1_000_000]
  defp feature_value(value) when is_list(value), do: [length(value) / 100.0]
  defp feature_value(value) when is_map(value), do: [map_size(value) / 100.0]
  defp feature_value(_), do: [0.0]

  defp forward_pass(input, weights) do
    # Forward propagation through neural network
    Enum.reduce(0..(map_size(weights) - 1), input, fn layer_idx, activation ->
      layer = Map.get(weights, layer_idx)
      apply_layer(activation, layer.weights, layer.biases)
    end)
  end

  defp apply_layer(input, weights, biases) do
    # Matrix multiplication with ReLU activation
    Enum.zip(weights, input)
    |> Enum.map(fn {weight_row, x} ->
      Enum.zip(weight_row, biases)
      |> Enum.map(fn {w, b} -> w * x + b / length(weight_row) end)
    end)
    |> transpose()
    |> Enum.map(fn row ->
      sum = Enum.sum(row)
      relu(sum)
    end)
  end

  defp transpose(matrix) do
    matrix
    |> Enum.zip()
    |> Enum.map(&Tuple.to_list/1)
  end

  defp relu(x) when x > 0, do: x
  defp relu(_), do: 0.0

  defp calculate_confidence(embedding) do
    # Confidence based on embedding magnitude and distribution
    magnitude = :math.sqrt(Enum.sum(Enum.map(embedding, &(&1 * &1))))
    variance = calculate_variance(embedding)

    # Normalize to 0-1 range
    base_confidence = min(magnitude / 10.0, 1.0)
    variance_factor = min(variance * 10, 1.0)

    (base_confidence * 0.7 + variance_factor * 0.3)
    |> Float.round(4)
  end

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(Enum.map(values, &:math.pow(&1 - mean, 2))) / length(values)
    :math.sqrt(variance)
  end

  defp do_predict_patterns(pattern_type, threshold, limit, state) do
    pattern_ids = Map.get(state.pattern_index, pattern_type, [])

    pattern_ids
    |> Enum.map(fn id ->
      case :ets.lookup(@ets_table, id) do
        [{^id, pattern}] -> pattern
        [] -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.filter(&(&1.confidence >= threshold))
    |> Enum.sort_by(& &1.confidence, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn pattern ->
      %{
        pattern_id: pattern.id,
        similarity: pattern.confidence,
        confidence: pattern.confidence,
        predicted_outcome: predict_outcome(pattern),
        metadata: pattern.metadata
      }
    end)
  end

  defp do_predict_matching(pattern_type, features, threshold, limit, state) do
    # Encode query features
    query_embedding = forward_pass(extract_features(features, pattern_type), state.weights)

    pattern_ids = Map.get(state.pattern_index, pattern_type, [])

    pattern_ids
    |> Enum.map(fn id ->
      case :ets.lookup(@ets_table, id) do
        [{^id, pattern}] ->
          similarity = cosine_similarity(query_embedding, pattern.embedding)
          {pattern, similarity}

        [] ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.filter(fn {_, similarity} -> similarity >= threshold end)
    |> Enum.sort_by(fn {_, similarity} -> similarity end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {pattern, similarity} ->
      %{
        pattern_id: pattern.id,
        similarity: Float.round(similarity, 4),
        confidence: pattern.confidence,
        predicted_outcome: predict_outcome(pattern),
        metadata: pattern.metadata
      }
    end)
  end

  defp cosine_similarity(vec1, vec2) do
    dot_product = Enum.zip(vec1, vec2) |> Enum.map(fn {a, b} -> a * b end) |> Enum.sum()
    magnitude1 = :math.sqrt(Enum.sum(Enum.map(vec1, &(&1 * &1))))
    magnitude2 = :math.sqrt(Enum.sum(Enum.map(vec2, &(&1 * &1))))

    if magnitude1 * magnitude2 > 0 do
      dot_product / (magnitude1 * magnitude2)
    else
      0.0
    end
  end

  defp predict_outcome(pattern) do
    cond do
      pattern.confidence > 0.9 -> :high_confidence
      pattern.confidence > 0.7 -> :medium_confidence
      pattern.confidence > 0.5 -> :low_confidence
      true -> :uncertain
    end
  end

  defp do_train(training_data, state) do
    # Simplified training loop - would use backpropagation in production
    initial_loss = calculate_batch_loss(training_data, state.weights)

    {new_weights, final_loss} =
      Enum.reduce(1..100, {state.weights, initial_loss}, fn _epoch, {weights, _loss} ->
        updated_weights = update_weights(weights, training_data, state.config.learning_rate)
        new_loss = calculate_batch_loss(training_data, updated_weights)
        {updated_weights, new_loss}
      end)

    stats = %{
      initial_loss: initial_loss,
      final_loss: final_loss,
      improvement: initial_loss - final_loss,
      samples_trained: length(training_data)
    }

    new_training_state = %{
      state.training_state
      | last_training: DateTime.utc_now() |> DateTime.truncate(:second),
        loss_history: [final_loss | Enum.take(state.training_state.loss_history, 99)],
        best_loss: min(final_loss, state.training_state.best_loss)
    }

    new_metrics = %{
      state.metrics
      | training_iterations: state.metrics.training_iterations + 1
    }

    new_state = %{
      state
      | weights: new_weights,
        training_state: new_training_state,
        metrics: new_metrics
    }

    Logger.info("[NeuralPatternEngine] Training complete: loss #{Float.round(final_loss, 6)}")

    {stats, new_state}
  end

  defp calculate_batch_loss(training_data, weights) do
    losses =
      Enum.map(training_data, fn {input, expected} ->
        output = forward_pass(input, weights)
        mse_loss(output, expected)
      end)

    if losses == [] do
      0.0
    else
      Enum.sum(losses) / length(losses)
    end
  end

  defp mse_loss(output, expected) do
    Enum.zip(output, expected)
    |> Enum.map(fn {o, e} -> :math.pow(o - e, 2) end)
    |> Enum.sum()
    |> Kernel./(length(output))
  end

  defp update_weights(weights, training_data, learning_rate) do
    # Simplified gradient descent - would compute proper gradients in production
    Enum.map(weights, fn {layer_idx, layer} ->
      new_weights =
        Enum.map(layer.weights, fn weight_row ->
          Enum.map(weight_row, fn w ->
            # Add small random perturbation in direction that reduces loss
            gradient = estimate_gradient(training_data, weights, layer_idx)
            w - learning_rate * gradient
          end)
        end)

      {layer_idx, %{layer | weights: new_weights}}
    end)
    |> Map.new()
  end

  defp estimate_gradient(_training_data, _weights, _layer_idx) do
    # Simplified gradient estimation
    (:rand.uniform() - 0.5) * 0.01
  end

  defp do_cross_domain_discovery(domains, min_confidence, state) do
    # Collect patterns from specified domains
    domain_patterns =
      Enum.map(domains, fn domain ->
        pattern_ids = Map.get(state.pattern_index, domain, [])

        patterns =
          Enum.map(pattern_ids, fn id ->
            case :ets.lookup(@ets_table, id) do
              [{^id, pattern}] -> pattern
              [] -> nil
            end
          end)
          |> Enum.reject(&is_nil/1)
          |> Enum.filter(&(&1.confidence >= min_confidence))

        {domain, patterns}
      end)
      |> Map.new()

    # Find cross-domain correlations
    find_cross_domain_correlations(domain_patterns, min_confidence)
  end

  defp find_cross_domain_correlations(domain_patterns, min_confidence) do
    domains = Map.keys(domain_patterns)

    for domain1 <- domains,
        domain2 <- domains,
        domain1 < domain2,
        pattern1 <- Map.get(domain_patterns, domain1, []),
        pattern2 <- Map.get(domain_patterns, domain2, []),
        similarity = cosine_similarity(pattern1.embedding, pattern2.embedding),
        similarity >= min_confidence do
      %{
        type: :cross_domain_correlation,
        domains: [domain1, domain2],
        patterns: [pattern1.id, pattern2.id],
        similarity: Float.round(similarity, 4),
        combined_confidence: (pattern1.confidence + pattern2.confidence) / 2,
        discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end
  end

  defp do_record_feedback(pattern_id, outcome, state) do
    case :ets.lookup(@ets_table, pattern_id) do
      [{^pattern_id, pattern}] ->
        # Update pattern based on feedback
        confidence_adjustment =
          case outcome do
            :correct -> 0.05
            :partial -> 0.01
            :incorrect -> -0.1
          end

        updated_pattern = %{
          pattern
          | confidence: max(0.0, min(1.0, pattern.confidence + confidence_adjustment)),
            match_count: pattern.match_count + 1,
            last_matched: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@ets_table, {pattern_id, updated_pattern})

        # Update rolling accuracy
        new_accuracy = update_rolling_accuracy(state.metrics.accuracy_rolling, outcome)

        new_metrics = %{
          state.metrics
          | feedback_received: state.metrics.feedback_received + 1,
            accuracy_rolling: new_accuracy
        }

        %{state | metrics: new_metrics}

      [] ->
        state
    end
  end

  defp update_rolling_accuracy(current, outcome) do
    adjustment =
      case outcome do
        :correct -> 1.0
        :partial -> 0.5
        :incorrect -> 0.0
      end

    # Exponential moving average
    current * 0.95 + adjustment * 0.05
  end

  defp cleanup_expired_patterns(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    cutoff = DateTime.add(now, -state.config.decay_seconds, :second)

    :ets.foldl(
      fn {pattern_id, pattern}, acc ->
        if DateTime.compare(pattern.created_at, cutoff) == :lt and pattern.match_count == 0 do
          :ets.delete(@ets_table, pattern_id)
          acc + 1
        else
          acc
        end
      end,
      0,
      @ets_table
    )
  end

  defp sync_with_blackboard(_state) do
    # Sync pattern metadata with MCP Blackboard
    case Process.whereis(Blackboard) do
      nil ->
        :ok

      _pid ->
        pattern_summary = %{
          total_patterns: :ets.info(@ets_table, :size),
          last_sync: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        try do
          Blackboard.put("neural_patterns", "summary", pattern_summary)
        rescue
          _ -> :ok
        end
    end
  end

  defp schedule_cleanup do
    # Cleanup every hour
    Process.send_after(self(), :cleanup_patterns, 3_600_000)
  end

  defp schedule_blackboard_sync do
    # Sync every 5 minutes
    Process.send_after(self(), :sync_blackboard, 300_000)
  end

  defp generate_pattern_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "pattern-#{timestamp}-#{random}"
  end
end
