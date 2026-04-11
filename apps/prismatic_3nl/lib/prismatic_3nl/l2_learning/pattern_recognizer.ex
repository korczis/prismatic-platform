defmodule Prismatic3NL.L2Learning.PatternRecognizer do
  @moduledoc """
  Pattern Recognizer - Pattern Detection and Classification

  The Pattern Recognizer provides pattern detection, classification, and
  feature extraction capabilities using trained neural network models.

  ## Features

  - Pattern detection in sequential and spatial data
  - Multi-class classification with confidence scores
  - Feature extraction and embedding generation
  - Template matching and similarity search
  - Anomaly detection

  ## Pattern Types

  - Temporal patterns (sequences, time series)
  - Spatial patterns (images, 2D grids)
  - Structural patterns (graphs, hierarchies)
  - Semantic patterns (text, concepts)

  ## Usage

      # Recognize patterns in data
      {:ok, patterns} = PatternRecognizer.recognize_patterns(data,
        method: :cnn,
        threshold: 0.8
      )

      # Classify input
      {:ok, class, confidence} = PatternRecognizer.classify(model_id, input)

      # Extract features
      {:ok, features} = PatternRecognizer.extract_features(model_id, input)

  """

  use GenServer

  alias Prismatic3NL.L2Learning.Core.{ModelRegistry, Types}
  alias Prismatic3NL.L2Learning.NeuralEngine

  require Logger

  @type state :: %{
          pattern_models: map(),
          feature_cache: map(),
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Pattern Recognizer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Recognize patterns in input data.

  ## Options

  - `:method` - Recognition method (:cnn, :template, :statistical, :neural)
  - `:threshold` - Confidence threshold (default: 0.5)
  - `:top_k` - Return top K patterns (default: 5)
  - `:model_id` - Specific model to use
  - `:include_features` - Include feature vectors (default: false)

  ## Examples

      {:ok, patterns} = PatternRecognizer.recognize_patterns(image_data,
        method: :cnn,
        threshold: 0.8,
        top_k: 3
      )
      # [
      #   %{id: "pattern_1", type: :cat, confidence: 0.95, ...},
      #   %{id: "pattern_2", type: :dog, confidence: 0.82, ...}
      # ]

  """
  @spec recognize_patterns(term(), keyword()) ::
          {:ok, [Types.pattern()]} | {:error, term()}
  def recognize_patterns(data, opts \\ []) do
    GenServer.call(__MODULE__, {:recognize_patterns, data, opts}, 15_000)
  end

  @doc """
  Classify input into predefined categories.

  ## Options

  - `:probabilities` - Return all class probabilities (default: false)

  ## Examples

      {:ok, class, confidence} = PatternRecognizer.classify(model_id, input)
      # {:ok, :cat, 0.95}

  """
  @spec classify(Types.model_id(), term(), keyword()) ::
          {:ok, term(), float()} | {:error, term()}
  def classify(model_id, input, opts \\ []) do
    GenServer.call(__MODULE__, {:classify, model_id, input, opts}, 15_000)
  end

  @doc """
  Extract features from input using a trained model.

  Returns the intermediate layer activations as feature vectors.

  ## Options

  - `:layer` - Layer name to extract from (default: last hidden layer)
  - `:normalize` - Normalize features (default: true)

  ## Examples

      {:ok, features} = PatternRecognizer.extract_features(model_id, input)
      # features is an Nx.Tensor of shape {feature_dim}

  """
  @spec extract_features(Types.model_id(), term(), keyword()) ::
          {:ok, Nx.Tensor.t()} | {:error, term()}
  def extract_features(model_id, input, opts \\ []) do
    GenServer.call(__MODULE__, {:extract_features, model_id, input, opts}, 15_000)
  end

  @doc """
  Find similar patterns using cosine similarity.

  ## Options

  - `:top_k` - Number of similar patterns to return (default: 5)
  - `:threshold` - Minimum similarity threshold (default: 0.0)

  ## Examples

      {:ok, similar} = PatternRecognizer.find_similar(model_id, query, database,
        top_k: 10
      )

  """
  @spec find_similar(Types.model_id(), term(), [term()], keyword()) ::
          {:ok, [{term(), float()}]} | {:error, term()}
  def find_similar(model_id, query, database, opts \\ []) do
    GenServer.call(__MODULE__, {:find_similar, model_id, query, database, opts}, 15_000)
  end

  @doc """
  Detect anomalies in input data.

  Uses reconstruction error or statistical methods to identify anomalies.

  ## Options

  - `:method` - Detection method (:autoencoder, :isolation_forest, :statistical)
  - `:threshold` - Anomaly threshold (default: auto)
  - `:sensitivity` - Detection sensitivity (default: 0.5)

  ## Examples

      {:ok, anomalies} = PatternRecognizer.detect_anomalies(data,
        method: :autoencoder,
        sensitivity: 0.8
      )

  """
  @spec detect_anomalies(term(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  def detect_anomalies(data, opts \\ []) do
    GenServer.call(__MODULE__, {:detect_anomalies, data, opts}, 15_000)
  end

  @doc """
  Register a pattern model for recognition.

  ## Examples

      :ok = PatternRecognizer.register_model(:image_classifier, model_id,
        categories: [:cat, :dog, :bird],
        input_shape: {224, 224, 3}
      )

  """
  @spec register_model(atom(), Types.model_id(), keyword()) :: :ok | {:error, term()}
  def register_model(name, model_id, opts \\ []) do
    GenServer.call(__MODULE__, {:register_model, name, model_id, opts}, 15_000)
  end

  @doc """
  Get pattern recognizer info.
  """
  @spec info() :: map()
  def info do
    GenServer.call(__MODULE__, :info, 15_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      pattern_models: %{},
      feature_cache: %{},
      config: %{
        default_threshold: Keyword.get(opts, :threshold, 0.5),
        cache_size: Keyword.get(opts, :cache_size, 1000),
        default_method: Keyword.get(opts, :method, :neural)
      }
    }

    Logger.info("[PatternRecognizer] Started")

    {:ok, state}
  end

  @impl true
  def handle_call({:recognize_patterns, data, opts}, _from, state) do
    result = do_recognize_patterns(data, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:classify, model_id, input, opts}, _from, state) do
    result = do_classify(model_id, input, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:extract_features, model_id, input, opts}, _from, state) do
    result = do_extract_features(model_id, input, opts, state)

    # Update cache
    new_state =
      case result do
        {:ok, features} ->
          cache_key = {model_id, :erlang.phash2(input)}
          update_cache(state, cache_key, features)

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:find_similar, model_id, query, database, opts}, _from, state) do
    result = do_find_similar(model_id, query, database, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:detect_anomalies, data, opts}, _from, state) do
    result = do_detect_anomalies(data, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:register_model, name, model_id, opts}, _from, state) do
    model_config = %{
      model_id: model_id,
      categories: Keyword.get(opts, :categories, []),
      input_shape: Keyword.get(opts, :input_shape),
      registered_at: DateTime.utc_now()
    }

    new_state = put_in(state, [:pattern_models, name], model_config)

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:info, _from, state) do
    info = %{
      registered_models: map_size(state.pattern_models),
      cache_entries: map_size(state.feature_cache),
      config: state.config,
      models: Map.keys(state.pattern_models)
    }

    {:reply, info, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp do_recognize_patterns(data, opts, state) do
    method = Keyword.get(opts, :method, state.config.default_method)
    threshold = Keyword.get(opts, :threshold, state.config.default_threshold)
    top_k = Keyword.get(opts, :top_k, 5)

    try do
      patterns =
        case method do
          :neural -> recognize_neural(data, opts, state)
          :cnn -> recognize_cnn(data, opts, state)
          :template -> recognize_template(data, opts)
          :statistical -> recognize_statistical(data, opts)
          _ -> {:error, {:unsupported_method, method}}
        end

      case patterns do
        {:error, _} = error ->
          error

        patterns when is_list(patterns) ->
          filtered =
            patterns
            |> Enum.filter(fn p -> p.confidence >= threshold end)
            |> Enum.sort_by(& &1.confidence, :desc)
            |> Enum.take(top_k)

          {:ok, filtered}
      end
    rescue
      e ->
        Logger.error("[PatternRecognizer] Recognition failed: #{inspect(e)}")
        {:error, {:recognition_failed, e}}
    end
  end

  defp recognize_neural(data, opts, state) do
    model_name = Keyword.get(opts, :model, :default)

    case Map.get(state.pattern_models, model_name) do
      nil ->
        # Use built-in statistical pattern detection
        recognize_statistical(data, opts)

      %{model_id: model_id, categories: categories} ->
        case NeuralEngine.predict(model_id, data) do
          {:ok, prediction} ->
            build_patterns_from_prediction(prediction, categories)

          error ->
            error
        end
    end
  end

  defp recognize_cnn(data, opts, state) do
    # CNN-based pattern recognition
    # For now, delegate to neural recognition
    recognize_neural(data, Keyword.put(opts, :architecture, :cnn), state)
  end

  defp recognize_template(data, opts) do
    templates = Keyword.get(opts, :templates, [])

    if Enum.empty?(templates) do
      []
    else
      data_tensor = ensure_tensor(data)

      templates
      |> Enum.map(fn {name, template} ->
        similarity = compute_template_similarity(data_tensor, template)

        %{
          id: generate_pattern_id(),
          type: name,
          confidence: similarity,
          features: %{},
          location: nil,
          metadata: %{method: :template}
        }
      end)
    end
  end

  defp recognize_statistical(data, _opts) do
    data_tensor = ensure_tensor(data)

    # Compute statistical features
    mean_val = Nx.mean(data_tensor) |> Nx.to_number()
    std_val = Nx.standard_deviation(data_tensor) |> Nx.to_number()
    min_val = Nx.reduce_min(data_tensor) |> Nx.to_number()
    max_val = Nx.reduce_max(data_tensor) |> Nx.to_number()

    # Detect basic patterns based on statistics
    patterns = []

    # High variance pattern
    patterns =
      if std_val > mean_val * 0.5 do
        [
          %{
            id: generate_pattern_id(),
            type: :high_variance,
            confidence: min(std_val / mean_val, 1.0),
            features: %{mean: mean_val, std: std_val},
            location: nil,
            metadata: %{method: :statistical}
          }
          | patterns
        ]
      else
        patterns
      end

    # Outlier pattern
    patterns =
      if max_val > mean_val + 3 * std_val or min_val < mean_val - 3 * std_val do
        [
          %{
            id: generate_pattern_id(),
            type: :outliers_present,
            confidence: 0.8,
            features: %{min: min_val, max: max_val, mean: mean_val},
            location: nil,
            metadata: %{method: :statistical}
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp build_patterns_from_prediction(prediction, categories) do
    %{output: output, confidence: _confidence} = prediction

    probabilities = Nx.to_flat_list(output)

    probabilities
    |> Enum.with_index()
    |> Enum.map(fn {prob, idx} ->
      category =
        if idx < length(categories) do
          Enum.at(categories, idx)
        else
          :"class_#{idx}"
        end

      %{
        id: generate_pattern_id(),
        type: category,
        confidence: prob,
        features: %{class_index: idx},
        location: nil,
        metadata: %{method: :neural}
      }
    end)
  end

  defp do_classify(model_id, input, opts) do
    case NeuralEngine.predict(model_id, input) do
      {:ok, %{class: class, confidence: confidence, probabilities: probs}} ->
        if Keyword.get(opts, :probabilities, false) do
          {:ok, class, confidence, probs}
        else
          {:ok, class, confidence}
        end

      {:ok, %{output: output}} ->
        # Fallback for models without explicit class output
        class = Nx.argmax(output) |> Nx.to_number()
        confidence = Nx.reduce_max(output) |> Nx.to_number()
        {:ok, class, confidence}

      error ->
        error
    end
  end

  defp do_extract_features(model_id, input, opts, state) do
    # Check cache first
    cache_key = {model_id, :erlang.phash2(input)}

    case Map.get(state.feature_cache, cache_key) do
      nil ->
        extract_features_from_model(model_id, input, opts)

      cached_features ->
        {:ok, cached_features}
    end
  end

  defp extract_features_from_model(model_id, input, opts) do
    normalize = Keyword.get(opts, :normalize, true)

    case ModelRegistry.get(model_id) do
      {:ok, {model, params}} ->
        try do
          input_tensor = ensure_tensor(input)

          # Get penultimate layer output as features
          # This requires modifying the model to output intermediate layers
          # For now, use full model output as features
          features = Axon.predict(model, params, input_tensor)

          features =
            if normalize do
              normalize_features(features)
            else
              features
            end

          {:ok, features}
        rescue
          e ->
            Logger.error("[PatternRecognizer] Feature extraction failed: #{inspect(e)}")
            {:error, {:extraction_failed, e}}
        end

      error ->
        error
    end
  end

  defp normalize_features(features) do
    norm = Nx.LinAlg.norm(features)

    if Nx.to_number(norm) > 0 do
      Nx.divide(features, norm)
    else
      features
    end
  end

  defp do_find_similar(model_id, query, database, opts, state) do
    top_k = Keyword.get(opts, :top_k, 5)
    threshold = Keyword.get(opts, :threshold, 0.0)

    with {:ok, query_features} <- do_extract_features(model_id, query, opts, state) do
      try do
        similarities =
          database
          |> Enum.map(fn item ->
            case do_extract_features(model_id, item, opts, state) do
              {:ok, item_features} ->
                similarity = cosine_similarity(query_features, item_features)
                {item, similarity}

              _ ->
                {item, 0.0}
            end
          end)
          |> Enum.filter(fn {_item, sim} -> sim >= threshold end)
          |> Enum.sort_by(fn {_item, sim} -> sim end, :desc)
          |> Enum.take(top_k)

        {:ok, similarities}
      rescue
        e ->
          Logger.error("[PatternRecognizer] Similarity search failed: #{inspect(e)}")
          {:error, {:similarity_failed, e}}
      end
    end
  end

  defp cosine_similarity(a, b) do
    a_flat = Nx.flatten(a)
    b_flat = Nx.flatten(b)

    dot = Nx.dot(a_flat, b_flat) |> Nx.to_number()
    norm_a = Nx.LinAlg.norm(a_flat) |> Nx.to_number()
    norm_b = Nx.LinAlg.norm(b_flat) |> Nx.to_number()

    if norm_a > 0 and norm_b > 0 do
      dot / (norm_a * norm_b)
    else
      0.0
    end
  end

  defp do_detect_anomalies(data, opts, state) do
    method = Keyword.get(opts, :method, :statistical)
    sensitivity = Keyword.get(opts, :sensitivity, 0.5)

    try do
      anomalies =
        case method do
          :autoencoder ->
            detect_autoencoder_anomalies(data, opts, state)

          :statistical ->
            detect_statistical_anomalies(data, sensitivity)

          :isolation_forest ->
            # Placeholder for isolation forest implementation
            detect_statistical_anomalies(data, sensitivity)

          _ ->
            {:error, {:unsupported_method, method}}
        end

      case anomalies do
        {:error, _} = error -> error
        anomalies -> {:ok, anomalies}
      end
    rescue
      e ->
        Logger.error("[PatternRecognizer] Anomaly detection failed: #{inspect(e)}")
        {:error, {:anomaly_detection_failed, e}}
    end
  end

  defp detect_autoencoder_anomalies(data, opts, state) do
    model_name = Keyword.get(opts, :model, :autoencoder)

    case Map.get(state.pattern_models, model_name) do
      nil ->
        # Fall back to statistical detection
        detect_statistical_anomalies(data, 0.5)

      %{model_id: model_id} ->
        case NeuralEngine.predict(model_id, data) do
          {:ok, %{output: reconstructed}} ->
            data_tensor = ensure_tensor(data)
            error = Nx.mean(Nx.pow(Nx.subtract(data_tensor, reconstructed), 2))
            threshold = Keyword.get(opts, :threshold, 0.1)

            if Nx.to_number(error) > threshold do
              [
                %{
                  type: :reconstruction_anomaly,
                  score: Nx.to_number(error),
                  threshold: threshold,
                  indices: find_high_error_indices(data_tensor, reconstructed, threshold)
                }
              ]
            else
              []
            end

          _ ->
            detect_statistical_anomalies(data, 0.5)
        end
    end
  end

  defp detect_statistical_anomalies(data, sensitivity) do
    data_tensor = ensure_tensor(data)
    data_list = Nx.to_flat_list(data_tensor)

    mean_val = Enum.sum(data_list) / length(data_list)

    std_val =
      data_list
      |> Enum.map(fn x -> :math.pow(x - mean_val, 2) end)
      |> Enum.sum()
      |> Kernel./(length(data_list))
      |> :math.sqrt()

    # Z-score based threshold
    z_threshold = 3.0 - sensitivity * 2.0

    data_list
    |> Enum.with_index()
    |> Enum.filter(fn {x, _idx} ->
      z_score = abs(x - mean_val) / max(std_val, 0.0001)
      z_score > z_threshold
    end)
    |> Enum.map(fn {value, idx} ->
      %{
        type: :statistical_anomaly,
        index: idx,
        value: value,
        z_score: abs(value - mean_val) / max(std_val, 0.0001),
        threshold: z_threshold
      }
    end)
  end

  defp find_high_error_indices(original, reconstructed, threshold) do
    errors = Nx.pow(Nx.subtract(original, reconstructed), 2)
    errors_list = Nx.to_flat_list(errors)

    errors_list
    |> Enum.with_index()
    |> Enum.filter(fn {error, _idx} -> error > threshold end)
    |> Enum.map(fn {_error, idx} -> idx end)
  end

  defp compute_template_similarity(data, template) do
    template_tensor = ensure_tensor(template)
    cosine_similarity(data, template_tensor)
  end

  # Order: struct match first, then guard-based list match, then catch-all
  defp ensure_tensor(%Nx.Tensor{} = tensor), do: tensor
  defp ensure_tensor(data) when is_list(data), do: Nx.tensor(data)
  defp ensure_tensor(data), do: Nx.tensor([data])

  defp generate_pattern_id do
    random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "pattern_#{random}"
  end

  defp update_cache(state, key, value) do
    max_size = state.config.cache_size
    cache = state.feature_cache

    # Simple LRU: if at capacity, remove oldest entry
    cache =
      if map_size(cache) >= max_size do
        # Remove first (oldest) entry
        {oldest_key, _} = Enum.at(cache, 0)
        Map.delete(cache, oldest_key)
      else
        cache
      end

    %{state | feature_cache: Map.put(cache, key, value)}
  end
end
