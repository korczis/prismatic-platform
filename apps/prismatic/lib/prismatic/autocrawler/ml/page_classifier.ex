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
    batch_size: 32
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
    GenServer.call(classifier, {:classify, feature_vector})
  end

  @doc """
  Classify multiple pages in batch for improved performance.
  """
  @spec classify_batch(GenServer.server(), [map()]) ::
          {:ok, [classification_result()]} | {:error, atom()}
  def classify_batch(classifier, feature_vectors) do
    GenServer.call(classifier, {:classify_batch, feature_vectors})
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

    # Initialize with dummy parameters (would be loaded from training)
    params = initialize_dummy_params()

    # Feature normalization statistics (would be computed from training data)
    feature_stats = initialize_feature_stats()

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
      }
    }

    Logger.info("PageClassifier started with model version #{config.model_version}")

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
      content_length: %{mean: 50000.0, std: 100_000.0},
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
      features = feature_vector.features
      dom_features = features.dom_structural
      text_features = features.text_content
      response_features = features.response_meta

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
        length(text_features.content_categories || []) / 10.0,
        normalize_feature(text_features.total_text_length, %{mean: 5000.0, std: 8000.0}),

        # Response features (11)
        normalize_status_code(response_features.status_code),
        normalize_feature(response_features.content_length, feature_stats.content_length),
        encode_content_type(response_features.content_type),
        normalize_feature(response_features.response_time_ms, feature_stats.response_time_ms),
        normalize_feature(response_features.redirect_count, %{mean: 0.2, std: 0.5}),
        normalize_feature(response_features.compression_ratio, %{mean: 0.8, std: 0.2}),
        normalize_feature(response_features.header_count, feature_stats.header_count),
        length(response_features.cache_directives || []) / 5.0,
        length(response_features.security_headers || []) / 6.0,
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
end
