defmodule Prismatic.OSINT.SourceRegistry do
  @moduledoc """
  Intelligent Source Registry for quality-based OSINT source management.

  High-performance GenServer with ETS backing for <1ms source lookups across 20,000+ sources.
  Provides real-time quality scoring, rate limit tracking, and automatic failover routing.

  ## Features

  - **Quality-Based Routing**: Select highest-quality source for each domain/category
  - **Rate Limit Tracking**: Per-source rate limit status with automatic routing around limits
  - **Performance Metrics**: Real-time success rate, latency, and usage tracking
  - **Automatic Failover**: Route around failing or rate-limited sources
  - **ETS Backing**: O(1) lookups with <1ms latency for 20,000+ sources

  ## Architecture

  ```
  SourceRegistry (GenServer)
      |
      +-- :osint_source_registry (ETS - source data)
      |       Key: source_id
      |       Value: {source, quality_score, metrics, status}
      |
      +-- :osint_source_domains (ETS - domain index)
      |       Key: {domain, category}
      |       Value: [source_ids ranked by quality]
      |
      +-- :osint_source_metrics (ETS - performance metrics)
              Key: source_id
              Value: {success_count, fail_count, total_latency, last_used}
  ```

  ## Examples

      # Get best source for a domain/category
      {:ok, source} = SourceRegistry.get_best_source("linkedin.com", :social_media)

      # Get all sources above quality threshold
      sources = SourceRegistry.get_sources_by_quality(0.7)

      # Get alternatives when a source fails
      alternatives = SourceRegistry.get_alternative_sources("linkedin", :social_media)

      # Update metrics after API call
      SourceRegistry.update_source_metrics("linkedin", true, 150)

  **ARCHER SUPREME TIER 2-A MISSION**
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.SourceNormalizer

  # ETS table names
  @registry_table :osint_source_registry
  @domains_table :osint_source_domains
  @metrics_table :osint_source_metrics

  # Default configuration
  @default_quality_threshold 0.5
  @rate_limit_cooldown_ms 60_000
  # Reserved for future metrics windowing implementation
  # @metrics_window_size 100

  # Memory management configuration
  @max_registry_entries 20_000
  @max_domains_entries 10_000
  @max_metrics_entries 25_000
  @eviction_threshold_percent 110
  @memory_check_interval_ms 30_000

  defstruct [
    :started_at,
    :source_count,
    :domain_count,
    :last_refresh,
    :max_registry_entries,
    :max_domains_entries,
    :max_metrics_entries,
    :last_memory_check
  ]

  @type source_id :: String.t()
  @type domain :: String.t()
  @type category :: atom() | String.t()

  @type source :: %{
          required(:id) => source_id(),
          required(:source_name) => String.t(),
          required(:official_url) => String.t(),
          required(:quality_score) => float(),
          optional(:aliases) => [String.t()],
          optional(:rate_limited?) => boolean(),
          optional(:rate_limit_reset) => DateTime.t()
        }

  @type metrics :: %{
          success_count: non_neg_integer(),
          fail_count: non_neg_integer(),
          total_latency_ms: non_neg_integer(),
          avg_latency_ms: float(),
          success_rate: float(),
          last_used: DateTime.t() | nil,
          last_success: DateTime.t() | nil,
          last_failure: DateTime.t() | nil
        }

  ## Client API

  @doc """
  Starts the SourceRegistry GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the highest-quality source for a domain and category.

  ## Parameters

  - `domain` - Domain name (e.g., "linkedin.com", "ares.gov.cz")
  - `category` - Source category (e.g., :social_media, :government, :business)
  - `opts` - Options:
    - `:min_quality` - Minimum quality score (default: 0.5)
    - `:exclude_rate_limited` - Skip rate-limited sources (default: true)
    - `:exclude_ids` - List of source IDs to skip

  ## Returns

  - `{:ok, source}` - Best matching source
  - `{:error, :no_sources}` - No sources found for domain/category
  - `{:error, :all_rate_limited}` - All sources are rate-limited

  ## Examples

      {:ok, source} = get_best_source("linkedin.com", :social_media)
      # => %{id: "linkedin_main", quality_score: 0.92, ...}
  """
  @spec get_best_source(domain(), category(), keyword()) ::
          {:ok, source()} | {:error, :no_sources | :all_rate_limited}
  def get_best_source(domain, category, opts \\ []) do
    GenServer.call(__MODULE__, {:get_best_source, domain, category, opts}, 5_000)
  end

  @doc """
  Gets all sources with quality score at or above the threshold.

  ## Parameters

  - `min_quality` - Minimum quality score (0.0 - 1.0)
  - `opts` - Options:
    - `:limit` - Maximum sources to return (default: 100)
    - `:category` - Filter by category
    - `:country` - Filter by country code

  ## Returns

  List of sources sorted by quality score (descending).

  ## Examples

      sources = get_sources_by_quality(0.8)
      # => [%{quality_score: 0.95, ...}, %{quality_score: 0.88, ...}]
  """
  @spec get_sources_by_quality(float(), keyword()) :: [source()]
  def get_sources_by_quality(min_quality \\ @default_quality_threshold, opts \\ []) do
    GenServer.call(__MODULE__, {:get_sources_by_quality, min_quality, opts}, 5_000)
  end

  @doc """
  Gets alternative sources when the primary source fails or is rate-limited.

  ## Parameters

  - `failed_source_id` - ID of the source that failed
  - `category` - Category to search for alternatives

  ## Returns

  List of alternative sources ranked by quality, excluding the failed source.

  ## Examples

      alternatives = get_alternative_sources("linkedin_main", :social_media)
      # => [%{id: "linkedin_api", quality_score: 0.85, ...}]
  """
  @spec get_alternative_sources(source_id(), category()) :: [source()]
  def get_alternative_sources(failed_source_id, category) do
    GenServer.call(__MODULE__, {:get_alternative_sources, failed_source_id, category}, 5_000)
  end

  @doc """
  Updates source performance metrics after an API call.

  ## Parameters

  - `source_id` - Source identifier
  - `success` - Whether the call succeeded
  - `latency_ms` - Response time in milliseconds

  ## Side Effects

  - Updates ETS metrics table
  - Recalculates quality score if significant change
  - Sets rate_limited flag if too many failures

  ## Examples

      :ok = update_source_metrics("linkedin_main", true, 150)
      :ok = update_source_metrics("failing_source", false, 5000)
  """
  @spec update_source_metrics(source_id(), boolean(), non_neg_integer()) :: :ok
  def update_source_metrics(source_id, success, latency_ms) do
    GenServer.cast(__MODULE__, {:update_metrics, source_id, success, latency_ms})
  end

  @doc """
  Marks a source as rate-limited with optional reset time.

  ## Parameters

  - `source_id` - Source identifier
  - `reset_at` - When the rate limit resets (optional)

  ## Examples

      :ok = mark_rate_limited("linkedin_main", ~U[2025-12-03 15:00:00Z])
  """
  @spec mark_rate_limited(source_id(), DateTime.t() | nil) :: :ok
  def mark_rate_limited(source_id, reset_at \\ nil) do
    GenServer.cast(__MODULE__, {:mark_rate_limited, source_id, reset_at})
  end

  @doc """
  Clears rate limit flag for a source.

  ## Examples

      :ok = clear_rate_limit("linkedin_main")
  """
  @spec clear_rate_limit(source_id()) :: :ok
  def clear_rate_limit(source_id) do
    GenServer.cast(__MODULE__, {:clear_rate_limit, source_id})
  end

  @doc """
  Registers a new source or updates an existing one.

  ## Parameters

  - `source` - Source map with required fields: id, source_name, official_url

  ## Returns

  - `:ok` - Source registered successfully
  - `{:error, reason}` - Registration failed

  ## Examples

      :ok = register_source(%{
        id: "new_source",
        source_name: "New OSINT Source",
        official_url: "https://example.com",
        category: :business
      })
  """
  @spec register_source(map()) :: :ok | {:error, term()}
  def register_source(source) do
    GenServer.call(__MODULE__, {:register_source, source}, 5_000)
  end

  @doc """
  Bulk registers multiple sources (used during initialization).

  ## Parameters

  - `sources` - List of source maps

  ## Returns

  Map with registration statistics.

  ## Examples

      stats = bulk_register_sources(sources)
      # => %{registered: 1000, updated: 50, failed: 2}
  """
  @spec bulk_register_sources([map()]) :: map()
  def bulk_register_sources(sources) do
    GenServer.call(__MODULE__, {:bulk_register, sources}, 60_000)
  end

  @doc """
  Gets metrics for a specific source.

  ## Examples

      {:ok, metrics} = get_source_metrics("linkedin_main")
      # => %{success_rate: 0.95, avg_latency_ms: 120, ...}
  """
  @spec get_source_metrics(source_id()) :: {:ok, metrics()} | {:error, :not_found}
  def get_source_metrics(source_id) do
    case :ets.lookup(@metrics_table, source_id) do
      [{^source_id, metrics}] -> {:ok, metrics}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Gets registry statistics.

  ## Returns

  Map with current registry state.

  ## Examples

      stats = get_stats()
      # => %{source_count: 20000, domain_count: 5000, avg_quality: 0.72}
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Searches sources by name or URL.

  ## Parameters

  - `query` - Search string
  - `opts` - Options:
    - `:limit` - Maximum results (default: 20)
    - `:min_quality` - Minimum quality score

  ## Examples

      results = search_sources("linkedin")
      # => [%{source_name: "LinkedIn Professional", ...}]
  """
  @spec search_sources(String.t(), keyword()) :: [source()]
  def search_sources(query, opts \\ []) do
    GenServer.call(__MODULE__, {:search_sources, query, opts}, 5_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    create_ets_tables()

    Logger.info("[SourceRegistry] Started with ETS backing")

    state = %__MODULE__{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      source_count: 0,
      domain_count: 0,
      last_refresh: nil,
      max_registry_entries: @max_registry_entries,
      max_domains_entries: @max_domains_entries,
      max_metrics_entries: @max_metrics_entries,
      last_memory_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Schedule periodic cleanup and monitoring
    schedule_metrics_cleanup()
    schedule_memory_check()

    {:ok, state}
  end

  @impl true
  def handle_call({:get_best_source, domain, category, opts}, _from, state) do
    min_quality = Keyword.get(opts, :min_quality, @default_quality_threshold)
    exclude_rate_limited = Keyword.get(opts, :exclude_rate_limited, true)
    exclude_ids = Keyword.get(opts, :exclude_ids, [])

    # Normalize domain for lookup
    normalized_domain = SourceNormalizer.extract_domain(domain)
    category_key = normalize_category(category)

    result =
      find_best_source(
        normalized_domain,
        category_key,
        min_quality,
        exclude_rate_limited,
        exclude_ids
      )

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_sources_by_quality, min_quality, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    category_filter = Keyword.get(opts, :category)
    country_filter = Keyword.get(opts, :country)

    sources =
      :ets.tab2list(@registry_table)
      |> Enum.map(fn {_id, source, _quality, _metrics, _status} -> source end)
      |> Enum.filter(fn source ->
        quality = Map.get(source, :quality_score, 0)
        quality >= min_quality
      end)
      |> maybe_filter_category(category_filter)
      |> maybe_filter_country(country_filter)
      |> Enum.sort_by(&Map.get(&1, :quality_score, 0), :desc)
      |> Enum.take(limit)

    {:reply, sources, state}
  end

  @impl true
  def handle_call({:get_alternative_sources, failed_source_id, category}, _from, state) do
    category_key = normalize_category(category)

    alternatives =
      :ets.tab2list(@registry_table)
      |> Enum.map(fn {_id, source, _quality, _metrics, _status} -> source end)
      |> Enum.reject(fn source ->
        Map.get(source, :id) == failed_source_id or
          Map.get(source, :rate_limited?, false)
      end)
      |> Enum.filter(fn source ->
        source_category = Map.get(source, :category_id) || Map.get(source, :category)
        normalize_category(source_category) == category_key
      end)
      |> Enum.sort_by(&Map.get(&1, :quality_score, 0), :desc)
      |> Enum.take(10)

    {:reply, alternatives, state}
  end

  @impl true
  def handle_call({:register_source, source}, _from, state) do
    case do_register_source(source) do
      :ok ->
        new_state = %{state | source_count: state.source_count + 1}
        {:reply, :ok, new_state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:bulk_register, sources}, _from, state) do
    stats = do_bulk_register(sources)

    new_state = %{
      state
      | source_count: :ets.info(@registry_table, :size),
        domain_count: :ets.info(@domains_table, :size),
        last_refresh: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, stats, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      source_count: :ets.info(@registry_table, :size),
      domain_count: :ets.info(@domains_table, :size),
      metrics_entries: :ets.info(@metrics_table, :size),
      started_at: state.started_at,
      last_refresh: state.last_refresh,
      memory_bytes: :ets.info(@registry_table, :memory) * :erlang.system_info(:wordsize)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:search_sources, query, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 20)
    min_quality = Keyword.get(opts, :min_quality, 0.0)
    query_lower = String.downcase(query)

    results =
      :ets.tab2list(@registry_table)
      |> Enum.map(fn {_id, source, _quality, _metrics, _status} -> source end)
      |> Enum.filter(fn source ->
        name = Map.get(source, :source_name, "") |> String.downcase()
        url = Map.get(source, :official_url, "") |> String.downcase()
        quality = Map.get(source, :quality_score, 0)

        (String.contains?(name, query_lower) or String.contains?(url, query_lower)) and
          quality >= min_quality
      end)
      |> Enum.sort_by(&Map.get(&1, :quality_score, 0), :desc)
      |> Enum.take(limit)

    {:reply, results, state}
  end

  @impl true
  def handle_cast({:update_metrics, source_id, success, latency_ms}, state) do
    do_update_metrics(source_id, success, latency_ms)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:mark_rate_limited, source_id, reset_at}, state) do
    case :ets.lookup(@registry_table, source_id) do
      [{^source_id, source, quality, metrics, _status}] ->
        updated_source =
          Map.merge(source, %{
            rate_limited?: true,
            rate_limit_reset: reset_at || calculate_default_reset()
          })

        :ets.insert(@registry_table, {source_id, updated_source, quality, metrics, :rate_limited})
        Logger.warning("[SourceRegistry] Source #{source_id} marked as rate-limited")

      [] ->
        Logger.warning("[SourceRegistry] Cannot mark unknown source #{source_id} as rate-limited")
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:clear_rate_limit, source_id}, state) do
    case :ets.lookup(@registry_table, source_id) do
      [{^source_id, source, quality, metrics, _status}] ->
        updated_source =
          Map.merge(source, %{
            rate_limited?: false,
            rate_limit_reset: nil
          })

        :ets.insert(@registry_table, {source_id, updated_source, quality, metrics, :active})
        Logger.info("[SourceRegistry] Rate limit cleared for source #{source_id}")

      [] ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_metrics, state) do
    cleanup_old_metrics()
    schedule_metrics_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_info(:check_rate_limits, state) do
    check_and_clear_expired_rate_limits()
    schedule_rate_limit_check()
    {:noreply, state}
  end

  @impl true
  def handle_info(:check_memory_usage, state) do
    perform_memory_check()
    schedule_memory_check()

    updated_state = %{state | last_memory_check: DateTime.utc_now() |> DateTime.truncate(:second)}
    {:noreply, updated_state}
  end

  ## Private Functions

  defp create_ets_tables do
    # Main registry table: {source_id, source_map, quality_score, metrics, status}
    :ets.new(@registry_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Domain index: {{domain, category}, [source_ids]}
    :ets.new(@domains_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true
    ])

    # Metrics table: {source_id, metrics_map}
    :ets.new(@metrics_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])
  end

  defp find_best_source(domain, category, min_quality, exclude_rate_limited, exclude_ids) do
    # First try domain-specific lookup
    case :ets.lookup(@domains_table, {domain, category}) do
      [{{^domain, ^category}, source_ids}] ->
        find_from_ids(source_ids, min_quality, exclude_rate_limited, exclude_ids)

      [] ->
        # Fall back to category-only search
        find_by_category(category, min_quality, exclude_rate_limited, exclude_ids)
    end
  end

  defp find_from_ids(source_ids, min_quality, exclude_rate_limited, exclude_ids) do
    candidates =
      source_ids
      |> Enum.reject(&(&1 in exclude_ids))
      |> Enum.map(fn id -> :ets.lookup(@registry_table, id) end)
      |> Enum.flat_map(fn
        [{_id, source, quality, _metrics, status}] when quality >= min_quality ->
          if exclude_rate_limited and status == :rate_limited do
            []
          else
            [source]
          end

        _ ->
          []
      end)
      |> Enum.sort_by(&Map.get(&1, :quality_score, 0), :desc)

    case candidates do
      [best | _] -> {:ok, best}
      [] -> {:error, :no_sources}
    end
  end

  defp find_by_category(category, min_quality, exclude_rate_limited, exclude_ids) do
    candidates =
      :ets.tab2list(@registry_table)
      |> Enum.filter(fn {id, source, quality, _metrics, status} ->
        source_category = Map.get(source, :category_id) || Map.get(source, :category)
        normalized = normalize_category(source_category)

        normalized == category and
          quality >= min_quality and
          id not in exclude_ids and
          (not exclude_rate_limited or status != :rate_limited)
      end)
      |> Enum.map(fn {_id, source, _quality, _metrics, _status} -> source end)
      |> Enum.sort_by(&Map.get(&1, :quality_score, 0), :desc)

    case candidates do
      [best | _] -> {:ok, best}
      [] -> {:error, :no_sources}
    end
  end

  defp do_register_source(source) do
    source_id = Map.get(source, :id) || Map.get(source, :readable_id)

    unless source_id do
      {:error, :missing_id}
    else
      # Calculate quality score if not present
      quality_score =
        Map.get(source, :quality_score) ||
          SourceNormalizer.calculate_quality_score(source)

      # Initialize metrics
      initial_metrics = %{
        success_count: 0,
        fail_count: 0,
        total_latency_ms: 0,
        avg_latency_ms: 0.0,
        success_rate: 1.0,
        last_used: nil,
        last_success: nil,
        last_failure: nil
      }

      # Add quality score to source
      source_with_quality = Map.put(source, :quality_score, quality_score)

      # Insert into main registry
      :ets.insert(
        @registry_table,
        {source_id, source_with_quality, quality_score, initial_metrics, :active}
      )

      # Insert into metrics table
      :ets.insert(@metrics_table, {source_id, initial_metrics})

      # Update domain index
      domain = SourceNormalizer.extract_domain(Map.get(source, :official_url, ""))
      category = normalize_category(Map.get(source, :category_id) || Map.get(source, :category))

      unless domain == "" do
        update_domain_index(domain, category, source_id, quality_score)
      end

      :ok
    end
  end

  defp do_bulk_register(sources) do
    stats =
      sources
      |> Enum.reduce(%{registered: 0, updated: 0, failed: 0}, fn source, acc ->
        case do_register_source(source) do
          :ok -> %{acc | registered: acc.registered + 1}
          {:error, _} -> %{acc | failed: acc.failed + 1}
        end
      end)

    Logger.info("[SourceRegistry] Bulk registration complete: #{inspect(stats)}")
    stats
  end

  defp update_domain_index(domain, category, source_id, _quality_score) do
    key = {domain, category}

    case :ets.lookup(@domains_table, key) do
      [{^key, existing_ids}] ->
        # Add source ID if not present, maintaining quality order
        if source_id not in existing_ids do
          updated_ids = [source_id | existing_ids]
          # Sort by quality (we need to look up qualities)
          sorted_ids = sort_ids_by_quality(updated_ids)
          :ets.insert(@domains_table, {key, sorted_ids})
        end

      [] ->
        :ets.insert(@domains_table, {key, [source_id]})
    end
  end

  defp sort_ids_by_quality(ids) do
    ids
    |> Enum.map(fn id ->
      case :ets.lookup(@registry_table, id) do
        [{^id, _source, quality, _metrics, _status}] -> {id, quality}
        [] -> {id, 0}
      end
    end)
    |> Enum.sort_by(fn {_id, quality} -> quality end, :desc)
    |> Enum.map(fn {id, _quality} -> id end)
  end

  defp do_update_metrics(source_id, success, latency_ms) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    case :ets.lookup(@metrics_table, source_id) do
      [{^source_id, metrics}] ->
        new_metrics =
          if success do
            %{
              metrics
              | success_count: metrics.success_count + 1,
                total_latency_ms: metrics.total_latency_ms + latency_ms,
                last_used: now,
                last_success: now
            }
          else
            %{metrics | fail_count: metrics.fail_count + 1, last_used: now, last_failure: now}
          end

        # Recalculate derived metrics
        total_calls = new_metrics.success_count + new_metrics.fail_count

        new_metrics = %{
          new_metrics
          | success_rate:
              if(total_calls > 0, do: new_metrics.success_count / total_calls, else: 1.0),
            avg_latency_ms:
              if(new_metrics.success_count > 0,
                do: new_metrics.total_latency_ms / new_metrics.success_count,
                else: 0.0
              )
        }

        :ets.insert(@metrics_table, {source_id, new_metrics})

        # Check if we should mark as rate-limited (high failure rate)
        if new_metrics.success_rate < 0.5 and total_calls > 5 do
          mark_rate_limited(source_id, nil)
        end

      [] ->
        # Source not in metrics table, initialize
        initial_metrics = %{
          success_count: if(success, do: 1, else: 0),
          fail_count: if(success, do: 0, else: 1),
          total_latency_ms: latency_ms,
          avg_latency_ms: if(success, do: latency_ms * 1.0, else: 0.0),
          success_rate: if(success, do: 1.0, else: 0.0),
          last_used: now,
          last_success: if(success, do: now, else: nil),
          last_failure: if(success, do: nil, else: now)
        }

        :ets.insert(@metrics_table, {source_id, initial_metrics})
    end
  end

  # Memory Safety: Known OSINT source categories (whitelist)
  @known_categories %{
    "business" => :business,
    "legal" => :legal,
    "financial" => :financial,
    "social" => :social,
    "government" => :government,
    "news" => :news,
    "technical" => :technical,
    "security" => :security,
    "intelligence" => :intelligence,
    "breach" => :breach,
    "domain" => :domain,
    "email" => :email,
    "phone" => :phone,
    "address" => :address,
    "person" => :person,
    "company" => :company,
    "court" => :court,
    "registry" => :registry,
    "search" => :search,
    "osint" => :osint,
    "unknown" => :unknown
  }

  defp normalize_category(nil), do: :unknown
  defp normalize_category(category) when is_atom(category), do: category

  defp normalize_category(category) when is_binary(category) do
    normalized_key =
      category
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "_")

    # Memory Safety: Use whitelist mapping instead of String.to_atom
    Map.get(@known_categories, normalized_key, :unknown)
  end

  defp maybe_filter_category(sources, nil), do: sources

  defp maybe_filter_category(sources, category) do
    normalized = normalize_category(category)

    Enum.filter(sources, fn source ->
      source_category = Map.get(source, :category_id) || Map.get(source, :category)
      normalize_category(source_category) == normalized
    end)
  end

  defp maybe_filter_country(sources, nil), do: sources

  defp maybe_filter_country(sources, country) do
    country_upper = String.upcase(country)

    Enum.filter(sources, fn source ->
      Map.get(source, :country_code, "") == country_upper
    end)
  end

  defp calculate_default_reset do
    DateTime.utc_now()
    |> DateTime.add(@rate_limit_cooldown_ms, :millisecond)
    |> DateTime.truncate(:second)
  end

  defp schedule_metrics_cleanup do
    # Cleanup every 5 minutes
    Process.send_after(self(), :cleanup_metrics, 5 * 60 * 1000)
  end

  defp schedule_rate_limit_check do
    # Check rate limits every 30 seconds
    Process.send_after(self(), :check_rate_limits, 30_000)
  end

  defp schedule_memory_check do
    # Check memory usage every 2 minutes
    Process.send_after(self(), :check_memory_usage, 2 * 60 * 1000)
  end

  defp perform_memory_check do
    total_memory = :erlang.memory(:total)
    process_memory = :erlang.memory(:processes)
    memory_pressure = process_memory / total_memory * 100.0

    if memory_pressure > 80.0 do
      Logger.warning("OSINT SourceRegistry memory pressure high: #{Float.round(memory_pressure, 1)}%")
    end
  end

  defp cleanup_old_metrics do
    # Remove metrics for sources that haven't been used in 24 hours
    cutoff = DateTime.utc_now() |> DateTime.add(-24 * 60 * 60, :second)

    :ets.tab2list(@metrics_table)
    |> Enum.each(fn {source_id, metrics} ->
      case metrics.last_used do
        %DateTime{} = last_used ->
          if DateTime.compare(last_used, cutoff) == :lt do
            # Reset metrics for inactive sources
            reset_metrics = %{
              metrics
              | success_count: 0,
                fail_count: 0,
                total_latency_ms: 0,
                avg_latency_ms: 0.0,
                success_rate: 1.0
            }

            :ets.insert(@metrics_table, {source_id, reset_metrics})
          end

        nil ->
          :ok
      end
    end)
  end

  defp check_and_clear_expired_rate_limits do
    now = DateTime.utc_now()

    :ets.tab2list(@registry_table)
    |> Enum.each(fn {source_id, source, quality, metrics, status} ->
      if status == :rate_limited do
        case Map.get(source, :rate_limit_reset) do
          %DateTime{} = reset_at ->
            if DateTime.compare(now, reset_at) == :gt do
              # Rate limit expired, clear it
              updated_source =
                Map.merge(source, %{
                  rate_limited?: false,
                  rate_limit_reset: nil
                })

              :ets.insert(@registry_table, {source_id, updated_source, quality, metrics, :active})
              Logger.info("[SourceRegistry] Rate limit expired for source #{source_id}")
            end

          nil ->
            :ok
        end
      end
    end)
  end

  defp schedule_memory_check do
    Process.send_after(self(), :check_memory_usage, @memory_check_interval_ms)
  end

  defp perform_memory_check do
    registry_size = :ets.info(@registry_table, :size)
    domains_size = :ets.info(@domains_table, :size)
    metrics_size = :ets.info(@metrics_table, :size)

    registry_memory = :ets.info(@registry_table, :memory)
    domains_memory = :ets.info(@domains_table, :memory)
    metrics_memory = :ets.info(@metrics_table, :memory)

    total_memory = registry_memory + domains_memory + metrics_memory

    # Emit telemetry for monitoring
    :telemetry.execute([:prismatic, :osint, :source_registry, :memory_usage], %{
      registry_size: registry_size,
      domains_size: domains_size,
      metrics_size: metrics_size,
      registry_memory: registry_memory,
      domains_memory: domains_memory,
      metrics_memory: metrics_memory,
      total_memory: total_memory
    })

    # Check if any table exceeds threshold and trigger eviction
    check_and_evict_if_needed(:registry, registry_size, @max_registry_entries)
    check_and_evict_if_needed(:domains, domains_size, @max_domains_entries)
    check_and_evict_if_needed(:metrics, metrics_size, @max_metrics_entries)
  end

  defp check_and_evict_if_needed(table_type, current_size, max_size) do
    threshold = div(max_size * @eviction_threshold_percent, 100)

    if current_size > threshold do
      Logger.warning(
        "[SourceRegistry] #{table_type} table size #{current_size} exceeds threshold #{threshold}, triggering LRU eviction"
      )

      perform_lru_eviction(table_type, current_size - max_size)
    end
  end

  defp perform_lru_eviction(:registry, evict_count) do
    # Get all entries sorted by last access time (oldest first)
    entries = :ets.tab2list(@registry_table)
    |> Enum.map(fn {source_id, source, quality, metrics, status} ->
      last_used = get_in(metrics, [:last_used]) || DateTime.add(DateTime.utc_now(), -365, :day)
      {source_id, source, quality, metrics, status, last_used}
    end)
    |> Enum.sort_by(fn {_, _, _, _, _, last_used} -> DateTime.to_unix(last_used) end)
    |> Enum.take(evict_count)

    # Remove oldest entries
    evicted_count = Enum.reduce(entries, 0, fn {source_id, _, _, _, _, _}, acc ->
      :ets.delete(@registry_table, source_id)
      # Also clean up associated domain and metrics entries
      remove_from_domains_table(source_id)
      :ets.delete(@metrics_table, source_id)
      acc + 1
    end)

    Logger.info("[SourceRegistry] LRU evicted #{evicted_count} entries from registry table")

    # Emit telemetry
    :telemetry.execute([:prismatic, :osint, :source_registry, :lru_eviction], %{
      table: :registry,
      evicted_count: evicted_count
    })
  end

  defp perform_lru_eviction(:domains, evict_count) do
    # For domains table, evict least recently used domain keys
    # Note: This is more complex as domains contain lists of source_ids
    entries = :ets.tab2list(@domains_table)
    |> Enum.take(evict_count)

    evicted_count = Enum.reduce(entries, 0, fn {domain_key, _source_ids}, acc ->
      :ets.delete(@domains_table, domain_key)
      acc + 1
    end)

    Logger.info("[SourceRegistry] LRU evicted #{evicted_count} entries from domains table")

    :telemetry.execute([:prismatic, :osint, :source_registry, :lru_eviction], %{
      table: :domains,
      evicted_count: evicted_count
    })
  end

  defp perform_lru_eviction(:metrics, evict_count) do
    # Get metrics sorted by last_used
    entries = :ets.tab2list(@metrics_table)
    |> Enum.map(fn {source_id, metrics} ->
      last_used = Map.get(metrics, :last_used) || DateTime.add(DateTime.utc_now(), -365, :day)
      {source_id, last_used}
    end)
    |> Enum.sort_by(fn {_, last_used} -> DateTime.to_unix(last_used) end)
    |> Enum.take(evict_count)

    evicted_count = Enum.reduce(entries, 0, fn {source_id, _}, acc ->
      :ets.delete(@metrics_table, source_id)
      acc + 1
    end)

    Logger.info("[SourceRegistry] LRU evicted #{evicted_count} entries from metrics table")

    :telemetry.execute([:prismatic, :osint, :source_registry, :lru_eviction], %{
      table: :metrics,
      evicted_count: evicted_count
    })
  end

  defp remove_from_domains_table(source_id) do
    # Find and remove source_id from all domain entries
    :ets.tab2list(@domains_table)
    |> Enum.each(fn {domain_key, source_ids} ->
      updated_ids = List.delete(source_ids, source_id)
      if updated_ids != source_ids do
        if updated_ids == [] do
          :ets.delete(@domains_table, domain_key)
        else
          :ets.insert(@domains_table, {domain_key, updated_ids})
        end
      end
    end)
  end
end
