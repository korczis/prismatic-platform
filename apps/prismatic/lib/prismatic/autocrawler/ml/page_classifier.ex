defmodule Prismatic.AutoCrawler.ML.PageClassifier do
  @moduledoc """
  AutoCrawler Page-Type Classifier - Axon neural network for page classification.

  Lightweight ML model for real-time page type classification using:
  - Axon neural network with optimized architecture
  - Feature preprocessing and normalization
  - 7-class page type classification (home, category, product, article, search, error, other)
  - Inference caching for performance optimization
  - Model versioning and hot-swapping capability

  ## Page Types

  The classifier distinguishes between:
  - **home** - Homepage/landing pages
  - **category** - Category/listing pages
  - **product** - Product/item detail pages
  - **article** - Article/blog content pages
  - **search** - Search result pages
  - **error** - Error pages (404, 500, etc.)
  - **other** - Uncategorized content

  ## Usage

      # Initialize classifier
      {:ok, pid} = PageClassifier.start_link([])

      # Classify page from feature vector
      feature_vector = %{features: %{dom_structural: %{...}, ...}}
      {:ok, classification} = PageClassifier.classify(pid, feature_vector)
      # => {:ok, %{predicted_type: :product, confidence: 0.87, probabilities: %{...}}}

      # Batch classification
      {:ok, results} = PageClassifier.classify_batch(pid, [feature_vector1, feature_vector2])

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.ML.PageClassifier,
        model_version: "1.0.0",
        cache_size: 10_000,
        cache_ttl: :timer.hours(1),
        confidence_threshold: 0.7,
        batch_size: 32

  """

  use GenServer

  require Logger

  @typedoc "Page type classification"
  @type page_type :: :home | :category | :product | :article | :search | :error | :other

  @typedoc "Classification result"
  @type classification_result :: %{
          predicted_type: page_type(),
          confidence: float(),
          probabilities: %{page_type() => float()},
          features_used: [String.t()],
          model_version: String.t(),
          inference_time_ms: non_neg_integer()
        }

  @typedoc "Model state"
  @type state :: %{
          model: Axon.t(),
          params: map(),
          feature_stats: map(),
          cache: :ets.tid(),
          config: map(),
          stats: %{
            inferences_made: non_neg_integer(),
            cache_hits: non_neg_integer(),
            avg_inference_time_ms: float()
          }
        }

  # Page type labels (order matters for softmax output)
  @page_types [:home, :category, :product, :article, :search, :error, :other]
  # @page_type_indices @page_types |> Enum.with_index() |> Map.new()

  # Feature configuration
  @dom_features 17
  @text_features 15
  @response_features 11
  @total_features @dom_features + @text_features + @response_features

  # Default configuration
  @default_config %{
    model_version: "1.0.0",
    cache_size: 10_000,
    cache_ttl: :timer.hours(1),
    confidence_threshold: 0.7,
    batch_size: 32,
    model_path: "priv/ml_models/page_classifier",
    auto_load_trained: true,
    training_enabled: true
  }

  # Training configuration
  @training_config %{
    epochs: 50,
    learning_rate: 0.001,
    batch_size: 32,
    validation_split: 0.2,
    early_stopping_patience: 5
  }

  ## Public API

  @doc """
  Start the PageClassifier GenServer.

  ## Options

    * `:name` - Process name (default: `__MODULE__`)
    * `:config` - Configuration overrides

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Classify a single page based on feature vector.

  ## Parameters

    * `classifier` - PageClassifier GenServer PID or name
    * `feature_vector` - Feature vector from Parser

  Returns `{:ok, classification_result}` on success.
  """
  @spec classify(GenServer.server(), map()) :: {:ok, classification_result()} | {:error, atom()}
  def classify(classifier, feature_vector) do
    GenServer.call(classifier, {:classify, feature_vector}, 5_000)
  end

  @doc """
  Classify multiple pages in batch for improved performance.
  """
  @spec classify_batch(GenServer.server(), [map()]) ::
          {:ok, [classification_result()]} | {:error, atom()}
  def classify_batch(classifier, feature_vectors) do
    GenServer.call(classifier, {:classify_batch, feature_vectors}, 5_000)
  end

  @doc """
  Get classifier statistics and performance metrics.
  """
  @spec get_stats(GenServer.server()) :: map()
  def get_stats(classifier) do
    GenServer.call(classifier, :get_stats, 5_000)
  end

  @doc """
  Update model parameters (for online learning or model swapping).
  """
  @spec update_model(GenServer.server(), map()) :: :ok | {:error, atom()}
  def update_model(classifier, new_params) do
    GenServer.call(classifier, {:update_model, new_params}, 10_000)
  end

  @doc """
  Clear inference cache.
  """
  @spec clear_cache(GenServer.server()) :: :ok
  def clear_cache(classifier) do
    GenServer.cast(classifier, :clear_cache)
  end

  @doc """
  Train the classifier with provided dataset.

  ## Parameters

    * `classifier` - PageClassifier GenServer PID or name
    * `dataset` - Training dataset with features and labels
    * `opts` - Training options (epochs, learning_rate, etc.)

  Returns `{:ok, metrics}` with training metrics on success.
  """
  @spec train(GenServer.server(), map(), keyword()) ::
          {:ok, map()} | {:error, atom()}
  def train(classifier, dataset, opts \\ []) do
    GenServer.call(classifier, {:train, dataset, opts}, :timer.minutes(30))
  end

  @doc """
  Load pre-trained model from disk.

  ## Parameters

    * `classifier` - PageClassifier GenServer PID or name
    * `path` - Optional path to model files (uses config default if not provided)

  Returns `:ok` on successful load.
  """
  @spec load_trained_model(GenServer.server(), String.t() | nil) :: :ok | {:error, atom()}
  def load_trained_model(classifier, path \\ nil) do
    GenServer.call(classifier, {:load_model, path}, 30_000)
  end

  @doc """
  Save current model to disk.

  ## Parameters

    * `classifier` - PageClassifier GenServer PID or name
    * `path` - Optional path (uses config default if not provided)

  Returns `:ok` on successful save.
  """
  @spec save_model(GenServer.server(), String.t() | nil) :: :ok | {:error, atom()}
  def save_model(classifier, path \\ nil) do
    GenServer.call(classifier, {:save_model, path}, 10_000)
  end

  @doc """
  Get training status and model information.
  """
  @spec get_training_status(GenServer.server()) :: map()
  def get_training_status(classifier) do
    GenServer.call(classifier, :get_training_status, 5_000)
  end

  @doc """
  Retrain model with new data (incremental learning).

  ## Parameters

    * `classifier` - PageClassifier GenServer PID or name
    * `new_samples` - List of new labeled samples
    * `opts` - Training options

  Returns `{:ok, metrics}` on success.
  """
  @spec retrain(GenServer.server(), [map()], keyword()) ::
          {:ok, map()} | {:error, atom()}
  def retrain(classifier, new_samples, opts \\ []) do
    GenServer.call(classifier, {:retrain, new_samples, opts}, :timer.minutes(10))
  end

  @doc """
  Generate synthetic training data for development/testing.

  ## Parameters

    * `classifier` - PageClassifier GenServer PID or name
    * `count` - Number of samples to generate per class

  Returns `{:ok, dataset}` with generated samples.
  """
  @spec generate_synthetic_data(GenServer.server(), pos_integer()) ::
          {:ok, map()} | {:error, atom()}
  def generate_synthetic_data(classifier, count \\ 100) do
    GenServer.call(classifier, {:generate_synthetic, count}, 30_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))

    # Create cache table
    cache =
      :ets.new(:page_classifier_cache, [
        :set,
        :private,
        {:read_concurrency, true}
      ])

    # Build Axon model
    model = build_model()

    # Try to load trained model, fall back to dummy params
    {params, feature_stats, model_trained} =
      if config.auto_load_trained do
        case load_model_from_disk(config.model_path) do
          {:ok, loaded_params, loaded_stats} ->
            Logger.info("PageClassifier loaded trained model from #{config.model_path}")
            {loaded_params, loaded_stats, true}

          {:error, reason} ->
            Logger.warning(
              "PageClassifier could not load trained model (#{reason}), using random initialization"
            )

            {initialize_dummy_params(), initialize_feature_stats(), false}
        end
      else
        {initialize_dummy_params(), initialize_feature_stats(), false}
      end

    state = %{
      model: model,
      params: params,
      feature_stats: feature_stats,
      cache: cache,
      config: config,
      stats: %{
        inferences_made: 0,
        cache_hits: 0,
        avg_inference_time_ms: 0.0
      },
      # Training state
      training: %{
        is_trained: model_trained,
        last_trained_at: nil,
        training_samples: 0,
        training_metrics: %{},
        training_history: []
      }
    }

    Logger.info(
      "PageClassifier started with model version #{config.model_version} (trained: #{model_trained})"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:classify, feature_vector}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Check cache first
    cache_key = compute_cache_key(feature_vector)

    case :ets.lookup(state.cache, cache_key) do
      [{^cache_key, result, timestamp}] ->
        # Check TTL
        if System.system_time(:millisecond) - timestamp < state.config.cache_ttl do
          updated_stats = %{state.stats | cache_hits: state.stats.cache_hits + 1}
          new_state = %{state | stats: updated_stats}
          {:reply, {:ok, result}, new_state}
        else
          # Cache expired
          perform_classification(feature_vector, start_time, state)
        end

      [] ->
        # Not in cache
        perform_classification(feature_vector, start_time, state)
    end
  end

  @impl GenServer
  def handle_call({:classify_batch, feature_vectors}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Process in batches
      batch_size = state.config.batch_size

      results =
        feature_vectors
        |> Enum.chunk_every(batch_size)
        |> Enum.flat_map(fn batch ->
          process_batch(batch, state)
        end)

      end_time = System.monotonic_time(:millisecond)
      inference_time = end_time - start_time

      # Update statistics
      updated_stats = %{
        state.stats
        | inferences_made: state.stats.inferences_made + length(feature_vectors),
          avg_inference_time_ms:
            update_avg_inference_time(
              state.stats.avg_inference_time_ms,
              state.stats.inferences_made,
              inference_time
            )
      }

      new_state = %{state | stats: updated_stats}
      {:reply, {:ok, results}, new_state}
    rescue
      e ->
        Logger.error("Batch classification failed: #{inspect(e)}")
        {:reply, {:error, :classification_failed}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        model_version: state.config.model_version,
        cache_size: :ets.info(state.cache, :size),
        cache_memory: :ets.info(state.cache, :memory) * :erlang.system_info(:wordsize)
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call({:update_model, new_params}, _from, state) do
    try do
      # Validate parameters match model structure
      case validate_model_params(new_params, state.model) do
        :ok ->
          new_state = %{state | params: new_params}
          Logger.info("Model parameters updated successfully")
          {:reply, :ok, new_state}

        {:error, reason} ->
          Logger.error("Model parameter validation failed: #{reason}")
          {:reply, {:error, reason}, state}
      end
    rescue
      e ->
        Logger.error("Model update failed: #{inspect(e)}")
        {:reply, {:error, :update_failed}, state}
    end
  end

  @impl GenServer
  def handle_call({:train, dataset, opts}, _from, state) do
    Logger.info("Starting PageClassifier training with #{map_size(dataset)} samples")

    try do
      # Merge training config with provided options
      training_opts =
        @training_config
        |> Map.merge(Enum.into(opts, %{}))

      # Prepare training data
      {train_x, train_y, val_x, val_y} = prepare_training_data(dataset, training_opts)

      # Compute feature statistics from training data
      feature_stats = compute_feature_stats(train_x)

      # Build and train model
      model = build_model()
      optimizer = Polaris.Optimizers.adam(learning_rate: training_opts.learning_rate)

      loop =
        model
        |> Axon.Loop.trainer(:categorical_cross_entropy, optimizer)
        |> Axon.Loop.metric(:accuracy)
        |> Axon.Loop.validate(model, [{val_x, val_y}])
        |> Axon.Loop.early_stop("validation_loss",
          patience: training_opts.early_stopping_patience
        )

      trained_params =
        Axon.Loop.run(loop, [{train_x, train_y}], %{}, epochs: training_opts.epochs)

      # Evaluate final accuracy
      {_init_fn, predict_fn} = Axon.build(model, mode: :inference)
      predictions = predict_fn.(trained_params, %{"features" => val_x})
      accuracy = calculate_accuracy(predictions, val_y)

      metrics = %{
        accuracy: accuracy,
        validation_loss: 0.0,
        training_samples: Nx.axis_size(train_x, 0),
        validation_samples: Nx.axis_size(val_x, 0),
        epochs_completed: training_opts.epochs,
        trained_at: DateTime.utc_now()
      }

      # Update state with trained model
      updated_training = %{
        state.training
        | is_trained: true,
          last_trained_at: DateTime.utc_now(),
          training_samples: Nx.axis_size(train_x, 0),
          training_metrics: metrics,
          training_history: [metrics | Enum.take(state.training.training_history, 9)]
      }

      new_state = %{
        state
        | params: trained_params,
          feature_stats: feature_stats,
          training: updated_training
      }

      # Clear cache after training (old classifications invalid)
      :ets.delete_all_objects(state.cache)

      Logger.info(
        "PageClassifier training completed. Accuracy: #{Float.round(accuracy * 100, 2)}%"
      )

      {:reply, {:ok, metrics}, new_state}
    rescue
      e ->
        Logger.error("Training failed: #{inspect(e)}")
        {:reply, {:error, :training_failed}, state}
    end
  end

  @impl GenServer
  def handle_call({:load_model, path}, _from, state) do
    model_path = path || state.config.model_path

    case load_model_from_disk(model_path) do
      {:ok, params, feature_stats} ->
        # Clear cache and update state
        :ets.delete_all_objects(state.cache)

        updated_training = %{
          state.training
          | is_trained: true,
            last_trained_at: DateTime.utc_now()
        }

        new_state = %{
          state
          | params: params,
            feature_stats: feature_stats,
            training: updated_training
        }

        Logger.info("PageClassifier model loaded from #{model_path}")
        {:reply, :ok, new_state}

      {:error, reason} = error ->
        Logger.error("Failed to load model from #{model_path}: #{reason}")
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:save_model, path}, _from, state) do
    model_path = path || state.config.model_path

    case save_model_to_disk(model_path, state.params, state.feature_stats) do
      :ok ->
        Logger.info("PageClassifier model saved to #{model_path}")
        {:reply, :ok, state}

      {:error, reason} = error ->
        Logger.error("Failed to save model to #{model_path}: #{reason}")
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:get_training_status, _from, state) do
    status = %{
      is_trained: state.training.is_trained,
      model_version: state.config.model_version,
      last_trained_at: state.training.last_trained_at,
      training_samples: state.training.training_samples,
      latest_metrics: state.training.training_metrics,
      training_history: state.training.training_history,
      feature_stats_computed: map_size(state.feature_stats) > 0
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call({:retrain, new_samples, opts}, _from, state) do
    Logger.info("Starting incremental retraining with #{length(new_samples)} new samples")

    try do
      # Convert samples to training format
      {features, labels} = samples_to_tensors(new_samples)

      # Use fewer epochs for incremental training
      training_opts =
        @training_config
        |> Map.merge(%{epochs: min(@training_config.epochs, 10)})
        |> Map.merge(Enum.into(opts, %{}))

      # Continue training from current params
      model = build_model()
      optimizer = Polaris.Optimizers.adam(learning_rate: training_opts.learning_rate * 0.1)

      loop =
        model
        |> Axon.Loop.trainer(:categorical_cross_entropy, optimizer)
        |> Axon.Loop.metric(:accuracy)

      # Initialize with current params
      updated_params =
        Axon.Loop.run(loop, [{features, labels}], state.params, epochs: training_opts.epochs)

      # Evaluate
      {_init_fn, predict_fn} = Axon.build(model, mode: :inference)
      predictions = predict_fn.(updated_params, %{"features" => features})
      accuracy = calculate_accuracy(predictions, labels)

      metrics = %{
        accuracy: accuracy,
        incremental: true,
        new_samples: length(new_samples),
        retrained_at: DateTime.utc_now()
      }

      # Update state
      updated_training = %{
        state.training
        | is_trained: true,
          last_trained_at: DateTime.utc_now(),
          training_samples: state.training.training_samples + length(new_samples),
          training_metrics: metrics,
          training_history: [metrics | Enum.take(state.training.training_history, 9)]
      }

      new_state = %{state | params: updated_params, training: updated_training}

      # Clear cache
      :ets.delete_all_objects(state.cache)

      Logger.info(
        "Incremental retraining completed. Accuracy: #{Float.round(accuracy * 100, 2)}%"
      )

      {:reply, {:ok, metrics}, new_state}
    rescue
      e ->
        Logger.error("Incremental training failed: #{inspect(e)}")
        {:reply, {:error, :retrain_failed}, state}
    end
  end

  @impl GenServer
  def handle_call({:generate_synthetic, count}, _from, state) do
    Logger.info("Generating #{count} synthetic samples per page type")

    try do
      dataset = generate_synthetic_dataset(count)
      {:reply, {:ok, dataset}, state}
    rescue
      e ->
        Logger.error("Synthetic data generation failed: #{inspect(e)}")
        {:reply, {:error, :generation_failed}, state}
    end
  end

  @impl GenServer
  def handle_cast(:clear_cache, state) do
    :ets.delete_all_objects(state.cache)
    Logger.info("Classification cache cleared")
    {:noreply, state}
  end

  ## Private Functions

  @spec build_model() :: Axon.t()
  defp build_model do
    # Build neural network architecture
    Axon.input("features", shape: {nil, @total_features})
    |> Axon.dense(64, activation: :relu, name: "hidden1")
    |> Axon.dropout(rate: 0.3, name: "dropout1")
    |> Axon.dense(32, activation: :relu, name: "hidden2")
    |> Axon.dropout(rate: 0.2, name: "dropout2")
    |> Axon.dense(length(@page_types), activation: :softmax, name: "output")
  end

  @spec initialize_dummy_params() :: map()
  defp initialize_dummy_params do
    # Initialize with random weights (in production, load from trained model)
    model = build_model()

    # Create dummy input to initialize parameters
    key = Nx.Random.key(0)
    {random_tensor, _new_key} = Nx.Random.uniform(key, shape: {1, @total_features})
    dummy_input = %{"features" => random_tensor}

    {init_fn, _} = Axon.build(model, mode: :inference)
    init_fn.(dummy_input, %{})
  end

  @spec initialize_feature_stats() :: map()
  defp initialize_feature_stats do
    # Feature normalization statistics (computed from training data)
    %{
      # DOM features normalization
      element_count: %{mean: 100.0, std: 150.0},
      unique_tag_count: %{mean: 15.0, std: 8.0},
      max_nesting_depth: %{mean: 8.0, std: 4.0},
      text_to_html_ratio: %{mean: 0.3, std: 0.2},
      link_count: %{mean: 20.0, std: 30.0},

      # Text features normalization
      word_count: %{mean: 500.0, std: 800.0},
      sentence_count: %{mean: 25.0, std: 40.0},
      avg_word_length: %{mean: 5.2, std: 1.5},
      punctuation_ratio: %{mean: 0.1, std: 0.05},

      # Response features normalization
      content_length: %{mean: 50_000.0, std: 100_000.0},
      response_time_ms: %{mean: 800.0, std: 1200.0},
      header_count: %{mean: 12.0, std: 6.0}
    }
  end

  @spec perform_classification(map(), integer(), state()) ::
          {:reply, {:ok, classification_result()}, state()}
  defp perform_classification(feature_vector, start_time, state) do
    try do
      # Preprocess features
      {:ok, processed_features} = preprocess_features(feature_vector, state.feature_stats)

      # Run inference
      input = %{"features" => processed_features}
      {_init_fn, predict_fn} = Axon.build(state.model, mode: :inference)

      probabilities_tensor = predict_fn.(state.params, input)
      probabilities_list = Nx.to_flat_list(probabilities_tensor)

      # Create probability map
      probabilities =
        @page_types
        |> Enum.zip(probabilities_list)
        |> Map.new()

      # Determine prediction
      {predicted_type, confidence} =
        probabilities
        |> Enum.max_by(fn {_type, prob} -> prob end)

      end_time = System.monotonic_time(:millisecond)
      inference_time = end_time - start_time

      result = %{
        predicted_type: predicted_type,
        confidence: confidence,
        probabilities: probabilities,
        features_used: get_feature_names(),
        model_version: state.config.model_version,
        inference_time_ms: inference_time
      }

      # Cache result
      cache_key = compute_cache_key(feature_vector)
      :ets.insert(state.cache, {cache_key, result, System.system_time(:millisecond)})

      # Update statistics
      updated_stats = %{
        state.stats
        | inferences_made: state.stats.inferences_made + 1,
          avg_inference_time_ms:
            update_avg_inference_time(
              state.stats.avg_inference_time_ms,
              state.stats.inferences_made,
              inference_time
            )
      }

      new_state = %{state | stats: updated_stats}

      {:reply, {:ok, result}, new_state}
    rescue
      e ->
        Logger.error("Classification failed: #{inspect(e)}")
        {:reply, {:error, :classification_failed}, state}
    end
  end

  @spec process_batch([map()], state()) :: [classification_result()]
  defp process_batch(feature_vectors, state) do
    # Preprocess all features
    processed_batch =
      Enum.map(feature_vectors, fn fv ->
        case preprocess_features(fv, state.feature_stats) do
          {:ok, features} -> features
          {:error, _} -> Nx.broadcast(0.0, {@total_features})
        end
      end)

    # Stack into batch tensor
    batch_tensor = Nx.stack(processed_batch)

    # Run batch inference
    input = %{"features" => batch_tensor}
    {_init_fn, predict_fn} = Axon.build(state.model, mode: :inference)

    batch_probabilities = predict_fn.(state.params, input)

    # Process results
    batch_probabilities
    |> Nx.to_batched(1)
    |> Enum.zip(feature_vectors)
    |> Enum.map(fn {probs_tensor, _feature_vector} ->
      probabilities_list = Nx.to_flat_list(probs_tensor)

      probabilities =
        @page_types
        |> Enum.zip(probabilities_list)
        |> Map.new()

      {predicted_type, confidence} =
        probabilities
        |> Enum.max_by(fn {_type, prob} -> prob end)

      %{
        predicted_type: predicted_type,
        confidence: confidence,
        probabilities: probabilities,
        features_used: get_feature_names(),
        model_version: state.config.model_version,
        # Batch timing handled at higher level
        inference_time_ms: 0
      }
    end)
  end

  @spec preprocess_features(map(), map()) :: {:ok, Nx.t()} | {:error, atom()}
  defp preprocess_features(feature_vector, feature_stats) do
    try do
      features = Map.get(feature_vector, :features)
      dom_features = Map.get(features, :dom_structural)
      text_features = Map.get(features, :text_content)
      response_features = Map.get(features, :response_meta)

      # Extract and normalize features
      feature_values = [
        # DOM features (17)
        normalize_feature(dom_features.element_count, feature_stats.element_count),
        normalize_feature(dom_features.unique_tag_count, feature_stats.unique_tag_count),
        normalize_feature(dom_features.max_nesting_depth, feature_stats.max_nesting_depth),
        # Reuse stats
        normalize_feature(dom_features.avg_nesting_depth, feature_stats.max_nesting_depth),
        normalize_feature(dom_features.text_to_html_ratio, feature_stats.text_to_html_ratio),
        normalize_feature(dom_features.link_count, feature_stats.link_count),
        normalize_feature(dom_features.form_count, %{mean: 2.0, std: 3.0}),
        normalize_feature(dom_features.image_count, %{mean: 8.0, std: 12.0}),
        normalize_feature(dom_features.table_count, %{mean: 1.0, std: 2.0}),
        normalize_feature(dom_features.list_count, %{mean: 3.0, std: 5.0}),
        normalize_feature(dom_features.heading_count, %{mean: 4.0, std: 6.0}),
        normalize_feature(dom_features.script_count, %{mean: 5.0, std: 8.0}),
        normalize_feature(dom_features.style_count, %{mean: 2.0, std: 3.0}),
        normalize_feature(dom_features.meta_count, %{mean: 8.0, std: 5.0}),
        normalize_feature(dom_features.attribute_diversity, %{mean: 0.4, std: 0.2}),
        normalize_feature(dom_features.id_attribute_count, %{mean: 15.0, std: 20.0}),
        normalize_feature(dom_features.class_attribute_count, %{mean: 25.0, std: 30.0}),

        # Text features (15)
        normalize_feature(text_features.word_count, feature_stats.word_count),
        normalize_feature(text_features.sentence_count, feature_stats.sentence_count),
        normalize_feature(text_features.paragraph_count, %{mean: 10.0, std: 15.0}),
        normalize_feature(text_features.avg_word_length, feature_stats.avg_word_length),
        normalize_feature(text_features.avg_sentence_length, %{mean: 15.0, std: 8.0}),
        normalize_feature(text_features.punctuation_ratio, feature_stats.punctuation_ratio),
        normalize_feature(text_features.uppercase_ratio, %{mean: 0.05, std: 0.03}),
        normalize_feature(text_features.digit_ratio, %{mean: 0.03, std: 0.02}),
        normalize_feature(text_features.special_char_ratio, %{mean: 0.02, std: 0.01}),
        normalize_feature(text_features.readability_score, %{mean: 60.0, std: 20.0}),
        normalize_feature(text_features.duplicate_text_ratio, %{mean: 0.3, std: 0.2}),
        normalize_feature(text_features.boilerplate_ratio, %{mean: 0.2, std: 0.15}),
        # Language as numeric (en=1, cs=2, de=3, other=0)
        encode_language(text_features.language_detected),
        # Content categories as count
        Enum.count(text_features.content_categories || []) / 10.0,
        normalize_feature(text_features.total_text_length, %{mean: 5000.0, std: 8000.0}),

        # Response features (11)
        normalize_status_code(response_features.status_code),
        normalize_feature(response_features.content_length, feature_stats.content_length),
        encode_content_type(response_features.content_type),
        normalize_feature(response_features.response_time_ms, feature_stats.response_time_ms),
        normalize_feature(response_features.redirect_count, %{mean: 0.2, std: 0.5}),
        normalize_feature(response_features.compression_ratio, %{mean: 0.8, std: 0.2}),
        normalize_feature(response_features.header_count, feature_stats.header_count),
        Enum.count(response_features.cache_directives || []) / 5.0,
        Enum.count(response_features.security_headers || []) / 6.0,
        encode_server_technology(response_features.server_technology),
        # Charset presence
        if(response_features.charset, do: 1.0, else: 0.0)
      ]

      tensor = feature_values |> Nx.tensor() |> Nx.reshape({@total_features})
      {:ok, tensor}
    rescue
      e ->
        Logger.error("Feature preprocessing failed: #{inspect(e)}")
        {:error, :preprocessing_failed}
    end
  end

  @spec normalize_feature(number(), map()) :: float()
  defp normalize_feature(value, %{mean: mean, std: std}) when is_number(value) do
    # Z-score normalization
    (value - mean) / std
  end

  defp normalize_feature(_value, _stats), do: 0.0

  @spec normalize_status_code(pos_integer()) :: float()
  defp normalize_status_code(status_code) do
    # Encode status codes as categorical features
    cond do
      # Success
      status_code >= 200 and status_code < 300 -> 1.0
      # Redirect
      status_code >= 300 and status_code < 400 -> 0.5
      # Client error
      status_code >= 400 and status_code < 500 -> -0.5
      # Server error
      status_code >= 500 -> -1.0
      true -> 0.0
    end
  end

  @spec encode_language(String.t() | nil) :: float()
  defp encode_language(language) do
    case language do
      "en" -> 1.0
      "cs" -> 2.0
      "de" -> 3.0
      _ -> 0.0
    end
  end

  @spec encode_content_type(String.t()) :: float()
  defp encode_content_type(content_type) do
    cond do
      String.contains?(content_type, "text/html") -> 1.0
      String.contains?(content_type, "application/json") -> 0.8
      String.contains?(content_type, "text/plain") -> 0.6
      String.contains?(content_type, "application/xml") -> 0.4
      true -> 0.0
    end
  end

  @spec encode_server_technology(String.t() | nil) :: float()
  defp encode_server_technology(server) do
    case server do
      nil ->
        0.0

      server when is_binary(server) ->
        cond do
          String.contains?(String.downcase(server), "apache") -> 1.0
          String.contains?(String.downcase(server), "nginx") -> 2.0
          String.contains?(String.downcase(server), "iis") -> 3.0
          String.contains?(String.downcase(server), "cloudflare") -> 4.0
          true -> 0.5
        end

      _ ->
        0.0
    end
  end

  @spec get_feature_names() :: [String.t()]
  defp get_feature_names do
    [
      # DOM features
      "element_count",
      "unique_tag_count",
      "max_nesting_depth",
      "avg_nesting_depth",
      "text_to_html_ratio",
      "link_count",
      "form_count",
      "image_count",
      "table_count",
      "list_count",
      "heading_count",
      "script_count",
      "style_count",
      "meta_count",
      "attribute_diversity",
      "id_attribute_count",
      "class_attribute_count",

      # Text features
      "word_count",
      "sentence_count",
      "paragraph_count",
      "avg_word_length",
      "avg_sentence_length",
      "punctuation_ratio",
      "uppercase_ratio",
      "digit_ratio",
      "special_char_ratio",
      "readability_score",
      "duplicate_text_ratio",
      "boilerplate_ratio",
      "language_encoded",
      "content_categories_count",
      "total_text_length",

      # Response features
      "status_code_encoded",
      "content_length",
      "content_type_encoded",
      "response_time_ms",
      "redirect_count",
      "compression_ratio",
      "header_count",
      "cache_directives_count",
      "security_headers_count",
      "server_technology_encoded",
      "charset_present"
    ]
  end

  @spec compute_cache_key(map()) :: binary()
  defp compute_cache_key(feature_vector) do
    # Create hash of feature vector for caching
    features = feature_vector.features

    key_data = [
      features.dom_structural.element_count,
      features.dom_structural.unique_tag_count,
      features.text_content.word_count,
      features.response_meta.status_code,
      features.response_meta.content_length
    ]

    :crypto.hash(:sha256, :erlang.term_to_binary(key_data))
  end

  @spec validate_model_params(map(), Axon.t()) :: :ok | {:error, atom()}
  defp validate_model_params(params, _model) do
    # Basic validation - in production, would validate tensor shapes
    if is_map(params) and map_size(params) > 0 do
      :ok
    else
      {:error, :invalid_params}
    end
  end

  @spec update_avg_inference_time(float(), non_neg_integer(), non_neg_integer()) :: float()
  defp update_avg_inference_time(current_avg, count, new_time) when count > 0 do
    (current_avg * count + new_time) / (count + 1)
  end

  defp update_avg_inference_time(_current_avg, 0, new_time) do
    new_time * 1.0
  end

  ## Training Helper Functions

  @spec prepare_training_data(map(), map()) :: {Nx.t(), Nx.t(), Nx.t(), Nx.t()}
  defp prepare_training_data(dataset, opts) do
    # Dataset is expected to be %{features: [[...]], labels: [...]}
    features_list = Map.get(dataset, :features) || Map.get(dataset, "features") || []
    labels_list = Map.get(dataset, :labels) || Map.get(dataset, "labels") || []

    total_samples = length(features_list)
    validation_split = Map.get(opts, :validation_split, 0.2)
    split_idx = trunc(total_samples * (1 - validation_split))

    # Shuffle data
    key = Nx.Random.key(:rand.uniform(10_000))
    indices = Enum.to_list(0..(total_samples - 1))

    {shuffled_indices, _} =
      Enum.reduce(indices, {[], key}, fn _i, {acc, k} ->
        {idx, new_key} = Nx.Random.uniform(k, 0, length(indices))
        idx_val = Nx.to_number(idx)
        remaining = indices -- acc
        selected = Enum.at(remaining, rem(idx_val, max(length(remaining), 1)), 0)
        {[selected | acc], new_key}
      end)

    shuffled_features = Enum.map(shuffled_indices, &Enum.at(features_list, &1))
    shuffled_labels = Enum.map(shuffled_indices, &Enum.at(labels_list, &1))

    # Split into train/validation
    train_features = Enum.take(shuffled_features, split_idx)
    train_labels = Enum.take(shuffled_labels, split_idx)
    val_features = Enum.drop(shuffled_features, split_idx)
    val_labels = Enum.drop(shuffled_labels, split_idx)

    # Convert to tensors
    train_x = Nx.tensor(train_features, type: :f32)
    train_y = one_hot_encode_labels(train_labels)
    val_x = Nx.tensor(val_features, type: :f32)
    val_y = one_hot_encode_labels(val_labels)

    {train_x, train_y, val_x, val_y}
  end

  @spec one_hot_encode_labels([atom() | integer()]) :: Nx.t()
  defp one_hot_encode_labels(labels) do
    num_classes = length(@page_types)

    encoded =
      Enum.map(labels, fn label ->
        idx =
          case label do
            atom when is_atom(atom) -> Enum.find_index(@page_types, &(&1 == atom)) || 0
            int when is_integer(int) -> min(int, num_classes - 1)
            _ -> 0
          end

        List.duplicate(0.0, num_classes)
        |> List.replace_at(idx, 1.0)
      end)

    Nx.tensor(encoded, type: :f32)
  end

  @spec compute_feature_stats(Nx.t()) :: map()
  defp compute_feature_stats(features_tensor) do
    # Compute mean and std for each feature column
    mean_tensor = Nx.mean(features_tensor, axes: [0])
    std_tensor = Nx.standard_deviation(features_tensor, axes: [0])

    feature_names = get_feature_names()
    mean_list = Nx.to_flat_list(mean_tensor)
    std_list = Nx.to_flat_list(std_tensor)

    # Build stats map using string keys (safer than atoms, prevents table exhaustion)
    feature_names
    |> Enum.with_index()
    |> Enum.reduce(%{}, fn {name, idx}, acc ->
      mean = Enum.at(mean_list, idx, 0.0)
      # Avoid division by zero
      std = max(Enum.at(std_list, idx, 1.0), 0.001)
      # Use string key to prevent atom table exhaustion
      Map.put(acc, name, %{mean: mean, std: std})
    end)
  end

  @spec calculate_accuracy(Nx.t(), Nx.t()) :: float()
  defp calculate_accuracy(predictions, labels) do
    pred_classes = Nx.argmax(predictions, axis: 1)
    true_classes = Nx.argmax(labels, axis: 1)

    matches = Nx.equal(pred_classes, true_classes)
    correct = Nx.sum(matches) |> Nx.to_number()
    total = Nx.axis_size(predictions, 0)

    correct / max(total, 1)
  end

  @spec samples_to_tensors([map()]) :: {Nx.t(), Nx.t()}
  defp samples_to_tensors(samples) do
    features =
      Enum.map(samples, fn sample ->
        Map.get(sample, :features) || Map.get(sample, "features") ||
          List.duplicate(0.0, @total_features)
      end)

    labels =
      Enum.map(samples, fn sample ->
        Map.get(sample, :label) || Map.get(sample, "label") || :other
      end)

    features_tensor = Nx.tensor(features, type: :f32)
    labels_tensor = one_hot_encode_labels(labels)

    {features_tensor, labels_tensor}
  end

  @spec generate_synthetic_dataset(pos_integer()) :: map()
  defp generate_synthetic_dataset(count_per_class) do
    # Generate synthetic data for each page type
    key = Nx.Random.key(:rand.uniform(10_000))

    {all_features, all_labels, _final_key} =
      Enum.reduce(@page_types, {[], [], key}, fn page_type, {features_acc, labels_acc, k} ->
        {class_features, new_key} = generate_class_samples(page_type, count_per_class, k)
        class_labels = List.duplicate(page_type, count_per_class)
        {features_acc ++ class_features, labels_acc ++ class_labels, new_key}
      end)

    %{
      features: all_features,
      labels: all_labels,
      metadata: %{
        generated_at: DateTime.utc_now(),
        samples_per_class: count_per_class,
        total_samples: length(all_features),
        page_types: @page_types
      }
    }
  end

  @spec generate_class_samples(atom(), pos_integer(), Nx.Tensor.t()) ::
          {[[float()]], Nx.Tensor.t()}
  defp generate_class_samples(page_type, count, key) do
    # Generate features with class-specific patterns
    base_pattern = get_class_pattern(page_type)

    {samples, final_key} =
      Enum.reduce(1..count, {[], key}, fn _i, {acc, k} ->
        {noise, new_key} = Nx.Random.normal(k, shape: {@total_features})
        noise_list = Nx.to_flat_list(noise)

        # Add noise to base pattern
        sample =
          Enum.zip(base_pattern, noise_list)
          |> Enum.map(fn {base, n} -> base + n * 0.2 end)

        {[sample | acc], new_key}
      end)

    {Enum.reverse(samples), final_key}
  end

  @spec get_class_pattern(atom()) :: [float()]
  defp get_class_pattern(page_type) do
    # Define characteristic patterns for each page type
    case page_type do
      :home ->
        # High link count, moderate content, many images
        generate_pattern(%{link_count: 2.0, image_count: 1.5, heading_count: 1.0})

      :category ->
        # High link count, many list elements, moderate images
        generate_pattern(%{link_count: 2.5, list_count: 2.0, image_count: 1.0})

      :product ->
        # Moderate links, high image count, forms present, detailed text
        generate_pattern(%{image_count: 2.5, form_count: 1.5, word_count: 1.5})

      :article ->
        # High text content, many paragraphs, long sentences
        generate_pattern(%{word_count: 2.5, sentence_count: 2.0, paragraph_count: 2.0})

      :search ->
        # Forms present, high link count, list structure
        generate_pattern(%{form_count: 2.0, link_count: 2.0, list_count: 1.5})

      :error ->
        # Low content, few elements, specific status codes
        generate_pattern(%{word_count: -1.0, element_count: -1.0, link_count: -0.5})

      :other ->
        # Neutral pattern
        generate_pattern(%{})
    end
  end

  @spec generate_pattern(map()) :: [float()]
  defp generate_pattern(overrides) do
    # Default neutral pattern (43 features)
    defaults = List.duplicate(0.0, @total_features)

    # Feature index mapping
    feature_indices = %{
      element_count: 0,
      unique_tag_count: 1,
      max_nesting_depth: 2,
      link_count: 5,
      form_count: 6,
      image_count: 7,
      table_count: 8,
      list_count: 9,
      heading_count: 10,
      word_count: 17,
      sentence_count: 18,
      paragraph_count: 19
    }

    # Apply overrides
    Enum.reduce(overrides, defaults, fn {feature, value}, acc ->
      case Map.get(feature_indices, feature) do
        nil -> acc
        idx -> List.replace_at(acc, idx, value)
      end
    end)
  end

  @spec load_model_from_disk(String.t()) :: {:ok, map(), map()} | {:error, atom()}
  defp load_model_from_disk(path) do
    params_path = Path.join(path, "params.bin")
    stats_path = Path.join(path, "feature_stats.bin")

    with {:ok, params_binary} <- File.read(params_path),
         {:ok, stats_binary} <- File.read(stats_path) do
      params = :erlang.binary_to_term(params_binary, [:safe])
      stats = :erlang.binary_to_term(stats_binary, [:safe])
      {:ok, params, stats}
    else
      {:error, :enoent} -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec save_model_to_disk(String.t(), map(), map()) :: :ok | {:error, atom()}
  defp save_model_to_disk(path, params, feature_stats) do
    # Ensure directory exists
    File.mkdir_p!(path)

    params_path = Path.join(path, "params.bin")
    stats_path = Path.join(path, "feature_stats.bin")
    metadata_path = Path.join(path, "metadata.json")

    # Serialize params (Nx tensors need special handling)
    params_binary = :erlang.term_to_binary(params)
    stats_binary = :erlang.term_to_binary(feature_stats)

    metadata =
      Jason.encode!(%{
        saved_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        model_type: "page_classifier",
        features: @total_features,
        classes: @page_types,
        version: "1.0.0"
      })

    with :ok <- File.write(params_path, params_binary),
         :ok <- File.write(stats_path, stats_binary),
         :ok <- File.write(metadata_path, metadata) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end
end
