defmodule Prismatic.AutoCrawler.ML.NeuralPrioritizer do
  @moduledoc """
  Neural URL Prioritizer - Axon-based intelligent URL scoring for crawl frontier.

  Implements a production-ready neural network for URL prioritization using:
  - Axon deep learning for multi-factor scoring
  - URL feature extraction (structural, lexical, contextual)
  - Real-time inference with ETS caching
  - Continuous learning from crawl outcomes
  - Integration with genetic algorithm for hybrid optimization

  ## Neural Architecture

  ```
  URL Features (48-dim) -> Dense(128) -> ReLU -> Dropout(0.3)
                        -> Dense(64)  -> ReLU -> Dropout(0.2)
                        -> Dense(32)  -> ReLU
                        -> Dense(1)   -> Sigmoid -> Priority Score [0, 1]
  ```

  ## Feature Categories

  1. **Structural Features** (12): Path depth, query params, fragment, extension
  2. **Lexical Features** (16): Character distributions, token patterns, entropy
  3. **Contextual Features** (12): Domain signals, discovery source, crawl history
  4. **Temporal Features** (8): Freshness, update frequency, age signals

  ## Usage

      # Start prioritizer
      {:ok, pid} = NeuralPrioritizer.start_link([])

      # Score single URL
      {:ok, score} = NeuralPrioritizer.score_url(pid, "https://example.com/article/123")
      # => {:ok, %{priority_score: 0.87, confidence: 0.92, features: %{...}}}

      # Score batch for efficiency
      urls = ["https://a.com/1", "https://b.com/2", "https://c.com/3"]
      {:ok, scores} = NeuralPrioritizer.score_batch(pid, urls, context)

      # Report crawl outcome for continuous learning
      :ok = NeuralPrioritizer.report_outcome(pid, url, %{success: true, value: 0.9})

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.ML.NeuralPrioritizer,
        model_version: "1.0.0",
        cache_size: 50_000,
        cache_ttl: :timer.minutes(15),
        learning_rate: 0.0005,
        batch_size: 64

  """

  use GenServer

  require Logger

  @typedoc "URL scoring result"
  @type score_result :: %{
          priority_score: float(),
          confidence: float(),
          category: :critical | :high | :normal | :low,
          features: map(),
          feature_importance: map(),
          inference_time_ms: non_neg_integer(),
          model_version: String.t()
        }

  @typedoc "Crawl outcome for learning"
  @type crawl_outcome :: %{
          success: boolean(),
          value: float(),
          response_code: pos_integer() | nil,
          content_value: float() | nil,
          discovery_count: non_neg_integer() | nil
        }

  @typedoc "Prioritizer state"
  @type state :: %{
          model: Axon.t(),
          params: map(),
          feature_stats: map(),
          cache: :ets.tid(),
          outcome_buffer: :queue.queue(),
          config: map(),
          stats: %{
            scores_computed: non_neg_integer(),
            cache_hits: non_neg_integer(),
            avg_score: float(),
            outcomes_collected: non_neg_integer()
          }
        }

  # Feature dimensions
  @structural_features 12
  @lexical_features 16
  @contextual_features 12
  @temporal_features 8
  @total_features @structural_features + @lexical_features + @contextual_features +
                    @temporal_features

  # Hidden layer dimensions
  @hidden_1 128
  @hidden_2 64
  @hidden_3 32

  # Default configuration
  @default_config %{
    model_version: "1.0.0",
    cache_size: 50_000,
    cache_ttl: :timer.minutes(15),
    learning_rate: 0.0005,
    batch_size: 64,
    online_learning_threshold: 100,
    priority_thresholds: %{
      critical: 0.9,
      high: 0.7,
      normal: 0.4,
      low: 0.0
    }
  }

  # Common TLD authority signals
  @tld_authority %{
    "gov" => 0.95,
    "edu" => 0.90,
    "org" => 0.75,
    "com" => 0.60,
    "net" => 0.55,
    "io" => 0.50,
    "co" => 0.45,
    "info" => 0.30,
    "biz" => 0.25
  }

  # High-value URL patterns
  @high_value_patterns [
    ~r/\/article\//i,
    ~r/\/product\//i,
    ~r/\/detail\//i,
    ~r/\/profile\//i,
    ~r/\/company\//i,
    ~r/\/news\//i,
    ~r/\/press-release\//i
  ]

  # Low-value URL patterns
  @low_value_patterns [
    ~r/\/login\//i,
    ~r/\/logout\//i,
    ~r/\/admin\//i,
    ~r/\/api\//i,
    ~r/\/static\//i,
    ~r/\/assets\//i,
    ~r/\/cdn\//i,
    ~r/\.(css|js|ico|woff|ttf)$/i
  ]

  ## Public API

  @doc """
  Start the NeuralPrioritizer GenServer.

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
  Score a single URL for crawl priority.

  ## Parameters

    * `prioritizer` - NeuralPrioritizer GenServer PID or name
    * `url` - URL to score
    * `context` - Optional context (discovery source, domain info)

  Returns `{:ok, score_result}` on success.
  """
  @spec score_url(GenServer.server(), String.t(), map()) ::
          {:ok, score_result()} | {:error, atom()}
  def score_url(prioritizer, url, context \\ %{}) do
    GenServer.call(prioritizer, {:score_url, url, context}, 10_000)
  end

  @doc """
  Score multiple URLs in batch for improved performance.
  """
  @spec score_batch(GenServer.server(), [String.t()], map()) ::
          {:ok, [score_result()]} | {:error, atom()}
  def score_batch(prioritizer, urls, context \\ %{}) do
    GenServer.call(prioritizer, {:score_batch, urls, context}, 30_000)
  end

  @doc """
  Report crawl outcome for continuous learning.
  """
  @spec report_outcome(GenServer.server(), String.t(), crawl_outcome()) :: :ok
  def report_outcome(prioritizer, url, outcome) do
    GenServer.cast(prioritizer, {:report_outcome, url, outcome})
  end

  @doc """
  Get prioritizer statistics and performance metrics.
  """
  @spec get_stats(GenServer.server()) :: map()
  def get_stats(prioritizer) do
    GenServer.call(prioritizer, :get_stats, 5_000)
  end

  @doc """
  Trigger model update from collected outcomes.
  """
  @spec trigger_learning(GenServer.server()) :: {:ok, map()} | {:error, atom()}
  def trigger_learning(prioritizer) do
    GenServer.call(prioritizer, :trigger_learning, :timer.minutes(5))
  end

  @doc """
  Clear URL score cache.
  """
  @spec clear_cache(GenServer.server()) :: :ok
  def clear_cache(prioritizer) do
    GenServer.cast(prioritizer, :clear_cache)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))

    # Create ETS cache table
    cache =
      :ets.new(:neural_prioritizer_cache, [
        :set,
        :private,
        {:read_concurrency, true}
      ])

    # Build Axon model
    model = build_model()

    # Initialize parameters with Xavier initialization
    params = initialize_params()

    # Feature normalization statistics
    feature_stats = initialize_feature_stats()

    state = %{
      model: model,
      params: params,
      feature_stats: feature_stats,
      cache: cache,
      outcome_buffer: :queue.new(),
      config: config,
      stats: %{
        scores_computed: 0,
        cache_hits: 0,
        avg_score: 0.0,
        outcomes_collected: 0
      }
    }

    Logger.info(
      "[NeuralPrioritizer] Started with #{@total_features}-dim features, model v#{config.model_version}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:score_url, url, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Check cache first
    cache_key = compute_cache_key(url, context)

    case :ets.lookup(state.cache, cache_key) do
      [{^cache_key, result, timestamp}] ->
        if System.system_time(:millisecond) - timestamp < state.config.cache_ttl do
          updated_stats = %{state.stats | cache_hits: state.stats.cache_hits + 1}
          {:reply, {:ok, result}, %{state | stats: updated_stats}}
        else
          perform_scoring(url, context, start_time, state)
        end

      [] ->
        perform_scoring(url, context, start_time, state)
    end
  end

  @impl GenServer
  def handle_call({:score_batch, urls, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      batch_size = state.config.batch_size

      urls_count = Enum.count(urls)

      results =
        urls
        |> Enum.chunk_every(batch_size)
        |> Enum.flat_map(fn batch ->
          process_scoring_batch(batch, context, state)
        end)

      end_time = System.monotonic_time(:millisecond)

      updated_stats = %{
        state.stats
        | scores_computed: state.stats.scores_computed + urls_count
      }

      Logger.debug(
        "[NeuralPrioritizer] Scored #{urls_count} URLs in #{end_time - start_time}ms"
      )

      {:reply, {:ok, results}, %{state | stats: updated_stats}}
    rescue
      e ->
        Logger.error("[NeuralPrioritizer] Batch scoring failed: #{inspect(e)}")
        {:reply, {:error, :scoring_failed}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        model_version: state.config.model_version,
        cache_size: :ets.info(state.cache, :size),
        cache_memory_bytes: :ets.info(state.cache, :memory) * :erlang.system_info(:wordsize),
        outcome_buffer_size: :queue.len(state.outcome_buffer),
        total_features: @total_features
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:trigger_learning, _from, state) do
    case :queue.len(state.outcome_buffer) do
      0 ->
        {:reply, {:error, :no_outcomes}, state}

      count when count < 10 ->
        {:reply, {:error, :insufficient_data}, state}

      _count ->
        case perform_online_learning(state) do
          {:ok, new_params, metrics} ->
            new_state = %{
              state
              | params: new_params,
                outcome_buffer: :queue.new()
            }

            {:reply, {:ok, metrics}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl GenServer
  def handle_cast({:report_outcome, url, outcome}, state) do
    # Extract features for the URL
    {:ok, features} = extract_features(url, %{})

    learning_sample = %{
      url: url,
      features: features,
      outcome: outcome,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_buffer = :queue.in(learning_sample, state.outcome_buffer)

    # Prune old samples (keep last 1000)
    pruned_buffer =
      if :queue.len(new_buffer) > 1000 do
        {_, trimmed} = :queue.out(new_buffer)
        trimmed
      else
        new_buffer
      end

    new_stats = %{
      state.stats
      | outcomes_collected: state.stats.outcomes_collected + 1
    }

    {:noreply, %{state | outcome_buffer: pruned_buffer, stats: new_stats}}
  end

  @impl GenServer
  def handle_cast(:clear_cache, state) do
    :ets.delete_all_objects(state.cache)
    Logger.info("[NeuralPrioritizer] Cache cleared")
    {:noreply, state}
  end

  ## Private Functions - Model Building

  @spec build_model() :: Axon.t()
  defp build_model do
    Axon.input("features", shape: {nil, @total_features})
    |> Axon.dense(@hidden_1, activation: :relu, name: "hidden1")
    |> Axon.dropout(rate: 0.3, name: "dropout1")
    |> Axon.dense(@hidden_2, activation: :relu, name: "hidden2")
    |> Axon.dropout(rate: 0.2, name: "dropout2")
    |> Axon.dense(@hidden_3, activation: :relu, name: "hidden3")
    |> Axon.dense(1, activation: :sigmoid, name: "priority_output")
  end

  @spec initialize_params() :: map()
  defp initialize_params do
    model = build_model()

    key = Nx.Random.key(42)
    {random_tensor, _} = Nx.Random.uniform(key, shape: {1, @total_features})
    dummy_input = %{"features" => random_tensor}

    {init_fn, _} = Axon.build(model, mode: :inference)
    init_fn.(dummy_input, %{})
  end

  @spec initialize_feature_stats() :: map()
  defp initialize_feature_stats do
    %{
      # Structural features
      path_depth: %{mean: 2.5, std: 2.0},
      path_length: %{mean: 30.0, std: 25.0},
      query_param_count: %{mean: 1.0, std: 2.0},
      fragment_present: %{mean: 0.1, std: 0.3},

      # Lexical features
      url_length: %{mean: 60.0, std: 40.0},
      digit_ratio: %{mean: 0.1, std: 0.15},
      special_char_ratio: %{mean: 0.05, std: 0.08},
      entropy: %{mean: 4.0, std: 1.5},

      # Contextual features
      domain_authority: %{mean: 0.5, std: 0.3},
      tld_score: %{mean: 0.5, std: 0.3},
      subdomain_depth: %{mean: 1.0, std: 1.0},

      # Temporal features
      freshness_score: %{mean: 0.5, std: 0.3}
    }
  end

  ## Private Functions - Scoring

  @spec perform_scoring(String.t(), map(), integer(), state()) ::
          {:reply, {:ok, score_result()}, state()}
  defp perform_scoring(url, context, start_time, state) do
    try do
      # Extract and preprocess features
      {:ok, raw_features} = extract_features(url, context)
      processed_features = preprocess_features(raw_features, state.feature_stats)

      # Run neural network inference
      input = %{"features" => processed_features}
      {_init_fn, predict_fn} = Axon.build(state.model, mode: :inference)

      priority_tensor = predict_fn.(state.params, input)
      priority_score = Nx.to_number(priority_tensor)

      # Determine category from score
      category = score_to_category(priority_score, state.config.priority_thresholds)

      # Calculate confidence based on feature quality
      confidence = calculate_confidence(raw_features, priority_score)

      # Calculate feature importance (simplified attribution)
      feature_importance = calculate_feature_importance(processed_features)

      end_time = System.monotonic_time(:millisecond)
      inference_time = end_time - start_time

      result = %{
        priority_score: priority_score,
        confidence: confidence,
        category: category,
        features: raw_features,
        feature_importance: feature_importance,
        inference_time_ms: inference_time,
        model_version: state.config.model_version
      }

      # Cache result
      cache_key = compute_cache_key(url, context)
      :ets.insert(state.cache, {cache_key, result, System.system_time(:millisecond)})

      # Update statistics
      updated_stats = %{
        state.stats
        | scores_computed: state.stats.scores_computed + 1,
          avg_score:
            update_running_avg(state.stats.avg_score, state.stats.scores_computed, priority_score)
      }

      {:reply, {:ok, result}, %{state | stats: updated_stats}}
    rescue
      e ->
        Logger.error("[NeuralPrioritizer] Scoring failed for #{url}: #{inspect(e)}")
        {:reply, {:error, :scoring_failed}, state}
    end
  end

  @spec process_scoring_batch([String.t()], map(), state()) :: [score_result()]
  defp process_scoring_batch(urls, context, state) do
    # Extract and preprocess all features
    processed_batch =
      Enum.map(urls, fn url ->
        case extract_features(url, context) do
          {:ok, raw_features} ->
            {url, raw_features, preprocess_features(raw_features, state.feature_stats)}

          {:error, _} ->
            {url, %{}, Nx.broadcast(0.0, {@total_features})}
        end
      end)

    # Stack into batch tensor
    feature_tensors = Enum.map(processed_batch, fn {_, _, features} -> features end)
    batch_tensor = Nx.stack(feature_tensors)

    # Run batch inference
    input = %{"features" => batch_tensor}
    {_init_fn, predict_fn} = Axon.build(state.model, mode: :inference)

    batch_scores = predict_fn.(state.params, input)

    # Process results
    batch_scores
    |> Nx.to_flat_list()
    |> Enum.zip(processed_batch)
    |> Enum.map(fn {priority_score, {_url, raw_features, _processed}} ->
      category = score_to_category(priority_score, state.config.priority_thresholds)
      confidence = calculate_confidence(raw_features, priority_score)

      %{
        priority_score: priority_score,
        confidence: confidence,
        category: category,
        features: raw_features,
        feature_importance: %{},
        inference_time_ms: 0,
        model_version: state.config.model_version
      }
    end)
  end

  ## Private Functions - Feature Extraction

  @spec extract_features(String.t(), map()) :: {:ok, map()} | {:error, atom()}
  defp extract_features(url, context) do
    try do
      uri = URI.parse(url)

      structural = extract_structural_features(uri)
      lexical = extract_lexical_features(url, uri)
      contextual = extract_contextual_features(uri, context)
      temporal = extract_temporal_features(context)

      features = %{
        structural: structural,
        lexical: lexical,
        contextual: contextual,
        temporal: temporal
      }

      {:ok, features}
    rescue
      e ->
        Logger.warning("[NeuralPrioritizer] Feature extraction failed: #{inspect(e)}")
        {:error, :extraction_failed}
    end
  end

  @spec extract_structural_features(URI.t()) :: map()
  defp extract_structural_features(uri) do
    path = uri.path || "/"
    path_segments = String.split(path, "/", trim: true)
    query_params = if uri.query, do: URI.decode_query(uri.query), else: %{}

    extension =
      path
      |> Path.extname()
      |> String.downcase()

    %{
      path_depth: Enum.count(path_segments),
      path_length: String.length(path),
      query_param_count: map_size(query_params),
      query_length: String.length(uri.query || ""),
      fragment_present: if(uri.fragment, do: 1.0, else: 0.0),
      has_extension: if(extension != "", do: 1.0, else: 0.0),
      is_index: if(String.contains?(path, "index"), do: 1.0, else: 0.0),
      is_root: if(path == "/" or path == "", do: 1.0, else: 0.0),
      has_id_param: if(has_id_in_query?(query_params), do: 1.0, else: 0.0),
      has_pagination: if(has_pagination_param?(query_params), do: 1.0, else: 0.0),
      extension_score: extension_score(extension),
      path_pattern_score: path_pattern_score(path)
    }
  end

  @spec extract_lexical_features(String.t(), URI.t()) :: map()
  defp extract_lexical_features(url, uri) do
    path = uri.path || "/"

    # Character distributions
    chars = String.graphemes(url)
    total_chars = max(Enum.count(chars), 1)

    digits = Enum.count(chars, &(&1 =~ ~r/\d/))
    specials = Enum.count(chars, &(&1 =~ ~r/[^\w\/\.\-]/))
    uppercase = Enum.count(chars, &(&1 =~ ~r/[A-Z]/))

    # Token analysis
    tokens = String.split(path, ~r/[\/\-_\.]/, trim: true)

    %{
      url_length: String.length(url),
      path_token_count: Enum.count(tokens),
      avg_token_length: avg_list_value(Enum.map(tokens, &String.length/1)),
      max_token_length: max_list_value(Enum.map(tokens, &String.length/1)),
      digit_ratio: digits / total_chars,
      special_char_ratio: specials / total_chars,
      uppercase_ratio: uppercase / total_chars,
      hyphen_count: count_char(url, "-"),
      underscore_count: count_char(url, "_"),
      dot_count: count_char(url, "."),
      entropy: calculate_entropy(url),
      has_uuid:
        if(String.match?(url, ~r/[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}/i),
          do: 1.0,
          else: 0.0
        ),
      has_hash: if(String.match?(url, ~r/[a-f0-9]{32,}/i), do: 1.0, else: 0.0),
      has_date_pattern:
        if(String.match?(path, ~r/\d{4}[\/\-]\d{2}[\/\-]\d{2}/), do: 1.0, else: 0.0),
      high_value_pattern: high_value_pattern_score(url),
      low_value_pattern: low_value_pattern_score(url)
    }
  end

  @spec extract_contextual_features(URI.t(), map()) :: map()
  defp extract_contextual_features(uri, context) do
    host = uri.host || ""
    host_parts = String.split(host, ".")

    tld = List.last(host_parts) || ""
    subdomain_depth = max(0, Enum.count(host_parts) - 2)

    %{
      domain_length: String.length(host),
      subdomain_depth: subdomain_depth,
      tld_score: Map.get(@tld_authority, tld, 0.4),
      domain_authority: Map.get(context, :domain_authority, 0.5),
      is_www: if(String.starts_with?(host, "www."), do: 1.0, else: 0.0),
      port_specified: if(uri.port && uri.port not in [80, 443], do: 1.0, else: 0.0),
      is_https: if(uri.scheme == "https", do: 1.0, else: 0.0),
      discovery_depth: Map.get(context, :discovery_depth, 0) / 10.0,
      same_domain: if(Map.get(context, :same_domain, true), do: 1.0, else: 0.0),
      parent_priority: Map.get(context, :parent_priority, 0.5),
      link_position_score: Map.get(context, :link_position, 0.5),
      anchor_relevance: Map.get(context, :anchor_relevance, 0.5)
    }
  end

  @spec extract_temporal_features(map()) :: map()
  defp extract_temporal_features(context) do
    now = DateTime.utc_now()

    last_seen = Map.get(context, :last_seen)
    last_modified = Map.get(context, :last_modified)

    freshness =
      case last_modified do
        nil ->
          0.5

        dt ->
          hours_ago = DateTime.diff(now, dt, :hour)
          max(0.0, 1.0 - hours_ago / (24.0 * 30))
      end

    recency =
      case last_seen do
        nil ->
          0.0

        dt ->
          hours_ago = DateTime.diff(now, dt, :hour)
          max(0.0, 1.0 - hours_ago / (24.0 * 7))
      end

    %{
      freshness_score: freshness,
      recency_score: recency,
      update_frequency: Map.get(context, :update_frequency, 0.5),
      crawl_age: Map.get(context, :crawl_age, 0.0),
      last_success_recency: Map.get(context, :last_success_recency, 0.5),
      retry_penalty: min(1.0, Map.get(context, :retry_count, 0) * 0.2),
      domain_crawl_rate: Map.get(context, :domain_crawl_rate, 0.5),
      global_priority_boost: Map.get(context, :priority_boost, 0.0)
    }
  end

  ## Private Functions - Feature Preprocessing

  @spec preprocess_features(map(), map()) :: Nx.t()
  defp preprocess_features(features, feature_stats) do
    structural = features.structural
    lexical = features.lexical
    contextual = features.contextual
    temporal = features.temporal

    feature_values = [
      # Structural features (12)
      normalize(structural.path_depth, feature_stats.path_depth),
      normalize(structural.path_length, feature_stats.path_length),
      normalize(structural.query_param_count, feature_stats.query_param_count),
      structural.query_length / 100.0,
      structural.fragment_present,
      structural.has_extension,
      structural.is_index,
      structural.is_root,
      structural.has_id_param,
      structural.has_pagination,
      structural.extension_score,
      structural.path_pattern_score,

      # Lexical features (16)
      normalize(lexical.url_length, feature_stats.url_length),
      lexical.path_token_count / 10.0,
      lexical.avg_token_length / 15.0,
      lexical.max_token_length / 30.0,
      normalize(lexical.digit_ratio, feature_stats.digit_ratio),
      normalize(lexical.special_char_ratio, feature_stats.special_char_ratio),
      lexical.uppercase_ratio,
      lexical.hyphen_count / 10.0,
      lexical.underscore_count / 10.0,
      lexical.dot_count / 5.0,
      normalize(lexical.entropy, feature_stats.entropy),
      lexical.has_uuid,
      lexical.has_hash,
      lexical.has_date_pattern,
      lexical.high_value_pattern,
      lexical.low_value_pattern,

      # Contextual features (12)
      contextual.domain_length / 50.0,
      contextual.subdomain_depth / 3.0,
      contextual.tld_score,
      contextual.domain_authority,
      contextual.is_www,
      contextual.port_specified,
      contextual.is_https,
      contextual.discovery_depth,
      contextual.same_domain,
      contextual.parent_priority,
      contextual.link_position_score,
      contextual.anchor_relevance,

      # Temporal features (8)
      temporal.freshness_score,
      temporal.recency_score,
      temporal.update_frequency,
      temporal.crawl_age,
      temporal.last_success_recency,
      temporal.retry_penalty,
      temporal.domain_crawl_rate,
      temporal.global_priority_boost
    ]

    feature_values
    |> Nx.tensor()
    |> Nx.reshape({1, @total_features})
  end

  ## Private Functions - Learning

  @spec perform_online_learning(state()) :: {:ok, map(), map()} | {:error, atom()}
  defp perform_online_learning(state) do
    try do
      # Convert outcome buffer to training data
      samples = :queue.to_list(state.outcome_buffer)

      # Prepare training tensors
      {features, labels} = prepare_training_data(samples)

      # Fine-tune model with collected outcomes
      model = state.model
      optimizer = Polaris.Optimizers.adam(learning_rate: state.config.learning_rate)

      loop =
        model
        |> Axon.Loop.trainer(:mean_squared_error, optimizer)

      # Run training for a few epochs
      updated_params =
        Axon.Loop.run(
          loop,
          [{features, labels}],
          state.params,
          epochs: 5
        )

      # Calculate improvement metrics
      samples_count = Enum.count(samples)

      metrics = %{
        samples_used: samples_count,
        epochs: 5,
        trained_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      Logger.info("[NeuralPrioritizer] Online learning completed with #{samples_count} samples")

      {:ok, updated_params, metrics}
    rescue
      e ->
        Logger.error("[NeuralPrioritizer] Online learning failed: #{inspect(e)}")
        {:error, :learning_failed}
    end
  end

  @spec prepare_training_data([map()]) :: {Nx.t(), Nx.t()}
  defp prepare_training_data(samples) do
    # Combine outcome signals into target priority score
    processed =
      Enum.map(samples, fn sample ->
        features = sample.features
        outcome = sample.outcome

        # Target: weighted combination of success and value
        target =
          if(outcome.success, do: 0.5, else: 0.0) +
            Map.get(outcome, :value, 0.0) * 0.3 +
            min(Map.get(outcome, :discovery_count, 0), 10) / 10.0 * 0.2

        target = min(1.0, max(0.0, target))

        {features, target}
      end)

    # Build tensors
    feature_stats = initialize_feature_stats()

    features =
      processed
      |> Enum.map(fn {features, _} ->
        preprocess_features(features, feature_stats)
      end)
      |> Nx.concatenate(axis: 0)

    labels =
      processed
      |> Enum.map(fn {_, target} -> target end)
      |> Nx.tensor()
      |> Nx.reshape({:auto, 1})

    {features, labels}
  end

  ## Private Functions - Helpers

  @spec normalize(number(), map()) :: float()
  defp normalize(value, %{mean: mean, std: std}) when std > 0 do
    (value - mean) / std
  end

  defp normalize(value, _stats), do: value * 1.0

  @spec score_to_category(float(), map()) :: :critical | :high | :normal | :low
  defp score_to_category(score, thresholds) do
    cond do
      score >= thresholds.critical -> :critical
      score >= thresholds.high -> :high
      score >= thresholds.normal -> :normal
      true -> :low
    end
  end

  @spec calculate_confidence(map(), float()) :: float()
  defp calculate_confidence(features, priority_score) do
    # Confidence based on feature completeness and score extremity
    feature_completeness = 1.0 - count_nil_features(features) / 10.0
    score_extremity = abs(priority_score - 0.5) * 2

    min(1.0, feature_completeness * 0.7 + score_extremity * 0.3)
  end

  @spec count_nil_features(map()) :: non_neg_integer()
  defp count_nil_features(features) when is_map(features) do
    features
    |> Map.values()
    |> Enum.reduce(0, fn value, acc ->
      case value do
        nil -> acc + 1
        m when is_map(m) -> acc + count_nil_features(m)
        _ -> acc
      end
    end)
  end

  @spec calculate_feature_importance(Nx.t()) :: map()
  defp calculate_feature_importance(features) do
    feature_list = Nx.to_flat_list(features)

    %{
      high_impact: Enum.count(feature_list, &(abs(&1) > 2.0)),
      medium_impact: Enum.count(feature_list, &(abs(&1) > 1.0 and abs(&1) <= 2.0)),
      low_impact: Enum.count(feature_list, &(abs(&1) <= 1.0))
    }
  end

  @spec compute_cache_key(String.t(), map()) :: binary()
  defp compute_cache_key(url, context) do
    key_data = {url, Map.get(context, :domain_authority), Map.get(context, :discovery_depth)}
    :crypto.hash(:sha256, :erlang.term_to_binary(key_data))
  end

  @spec update_running_avg(float(), non_neg_integer(), float()) :: float()
  defp update_running_avg(current_avg, count, new_value) when count > 0 do
    (current_avg * count + new_value) / (count + 1)
  end

  defp update_running_avg(_, 0, new_value), do: new_value

  # Helper functions for feature extraction
  defp has_id_in_query?(params) do
    Enum.any?(
      Map.keys(params),
      &(String.downcase(&1) in ["id", "item_id", "product_id", "page_id"])
    )
  end

  defp has_pagination_param?(params) do
    Enum.any?(
      Map.keys(params),
      &(String.downcase(&1) in ["page", "p", "offset", "limit", "start"])
    )
  end

  defp extension_score(extension) do
    case extension do
      "" -> 0.5
      ".html" -> 0.8
      ".htm" -> 0.8
      ".php" -> 0.6
      ".asp" -> 0.5
      ".aspx" -> 0.5
      ".jsp" -> 0.5
      ".pdf" -> 0.3
      ".doc" -> 0.2
      ".docx" -> 0.2
      ".xls" -> 0.2
      ".xlsx" -> 0.2
      ".js" -> 0.0
      ".css" -> 0.0
      ".json" -> 0.2
      ".xml" -> 0.3
      _ -> 0.4
    end
  end

  defp path_pattern_score(path) do
    cond do
      String.contains?(path, "/article/") -> 0.9
      String.contains?(path, "/product/") -> 0.85
      String.contains?(path, "/detail/") -> 0.8
      String.contains?(path, "/category/") -> 0.6
      String.contains?(path, "/tag/") -> 0.5
      String.contains?(path, "/search/") -> 0.4
      String.contains?(path, "/admin/") -> 0.1
      String.contains?(path, "/api/") -> 0.1
      true -> 0.5
    end
  end

  defp high_value_pattern_score(url) do
    matches = Enum.count(@high_value_patterns, &Regex.match?(&1, url))
    min(1.0, matches * 0.3)
  end

  defp low_value_pattern_score(url) do
    matches = Enum.count(@low_value_patterns, &Regex.match?(&1, url))
    min(1.0, matches * 0.3)
  end

  defp count_char(string, char) do
    string
    |> String.graphemes()
    |> Enum.count(&(&1 == char))
  end

  defp calculate_entropy(string) do
    chars = String.graphemes(string)
    total = Enum.count(chars)

    if total == 0 do
      0.0
    else
      chars
      |> Enum.frequencies()
      |> Map.values()
      |> Enum.map(fn count ->
        p = count / total
        -p * :math.log2(p)
      end)
      |> Enum.sum()
    end
  end

  defp avg_list_value([]), do: 0.0
  defp avg_list_value(list), do: Enum.sum(list) / Enum.count(list)

  defp max_list_value([]), do: 0
  defp max_list_value(list), do: Enum.max(list)
end
