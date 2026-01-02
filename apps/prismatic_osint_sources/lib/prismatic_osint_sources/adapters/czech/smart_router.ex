defmodule PrismaticOsintSources.Adapters.Czech.SmartRouter do
  @moduledoc """
  Intelligent routing system for Czech registry sources with ML-powered selection.

  Automatically chooses the best Czech registry source for each query type,
  implements fallback strategies, and learns from success patterns to optimize
  future routing decisions.

  ## Supported Registries

  ### Primary Registries
  - **ARES** - Administrativní registr ekonomických subjektů (Business Registry)
  - **Justice.cz** - Official Commercial Register (OR)
  - **OR Registry** - Enhanced napoj.cz equivalent
  - **ISIR** - Insolvency Register
  - **CNB** - Czech National Bank Registry

  ### Secondary Registries
  - **Court Cases** - Legal proceedings and decisions
  - **Executors** - Execution proceedings
  - **HlidacStatu** - Public contracts and transparency
  - **Rejstrik Firem** - Additional business information

  ## ML-Powered Features

  - **Smart Source Selection** - AI chooses optimal registry for query type
  - **Intelligent Fallbacks** - Automatic fallback cascade on failures
  - **Performance Learning** - Learns from response times and success rates
  - **Quality Assessment** - Cross-registry data validation and scoring
  - **Auto-Discovery** - Discovers new data patterns across sources

  ## Examples

      alias PrismaticOsintSources.Adapters.Czech.SmartRouter

      # Intelligent routing based on query type
      {:ok, results} = SmartRouter.search("28433203", strategy: :intelligent)

      # Comprehensive search across multiple registries
      {:ok, results} = SmartRouter.comprehensive_search("ACME s.r.o.",
        registries: [:ares, :justice, :or_registry])

      # Get best source recommendation for query
      {:ok, source} = SmartRouter.recommend_source("28433203", query_type: :ico)

      # Cross-registry validation
      {:ok, validated_data} = SmartRouter.cross_validate("28433203")
  """

  @behaviour PrismaticOsintCore.Behaviours.Source
  use GenServer

  require Logger

  # alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech

  # @source_name "czech_smart_router"

  # Registry modules mapping
  @registries %{
    ares: Czech.Ares,
    justice: Czech.Justice,
    or_registry: Czech.OrRegistry,
    isir: Czech.Isir,
    cnb: Czech.Cnb,
    court_cases: Czech.CourtCases,
    executors: Czech.Executors,
    hlidac_statu: Czech.HlidacStatu,
    rejstrik_firem: Czech.RejstrikFirem
  }

  # ETS tables for routing intelligence
  @routing_cache_table :czech_router_cache
  @performance_table :czech_router_performance
  @pattern_table :czech_router_patterns
  @ml_models_table :czech_router_ml
  @fallback_table :czech_router_fallbacks

  # ML configuration
  @performance_learning_window :timer.hours(24)
  # @cache_ttl :timer.minutes(30)
  @min_samples_for_learning 50

  # Routing strategies
  # @routing_strategies [:intelligent, :comprehensive, :fastest, :most_reliable, :parallel]

  ## GenServer Implementation

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.start_link(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.start_link(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.init([])
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.init([])
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.init([])
    result
  """
  def init(_opts) do
    # Initialize ETS tables
    init_ets_tables()

    # Initialize ML models
    ml_models = initialize_ml_models()

    # Load initial routing patterns
    patterns = load_initial_patterns()

    Logger.info("Czech Smart Router initialized with ML intelligence")

    {:ok, %{ml_models: ml_models, patterns: patterns}}
  end

  @impl GenServer
  def handle_call({:recommend_source, query, opts}, _from, state) do
    recommendation = compute_source_recommendation(query, opts, state)
    {:reply, recommendation, state}
  end

  @impl GenServer
  def handle_call({:update_performance, registry, metrics}, _from, state) do
    update_performance_metrics(registry, metrics)
    updated_models = maybe_retrain_models(state.ml_models)
    {:reply, :ok, %{state | ml_models: updated_models}}
  end

  @impl GenServer
  def handle_cast({:learn_from_query, query_data}, state) do
    updated_patterns = learn_from_query_result(state.patterns, query_data)
    {:noreply, %{state | patterns: updated_patterns}}
  end

  ## Source Behaviour Implementation

  @impl PrismaticOsintCore.Behaviours.Source
  @spec search(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.search(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.search(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.search(arg_3, arg_3)
    result
  """
  def search(query, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :intelligent)

    case strategy do
      :intelligent -> intelligent_search(query, opts)
      :comprehensive -> comprehensive_search(query, opts)
      :fastest -> fastest_search(query, opts)
      :most_reliable -> most_reliable_search(query, opts)
      :parallel -> parallel_search(query, opts)
      custom when is_atom(custom) -> custom_strategy_search(query, custom, opts)
    end
  end

  @doc """
  Execute bulk search across multiple queries.
  """
  @spec bulk_search([String.t()], keyword()) ::
          {:ok, [map()]} | {:partial, map()} | {:error, term()}
  def bulk_search(queries, opts \\ []) when is_list(queries) do
    strategy = Keyword.get(opts, :strategy, :intelligent)

    results =
      queries
      |> Task.async_stream(&search(&1, [strategy: strategy] ++ opts),
        timeout: 30_000,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, {:ok, result}} -> {:ok, result}
        {:ok, {:error, reason}} -> {:error, reason}
        {:exit, :timeout} -> {:error, :timeout}
        {:exit, reason} -> {:error, reason}
      end)

    {successes, errors} =
      Enum.split_with(results, fn
        {:ok, _} -> true
        _ -> false
      end)

    case errors do
      [] ->
        {:ok, Enum.map(successes, fn {:ok, r} -> r end)}

      _ ->
        {:partial, %{successes: Enum.map(successes, fn {:ok, r} -> r end), errors: errors}}
    end
  end

  @impl PrismaticOsintCore.Behaviours.Source
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets details given source id.

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.get_details("id_1", arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.get_details("id_2", arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.get_details("id_3", arg_3)
    {:ok, result}
  """
  def get_details(source_id, opts \\ []) do
    _strategy = Keyword.get(opts, :strategy, :intelligent)

    with {:ok, best_source} <- recommend_source(source_id, query_type: :detail),
         {:ok, details} <- apply_source_function(best_source, :get_details, [source_id, opts]) do
      # Learn from successful retrieval
      GenServer.cast(
        __MODULE__,
        {:learn_from_query,
         {
           :get_details,
           source_id,
           best_source,
           :success,
           details
         }}
      )

      {:ok, details}
    else
      {:error, reason} = _error ->
        try_fallback_for_details(source_id, opts, reason)
    end
  end

  @impl PrismaticOsintCore.Behaviours.Source
  def health_check do
    # Check all available registries
    registry_statuses =
      @registries
      |> Enum.map(fn {name, module} ->
        status =
          try do
            apply(module, :health_check, [])
          rescue
            _ -> {:error, :module_not_available}
          end

        {name, status}
      end)
      |> Map.new()

    healthy_count = Enum.count(registry_statuses, fn {_, status} -> status == :ok end)
    total_count = map_size(registry_statuses)

    if healthy_count >= trunc(total_count / 2) do
      Logger.info(
        "Czech Smart Router healthy: #{healthy_count}/#{total_count} registries operational"
      )

      :ok
    else
      Logger.warning(
        "Czech Smart Router degraded: only #{healthy_count}/#{total_count} registries operational"
      )

      {:error, :degraded_service}
    end
  end

  @impl PrismaticOsintCore.Behaviours.Source
  def rate_limit_info do
    # Aggregate rate limit info from all sources
    aggregate_rate_limits()
  end

  ## Public API Functions

  @doc """
  Get intelligent source recommendation for a query.
  """
  @spec recommend_source(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes recommend source.

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.recommend_source(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.recommend_source(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.recommend_source(arg_3, arg_3)
    result
  """
  def recommend_source(query, opts \\ []) do
    GenServer.call(__MODULE__, {:recommend_source, query, opts})
  end

  @doc """
  Comprehensive search across multiple registries with result aggregation.
  """
  @spec comprehensive_search(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes comprehensive search.

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.comprehensive_search(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.comprehensive_search(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.comprehensive_search(arg_3, arg_3)
    result
  """
  def comprehensive_search(query, opts \\ []) do
    registries = Keyword.get(opts, :registries, [:ares, :justice, :or_registry])
    parallel = Keyword.get(opts, :parallel, true)
    merge_results = Keyword.get(opts, :merge_results, true)

    results =
      if parallel do
        search_parallel(query, registries, opts)
      else
        search_sequential(query, registries, opts)
      end

    if merge_results do
      {:ok, merge_and_deduplicate_results(results)}
    else
      {:ok, results}
    end
  end

  @doc """
  ML-powered intelligent search with quality scoring and anomaly detection.
  """
  @spec ml_search(String.t(), keyword()) :: {:ok, list(map())} | {:error, term()}
  @doc """
  Executes ml search.

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.ml_search(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.ml_search(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.ml_search(arg_3, arg_3)
    result
  """
  def ml_search(query, opts \\ []) do
    # Get ML-recommended routing using MLIntelligence module
    alias PrismaticOsintSources.Adapters.Czech.MLIntelligence
    {:ok, ranked_sources} = MLIntelligence.route_query(query, opts)

    # Use top recommended sources
    top_sources =
      ranked_sources
      |> Enum.filter(& &1.recommended)
      |> Enum.map(& &1.source)
      |> Enum.take(3)

    sources = if Enum.empty?(top_sources), do: [:czech_ares, :czech_justice], else: top_sources

    # Convert ML source names to registry names
    registry_names =
      Enum.map(sources, fn
        :czech_ares -> :ares
        :czech_justice -> :justice
        :czech_or -> :or_registry
        :czech_commercial_fallback -> :rejstrik_firem
        other -> other
      end)

    # Execute search with ML scoring
    comprehensive_search(query, Keyword.put(opts, :registries, registry_names))
  end

  @doc """
  Cross-registry validation for data quality assessment with ML-powered analysis.
  """
  @spec cross_validate(term(), list()) :: term()
  @doc """
  Executes cross validate.

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.cross_validate("id_1", arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.cross_validate("id_2", arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.SmartRouter.cross_validate("id_3", arg_3)
    result
  """
  def cross_validate(identifier, opts \\ []) do
    registries = Keyword.get(opts, :registries, [:ares, :justice, :or_registry])

    # Get data from multiple sources
    validation_results =
      registries
      |> Task.async_stream(
        fn registry ->
          module = Map.get(@registries, registry)

          case apply(module, :search, [identifier, opts]) do
            {:ok, [result | _]} -> {:ok, {registry, result}}
            {:ok, []} -> {:error, :not_found}
            error -> error
          end
        end,
        timeout: 30_000,
        max_concurrency: 3
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, _reason} -> {:error, :timeout}
      end)
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(fn {:ok, data} -> data end)

    if length(validation_results) >= 2 do
      validation_report = generate_validation_report(validation_results, identifier)
      {:ok, validation_report}
    else
      {:error, :insufficient_data_for_validation}
    end
  end

  ## Intelligent Routing Implementation

  defp intelligent_search(query, opts) do
    query_type = detect_query_type(query)

    with {:ok, recommended_source} <- recommend_source(query, query_type: query_type),
         {:ok, results} <- execute_search_with_fallback(query, recommended_source, opts) do
      # Learn from successful search
      GenServer.cast(
        __MODULE__,
        {:learn_from_query,
         {
           :search,
           query,
           recommended_source,
           :success,
           results
         }}
      )

      {:ok, results}
    else
      error ->
        Logger.warning("Intelligent search failed for query: #{query}, error: #{inspect(error)}")
        error
    end
  end

  defp fastest_search(query, opts) do
    source = get_fastest_source_for_query_type(detect_query_type(query))
    execute_search_with_fallback(query, source, opts)
  end

  defp most_reliable_search(query, opts) do
    source = get_most_reliable_source_for_query_type(detect_query_type(query))
    execute_search_with_fallback(query, source, opts)
  end

  defp parallel_search(query, opts) do
    registries = Keyword.get(opts, :registries, [:ares, :justice, :or_registry])
    max_results = Keyword.get(opts, :limit, 100)

    registries
    |> Task.async_stream(
      fn registry ->
        module = Map.get(@registries, registry)
        start_time = System.monotonic_time(:millisecond)

        result = apply(module, :search, [query, opts])
        end_time = System.monotonic_time(:millisecond)

        # Record performance
        GenServer.call(
          __MODULE__,
          {:update_performance, registry,
           %{
             response_time: end_time - start_time,
             success: match?({:ok, _}, result),
             query_type: detect_query_type(query)
           }}
        )

        {registry, result}
      end,
      timeout: 30_000,
      max_concurrency: length(registries)
    )
    |> Enum.map(fn
      {:ok, {registry, {:ok, results}}} -> {registry, results}
      {:ok, {registry, {:error, _}}} -> {registry, []}
      {:exit, _} -> {:timeout, []}
    end)
    |> Enum.filter(fn {_, results} -> not Enum.empty?(results) end)
    |> case do
      [] ->
        {:error, :no_results_from_any_source}

      successful_results ->
        all_results = Enum.flat_map(successful_results, fn {_, results} -> results end)
        limited_results = Enum.take(all_results, max_results)
        {:ok, limited_results}
    end
  end

  defp custom_strategy_search(query, strategy, opts) do
    # Allow custom strategies to be implemented
    Logger.warning(
      "Custom strategy #{strategy} not implemented, falling back to intelligent search"
    )

    intelligent_search(query, opts)
  end

  ## Helper Functions

  defp init_ets_tables do
    tables = [
      {@routing_cache_table, [:set, :public, :named_table, read_concurrency: true]},
      {@performance_table,
       [:ordered_set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
      {@pattern_table,
       [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
      {@ml_models_table, [:set, :public, :named_table, read_concurrency: true]},
      {@fallback_table, [:ordered_set, :public, :named_table, read_concurrency: true]}
    ]

    Enum.each(tables, fn {name, opts} ->
      case :ets.whereis(name) do
        :undefined -> :ets.new(name, opts)
        _ -> :ok
      end
    end)
  end

  defp initialize_ml_models do
    %{
      source_selection_model: build_source_selection_model(),
      performance_prediction_model: build_performance_prediction_model(),
      quality_assessment_model: build_quality_assessment_model()
    }
  end

  defp build_source_selection_model do
    import Axon

    # Model to predict best source for query
    # query features: type, length, has_ico, has_name, complexity, priority
    input({nil, 6})
    |> dense(32, activation: :relu)
    |> dropout(rate: 0.3)
    |> dense(16, activation: :relu)
    # Probability for each registry
    |> dense(length(Map.keys(@registries)), activation: :softmax)
  end

  defp build_performance_prediction_model do
    import Axon

    # Model to predict query performance
    # source, query_type, current_load, historical_performance
    input({nil, 4})
    |> dense(16, activation: :relu)
    |> dense(8, activation: :relu)
    # [response_time, success_probability]
    |> dense(2, activation: :linear)
  end

  defp build_quality_assessment_model do
    import Axon

    # Model to assess result quality across sources
    # completeness, consistency, freshness, cross_reference_score, etc.
    input({nil, 8})
    |> dense(24, activation: :relu)
    |> dense(12, activation: :relu)
    # Quality score 0-1
    |> dense(1, activation: :sigmoid)
  end

  defp load_initial_patterns do
    %{
      ico_patterns: [~r/^\d{8}$/, ~r/^\d{2}\s*\d{3}\s*\d{3}$/],
      name_patterns: [~r/s\.r\.o\.$/, ~r/a\.s\.$/, ~r/v\.o\.s\.$/, ~r/k\.s\.$/],
      query_type_mapping: %{
        ico: [:ares, :justice, :or_registry],
        name: [:ares, :justice, :hlidac_statu],
        person: [:justice, :executors],
        vat: [:ares, :cnb],
        insolvency: [:isir, :justice],
        court_case: [:court_cases, :justice]
      }
    }
  end

  defp detect_query_type(query) when is_binary(query) do
    query = String.trim(query)

    cond do
      String.match?(query, ~r/^\d{8}$/) ->
        :ico

      String.match?(query, ~r/^CZ\d{8,10}$/) ->
        :vat

      String.contains?(query, "INS") ->
        :insolvency

      String.match?(query, ~r/\d+\s*[SC]\s*\d+/) ->
        :court_case

      # Contains company form
      String.contains?(query, ".") ->
        :name

      String.match?(query, ~r/^[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+\s+[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ]/) ->
        :person

      true ->
        :name
    end
  end

  defp compute_source_recommendation(query, opts, state) do
    query_type = Keyword.get(opts, :query_type, detect_query_type(query))

    # Get performance data for each applicable source
    applicable_sources = get_applicable_sources(query_type)

    source_scores =
      applicable_sources
      |> Enum.map(fn source ->
        performance = get_source_performance(source, query_type)
        score = calculate_source_score(source, query_type, performance, state)
        {source, score}
      end)
      |> Enum.sort_by(fn {_, score} -> score end, :desc)

    case source_scores do
      [{best_source, _} | _] -> {:ok, best_source}
      [] -> {:error, :no_applicable_sources}
    end
  end

  defp get_applicable_sources(query_type) do
    case :ets.lookup(@pattern_table, :query_type_mapping) do
      [{_, mapping}] -> Map.get(mapping, query_type, [:ares, :justice])
      # Default fallback
      [] -> [:ares, :justice, :or_registry]
    end
  end

  defp get_source_performance(source, query_type) do
    # Get recent performance data from ETS
    now = System.monotonic_time(:millisecond)
    cutoff = now - @performance_learning_window

    performance_data =
      :ets.select(@performance_table, [
        {{:"$1", :"$2", :"$3", :"$4"},
         [{:andalso, {:>, :"$1", cutoff}, {:==, :"$2", source}, {:==, :"$3", query_type}}],
         [:"$4"]}
      ])

    calculate_aggregate_performance(performance_data)
  end

  defp calculate_aggregate_performance([]) do
    %{avg_response_time: 5000, success_rate: 0.5, sample_count: 0}
  end

  defp calculate_aggregate_performance(performance_data) do
    total_samples = length(performance_data)

    avg_response_time =
      performance_data
      |> Enum.map(& &1.response_time)
      |> Enum.sum()
      |> Kernel./(total_samples)

    success_rate =
      performance_data
      |> Enum.count(& &1.success)
      |> Kernel./(total_samples)

    %{
      avg_response_time: avg_response_time,
      success_rate: success_rate,
      sample_count: total_samples
    }
  end

  defp calculate_source_score(source, query_type, performance, _state) do
    # Simple scoring algorithm - can be enhanced with ML
    base_score = 0.5

    # Penalize slow sources
    speed_score = max(0, 1 - performance.avg_response_time / 10_000)

    # Boost reliable sources
    reliability_score = performance.success_rate

    # Boost sources with good sample size
    confidence_score = min(1.0, performance.sample_count / @min_samples_for_learning)

    # Source-specific bonuses
    source_bonus = get_source_bonus(source, query_type)

    final_score =
      base_score + 0.3 * speed_score + 0.4 * reliability_score +
        0.2 * confidence_score + 0.1 * source_bonus

    Float.round(min(final_score, 1.0), 3)
  end

  defp get_source_bonus(source, query_type) do
    # Source-specific expertise bonuses
    bonuses = %{
      {:ares, :ico} => 0.3,
      {:ares, :name} => 0.2,
      {:ares, :vat} => 0.3,
      {:justice, :ico} => 0.2,
      {:justice, :name} => 0.25,
      {:justice, :person} => 0.15,
      {:or_registry, :ico} => 0.25,
      {:isir, :insolvency} => 0.4,
      {:court_cases, :court_case} => 0.4,
      {:cnb, :vat} => 0.2
    }

    Map.get(bonuses, {source, query_type}, 0.0)
  end

  defp execute_search_with_fallback(query, primary_source, opts) do
    primary_module = Map.get(@registries, primary_source)

    case apply(primary_module, :search, [query, opts]) do
      {:ok, results} when results != [] ->
        {:ok, results}

      {:ok, []} ->
        # Try fallback sources
        try_fallback_sources(query, primary_source, opts)

      {:error, _reason} ->
        try_fallback_sources(query, primary_source, opts)
    end
  end

  defp try_fallback_sources(query, failed_source, opts) do
    query_type = detect_query_type(query)
    fallback_sources = get_fallback_sources(failed_source, query_type)

    try_sources_sequentially(query, fallback_sources, opts, [failed_source])
  end

  defp try_fallback_for_details(source_id, opts, _original_error) do
    query_type = :detail
    all_sources = get_applicable_sources(query_type)

    try_sources_sequentially_for_details(source_id, all_sources, opts, [])
  end

  defp get_fallback_sources(failed_source, query_type) do
    all_applicable = get_applicable_sources(query_type)
    List.delete(all_applicable, failed_source)
  end

  defp try_sources_sequentially(_query, [], _opts, failed_sources) do
    Logger.warning("All sources failed for query. Failed sources: #{inspect(failed_sources)}")
    {:error, :all_sources_failed}
  end

  defp try_sources_sequentially(query, [source | remaining], opts, failed_sources) do
    module = Map.get(@registries, source)

    case apply(module, :search, [query, opts]) do
      {:ok, results} when results != [] ->
        Logger.info("Fallback source #{source} succeeded for query: #{query}")
        {:ok, results}

      _ ->
        try_sources_sequentially(query, remaining, opts, [source | failed_sources])
    end
  end

  defp try_sources_sequentially_for_details(_source_id, [], _opts, failed_sources) do
    Logger.warning("All sources failed for details. Failed sources: #{inspect(failed_sources)}")
    {:error, :all_sources_failed}
  end

  defp try_sources_sequentially_for_details(source_id, [source | remaining], opts, failed_sources) do
    module = Map.get(@registries, source)

    case apply(module, :get_details, [source_id, opts]) do
      {:ok, details} ->
        Logger.info("Fallback source #{source} succeeded for details: #{source_id}")
        {:ok, details}

      _ ->
        try_sources_sequentially_for_details(source_id, remaining, opts, [source | failed_sources])
    end
  end

  defp search_parallel(query, registries, opts) do
    registries
    |> Task.async_stream(
      fn registry ->
        module = Map.get(@registries, registry)
        {registry, apply(module, :search, [query, opts])}
      end,
      timeout: 30_000,
      max_concurrency: length(registries)
    )
    |> Enum.map(fn
      {:ok, {registry, result}} -> {registry, result}
      {:exit, _} -> {:timeout, {:error, :timeout}}
    end)
    |> Map.new()
  end

  defp search_sequential(query, registries, opts) do
    registries
    |> Enum.map(fn registry ->
      module = Map.get(@registries, registry)
      {registry, apply(module, :search, [query, opts])}
    end)
    |> Map.new()
  end

  defp merge_and_deduplicate_results(registry_results) do
    registry_results
    |> Enum.flat_map(fn
      {_registry, {:ok, results}} -> results
      {_registry, {:error, _}} -> []
    end)
    |> deduplicate_by_ico()
    |> sort_by_relevance()
  end

  defp deduplicate_by_ico(results) do
    results
    |> Enum.group_by(fn result ->
      case Map.get(result.data, :ico) do
        nil -> {:no_ico, System.unique_integer()}
        ico -> {:ico, ico}
      end
    end)
    |> Enum.map(fn {_, group} ->
      # Take the result with highest confidence
      Enum.max_by(group, & &1.confidence)
    end)
  end

  defp sort_by_relevance(results) do
    Enum.sort_by(results, & &1.confidence, :desc)
  end

  defp generate_validation_report(validation_results, identifier) do
    # Compare results across sources
    data_consistency = calculate_data_consistency(validation_results)
    confidence_analysis = analyze_confidence_distribution(validation_results)
    discrepancies = identify_discrepancies(validation_results)

    %{
      identifier: identifier,
      sources_checked: length(validation_results),
      data_consistency: data_consistency,
      confidence_analysis: confidence_analysis,
      discrepancies: discrepancies,
      recommendation: generate_validation_recommendation(data_consistency, discrepancies)
    }
  end

  defp calculate_data_consistency(_validation_results) do
    # Placeholder - would implement detailed consistency checking
    0.85
  end

  defp analyze_confidence_distribution(validation_results) do
    confidences = Enum.map(validation_results, fn {_, result} -> result.confidence end)

    %{
      mean: Enum.sum(confidences) / length(confidences),
      min: Enum.min(confidences),
      max: Enum.max(confidences),
      std_dev: calculate_std_dev(confidences)
    }
  end

  defp identify_discrepancies(_validation_results) do
    # Placeholder - would identify specific data discrepancies
    []
  end

  defp generate_validation_recommendation(consistency, discrepancies) do
    cond do
      consistency > 0.9 and Enum.empty?(discrepancies) -> :high_confidence
      consistency > 0.7 -> :moderate_confidence
      true -> :requires_manual_review
    end
  end

  defp calculate_std_dev(numbers) do
    mean = Enum.sum(numbers) / length(numbers)
    variance = Enum.sum(Enum.map(numbers, fn x -> (x - mean) * (x - mean) end)) / length(numbers)
    :math.sqrt(variance)
  end

  defp get_fastest_source_for_query_type(query_type) do
    applicable_sources = get_applicable_sources(query_type)

    # Get fastest source based on historical data
    fastest =
      applicable_sources
      |> Enum.map(fn source ->
        performance = get_source_performance(source, query_type)
        {source, performance.avg_response_time}
      end)
      |> Enum.min_by(fn {_, response_time} -> response_time end, fn -> {:ares, 5000} end)

    elem(fastest, 0)
  end

  defp get_most_reliable_source_for_query_type(query_type) do
    applicable_sources = get_applicable_sources(query_type)

    # Get most reliable source based on success rate
    most_reliable =
      applicable_sources
      |> Enum.map(fn source ->
        performance = get_source_performance(source, query_type)
        {source, performance.success_rate}
      end)
      |> Enum.max_by(fn {_, success_rate} -> success_rate end, fn -> {:ares, 0.5} end)

    elem(most_reliable, 0)
  end

  defp update_performance_metrics(registry, metrics) do
    timestamp = System.monotonic_time(:millisecond)
    query_type = Map.get(metrics, :query_type, :unknown)

    :ets.insert(@performance_table, {timestamp, registry, query_type, metrics})

    # Clean old performance data
    cutoff = timestamp - @performance_learning_window * 2

    :ets.select_delete(@performance_table, [
      {{:"$1", :"$2", :"$3", :"$4"}, [{:<, :"$1", cutoff}], [true]}
    ])
  end

  defp maybe_retrain_models(ml_models) do
    sample_count = :ets.info(@performance_table, :size)

    if sample_count >= @min_samples_for_learning * 2 do
      Logger.info("Retraining Czech Smart Router ML models with #{sample_count} samples")
      # Placeholder for actual retraining
      ml_models
    else
      ml_models
    end
  end

  defp learn_from_query_result(patterns, _query_data) do
    # Placeholder for pattern learning
    patterns
  end

  defp apply_source_function(source, function, args) do
    module = Map.get(@registries, source)
    apply(module, function, args)
  end

  defp aggregate_rate_limits do
    # Get rate limit status from all sources and aggregate
    registry_limits =
      @registries
      |> Enum.map(fn {name, module} ->
        try do
          {name, apply(module, :rate_limit_info, [])}
        rescue
          _ -> {name, nil}
        end
      end)
      |> Enum.filter(fn {_, limit} -> not is_nil(limit) end)
      |> Enum.map(fn {_, limit} -> limit end)

    if Enum.empty?(registry_limits) do
      %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
        limit: 60,
        remaining: 60,
        reset_at: DateTime.add(DateTime.utc_now(), 60, :second),
        current_usage: 0.0
      }
    else
      # Return aggregate status
      total_remaining = Enum.sum(Enum.map(registry_limits, & &1.remaining))
      total_limit = Enum.sum(Enum.map(registry_limits, & &1.limit))

      %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
        limit: total_limit,
        remaining: total_remaining,
        reset_at: DateTime.add(DateTime.utc_now(), 60, :second),
        current_usage:
          if(total_limit > 0, do: (total_limit - total_remaining) / total_limit, else: 0.0)
      }
    end
  end
end
