defmodule Prismatic.AutoCrawler.ML.RelevanceScorer do
  @moduledoc """
  AutoCrawler Relevance Scorer - Axon neural network for content relevance scoring.

  Lightweight ML model for real-time relevance assessment using:
  - Axon neural network optimized for regression
  - Query-content matching and semantic similarity
  - Content quality assessment and freshness scoring
  - Relevance scores (0.0-1.0) for frontier prioritization
  - Performance optimization with caching and batch processing

  ## Relevance Factors

  The scorer considers multiple relevance dimensions:
  - **Query Matching** - Keyword and semantic similarity to crawl objectives
  - **Content Quality** - Page structure, readability, information density
  - **Content Freshness** - Recency indicators and update patterns
  - **Authority Signals** - Domain reputation and linking patterns
  - **User Intent Match** - Alignment with expected content types

  ## Usage

      # Initialize relevance scorer
      {:ok, pid} = RelevanceScorer.start_link([])

      # Score single page
      query_context = %{keywords: ["elixir", "programming"], intent: :educational}
      feature_vector = %{features: %{...}}
      {:ok, score} = RelevanceScorer.score_relevance(pid, feature_vector, query_context)
      # => {:ok, %{relevance_score: 0.87, confidence: 0.92, factors: %{...}}}

      # Batch scoring for frontier prioritization
      pages = [{feature_vector1, url1}, {feature_vector2, url2}]
      {:ok, scores} = RelevanceScorer.score_batch(pid, pages, query_context)

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.ML.RelevanceScorer,
        model_version: "1.0.0",
        cache_size: 15_000,
        cache_ttl: :timer.minutes(30),
        quality_weight: 0.4,
        freshness_weight: 0.2,
        authority_weight: 0.3,
        match_weight: 0.1

  """

  use GenServer

  require Logger

  @typedoc "Query context for relevance scoring"
  @type query_context :: %{
          keywords: [String.t()],
          intent: :educational | :commercial | :navigational | :informational,
          domain_preferences: [String.t()],
          content_type_preferences: [String.t()],
          freshness_requirement: :any | :recent | :latest,
          quality_threshold: float()
        }

  @typedoc "Relevance scoring result"
  @type relevance_result :: %{
          relevance_score: float(),
          confidence: float(),
          factors: %{
            query_match: float(),
            content_quality: float(),
            content_freshness: float(),
            authority_signals: float(),
            intent_alignment: float()
          },
          feature_contributions: map(),
          model_version: String.t(),
          inference_time_ms: non_neg_integer()
        }

  @typedoc "Scorer state"
  @type state :: %{
          model: Axon.t(),
          params: map(),
          feature_stats: map(),
          query_embeddings: map(),
          cache: :ets.tid(),
          config: map(),
          stats: %{
            scores_computed: non_neg_integer(),
            cache_hits: non_neg_integer(),
            avg_score: float(),
            avg_inference_time_ms: float()
          }
        }

  # Feature dimensions
  # From PageClassifier
  @base_features 43
  # Query context features
  @query_features 10
  @total_features @base_features + @query_features

  # Relevance factor weights
  # @default_weights %{
  #   quality_weight: 0.4,
  #   freshness_weight: 0.2,
  #   authority_weight: 0.3,
  #   match_weight: 0.1
  # }

  # Default configuration
  @default_config %{
    model_version: "1.0.0",
    cache_size: 15_000,
    cache_ttl: :timer.minutes(30),
    quality_weight: 0.4,
    freshness_weight: 0.2,
    authority_weight: 0.3,
    match_weight: 0.1,
    batch_size: 32
  }

  # Common domain authority scores (simplified)
  @domain_authority %{
    "wikipedia.org" => 0.95,
    "github.com" => 0.90,
    "stackoverflow.com" => 0.88,
    "medium.com" => 0.75,
    "reddit.com" => 0.70
  }

  ## Public API

  @doc """
  Start the RelevanceScorer GenServer.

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
  Score relevance of a single page against query context.

  ## Parameters

    * `scorer` - RelevanceScorer GenServer PID or name
    * `feature_vector` - Feature vector from Parser
    * `query_context` - Query context and preferences

  Returns `{:ok, relevance_result}` on success.
  """
  @spec score_relevance(GenServer.server(), map(), query_context()) ::
          {:ok, relevance_result()} | {:error, atom()}
  def score_relevance(scorer, feature_vector, query_context) do
    GenServer.call(scorer, {:score_relevance, feature_vector, query_context}, 10_000)
  end

  @doc """
  Score relevance for multiple pages in batch.
  """
  @spec score_batch(GenServer.server(), [{map(), String.t()}], query_context()) ::
          {:ok, [relevance_result()]} | {:error, atom()}
  def score_batch(scorer, page_data, query_context) do
    GenServer.call(scorer, {:score_batch, page_data, query_context}, 30_000)
  end

  @doc """
  Update query embeddings for improved matching.
  """
  @spec update_query_embeddings(GenServer.server(), map()) :: :ok
  def update_query_embeddings(scorer, embeddings) do
    GenServer.cast(scorer, {:update_embeddings, embeddings})
  end

  @doc """
  Get scorer statistics and performance metrics.
  """
  @spec get_stats(GenServer.server()) :: map()
  def get_stats(scorer) do
    GenServer.call(scorer, :get_stats, 5_000)
  end

  @doc """
  Clear relevance cache.
  """
  @spec clear_cache(GenServer.server()) :: :ok
  def clear_cache(scorer) do
    GenServer.cast(scorer, :clear_cache)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))

    # Create cache table
    cache =
      :ets.new(:relevance_scorer_cache, [
        :set,
        :private,
        {:read_concurrency, true}
      ])

    # Build Axon model
    model = build_model()

    # Initialize with dummy parameters
    params = initialize_dummy_params()

    # Feature normalization statistics
    feature_stats = initialize_feature_stats()

    # Query embeddings storage
    query_embeddings = %{}

    state = %{
      model: model,
      params: params,
      feature_stats: feature_stats,
      query_embeddings: query_embeddings,
      cache: cache,
      config: config,
      stats: %{
        scores_computed: 0,
        cache_hits: 0,
        avg_score: 0.0,
        avg_inference_time_ms: 0.0
      }
    }

    Logger.info("RelevanceScorer started with model version #{config.model_version}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:score_relevance, feature_vector, query_context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Check cache first
    cache_key = compute_cache_key(feature_vector, query_context)

    case :ets.lookup(state.cache, cache_key) do
      [{^cache_key, result, timestamp}] ->
        # Check TTL
        if System.system_time(:millisecond) - timestamp < state.config.cache_ttl do
          updated_stats = %{state.stats | cache_hits: state.stats.cache_hits + 1}
          new_state = %{state | stats: updated_stats}
          {:reply, {:ok, result}, new_state}
        else
          # Cache expired
          perform_scoring(feature_vector, query_context, start_time, state)
        end

      [] ->
        # Not in cache
        perform_scoring(feature_vector, query_context, start_time, state)
    end
  end

  @impl GenServer
  def handle_call({:score_batch, page_data, query_context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Process in batches
      batch_size = state.config.batch_size

      results =
        page_data
        |> Enum.chunk_every(batch_size)
        |> Enum.flat_map(fn batch ->
          process_scoring_batch(batch, query_context, state)
        end)

      end_time = System.monotonic_time(:millisecond)
      inference_time = end_time - start_time

      # Update statistics
      updated_stats = %{
        state.stats
        | scores_computed: state.stats.scores_computed + Enum.count(page_data),
          avg_inference_time_ms:
            update_avg_inference_time(
              state.stats.avg_inference_time_ms,
              state.stats.scores_computed,
              inference_time
            )
      }

      new_state = %{state | stats: updated_stats}
      {:reply, {:ok, results}, new_state}
    rescue
      e ->
        Logger.error("Batch relevance scoring failed: #{inspect(e)}")
        {:reply, {:error, :scoring_failed}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        model_version: state.config.model_version,
        cache_size: :ets.info(state.cache, :size),
        cache_memory: :ets.info(state.cache, :memory) * :erlang.system_info(:wordsize),
        query_embeddings_count: map_size(state.query_embeddings)
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_cast({:update_embeddings, embeddings}, state) do
    new_state = %{state | query_embeddings: Map.merge(state.query_embeddings, embeddings)}
    Logger.info("Query embeddings updated: #{map_size(embeddings)} new entries")
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast(:clear_cache, state) do
    :ets.delete_all_objects(state.cache)
    Logger.info("Relevance scoring cache cleared")
    {:noreply, state}
  end

  ## Private Functions

  @spec build_model() :: Axon.t()
  defp build_model do
    # Build neural network for relevance scoring
    Axon.input("features", shape: {nil, @total_features})
    |> Axon.dense(64, activation: :relu, name: "hidden1")
    |> Axon.dropout(rate: 0.3, name: "dropout1")
    |> Axon.dense(32, activation: :relu, name: "hidden2")
    |> Axon.dropout(rate: 0.2, name: "dropout2")
    |> Axon.dense(16, activation: :relu, name: "hidden3")
    # Single relevance score
    |> Axon.dense(1, activation: :sigmoid, name: "output")
  end

  @spec initialize_dummy_params() :: map()
  defp initialize_dummy_params do
    # Initialize with random weights
    model = build_model()

    key = Nx.Random.key(0)
    {random_tensor, _new_key} = Nx.Random.uniform(key, shape: {1, @total_features})
    dummy_input = %{"features" => random_tensor}

    {init_fn, _} = Axon.build(model, mode: :inference)
    init_fn.(dummy_input, %{})
  end

  @spec initialize_feature_stats() :: map()
  defp initialize_feature_stats do
    # Extend base feature stats with query-specific features
    # Note: PageClassifier.initialize_feature_stats/0 is private, using local defaults
    base_stats = %{}

    Map.merge(base_stats, %{
      # Query context features
      keyword_density: %{mean: 0.02, std: 0.015},
      semantic_similarity: %{mean: 0.5, std: 0.3},
      domain_authority: %{mean: 0.5, std: 0.3},
      content_freshness: %{mean: 0.3, std: 0.4},
      intent_alignment: %{mean: 0.6, std: 0.3}
    })
  end

  @spec perform_scoring(map(), query_context(), integer(), state()) ::
          {:reply, {:ok, relevance_result()}, state()}
  defp perform_scoring(feature_vector, query_context, start_time, state) do
    try do
      # Preprocess features with query context
      {:ok, processed_features} =
        preprocess_features_with_query(
          feature_vector,
          query_context,
          state.feature_stats,
          state.query_embeddings
        )

      # Run inference
      input = %{"features" => processed_features}
      {_init_fn, predict_fn} = Axon.build(state.model, mode: :inference)

      relevance_tensor = predict_fn.(state.params, input)
      relevance_score = Nx.to_number(relevance_tensor)

      # Calculate individual factor scores
      factors = calculate_relevance_factors(feature_vector, query_context, state.config)

      # Calculate feature contributions (simplified attribution)
      feature_contributions = calculate_feature_contributions(processed_features)

      end_time = System.monotonic_time(:millisecond)
      inference_time = end_time - start_time

      # Determine confidence based on score consistency
      confidence = calculate_confidence(relevance_score, factors)

      result = %{
        relevance_score: relevance_score,
        confidence: confidence,
        factors: factors,
        feature_contributions: feature_contributions,
        model_version: state.config.model_version,
        inference_time_ms: inference_time
      }

      # Cache result
      cache_key = compute_cache_key(feature_vector, query_context)
      :ets.insert(state.cache, {cache_key, result, System.system_time(:millisecond)})

      # Update statistics
      updated_stats = %{
        state.stats
        | scores_computed: state.stats.scores_computed + 1,
          avg_score:
            update_avg_score(state.stats.avg_score, state.stats.scores_computed, relevance_score),
          avg_inference_time_ms:
            update_avg_inference_time(
              state.stats.avg_inference_time_ms,
              state.stats.scores_computed,
              inference_time
            )
      }

      new_state = %{state | stats: updated_stats}

      {:reply, {:ok, result}, new_state}
    rescue
      e ->
        Logger.error("Relevance scoring failed: #{inspect(e)}")
        {:reply, {:error, :scoring_failed}, state}
    end
  end

  @spec process_scoring_batch([{map(), String.t()}], query_context(), state()) :: [
          relevance_result()
        ]
  defp process_scoring_batch(batch, query_context, state) do
    # Preprocess all features with query context
    processed_batch =
      Enum.map(batch, fn {feature_vector, _url} ->
        case preprocess_features_with_query(
               feature_vector,
               query_context,
               state.feature_stats,
               state.query_embeddings
             ) do
          {:ok, features} -> features
          {:error, _} -> Nx.broadcast(0.0, {@total_features})
        end
      end)

    # Stack into batch tensor
    batch_tensor = Nx.stack(processed_batch)

    # Run batch inference
    input = %{"features" => batch_tensor}
    {_init_fn, predict_fn} = Axon.build(state.model, mode: :inference)

    batch_scores = predict_fn.(state.params, input)

    # Process results
    batch_scores
    |> Nx.to_flat_list()
    |> Enum.zip(batch)
    |> Enum.map(fn {relevance_score, {feature_vector, _url}} ->
      factors = calculate_relevance_factors(feature_vector, query_context, state.config)
      confidence = calculate_confidence(relevance_score, factors)

      %{
        relevance_score: relevance_score,
        confidence: confidence,
        factors: factors,
        # Skip for batch processing
        feature_contributions: %{},
        model_version: state.config.model_version,
        # Batch timing handled at higher level
        inference_time_ms: 0
      }
    end)
  end

  @spec preprocess_features_with_query(map(), query_context(), map(), map()) ::
          {:ok, Nx.t()} | {:error, atom()}
  defp preprocess_features_with_query(
         feature_vector,
         query_context,
         feature_stats,
         query_embeddings
       ) do
    try do
      # Get base features (local preprocessing)
      # Note: PageClassifier.preprocess_features/2 is private, using local implementation
      base_features = local_preprocess_features(feature_vector, feature_stats)

      # Extract query context features
      query_features = extract_query_features(feature_vector, query_context, query_embeddings)

      # Combine base and query features
      combined_features = Nx.concatenate([base_features, query_features])

      {:ok, combined_features}
    rescue
      e ->
        Logger.error("Feature preprocessing with query failed: #{inspect(e)}")
        {:error, :preprocessing_failed}
    end
  end

  # Local preprocessing to avoid calling private PageClassifier function
  @spec local_preprocess_features(map(), map()) :: Nx.t()
  defp local_preprocess_features(feature_vector, feature_stats) do
    # Extract and normalize base features locally
    text_features = Map.get(feature_vector, :features, %{}) |> Map.get(:text_content, %{})
    dom_features = Map.get(feature_vector, :features, %{}) |> Map.get(:dom_structural, %{})

    base_values = [
      normalize_value(
        Map.get(text_features, :word_count, 0),
        Map.get(feature_stats, :word_count)
      ),
      normalize_value(
        Map.get(text_features, :readability_score, 50),
        Map.get(feature_stats, :readability_score)
      ),
      normalize_value(
        Map.get(dom_features, :element_count, 0),
        Map.get(feature_stats, :element_count)
      ),
      normalize_value(
        Map.get(dom_features, :heading_count, 0),
        Map.get(feature_stats, :heading_count)
      )
    ]

    Nx.tensor(base_values)
  end

  # Normalize a value using z-score normalization
  @spec normalize_value(number(), map() | nil) :: float()
  defp normalize_value(value, nil), do: value * 1.0

  defp normalize_value(value, %{mean: mean, std: std}) when std > 0 do
    (value - mean) / std
  end

  defp normalize_value(value, _stats), do: value * 1.0

  @spec extract_query_features(map(), query_context(), map()) :: Nx.t()
  defp extract_query_features(feature_vector, query_context, query_embeddings) do
    url = feature_vector.url
    text_features = feature_vector.features.text_content

    query_feature_values = [
      # Keyword density in content
      calculate_keyword_density(text_features, query_context.keywords),

      # Semantic similarity (simplified)
      calculate_semantic_similarity(text_features, query_context, query_embeddings),

      # Domain authority
      calculate_domain_authority(url),

      # Content freshness indicators
      calculate_content_freshness(feature_vector),

      # Intent alignment
      calculate_intent_alignment(feature_vector, query_context),

      # Domain preference match
      calculate_domain_preference_match(url, query_context),

      # Content type preference match
      calculate_content_type_match(feature_vector, query_context),

      # Quality threshold compliance
      calculate_quality_compliance(feature_vector, query_context),

      # Freshness requirement match
      calculate_freshness_requirement_match(feature_vector, query_context),

      # Overall query relevance (meta-feature)
      calculate_meta_relevance(feature_vector, query_context)
    ]

    Nx.tensor(query_feature_values)
  end

  @spec calculate_keyword_density(map(), [String.t()]) :: float()
  defp calculate_keyword_density(text_features, keywords) do
    if Enum.empty?(keywords) or text_features.word_count == 0 do
      0.0
    else
      # Simplified keyword density calculation
      keyword_count = length(keywords)
      # Simplified estimation
      estimated_matches = keyword_count * 0.1
      estimated_matches / text_features.word_count
    end
  end

  @spec calculate_semantic_similarity(map(), query_context(), map()) :: float()
  defp calculate_semantic_similarity(text_features, query_context, _query_embeddings) do
    # Simplified semantic similarity based on content categories and language
    intent_score =
      case query_context.intent do
        :educational -> if "content" in text_features.content_categories, do: 0.8, else: 0.3
        :commercial -> if "form" in text_features.content_categories, do: 0.7, else: 0.4
        :navigational -> if "navigation" in text_features.content_categories, do: 0.9, else: 0.2
        :informational -> if "article" in text_features.content_categories, do: 0.8, else: 0.5
        _ -> 0.5
      end

    # Language matching bonus
    language_bonus =
      case {text_features.language_detected, Map.get(query_context, :language_preference)} do
        {lang, lang} when not is_nil(lang) -> 0.1
        _ -> 0.0
      end

    min(1.0, intent_score + language_bonus)
  end

  @spec calculate_domain_authority(String.t()) :: float()
  defp calculate_domain_authority(url) do
    domain = url |> URI.parse() |> Map.get(:host, "")

    # Check exact match first
    case Map.get(@domain_authority, domain) do
      nil ->
        # Check for subdomain patterns
        domain_parts = String.split(domain, ".")

        if Enum.count(domain_parts) >= 2 do
          root_domain = Enum.take(domain_parts, -2) |> Enum.join(".")
          # Default authority
          Map.get(@domain_authority, root_domain, 0.5)
        else
          0.5
        end

      authority ->
        authority
    end
  end

  @spec calculate_content_freshness(map()) :: float()
  defp calculate_content_freshness(feature_vector) do
    # Estimate freshness based on response headers and content indicators
    response_features = feature_vector.features.response_meta

    base_freshness = 0.5

    # Check for freshness indicators in cache directives
    freshness_bonus =
      if "no-cache" in response_features.cache_directives do
        0.3
      else
        0.0
      end

    # Response time as freshness indicator (faster = more likely fresh)
    response_time_bonus = max(0.0, (1000 - response_features.response_time_ms) / 2000)

    min(1.0, base_freshness + freshness_bonus + response_time_bonus)
  end

  @spec calculate_intent_alignment(map(), query_context()) :: float()
  defp calculate_intent_alignment(feature_vector, query_context) do
    text_features = feature_vector.features.text_content
    dom_features = feature_vector.features.dom_structural

    case query_context.intent do
      :educational ->
        # Educational content indicators
        article_score = if "content" in text_features.content_categories, do: 0.4, else: 0.0
        readability_score = text_features.readability_score / 100.0 * 0.3
        structure_score = if dom_features.heading_count > 2, do: 0.3, else: 0.1
        article_score + readability_score + structure_score

      :commercial ->
        # Commercial indicators
        form_score = (dom_features.form_count > 0 && 0.4) || 0.0
        link_density = min(0.3, dom_features.link_count / 100.0)
        product_score = if text_features.word_count > 200, do: 0.3, else: 0.1
        form_score + link_density + product_score

      :navigational ->
        # Navigation indicators
        nav_score = if "navigation" in text_features.content_categories, do: 0.6, else: 0.2
        link_score = min(0.4, dom_features.link_count / 50.0)
        nav_score + link_score

      :informational ->
        # Information indicators
        content_score = (text_features.word_count > 300 && 0.4) || 0.2
        structure_score = (dom_features.heading_count > 1 && 0.3) || 0.1
        readability_score = text_features.readability_score / 100.0 * 0.3
        content_score + structure_score + readability_score
    end
    |> min(1.0)
  end

  @spec calculate_domain_preference_match(String.t(), query_context()) :: float()
  defp calculate_domain_preference_match(url, query_context) do
    case Map.get(query_context, :domain_preferences, []) do
      # No preference
      [] ->
        0.5

      preferences ->
        domain = url |> URI.parse() |> Map.get(:host, "")

        if Enum.any?(preferences, &String.contains?(domain, &1)) do
          1.0
        else
          0.2
        end
    end
  end

  @spec calculate_content_type_match(map(), query_context()) :: float()
  defp calculate_content_type_match(feature_vector, query_context) do
    case Map.get(query_context, :content_type_preferences, []) do
      # No preference
      [] ->
        0.5

      preferences ->
        content_type = feature_vector.features.response_meta.content_type

        if Enum.any?(preferences, &String.contains?(content_type, &1)) do
          1.0
        else
          0.3
        end
    end
  end

  @spec calculate_quality_compliance(map(), query_context()) :: float()
  defp calculate_quality_compliance(feature_vector, query_context) do
    threshold = Map.get(query_context, :quality_threshold, 0.5)
    text_features = feature_vector.features.text_content

    # Simple quality score based on readability and content length
    quality_score =
      text_features.readability_score / 100.0 * 0.6 +
        min(1.0, text_features.word_count / 1000.0) * 0.4

    if quality_score >= threshold, do: 1.0, else: quality_score / threshold
  end

  @spec calculate_freshness_requirement_match(map(), query_context()) :: float()
  defp calculate_freshness_requirement_match(feature_vector, query_context) do
    requirement = Map.get(query_context, :freshness_requirement, :any)
    freshness_score = calculate_content_freshness(feature_vector)

    case requirement do
      :any -> 1.0
      :recent -> if freshness_score > 0.5, do: 1.0, else: freshness_score * 2
      :latest -> if freshness_score > 0.8, do: 1.0, else: freshness_score * 1.25
    end
  end

  @spec calculate_meta_relevance(map(), query_context()) :: float()
  defp calculate_meta_relevance(feature_vector, query_context) do
    # Meta-feature combining multiple signals
    text_features = feature_vector.features.text_content
    dom_features = feature_vector.features.dom_structural

    # Content density
    content_density = text_features.word_count / max(1, dom_features.element_count)

    # Structural coherence
    structure_score =
      if dom_features.heading_count > 0 and dom_features.paragraph_count > 0 do
        0.6
      else
        0.3
      end

    # Keyword presence estimation
    keyword_presence =
      if !Enum.empty?(query_context.keywords) do
        # Simplified estimation
        0.4
      else
        0.2
      end

    min(1.0, content_density / 10.0) * 0.4 + structure_score * 0.3 + keyword_presence * 0.3
  end

  @spec calculate_relevance_factors(map(), query_context(), map()) :: map()
  defp calculate_relevance_factors(feature_vector, query_context, _config) do
    %{
      query_match:
        calculate_keyword_density(feature_vector.features.text_content, query_context.keywords) *
          5.0,
      content_quality: feature_vector.features.text_content.readability_score / 100.0,
      content_freshness: calculate_content_freshness(feature_vector),
      authority_signals: calculate_domain_authority(feature_vector.url),
      intent_alignment: calculate_intent_alignment(feature_vector, query_context)
    }
  end

  @spec calculate_confidence(float(), map()) :: float()
  defp calculate_confidence(relevance_score, factors) do
    # Calculate confidence based on factor consistency
    factor_values = Map.values(factors)
    factor_variance = calculate_variance(factor_values)

    # Higher variance = lower confidence
    base_confidence = 1.0 - factor_variance
    score_confidence = if relevance_score > 0.7 or relevance_score < 0.3, do: 0.1, else: 0.0

    min(1.0, base_confidence + score_confidence)
  end

  @spec calculate_variance([float()]) :: float()
  defp calculate_variance([]), do: 0.0

  defp calculate_variance(values) do
    values_count = Enum.count(values)
    mean = Enum.sum(values) / values_count

    variance =
      values
      |> Enum.map(&((&1 - mean) ** 2))
      |> Enum.sum()
      |> Kernel./(values_count)

    min(1.0, variance)
  end

  @spec calculate_feature_contributions(Nx.t()) :: map()
  defp calculate_feature_contributions(features) do
    # Simplified feature contribution analysis
    feature_list = Nx.to_flat_list(features)

    %{
      high_impact: Enum.count(feature_list, &(&1 > 2.0)),
      medium_impact: Enum.count(feature_list, &(&1 > 1.0 and &1 <= 2.0)),
      low_impact: Enum.count(feature_list, &(&1 > -1.0 and &1 <= 1.0)),
      negative_impact: Enum.count(feature_list, &(&1 <= -1.0))
    }
  end

  @spec compute_cache_key(map(), query_context()) :: binary()
  defp compute_cache_key(feature_vector, query_context) do
    # Create hash combining feature vector and query context
    key_data = [
      feature_vector.url,
      feature_vector.features.text_content.word_count,
      query_context.keywords,
      query_context.intent
    ]

    :crypto.hash(:sha256, :erlang.term_to_binary(key_data))
  end

  @spec update_avg_score(float(), non_neg_integer(), float()) :: float()
  defp update_avg_score(current_avg, count, new_score) when count > 0 do
    (current_avg * count + new_score) / (count + 1)
  end

  defp update_avg_score(_current_avg, 0, new_score) do
    new_score
  end

  @spec update_avg_inference_time(float(), non_neg_integer(), non_neg_integer()) :: float()
  defp update_avg_inference_time(current_avg, count, new_time) when count > 0 do
    (current_avg * count + new_time) / (count + 1)
  end

  defp update_avg_inference_time(_current_avg, 0, new_time) do
    new_time * 1.0
  end
end
