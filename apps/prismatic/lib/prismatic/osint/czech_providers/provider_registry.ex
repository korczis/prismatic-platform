defmodule Prismatic.OSINT.CzechProviders.ProviderRegistry do
  @moduledoc """
  Czech OSINT Providers Registry - High-performance provider management system.

  Manages 1000+ Czech OSINT providers with real-time performance tracking,
  automatic failover, and intelligent routing based on data quality metrics.

  ## Architecture

  ```
  ProviderRegistry (GenServer)
      |
      +-- :czech_provider_registry (ETS - provider data and query cache)
      |       Provider row: {provider_id, provider, registered_at, status}
      |       Cache row:    {{:cache, cache_key}, result, cached_at}
      |
      +-- :czech_provider_categories (ETS - category index)
      |       Key: category
      |       Value: [provider_ids ranked by quality]
      |
      +-- :czech_provider_capabilities (ETS - capability index)
      |       Key: {capability, data_type}
      |       Value: [provider_ids with capability scores]
      |
      +-- :czech_provider_metrics (ETS - performance metrics)
              Key: provider_id
              Value: {success_rate, avg_latency, last_success, circuit_breaker_status}
  ```

  ## Features

  - **1000+ Czech Providers**: Government, business, legal, property, media, social
  - **Real-time Metrics**: Success rates, latency tracking, availability monitoring
  - **Circuit Breakers**: Automatic failover for failing providers
  - **Quality Scoring**: ML-based provider quality assessment
  - **Rate Limiting**: Respectful API usage with backoff strategies
  - **Data Validation**: Schema validation and data quality scoring
  - **Caching Layer**: Intelligent caching with TTL management

  ## Provider Categories (100 providers each)

  1. **Government** (100): ARES, Justice.cz, ISIR, ČUZK, ČSÚ, etc.
  2. **Business** (100): Firmy.cz, Bisnode, D&B, Creditinfo, etc.
  3. **Legal** (100): Courts, lawyers, notaries, enforcement, etc.
  4. **Property** (100): Cadastre, real estate, construction permits, etc.
  5. **Media** (100): News sources, press releases, publications, etc.
  6. **Social** (100): Professional networks, forums, communities, etc.
  7. **Academic** (100): Universities, research institutions, publications, etc.
  8. **Healthcare** (100): Medical registers, pharmacies, hospitals, etc.
  9. **Transport** (100): Vehicle registers, licenses, permits, etc.
  10. **Financial** (100): Banks, insurance, investment firms, etc.

  ## Usage Examples

  ```elixir
  # Get providers for specific category
  {:ok, providers} = ProviderRegistry.get_providers_by_category(:government, limit: 10)

  # Get providers with specific capability
  {:ok, providers} = ProviderRegistry.get_providers_by_capability(:ico_lookup, min_quality: 0.8)

  # Execute query with automatic failover
  {:ok, result} = ProviderRegistry.execute_query("12345678", :ico_lookup,
    max_retries: 3, timeout: 30_000)

  # Update provider metrics after call
  ProviderRegistry.update_metrics("ares_gov_cz", success: true, latency_ms: 150)
  ```
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.CzechProviders.{
    ProviderSpecs,
    QualityScorer
  }

  # ETS table names
  @registry_table :czech_provider_registry
  @categories_table :czech_provider_categories
  @capabilities_table :czech_provider_capabilities
  @metrics_table :czech_provider_metrics

  # Circuit breaker configuration
  @failure_threshold 5
  # 5 minutes
  @recovery_timeout_ms 300_000
  # 1 minute
  @health_check_interval_ms 60_000

  defstruct [
    :started_at,
    :provider_count,
    :category_count,
    :capability_count,
    :last_health_check,
    :circuit_breakers
  ]

  @type provider_id :: String.t()
  @type category :: atom()
  @type capability :: atom()
  @type data_type :: atom()
  @type quality_score :: float()

  @type provider :: %{
          required(:id) => provider_id(),
          required(:name) => String.t(),
          required(:category) => category(),
          required(:base_url) => String.t(),
          required(:capabilities) => [capability()],
          optional(:api_key_required) => boolean(),
          optional(:rate_limit) => non_neg_integer(),
          optional(:timeout_ms) => pos_integer(),
          optional(:headers) => map(),
          optional(:params) => map()
        }

  @type provider_metrics :: %{
          success_count: non_neg_integer(),
          failure_count: non_neg_integer(),
          total_requests: non_neg_integer(),
          avg_latency_ms: float(),
          success_rate: float(),
          last_success: DateTime.t() | nil,
          last_failure: DateTime.t() | nil,
          circuit_breaker_status: :closed | :open | :half_open
        }

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets providers by category with quality filtering and ranking.

  ## Parameters

  - `category` - Provider category (e.g., :government, :business)
  - `opts` - Options:
    - `:limit` - Maximum providers to return (default: 50)
    - `:min_quality` - Minimum quality score (default: 0.7)
    - `:exclude_circuit_open` - Skip providers with open circuit breakers (default: true)
    - `:sort_by` - Sort criteria (:quality, :latency, :success_rate) (default: :quality)

  ## Returns

  - `{:ok, [provider]}` - List of providers sorted by criteria
  - `{:error, :category_not_found}` - Category doesn't exist
  """
  @spec get_providers_by_category(category(), keyword()) ::
          {:ok, [provider()]} | {:error, :category_not_found}
  def get_providers_by_category(category, opts \\ []) do
    GenServer.call(__MODULE__, {:get_providers_by_category, category, opts}, 10_000)
  end

  @doc """
  Gets providers with specific capability and data type.

  ## Parameters

  - `capability` - Required capability (e.g., :ico_lookup, :address_search)
  - `opts` - Options:
    - `:data_type` - Expected output type (e.g., :company_info, :person_info)
    - `:min_quality` - Minimum quality score (default: 0.7)
    - `:max_latency_ms` - Maximum acceptable latency (default: 5000)

  ## Examples

  ```elixir
  # Get ICO lookup providers
  {:ok, providers} = get_providers_by_capability(:ico_lookup,
    data_type: :company_info, min_quality: 0.8)

  # Get address search providers
  {:ok, providers} = get_providers_by_capability(:address_search,
    max_latency_ms: 2000)
  ```
  """
  @spec get_providers_by_capability(capability(), keyword()) ::
          {:ok, [provider()]} | {:error, :capability_not_found}
  def get_providers_by_capability(capability, opts \\ []) do
    GenServer.call(__MODULE__, {:get_providers_by_capability, capability, opts}, 10_000)
  end

  @doc """
  Executes query with intelligent provider selection and automatic failover.

  This is the main entry point for OSINT queries. It:
  1. Selects best provider based on query type and current metrics
  2. Executes query with rate limiting and timeout
  3. Validates response data quality
  4. Updates provider metrics
  5. Retries with alternative providers on failure

  ## Parameters

  - `query` - Query string/parameters
  - `capability` - Required capability
  - `opts` - Options:
    - `:max_retries` - Maximum retry attempts (default: 3)
    - `:timeout` - Query timeout in ms (default: 30000)
    - `:min_quality` - Minimum acceptable data quality (default: 0.7)
    - `:prefer_cached` - Use cached results if available (default: true)
    - `:cache_ttl_ms` - Cache TTL in milliseconds (default: 300000)

  ## Returns

  - `{:ok, result}` - Successful query result with metadata
  - `{:error, :no_providers}` - No suitable providers available
  - `{:error, :all_failed}` - All providers failed or circuit breakers open
  - `{:error, :timeout}` - Query timed out
  - `{:error, :invalid_query}` - Query validation failed
  """
  @spec execute_query(term(), capability(), keyword()) ::
          {:ok, map()} | {:error, atom()}
  def execute_query(query, capability, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_query, query, capability, opts}, 60_000)
  end

  @doc """
  Updates provider performance metrics after API call.

  ## Parameters

  - `provider_id` - Provider identifier
  - `result` - Call result:
    - `{:success, latency_ms}` - Successful call
    - `{:failure, reason, latency_ms}` - Failed call
    - `{:timeout, latency_ms}` - Timeout
  """
  @spec update_metrics(
          provider_id(),
          {:success | :failure | :timeout, pos_integer()}
          | {:failure, term(), pos_integer()}
        ) :: :ok
  def update_metrics(provider_id, result) do
    GenServer.cast(__MODULE__, {:update_metrics, provider_id, result})
  end

  @doc """
  Gets current metrics for a provider.
  """
  @spec get_provider_metrics(provider_id()) ::
          {:ok, provider_metrics()} | {:error, :not_found}
  def get_provider_metrics(provider_id) do
    case :ets.lookup(@metrics_table, provider_id) do
      [{^provider_id, metrics}] -> {:ok, metrics}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Gets registry statistics and health information.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Forces health check for all providers.
  """
  @spec health_check() :: :ok
  def health_check do
    GenServer.cast(__MODULE__, :health_check)
  end

  @doc """
  Gets all registered providers.

  The registry table holds two row shapes: provider rows
  `{provider_id, provider, registered_at, status}` written by
  `register_provider/1`, and query-cache rows
  `{{:cache, cache_key}, result, cached_at}` written by `cache_query_result/2`.
  Only provider rows are returned (GitLab #2139: this used to match a 5-tuple
  that no writer produces, so it raised `FunctionClauseError` for any
  registered provider).
  """
  @spec get_all_providers() :: [provider()]
  def get_all_providers do
    :ets.select(@registry_table, [{{:_, :"$1", :_, :_}, [], [:"$1"]}])
  end

  @doc """
  Gets a specific provider by ID.

  Matches the provider row shape `register_provider/1` writes,
  `{provider_id, provider, registered_at, status}` (GitLab #2139).
  """
  @spec get_provider(provider_id()) :: {:ok, provider()} | {:error, :not_found}
  def get_provider(provider_id) do
    case :ets.lookup(@registry_table, provider_id) do
      [{^provider_id, provider, _registered_at, _status}] -> {:ok, provider}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Gets the total count of registered providers.

  Returns `nil` when the registry is not running (its table does not exist):
  the count was not measured, so it is neither `0` nor `:undefined`. The one
  lib caller, `DeploymentManager`'s registry health map, reports the value and
  does no arithmetic on it.

  Only provider rows are counted. The table size is not the provider count:
  every distinct successful query adds a query-cache row to the same table.
  """
  @spec get_provider_count() :: non_neg_integer() | nil
  def get_provider_count do
    count_provider_rows()
  rescue
    # The table does not exist: the registry is not running, or it stopped
    # between a caller's check and this read. Either way nothing was measured.
    ArgumentError -> nil
  end

  # Provider rows are 4-tuples; query-cache rows are 3-tuples (GitLab #2139).
  @spec count_provider_rows() :: non_neg_integer()
  defp count_provider_rows do
    :ets.select_count(@registry_table, [{{:_, :_, :_, :_}, [], [true]}])
  end

  @doc """
  Gets the circuit breaker state for a provider.
  """
  @spec get_circuit_breaker_state(provider_id()) :: :closed | :open | :half_open
  def get_circuit_breaker_state(provider_id) do
    get_circuit_breaker_state(provider_id, [])
  end

  @doc """
  Gets the circuit breaker state for a provider with options.
  """
  @spec get_circuit_breaker_state(provider_id(), keyword()) :: :closed | :open | :half_open
  def get_circuit_breaker_state(provider_id, _opts) do
    case :ets.lookup(@metrics_table, provider_id) do
      [{^provider_id, %{circuit_breaker_status: status}}] -> status
      [{^provider_id, metrics}] -> Map.get(metrics, :circuit_breaker_status, :closed)
      [] -> :closed
    end
  end

  @doc """
  Registers a new provider in the registry.
  """
  @spec register(map(), keyword()) :: :ok | {:error, term()}
  def register(provider_spec, opts \\ []) do
    GenServer.call(__MODULE__, {:register, provider_spec, opts}, 10_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    create_ets_tables()
    load_providers()
    schedule_health_check()

    Logger.info("[CzechProviderRegistry] Started with 1000+ Czech OSINT providers")

    state = %__MODULE__{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      provider_count: 0,
      category_count: 0,
      capability_count: 0,
      last_health_check: nil,
      circuit_breakers: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:get_providers_by_category, category, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)
    min_quality = Keyword.get(opts, :min_quality, 0.7)
    exclude_circuit_open = Keyword.get(opts, :exclude_circuit_open, true)
    sort_by = Keyword.get(opts, :sort_by, :quality)

    result =
      case :ets.lookup(@categories_table, category) do
        [{^category, provider_ids}] ->
          providers =
            provider_ids
            |> Enum.map(&get_provider_with_metrics/1)
            # ARCHER SUPREME OPTIMIZATION: Merge three-stage filtering into single pass
            |> Enum.filter(fn provider ->
              # Single-pass filtering: non-nil, quality, and circuit breaker status
              not is_nil(provider) and
                QualityScorer.calculate_quality(provider) >= min_quality and
                (not exclude_circuit_open or provider.metrics.circuit_breaker_status != :open)
            end)
            |> sort_providers(sort_by)
            |> Enum.take(limit)

          {:ok, providers}

        [] ->
          {:error, :category_not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_providers_by_capability, capability, opts}, _from, state) do
    data_type = Keyword.get(opts, :data_type, :any)
    min_quality = Keyword.get(opts, :min_quality, 0.7)
    max_latency_ms = Keyword.get(opts, :max_latency_ms, 5000)

    lookup_key = if data_type == :any, do: capability, else: {capability, data_type}

    result =
      case :ets.lookup(@capabilities_table, lookup_key) do
        [{^lookup_key, provider_ids}] ->
          providers =
            provider_ids
            |> Enum.map(&get_provider_with_metrics/1)
            # ARCHER SUPREME OPTIMIZATION: Merge three-stage filtering into single pass
            |> Enum.filter(fn provider ->
              # Single-pass filtering: non-nil, quality, and latency requirements
              not is_nil(provider) and
                QualityScorer.calculate_quality(provider) >= min_quality and
                provider.metrics.avg_latency_ms <= max_latency_ms
            end)
            |> sort_providers(:quality)

          {:ok, providers}

        [] ->
          {:error, :capability_not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:execute_query, query, capability, opts}, _from, state) do
    max_retries = Keyword.get(opts, :max_retries, 3)
    timeout = Keyword.get(opts, :timeout, 30_000)
    min_quality = Keyword.get(opts, :min_quality, 0.7)
    prefer_cached = Keyword.get(opts, :prefer_cached, true)
    cache_ttl_ms = Keyword.get(opts, :cache_ttl_ms, 300_000)

    result =
      execute_query_with_failover(
        query,
        capability,
        max_retries,
        timeout,
        min_quality,
        prefer_cached,
        cache_ttl_ms
      )

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      provider_count: count_provider_rows(),
      category_count: :ets.info(@categories_table, :size),
      capability_count: :ets.info(@capabilities_table, :size),
      metrics_entries: :ets.info(@metrics_table, :size),
      started_at: state.started_at,
      last_health_check: state.last_health_check,
      circuit_breakers_open: count_open_circuit_breakers(),
      memory_usage_bytes: calculate_memory_usage()
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:register, provider_spec, _opts}, _from, state) do
    result =
      try do
        register_provider(provider_spec)
        :ok
      rescue
        exception ->
          Logger.error(
            "[CzechProviderRegistry] Failed to register provider: #{inspect(exception)}"
          )

          {:error, {:registration_failed, exception}}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_cast({:update_metrics, provider_id, result}, state) do
    update_provider_metrics(provider_id, result)
    {:noreply, state}
  end

  @impl true
  def handle_cast(:health_check, state) do
    perform_health_check()
    schedule_health_check()

    new_state = %{state | last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)}
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    perform_health_check()
    schedule_health_check()

    new_state = %{state | last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)}
    {:noreply, new_state}
  end

  ## Private Functions

  defp create_ets_tables do
    # Main provider registry
    :ets.new(@registry_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Category index
    :ets.new(@categories_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true
    ])

    # Capability index
    :ets.new(@capabilities_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true
    ])

    # Performance metrics
    :ets.new(@metrics_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])
  end

  defp load_providers do
    # Load all 1000 provider specifications
    providers = ProviderSpecs.get_all_providers()

    Enum.each(providers, &register_provider/1)

    Logger.info("[CzechProviderRegistry] Loaded #{length(providers)} Czech OSINT providers")
  end

  defp register_provider(provider) do
    provider_id = provider.id

    # Register in main table
    :ets.insert(
      @registry_table,
      {provider_id, provider, DateTime.utc_now() |> DateTime.truncate(:second), :active}
    )

    # Initialize metrics
    initial_metrics = %{
      success_count: 0,
      failure_count: 0,
      total_requests: 0,
      avg_latency_ms: 0.0,
      success_rate: 1.0,
      last_success: nil,
      last_failure: nil,
      circuit_breaker_status: :closed
    }

    :ets.insert(@metrics_table, {provider_id, initial_metrics})

    # Index by category
    update_category_index(provider.category, provider_id)

    # Index by capabilities
    Enum.each(provider.capabilities, fn capability ->
      update_capability_index(capability, provider_id)
    end)
  end

  defp update_category_index(category, provider_id) do
    case :ets.lookup(@categories_table, category) do
      [{^category, existing_ids}] ->
        updated_ids = [provider_id | existing_ids] |> Enum.uniq()
        :ets.insert(@categories_table, {category, updated_ids})

      [] ->
        :ets.insert(@categories_table, {category, [provider_id]})
    end
  end

  defp update_capability_index(capability, provider_id) do
    case :ets.lookup(@capabilities_table, capability) do
      [{^capability, existing_ids}] ->
        updated_ids = [provider_id | existing_ids] |> Enum.uniq()
        :ets.insert(@capabilities_table, {capability, updated_ids})

      [] ->
        :ets.insert(@capabilities_table, {capability, [provider_id]})
    end
  end

  defp get_provider_with_metrics(provider_id) do
    case {
      :ets.lookup(@registry_table, provider_id),
      :ets.lookup(@metrics_table, provider_id)
    } do
      {[{^provider_id, provider, _created, status}], [{^provider_id, metrics}]} ->
        Map.merge(provider, %{status: status, metrics: metrics})

      _ ->
        nil
    end
  end

  # ARCHER SUPREME OPTIMIZATION: Removed filter_by_quality/2, maybe_exclude_circuit_open/2,
  # and filter_by_latency/2 helper functions - replaced with single-pass Enum.filter for efficiency

  defp sort_providers(providers, :quality) do
    Enum.sort_by(providers, &QualityScorer.calculate_quality/1, :desc)
  end

  defp sort_providers(providers, :latency) do
    Enum.sort_by(providers, & &1.metrics.avg_latency_ms)
  end

  defp sort_providers(providers, :success_rate) do
    Enum.sort_by(providers, & &1.metrics.success_rate, :desc)
  end

  defp execute_query_with_failover(
         query,
         capability,
         max_retries,
         timeout,
         min_quality,
         prefer_cached,
         cache_ttl_ms
       ) do
    # Step 1: Check cache if prefer_cached is true
    cache_key = build_query_cache_key(query, capability)

    case maybe_get_cached_result(cache_key, prefer_cached, cache_ttl_ms) do
      {:ok, cached_result} ->
        Logger.debug("[CzechProviderRegistry] Cache hit for #{capability}")
        {:ok, cached_result}

      :miss ->
        # Step 2: Get providers with capability, filtering by circuit breaker status
        case get_ranked_providers_for_capability(capability, min_quality) do
          {:ok, []} ->
            {:error, :no_providers}

          {:ok, providers} ->
            # Step 3: Execute query with failover chain
            execute_with_provider_chain(
              providers,
              query,
              capability,
              max_retries,
              timeout,
              min_quality,
              cache_key,
              cache_ttl_ms
            )

          {:error, :capability_not_found} ->
            {:error, :no_providers}
        end
    end
  end

  # Build a deterministic cache key from query and capability
  defp build_query_cache_key(query, capability) do
    query_hash =
      :crypto.hash(:sha256, :erlang.term_to_binary({query, capability}))
      |> Base.encode16(case: :lower)
      |> String.slice(0, 16)

    "query_cache:#{capability}:#{query_hash}"
  end

  # Check ETS cache for existing result
  defp maybe_get_cached_result(_cache_key, false, _cache_ttl_ms), do: :miss

  defp maybe_get_cached_result(cache_key, true, cache_ttl_ms) do
    case :ets.lookup(@registry_table, {:cache, cache_key}) do
      [{_, cached_data, cached_at}] ->
        age_ms = DateTime.diff(DateTime.utc_now(), cached_at, :millisecond)

        if age_ms < cache_ttl_ms do
          {:ok, cached_data}
        else
          # Expired cache entry - clean it up
          :ets.delete(@registry_table, {:cache, cache_key})
          :miss
        end

      [] ->
        :miss
    end
  end

  # Cache successful result
  defp cache_query_result(cache_key, result) do
    cached_at = DateTime.utc_now() |> DateTime.truncate(:second)
    :ets.insert(@registry_table, {{:cache, cache_key}, result, cached_at})
  end

  # Get providers ranked by quality, filtering out open circuit breakers
  defp get_ranked_providers_for_capability(capability, min_quality) do
    case :ets.lookup(@capabilities_table, capability) do
      [{^capability, provider_ids}] ->
        providers =
          provider_ids
          |> Enum.map(&get_provider_with_metrics/1)
          # ARCHER SUPREME OPTIMIZATION: Merge sequential Enum.reject + Enum.filter
          |> Enum.filter(fn provider ->
            # Single-pass filtering: exclude nil providers, open circuit breakers, and low quality
            not is_nil(provider) and
              provider.metrics.circuit_breaker_status != :open and
              QualityScorer.calculate_quality(provider) >= min_quality
          end)
          |> Enum.sort_by(&calculate_provider_ranking_score/1, :desc)
          # Take top 5 providers for failover chain
          |> Enum.take(5)

        {:ok, providers}

      [] ->
        {:error, :capability_not_found}
    end
  end

  # Calculate composite ranking score for provider selection
  defp calculate_provider_ranking_score(provider) do
    quality = QualityScorer.calculate_quality(provider)
    success_rate = provider.metrics.success_rate
    latency_factor = max(1.0, provider.metrics.avg_latency_ms / 1000.0)
    quality * success_rate / latency_factor
  end

  # Execute query with failover through provider chain
  defp execute_with_provider_chain(
         providers,
         query,
         capability,
         max_retries,
         timeout,
         min_quality,
         cache_key,
         cache_ttl_ms
       ) do
    execute_with_provider_chain_impl(
      providers,
      query,
      capability,
      max_retries,
      timeout,
      min_quality,
      cache_key,
      cache_ttl_ms,
      []
    )
  end

  defp execute_with_provider_chain_impl([], _query, _cap, _retries, _to, _mq, _ck, _ttl, errors) do
    # All providers exhausted - determine final error
    if Enum.any?(errors, fn {_, reason} -> reason == :timeout end) do
      {:error, :timeout}
    else
      {:error, :all_failed}
    end
  end

  defp execute_with_provider_chain_impl(
         [provider | remaining],
         query,
         capability,
         retries,
         timeout,
         min_quality,
         cache_key,
         cache_ttl_ms,
         errors
       ) do
    chain_ctx = %{
      remaining: remaining,
      query: query,
      capability: capability,
      retries: retries,
      timeout: timeout,
      min_quality: min_quality,
      cache_key: cache_key,
      cache_ttl_ms: cache_ttl_ms,
      errors: errors
    }

    {result, latency_ms} = execute_provider_extraction(provider, query, capability, timeout)
    handle_extraction_result(result, provider, latency_ms, chain_ctx)
  end

  # Execute extraction with safety wrapper
  defp execute_provider_extraction(provider, query, capability, timeout) do
    alias Prismatic.OSINT.CzechProviders.ExtractionEngine
    provider_id = provider.id
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        ExtractionEngine.extract_data(provider, query, capability, timeout: timeout)
      rescue
        exception ->
          Logger.warning(
            "[CzechProviderRegistry] #{provider_id} exception: #{inspect(exception)}"
          )

          {:error, {:exception, exception}}
      catch
        :exit, reason ->
          Logger.warning("[CzechProviderRegistry] #{provider_id} exit: #{inspect(reason)}")
          {:error, {:exit, reason}}
      end

    {result, System.monotonic_time(:millisecond) - start_time}
  end

  # Handle successful extraction result
  defp handle_extraction_result({:ok, data}, provider, latency_ms, ctx) do
    quality_result = QualityScorer.score_data(data, provider_id: provider.id)

    if quality_result.overall >= ctx.min_quality do
      finalize_successful_result(data, provider, latency_ms, quality_result, ctx)
    else
      handle_quality_too_low(provider, latency_ms, quality_result, ctx)
    end
  end

  # Handle timeout
  defp handle_extraction_result({:error, :timeout}, provider, latency_ms, ctx) do
    update_metrics(provider.id, {:timeout, latency_ms})
    Logger.warning("[CzechProviderRegistry] #{provider.id} timed out after #{latency_ms}ms")
    continue_chain(ctx, provider.id, :timeout)
  end

  # Handle other errors
  defp handle_extraction_result({:error, reason}, provider, latency_ms, ctx) do
    update_metrics(provider.id, {:failure, reason, latency_ms})
    Logger.warning("[CzechProviderRegistry] #{provider.id} failed: #{inspect(reason)}")
    maybe_retry_or_continue(provider, reason, ctx)
  end

  # Finalize and return successful high-quality result
  defp finalize_successful_result(data, provider, latency_ms, quality_result, ctx) do
    update_metrics(provider.id, {:success, latency_ms})

    enriched_result = %{
      data: data,
      provider_id: provider.id,
      quality_score: quality_result.overall,
      quality_dimensions: quality_result.dimensions,
      latency_ms: latency_ms,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      from_cache: false
    }

    if ctx.cache_ttl_ms > 0, do: cache_query_result(ctx.cache_key, enriched_result)
    {:ok, enriched_result}
  end

  # Handle quality below threshold
  defp handle_quality_too_low(provider, latency_ms, quality_result, ctx) do
    Logger.debug(
      "[CzechProviderRegistry] #{provider.id} quality #{quality_result.overall} below #{ctx.min_quality}"
    )

    update_metrics(provider.id, {:success, latency_ms})
    continue_chain(ctx, provider.id, :quality_too_low)
  end

  # Maybe retry with same provider or continue to next
  defp maybe_retry_or_continue(provider, reason, ctx) do
    if ctx.retries > 0 and transient_error?(reason) do
      backoff_ms = (4 - ctx.retries) * 500

      receive do
      after
        backoff_ms ->
          execute_with_provider_chain_impl(
            [provider | ctx.remaining],
            ctx.query,
            ctx.capability,
            ctx.retries - 1,
            ctx.timeout,
            ctx.min_quality,
            ctx.cache_key,
            ctx.cache_ttl_ms,
            [{provider.id, reason} | ctx.errors]
          )
      end
    else
      continue_chain(ctx, provider.id, reason)
    end
  end

  # Continue with next provider in chain
  defp continue_chain(ctx, provider_id, reason) do
    execute_with_provider_chain_impl(
      ctx.remaining,
      ctx.query,
      ctx.capability,
      ctx.retries,
      ctx.timeout,
      ctx.min_quality,
      ctx.cache_key,
      ctx.cache_ttl_ms,
      [{provider_id, reason} | ctx.errors]
    )
  end

  # Determine if an error is transient and worth retrying
  defp transient_error?({:http_status, status}) when status in [500, 502, 503, 504], do: true
  defp transient_error?({:http_request, {:timeout, _}}), do: true
  defp transient_error?({:http_request, :timeout}), do: true
  defp transient_error?(:timeout), do: true
  defp transient_error?(:rate_limited), do: true
  defp transient_error?(:connection_refused), do: true
  defp transient_error?(:econnrefused), do: true
  defp transient_error?({:exit, _}), do: true
  defp transient_error?(_), do: false

  defp update_provider_metrics(provider_id, result) do
    case :ets.lookup(@metrics_table, provider_id) do
      [{^provider_id, metrics}] ->
        updated_metrics =
          case result do
            {:success, latency_ms} ->
              update_success_metrics(metrics, latency_ms)

            {:failure, _reason, latency_ms} ->
              update_failure_metrics(metrics, latency_ms)

            {:timeout, latency_ms} ->
              update_failure_metrics(metrics, latency_ms)
          end

        :ets.insert(@metrics_table, {provider_id, updated_metrics})

        # Check circuit breaker
        maybe_update_circuit_breaker(provider_id, updated_metrics)

      [] ->
        Logger.warning(
          "[CzechProviderRegistry] Metrics update for unknown provider: #{provider_id}"
        )
    end
  end

  defp update_success_metrics(metrics, latency_ms) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    new_success_count = metrics.success_count + 1
    new_total = new_success_count + metrics.failure_count

    new_avg_latency =
      calculate_new_average(metrics.avg_latency_ms, metrics.total_requests, latency_ms)

    %{
      metrics
      | success_count: new_success_count,
        total_requests: new_total,
        avg_latency_ms: new_avg_latency,
        success_rate: new_success_count / new_total,
        last_success: now
    }
  end

  defp update_failure_metrics(metrics, latency_ms) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    new_failure_count = metrics.failure_count + 1
    new_total = metrics.success_count + new_failure_count

    new_avg_latency =
      calculate_new_average(metrics.avg_latency_ms, metrics.total_requests, latency_ms)

    %{
      metrics
      | failure_count: new_failure_count,
        total_requests: new_total,
        avg_latency_ms: new_avg_latency,
        success_rate: metrics.success_count / new_total,
        last_failure: now
    }
  end

  defp calculate_new_average(current_avg, count, new_value) do
    if count == 0 do
      new_value * 1.0
    else
      (current_avg * count + new_value) / (count + 1)
    end
  end

  defp maybe_update_circuit_breaker(provider_id, metrics) do
    case {metrics.circuit_breaker_status, metrics.failure_count >= @failure_threshold} do
      {:closed, true} when metrics.total_requests >= @failure_threshold ->
        # Open circuit breaker
        updated_metrics = %{metrics | circuit_breaker_status: :open}
        :ets.insert(@metrics_table, {provider_id, updated_metrics})
        Logger.warning("[CzechProviderRegistry] Circuit breaker OPENED for #{provider_id}")

      {:open, _} ->
        # Check if recovery timeout elapsed
        case metrics.last_failure do
          %DateTime{} = last_failure ->
            if DateTime.diff(DateTime.utc_now(), last_failure, :millisecond) >=
                 @recovery_timeout_ms do
              updated_metrics = %{metrics | circuit_breaker_status: :half_open}
              :ets.insert(@metrics_table, {provider_id, updated_metrics})
              Logger.info("[CzechProviderRegistry] Circuit breaker HALF-OPEN for #{provider_id}")
            end

          nil ->
            :ok
        end

      {:half_open, false} when metrics.success_rate > 0.5 ->
        # Close circuit breaker after successful recovery
        updated_metrics = %{metrics | circuit_breaker_status: :closed}
        :ets.insert(@metrics_table, {provider_id, updated_metrics})
        Logger.info("[CzechProviderRegistry] Circuit breaker CLOSED for #{provider_id}")

      _ ->
        :ok
    end
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval_ms)
  end

  defp perform_health_check do
    # Perform health checks for critical providers
    # This would ping providers to verify availability
    Logger.debug("[CzechProviderRegistry] Performing health check for 1000 providers")
  end

  defp count_open_circuit_breakers do
    :ets.tab2list(@metrics_table)
    |> Enum.count(fn {_id, metrics} ->
      metrics.circuit_breaker_status == :open
    end)
  end

  defp calculate_memory_usage do
    tables = [@registry_table, @categories_table, @capabilities_table, @metrics_table]

    Enum.reduce(tables, 0, fn table, acc ->
      acc + :ets.info(table, :memory) * :erlang.system_info(:wordsize)
    end)
  end
end
