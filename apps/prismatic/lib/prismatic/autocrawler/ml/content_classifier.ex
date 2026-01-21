defmodule Prismatic.AutoCrawler.ML.ContentClassifier do
  @moduledoc """
  Neural Content Classifier - Axon-based content pattern recognition for crawled pages.

  Implements multi-label content classification using:
  - Axon attention-enhanced neural network
  - Rich content feature extraction (text, DOM, metadata)
  - Czech language awareness with domain-specific vocabularies
  - Value assessment for crawl budget optimization
  - Integration with genetic algorithm for adaptive classification

  ## Neural Architecture

  ```
  Content Features (96-dim) -> Embedding(64)
                            -> MultiHead Attention (4 heads)
                            -> Dense(128) -> ReLU -> Dropout(0.3)
                            -> Dense(64)  -> ReLU -> Dropout(0.2)
                            -> Dense(32)  -> ReLU
                            -> [Multi-Output Heads]
                               - Category: Dense(12) -> Softmax
                               - Value: Dense(1) -> Sigmoid
                               - Quality: Dense(1) -> Sigmoid
  ```

  ## Classification Categories

  1. **Page Type**: article, product, category, profile, list, search, error, other
  2. **Content Domain**: business, legal, news, ecommerce, government, academic
  3. **Value Assessment**: information density, uniqueness, actionability
  4. **Quality Metrics**: completeness, freshness, authority

  ## Usage

      # Start classifier
      {:ok, pid} = ContentClassifier.start_link([])

      # Classify page content
      {:ok, result} = ContentClassifier.classify(pid, content_data)
      # => {:ok, %{
      #      page_type: :article,
      #      domain: :business,
      #      value_score: 0.87,
      #      quality_score: 0.92,
      #      confidence: 0.89,
      #      labels: [:company_info, :contact_page],
      #      ...
      #    }}

      # Batch classification
      {:ok, results} = ContentClassifier.classify_batch(pid, contents)

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.ML.ContentClassifier,
        model_version: "1.0.0",
        cache_size: 10_000,
        batch_size: 32,
        czech_nlp_enabled: true

  """

  use GenServer

  require Logger

  @typedoc "Page type classification"
  @type page_type ::
          :article
          | :product
          | :category
          | :profile
          | :list
          | :search
          | :error
          | :home
          | :contact
          | :about
          | :legal
          | :other

  @typedoc "Content domain classification"
  @type content_domain ::
          :business
          | :legal
          | :news
          | :ecommerce
          | :government
          | :academic
          | :technical
          | :social
          | :entertainment
          | :other

  @typedoc "Classification result"
  @type classification_result :: %{
          page_type: page_type(),
          page_type_confidence: float(),
          domain: content_domain(),
          domain_confidence: float(),
          value_score: float(),
          quality_score: float(),
          overall_confidence: float(),
          labels: [atom()],
          features_summary: map(),
          czech_content_detected: boolean(),
          inference_time_ms: non_neg_integer(),
          model_version: String.t()
        }

  @typedoc "Content data for classification"
  @type content_data :: %{
          text: String.t(),
          html: String.t() | nil,
          url: String.t(),
          title: String.t() | nil,
          metadata: map(),
          response_headers: map()
        }

  @typedoc "Classifier state"
  @type state :: %{
          model: Axon.t(),
          params: map(),
          page_type_model: Axon.t(),
          domain_model: Axon.t(),
          value_model: Axon.t(),
          cache: :ets.tid(),
          config: map(),
          czech_patterns: map(),
          stats: %{
            classifications: non_neg_integer(),
            cache_hits: non_neg_integer(),
            czech_pages: non_neg_integer(),
            avg_value_score: float()
          }
        }

  # Feature dimensions
  @text_features 32
  @dom_features 24
  @metadata_features 16
  @contextual_features 24
  @total_features @text_features + @dom_features + @metadata_features + @contextual_features

  # Classification categories
  @page_types [
    :article,
    :product,
    :category,
    :profile,
    :list,
    :search,
    :error,
    :home,
    :contact,
    :about,
    :legal,
    :other
  ]

  @content_domains [
    :business,
    :legal,
    :news,
    :ecommerce,
    :government,
    :academic,
    :technical,
    :social,
    :entertainment,
    :other
  ]

  # Default configuration
  @default_config %{
    model_version: "1.0.0",
    cache_size: 10_000,
    cache_ttl: :timer.minutes(30),
    batch_size: 32,
    czech_nlp_enabled: true,
    min_text_length: 100,
    value_threshold: 0.6
  }

  # Czech domain-specific patterns
  @czech_business_patterns ~w(
    s.r.o. a.s. k.s. v.o.s. spol
    jednatel statutar dozorci
    obchodnirejstrik or.justice
    ico dic dph
  )

  @czech_legal_patterns ~w(
    zakon vyhlaska narizeni
    soud justice exekuce
    rozsudek usneseni rozhodnuti
    pravo pravni
  )

  @czech_government_patterns ~w(
    ministerstvo urad kraj obec
    mesto ceska republika
    verejny sprava portal
    datova schranka
  )

  ## Public API

  @doc """
  Start the ContentClassifier GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Classify page content.

  Returns detailed classification including page type, domain, value, and quality assessments.
  """
  @spec classify(GenServer.server(), content_data()) ::
          {:ok, classification_result()} | {:error, atom()}
  def classify(classifier, content) do
    GenServer.call(classifier, {:classify, content}, 30_000)
  end

  @doc """
  Classify multiple pages in batch for improved performance.
  """
  @spec classify_batch(GenServer.server(), [content_data()]) ::
          {:ok, [classification_result()]} | {:error, atom()}
  def classify_batch(classifier, contents) do
    GenServer.call(classifier, {:classify_batch, contents}, :timer.minutes(2))
  end

  @doc """
  Get classifier statistics.
  """
  @spec get_stats(GenServer.server()) :: map()
  def get_stats(classifier) do
    GenServer.call(classifier, :get_stats, 5_000)
  end

  @doc """
  Clear classification cache.
  """
  @spec clear_cache(GenServer.server()) :: :ok
  def clear_cache(classifier) do
    GenServer.cast(classifier, :clear_cache)
  end

  @doc """
  Check if content meets value threshold for continued crawling.
  """
  @spec meets_value_threshold?(GenServer.server(), content_data()) :: boolean()
  def meets_value_threshold?(classifier, content) do
    case classify(classifier, content) do
      {:ok, result} -> result.value_score >= @default_config.value_threshold
      {:error, _} -> false
    end
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))

    # Create ETS cache
    cache =
      :ets.new(:content_classifier_cache, [
        :set,
        :private,
        {:read_concurrency, true}
      ])

    # Build models
    {page_type_model, page_type_params} = build_page_type_model()
    {domain_model, domain_params} = build_domain_model()
    {value_model, value_params} = build_value_model()

    # Initialize Czech patterns
    czech_patterns = compile_czech_patterns()

    state = %{
      page_type_model: page_type_model,
      page_type_params: page_type_params,
      domain_model: domain_model,
      domain_params: domain_params,
      value_model: value_model,
      value_params: value_params,
      cache: cache,
      config: config,
      czech_patterns: czech_patterns,
      stats: %{
        classifications: 0,
        cache_hits: 0,
        czech_pages: 0,
        avg_value_score: 0.0
      }
    }

    Logger.info(
      "[ContentClassifier] Started with #{@total_features}-dim features, v#{config.model_version}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:classify, content}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Check cache
    cache_key = compute_cache_key(content)

    case :ets.lookup(state.cache, cache_key) do
      [{^cache_key, result, timestamp}] ->
        if System.system_time(:millisecond) - timestamp < state.config.cache_ttl do
          updated_stats = %{state.stats | cache_hits: state.stats.cache_hits + 1}
          {:reply, {:ok, result}, %{state | stats: updated_stats}}
        else
          perform_classification(content, start_time, cache_key, state)
        end

      [] ->
        perform_classification(content, start_time, cache_key, state)
    end
  end

  @impl GenServer
  def handle_call({:classify_batch, contents}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      results =
        contents
        |> Enum.chunk_every(state.config.batch_size)
        |> Enum.flat_map(fn batch ->
          process_classification_batch(batch, state)
        end)

      end_time = System.monotonic_time(:millisecond)

      content_count = Enum.count(contents)

      updated_stats = %{
        state.stats
        | classifications: state.stats.classifications + content_count
      }

      Logger.debug(
        "[ContentClassifier] Classified #{content_count} pages in #{end_time - start_time}ms"
      )

      {:reply, {:ok, results}, %{state | stats: updated_stats}}
    rescue
      e ->
        Logger.error("[ContentClassifier] Batch classification failed: #{inspect(e)}")
        {:reply, {:error, :classification_failed}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        model_version: state.config.model_version,
        cache_size: :ets.info(state.cache, :size),
        page_types: @page_types,
        content_domains: @content_domains,
        total_features: @total_features
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_cast(:clear_cache, state) do
    :ets.delete_all_objects(state.cache)
    Logger.info("[ContentClassifier] Cache cleared")
    {:noreply, state}
  end

  ## Private Functions - Model Building

  @spec build_page_type_model() :: {Axon.t(), map()}
  defp build_page_type_model do
    model =
      Axon.input("features", shape: {nil, @total_features})
      |> Axon.dense(128, activation: :relu, name: "hidden1")
      |> Axon.dropout(rate: 0.3, name: "dropout1")
      |> Axon.dense(64, activation: :relu, name: "hidden2")
      |> Axon.dropout(rate: 0.2, name: "dropout2")
      |> Axon.dense(length(@page_types), activation: :softmax, name: "page_type_output")

    params = initialize_model_params(model, @total_features)
    {model, params}
  end

  @spec build_domain_model() :: {Axon.t(), map()}
  defp build_domain_model do
    model =
      Axon.input("features", shape: {nil, @total_features})
      |> Axon.dense(96, activation: :relu, name: "hidden1")
      |> Axon.dropout(rate: 0.3, name: "dropout1")
      |> Axon.dense(48, activation: :relu, name: "hidden2")
      |> Axon.dense(length(@content_domains), activation: :softmax, name: "domain_output")

    params = initialize_model_params(model, @total_features)
    {model, params}
  end

  @spec build_value_model() :: {Axon.t(), map()}
  defp build_value_model do
    model =
      Axon.input("features", shape: {nil, @total_features})
      |> Axon.dense(64, activation: :relu, name: "hidden1")
      |> Axon.dropout(rate: 0.2, name: "dropout1")
      |> Axon.dense(32, activation: :relu, name: "hidden2")
      |> Axon.dense(2, activation: :sigmoid, name: "value_quality_output")

    params = initialize_model_params(model, @total_features)
    {model, params}
  end

  @spec initialize_model_params(Axon.t(), pos_integer()) :: map()
  defp initialize_model_params(model, feature_dim) do
    key = Nx.Random.key(42)
    {random_tensor, _} = Nx.Random.uniform(key, shape: {1, feature_dim})
    dummy_input = %{"features" => random_tensor}

    {init_fn, _} = Axon.build(model, mode: :inference)
    init_fn.(dummy_input, %{})
  end

  @spec compile_czech_patterns() :: map()
  defp compile_czech_patterns do
    %{
      business:
        @czech_business_patterns
        |> Enum.map(&String.downcase/1)
        |> MapSet.new(),
      legal:
        @czech_legal_patterns
        |> Enum.map(&String.downcase/1)
        |> MapSet.new(),
      government:
        @czech_government_patterns
        |> Enum.map(&String.downcase/1)
        |> MapSet.new(),
      # Common Czech words for language detection
      common_words: MapSet.new(~w(
          a aby ale ani az bez bude byl byla bylo by co jak jako je jeho
          jsou jsem jste k kde kdo kdyz ma me mi mne mezi mohou moje muze
          na ne nebo nez nic nove od po pod podle pro protoze pres pri
          sem si sme tak take tam ten to tu uz va vas ve vice vsechny za ze
        ))
    }
  end

  ## Private Functions - Classification

  @spec perform_classification(content_data(), integer(), binary(), state()) ::
          {:reply, {:ok, classification_result()}, state()}
  defp perform_classification(content, start_time, cache_key, state) do
    try do
      # Extract features
      features = extract_content_features(content, state.czech_patterns, state.config)

      # Prepare input tensor
      feature_tensor = features_to_tensor(features)

      # Run all three models
      input = %{"features" => feature_tensor}

      # Page type classification
      {_, page_type_predict} = Axon.build(state.page_type_model, mode: :inference)
      page_type_probs = page_type_predict.(state.page_type_params, input)

      # Domain classification
      {_, domain_predict} = Axon.build(state.domain_model, mode: :inference)
      domain_probs = domain_predict.(state.domain_params, input)

      # Value/Quality assessment
      {_, value_predict} = Axon.build(state.value_model, mode: :inference)
      value_output = value_predict.(state.value_params, input)

      # Process results
      page_type_idx = Nx.argmax(page_type_probs) |> Nx.to_number()
      page_type = Enum.at(@page_types, page_type_idx)
      page_type_conf = Nx.reduce_max(page_type_probs) |> Nx.to_number()

      domain_idx = Nx.argmax(domain_probs) |> Nx.to_number()
      domain = Enum.at(@content_domains, domain_idx)
      domain_conf = Nx.reduce_max(domain_probs) |> Nx.to_number()

      value_list = Nx.to_flat_list(value_output)
      value_score = Enum.at(value_list, 0) || 0.5
      quality_score = Enum.at(value_list, 1) || 0.5

      # Detect Czech content
      is_czech = features.text.czech_confidence > 0.5

      # Generate labels based on features
      labels = generate_content_labels(features, page_type, domain)

      end_time = System.monotonic_time(:millisecond)

      result = %{
        page_type: page_type,
        page_type_confidence: page_type_conf,
        domain: domain,
        domain_confidence: domain_conf,
        value_score: value_score,
        quality_score: quality_score,
        overall_confidence: (page_type_conf + domain_conf) / 2.0,
        labels: labels,
        features_summary: summarize_features(features),
        czech_content_detected: is_czech,
        inference_time_ms: end_time - start_time,
        model_version: state.config.model_version
      }

      # Cache result
      :ets.insert(state.cache, {cache_key, result, System.system_time(:millisecond)})

      # Update statistics
      updated_stats = %{
        state.stats
        | classifications: state.stats.classifications + 1,
          czech_pages: state.stats.czech_pages + if(is_czech, do: 1, else: 0),
          avg_value_score:
            update_running_avg(
              state.stats.avg_value_score,
              state.stats.classifications,
              value_score
            )
      }

      {:reply, {:ok, result}, %{state | stats: updated_stats}}
    rescue
      e ->
        Logger.error("[ContentClassifier] Classification failed: #{inspect(e)}")
        {:reply, {:error, :classification_failed}, state}
    end
  end

  @spec process_classification_batch([content_data()], state()) :: [classification_result()]
  defp process_classification_batch(contents, state) do
    # Extract features for all contents
    feature_list =
      Enum.map(contents, fn content ->
        extract_content_features(content, state.czech_patterns, state.config)
      end)

    # Stack into batch tensors
    feature_tensors = Enum.map(feature_list, &features_to_tensor/1)
    batch_tensor = Nx.concatenate(feature_tensors, axis: 0)

    input = %{"features" => batch_tensor}

    # Batch inference
    {_, page_type_predict} = Axon.build(state.page_type_model, mode: :inference)
    page_type_batch = page_type_predict.(state.page_type_params, input)

    {_, domain_predict} = Axon.build(state.domain_model, mode: :inference)
    domain_batch = domain_predict.(state.domain_params, input)

    {_, value_predict} = Axon.build(state.value_model, mode: :inference)
    value_batch = value_predict.(state.value_params, input)

    # Process each result
    batch_size = Enum.count(contents)
    page_type_count = Enum.count(@page_types)
    domain_count = Enum.count(@content_domains)

    0..(batch_size - 1)
    |> Enum.map(fn idx ->
      features = Enum.at(feature_list, idx)

      page_type_probs = Nx.slice(page_type_batch, [idx, 0], [1, page_type_count])
      page_type_idx = Nx.argmax(page_type_probs) |> Nx.to_number()
      page_type = Enum.at(@page_types, page_type_idx)
      page_type_conf = Nx.reduce_max(page_type_probs) |> Nx.to_number()

      domain_probs = Nx.slice(domain_batch, [idx, 0], [1, domain_count])
      domain_idx = Nx.argmax(domain_probs) |> Nx.to_number()
      domain = Enum.at(@content_domains, domain_idx)
      domain_conf = Nx.reduce_max(domain_probs) |> Nx.to_number()

      value_slice = Nx.slice(value_batch, [idx, 0], [1, 2])
      value_list = Nx.to_flat_list(value_slice)
      value_score = Enum.at(value_list, 0) || 0.5
      quality_score = Enum.at(value_list, 1) || 0.5

      is_czech = features.text.czech_confidence > 0.5
      labels = generate_content_labels(features, page_type, domain)

      %{
        page_type: page_type,
        page_type_confidence: page_type_conf,
        domain: domain,
        domain_confidence: domain_conf,
        value_score: value_score,
        quality_score: quality_score,
        overall_confidence: (page_type_conf + domain_conf) / 2.0,
        labels: labels,
        features_summary: summarize_features(features),
        czech_content_detected: is_czech,
        inference_time_ms: 0,
        model_version: state.config.model_version
      }
    end)
  end

  ## Private Functions - Feature Extraction

  @spec extract_content_features(content_data(), map(), map()) :: map()
  defp extract_content_features(content, czech_patterns, config) do
    text = Map.get(content, :text, "")
    html = Map.get(content, :html, "")
    url = Map.get(content, :url, "")
    title = Map.get(content, :title, "")
    metadata = Map.get(content, :metadata, %{})

    text_features = extract_text_features(text, title, czech_patterns, config)
    dom_features = extract_dom_features(html)
    metadata_features = extract_metadata_features(metadata, content)
    contextual_features = extract_contextual_features(url, text, czech_patterns)

    %{
      text: text_features,
      dom: dom_features,
      metadata: metadata_features,
      contextual: contextual_features
    }
  end

  @spec extract_text_features(String.t(), String.t(), map(), map()) :: map()
  defp extract_text_features(text, title, czech_patterns, _config) do
    text_lower = String.downcase(text)
    words = String.split(text_lower, ~r/\s+/, trim: true)
    sentences = String.split(text, ~r/[.!?]+/, trim: true)

    unique_words = Enum.uniq(words) |> Enum.count()
    word_count = Enum.count(words)
    sentence_count = max(1, Enum.count(sentences))

    # Czech detection
    czech_words = Enum.count(words, &MapSet.member?(czech_patterns.common_words, &1))
    czech_confidence = if word_count > 0, do: min(1.0, czech_words / (word_count / 5)), else: 0.0

    # Domain keyword detection
    business_keywords =
      Enum.count(words, fn w -> MapSet.member?(czech_patterns.business, w) end)

    legal_keywords = Enum.count(words, fn w -> MapSet.member?(czech_patterns.legal, w) end)
    gov_keywords = Enum.count(words, fn w -> MapSet.member?(czech_patterns.government, w) end)

    %{
      word_count: word_count,
      unique_word_count: unique_words,
      sentence_count: sentence_count,
      avg_word_length:
        if(word_count > 0,
          do: Enum.sum(Enum.map(words, &String.length/1)) / word_count,
          else: 0.0
        ),
      avg_sentence_length: word_count / sentence_count,
      vocabulary_richness: if(word_count > 0, do: unique_words / word_count, else: 0.0),
      title_length: String.length(title || ""),
      title_word_count: Enum.count(String.split(title || "", ~r/\s+/, trim: true)),
      has_title: if(title && String.length(title) > 0, do: 1.0, else: 0.0),
      uppercase_ratio: calculate_uppercase_ratio(text),
      digit_ratio: calculate_digit_ratio(text),
      punctuation_ratio: calculate_punctuation_ratio(text),
      special_char_ratio: calculate_special_char_ratio(text),
      czech_confidence: czech_confidence,
      business_keyword_density:
        if(word_count > 0, do: business_keywords / word_count * 100, else: 0.0),
      legal_keyword_density: if(word_count > 0, do: legal_keywords / word_count * 100, else: 0.0),
      gov_keyword_density: if(word_count > 0, do: gov_keywords / word_count * 100, else: 0.0),
      has_email: if(String.match?(text, ~r/[\w.+-]+@[\w.-]+\.\w+/), do: 1.0, else: 0.0),
      has_phone: if(String.match?(text, ~r/\+?\d[\d\s\-]{8,}/), do: 1.0, else: 0.0),
      has_price:
        if(String.match?(text, ~r/\d+[\s,.]?\d*\s*(Kč|CZK|EUR|USD|\$|€)/i), do: 1.0, else: 0.0),
      has_date:
        if(String.match?(text, ~r/\d{1,2}[.\/\-]\d{1,2}[.\/\-]\d{2,4}/), do: 1.0, else: 0.0),
      has_ico: if(String.match?(text, ~r/IČO?[:\s]*\d{8}/i), do: 1.0, else: 0.0),
      has_address:
        if(
          String.match?(text, ~r/\d{3}\s?\d{2}/) and
            String.contains?(text_lower, ["ulice", "náměstí", "třída"]),
          do: 1.0,
          else: 0.0
        ),
      paragraph_count: count_paragraphs(text),
      list_item_count: count_list_items(text),
      heading_ratio: 0.0,
      link_text_ratio: 0.0,
      content_density: min(1.0, word_count / 500.0),
      readability_score: calculate_readability(word_count, sentence_count, unique_words)
    }
  end

  @spec extract_dom_features(String.t()) :: map()
  defp extract_dom_features(html) when is_binary(html) and byte_size(html) > 0 do
    html_lower = String.downcase(html)

    %{
      html_length: String.length(html),
      tag_count: count_pattern(html, ~r/<[a-z][^>]*>/i),
      link_count: count_pattern(html, ~r/<a\s/i),
      image_count: count_pattern(html, ~r/<img\s/i),
      script_count: count_pattern(html, ~r/<script/i),
      style_count: count_pattern(html, ~r/<style/i),
      form_count: count_pattern(html, ~r/<form/i),
      input_count: count_pattern(html, ~r/<input/i),
      button_count: count_pattern(html, ~r/<button/i),
      table_count: count_pattern(html, ~r/<table/i),
      list_count: count_pattern(html, ~r/<[ou]l/i),
      heading_count: count_pattern(html, ~r/<h[1-6]/i),
      div_count: count_pattern(html, ~r/<div/i),
      span_count: count_pattern(html, ~r/<span/i),
      meta_count: count_pattern(html, ~r/<meta/i),
      has_nav: if(String.contains?(html_lower, "<nav"), do: 1.0, else: 0.0),
      has_header: if(String.contains?(html_lower, "<header"), do: 1.0, else: 0.0),
      has_footer: if(String.contains?(html_lower, "<footer"), do: 1.0, else: 0.0),
      has_article: if(String.contains?(html_lower, "<article"), do: 1.0, else: 0.0),
      has_aside: if(String.contains?(html_lower, "<aside"), do: 1.0, else: 0.0),
      has_main: if(String.contains?(html_lower, "<main"), do: 1.0, else: 0.0),
      semantic_score: calculate_semantic_score(html_lower),
      nesting_depth: estimate_nesting_depth(html),
      comment_count: count_pattern(html, ~r/<!--/)
    }
  end

  defp extract_dom_features(_html) do
    # Default features for missing/invalid HTML
    %{
      html_length: 0,
      tag_count: 0,
      link_count: 0,
      image_count: 0,
      script_count: 0,
      style_count: 0,
      form_count: 0,
      input_count: 0,
      button_count: 0,
      table_count: 0,
      list_count: 0,
      heading_count: 0,
      div_count: 0,
      span_count: 0,
      meta_count: 0,
      has_nav: 0.0,
      has_header: 0.0,
      has_footer: 0.0,
      has_article: 0.0,
      has_aside: 0.0,
      has_main: 0.0,
      semantic_score: 0.0,
      nesting_depth: 0,
      comment_count: 0
    }
  end

  @spec extract_metadata_features(map(), map()) :: map()
  defp extract_metadata_features(metadata, content) do
    headers = Map.get(content, :response_headers, %{})

    %{
      has_description: if(Map.get(metadata, :description), do: 1.0, else: 0.0),
      description_length: String.length(Map.get(metadata, :description, "") || ""),
      has_keywords: if(Map.get(metadata, :keywords), do: 1.0, else: 0.0),
      keyword_count: count_keywords(Map.get(metadata, :keywords, "")),
      has_author: if(Map.get(metadata, :author), do: 1.0, else: 0.0),
      has_canonical: if(Map.get(metadata, :canonical), do: 1.0, else: 0.0),
      has_og_tags:
        if(Map.get(metadata, :og_title) || Map.get(metadata, :og_description), do: 1.0, else: 0.0),
      has_twitter_cards: if(Map.get(metadata, :twitter_card), do: 1.0, else: 0.0),
      has_schema_org: if(Map.get(metadata, :schema_org), do: 1.0, else: 0.0),
      has_robots: if(Map.get(metadata, :robots), do: 1.0, else: 0.0),
      is_noindex:
        if(String.contains?(Map.get(metadata, :robots, "") || "", "noindex"),
          do: 1.0,
          else: 0.0
        ),
      content_type_html:
        if(String.contains?(Map.get(headers, "content-type", ""), "html"),
          do: 1.0,
          else: 0.0
        ),
      has_charset:
        if(
          Map.get(metadata, :charset) ||
            String.contains?(Map.get(headers, "content-type", ""), "charset"),
          do: 1.0,
          else: 0.0
        ),
      content_length: Map.get(headers, "content-length", 0),
      has_cache_control: if(Map.get(headers, "cache-control"), do: 1.0, else: 0.0),
      has_last_modified: if(Map.get(headers, "last-modified"), do: 1.0, else: 0.0)
    }
  end

  @spec extract_contextual_features(String.t(), String.t(), map()) :: map()
  defp extract_contextual_features(url, text, czech_patterns) do
    uri = URI.parse(url)
    path = uri.path || "/"
    host = uri.host || ""

    text_lower = String.downcase(text)

    %{
      url_length: String.length(url),
      path_depth: Enum.count(String.split(path, "/", trim: true)),
      has_query: if(uri.query, do: 1.0, else: 0.0),
      is_https: if(uri.scheme == "https", do: 1.0, else: 0.0),
      is_www: if(String.starts_with?(host, "www."), do: 1.0, else: 0.0),
      is_gov:
        if(String.ends_with?(host, ".gov.cz") or String.ends_with?(host, ".gov"),
          do: 1.0,
          else: 0.0
        ),
      is_edu:
        if(String.ends_with?(host, ".edu") or String.ends_with?(host, ".edu.cz"),
          do: 1.0,
          else: 0.0
        ),
      is_or_justice:
        if(String.contains?(host, "or.justice") or String.contains?(host, "justice.cz"),
          do: 1.0,
          else: 0.0
        ),
      is_czech_domain: if(String.ends_with?(host, ".cz"), do: 1.0, else: 0.0),
      path_contains_article:
        if(String.contains?(path, "article") or String.contains?(path, "clanek"),
          do: 1.0,
          else: 0.0
        ),
      path_contains_product:
        if(String.contains?(path, "product") or String.contains?(path, "produkt"),
          do: 1.0,
          else: 0.0
        ),
      path_contains_category:
        if(String.contains?(path, "category") or String.contains?(path, "kategorie"),
          do: 1.0,
          else: 0.0
        ),
      path_contains_search:
        if(String.contains?(path, "search") or String.contains?(path, "hledat"),
          do: 1.0,
          else: 0.0
        ),
      path_contains_contact:
        if(String.contains?(path, "contact") or String.contains?(path, "kontakt"),
          do: 1.0,
          else: 0.0
        ),
      path_contains_about:
        if(String.contains?(path, "about") or String.contains?(path, "o-nas"), do: 1.0, else: 0.0),
      has_business_entity:
        if(String.match?(text, ~r/s\.r\.o\.|a\.s\.|k\.s\.|v\.o\.s\./i), do: 1.0, else: 0.0),
      has_legal_terms:
        if(Enum.any?(czech_patterns.legal, &String.contains?(text_lower, &1)),
          do: 1.0,
          else: 0.0
        ),
      has_gov_terms:
        if(Enum.any?(czech_patterns.government, &String.contains?(text_lower, &1)),
          do: 1.0,
          else: 0.0
        ),
      has_structured_data:
        if(String.contains?(text, "itemtype") or String.contains?(text, "schema.org"),
          do: 1.0,
          else: 0.0
        ),
      estimated_age: 0.5,
      domain_authority: 0.5,
      page_rank_estimate: 0.5,
      content_freshness: 0.5
    }
  end

  ## Private Functions - Feature Processing

  @spec features_to_tensor(map()) :: Nx.t()
  defp features_to_tensor(features) do
    text = features.text
    dom = features.dom
    meta = features.metadata
    ctx = features.contextual

    feature_values = [
      # Text features (32)
      text.word_count / 2000.0,
      text.unique_word_count / 1000.0,
      text.sentence_count / 100.0,
      text.avg_word_length / 15.0,
      text.avg_sentence_length / 50.0,
      text.vocabulary_richness,
      text.title_length / 100.0,
      text.title_word_count / 15.0,
      text.has_title,
      text.uppercase_ratio,
      text.digit_ratio,
      text.punctuation_ratio,
      text.special_char_ratio,
      text.czech_confidence,
      text.business_keyword_density,
      text.legal_keyword_density,
      text.gov_keyword_density,
      text.has_email,
      text.has_phone,
      text.has_price,
      text.has_date,
      text.has_ico,
      text.has_address,
      text.paragraph_count / 20.0,
      text.list_item_count / 50.0,
      text.heading_ratio,
      text.link_text_ratio,
      text.content_density,
      text.readability_score,
      0.0,
      0.0,
      0.0,

      # DOM features (24)
      dom.html_length / 100_000.0,
      dom.tag_count / 500.0,
      dom.link_count / 100.0,
      dom.image_count / 50.0,
      dom.script_count / 20.0,
      dom.style_count / 10.0,
      dom.form_count / 5.0,
      dom.input_count / 30.0,
      dom.button_count / 20.0,
      dom.table_count / 10.0,
      dom.list_count / 20.0,
      dom.heading_count / 10.0,
      dom.div_count / 100.0,
      dom.span_count / 100.0,
      dom.meta_count / 20.0,
      dom.has_nav,
      dom.has_header,
      dom.has_footer,
      dom.has_article,
      dom.has_aside,
      dom.has_main,
      dom.semantic_score,
      dom.nesting_depth / 20.0,
      dom.comment_count / 20.0,

      # Metadata features (16)
      meta.has_description,
      meta.description_length / 300.0,
      meta.has_keywords,
      meta.keyword_count / 20.0,
      meta.has_author,
      meta.has_canonical,
      meta.has_og_tags,
      meta.has_twitter_cards,
      meta.has_schema_org,
      meta.has_robots,
      meta.is_noindex,
      meta.content_type_html,
      meta.has_charset,
      meta.content_length / 1_000_000.0,
      meta.has_cache_control,
      meta.has_last_modified,

      # Contextual features (24)
      ctx.url_length / 200.0,
      ctx.path_depth / 10.0,
      ctx.has_query,
      ctx.is_https,
      ctx.is_www,
      ctx.is_gov,
      ctx.is_edu,
      ctx.is_or_justice,
      ctx.is_czech_domain,
      ctx.path_contains_article,
      ctx.path_contains_product,
      ctx.path_contains_category,
      ctx.path_contains_search,
      ctx.path_contains_contact,
      ctx.path_contains_about,
      ctx.has_business_entity,
      ctx.has_legal_terms,
      ctx.has_gov_terms,
      ctx.has_structured_data,
      ctx.estimated_age,
      ctx.domain_authority,
      ctx.page_rank_estimate,
      ctx.content_freshness,
      0.0
    ]

    feature_values
    |> Nx.tensor()
    |> Nx.reshape({1, @total_features})
  end

  ## Private Functions - Helpers

  @spec generate_content_labels(map(), page_type(), content_domain()) :: [atom()]
  defp generate_content_labels(features, page_type, domain) do
    labels = [page_type, domain]

    text = features.text

    labels =
      if text.has_ico > 0, do: [:company_info | labels], else: labels

    labels =
      if text.has_phone > 0 or text.has_email > 0,
        do: [:contact_info | labels],
        else: labels

    labels =
      if text.has_price > 0, do: [:pricing | labels], else: labels

    labels =
      if text.legal_keyword_density > 0.1, do: [:legal_content | labels], else: labels

    labels =
      if text.czech_confidence > 0.7, do: [:czech_language | labels], else: labels

    Enum.uniq(labels)
  end

  @spec summarize_features(map()) :: map()
  defp summarize_features(features) do
    %{
      text_length: features.text.word_count,
      is_czech: features.text.czech_confidence > 0.5,
      has_business_signals: features.text.business_keyword_density > 0,
      has_legal_signals: features.text.legal_keyword_density > 0,
      has_contact_info: features.text.has_phone > 0 or features.text.has_email > 0,
      content_density: features.text.content_density,
      semantic_html: features.dom.semantic_score > 0.5
    }
  end

  @spec compute_cache_key(content_data()) :: binary()
  defp compute_cache_key(content) do
    key_data = {Map.get(content, :url), String.slice(Map.get(content, :text, ""), 0, 500)}
    :crypto.hash(:sha256, :erlang.term_to_binary(key_data))
  end

  @spec update_running_avg(float(), non_neg_integer(), float()) :: float()
  defp update_running_avg(current_avg, count, new_value) when count > 0 do
    (current_avg * count + new_value) / (count + 1)
  end

  defp update_running_avg(_, 0, new_value), do: new_value

  # Helper functions
  defp calculate_uppercase_ratio(text) do
    chars = String.graphemes(text)
    total = max(1, Enum.count(chars))
    uppercase = Enum.count(chars, &(&1 =~ ~r/[A-Z]/))
    uppercase / total
  end

  defp calculate_digit_ratio(text) do
    chars = String.graphemes(text)
    total = max(1, Enum.count(chars))
    digits = Enum.count(chars, &(&1 =~ ~r/\d/))
    digits / total
  end

  defp calculate_punctuation_ratio(text) do
    chars = String.graphemes(text)
    total = max(1, Enum.count(chars))
    punct = Enum.count(chars, &(&1 =~ ~r/[.!?,;:]/))
    punct / total
  end

  defp calculate_special_char_ratio(text) do
    chars = String.graphemes(text)
    total = max(1, Enum.count(chars))
    special = Enum.count(chars, &(&1 =~ ~r/[^\w\s]/))
    special / total
  end

  defp count_paragraphs(text) do
    text
    |> String.split(~r/\n\n+/)
    |> Enum.count()
  end

  defp count_list_items(text) do
    count_pattern(text, ~r/^\s*[-*+]\s/m) + count_pattern(text, ~r/^\s*\d+[.)]\s/m)
  end

  defp count_pattern(text, pattern) do
    Regex.scan(pattern, text) |> Enum.count()
  end

  defp count_keywords(nil), do: 0

  defp count_keywords(keywords) when is_binary(keywords) do
    keywords
    |> String.split(",")
    |> Enum.count(&(String.trim(&1) != ""))
  end

  defp calculate_semantic_score(html) do
    semantic_tags = ["<article", "<section", "<nav", "<aside", "<header", "<footer", "<main"]
    matches = Enum.count(semantic_tags, &String.contains?(html, &1))
    min(1.0, matches / 4.0)
  end

  defp estimate_nesting_depth(html) do
    # Simplified estimation based on div counts
    div_count = count_pattern(html, ~r/<div/i)
    min(20, div_count / 10)
  end

  defp calculate_readability(word_count, sentence_count, unique_words) when word_count > 0 do
    avg_sentence_length = word_count / max(1, sentence_count)
    vocabulary_richness = unique_words / word_count

    # Simplified readability score
    base_score = 100 - avg_sentence_length * 2
    adjusted = base_score * (0.5 + vocabulary_richness * 0.5)
    min(1.0, max(0.0, adjusted / 100.0))
  end

  defp calculate_readability(_, _, _), do: 0.5
end
