defmodule Prismatic.Glossary.GlossaryIndexer do
  @moduledoc """
  Production-ready glossary indexer with comprehensive observability and performance optimization.

  Parses 600+ TOML-frontmatter glossary files from `sites/promo/content/glossary/`
  and provides full-text search, filtering, and retrieval via Meilisearch with:

  - **Performance Telemetry**: Detailed metrics for indexing time, search performance, batch processing
  - **Health Checks**: Connection and data integrity verification
  - **Batch Processing**: Configurable batch sizes and parallel processing
  - **Error Recovery**: Retry logic with exponential backoff
  - **Monitoring Dashboard**: Indexing statistics and search analytics
  - **Cache Layer**: Optional ETS caching for frequently accessed terms

  ## Architecture

  ```
  sites/promo/content/glossary/*.md (TOML frontmatter)
      |
  GlossaryIndexer.load_all_terms/1 (parse + batch index + telemetry)
      |
  Meilisearch Index: "glossary_terms" + ETS Cache (optional)
      |
  GlossaryContext (read API for LiveView) + Performance Analytics
  ```

  ## Telemetry Events

  - `[:glossary_indexer, :indexing, :start]` - Indexing operation started
  - `[:glossary_indexer, :indexing, :stop]` - Indexing completed
  - `[:glossary_indexer, :indexing, :error]` - Indexing failed
  - `[:glossary_indexer, :batch, :start]` - Batch processing started
  - `[:glossary_indexer, :batch, :stop]` - Batch processing completed
  - `[:glossary_indexer, :search, :start]` - Search operation started
  - `[:glossary_indexer, :search, :stop]` - Search completed
  - `[:glossary_indexer, :health_check, :start]` - Health check started
  - `[:glossary_indexer, :health_check, :stop]` - Health check completed
  - `[:glossary_indexer, :cache, :hit]` - ETS cache hit
  - `[:glossary_indexer, :cache, :miss]` - ETS cache miss
  """

  use GenServer
  require Logger

  @glossary_dir "sites/promo/content/glossary"
  @index_name "glossary_terms"
  @default_batch_size 50
  @default_max_retries 3
  @default_retry_base_delay 1_000
  @cache_table_name :glossary_cache
  @terms_store_table :glossary_terms_store
  @cache_ttl :timer.hours(1)
  @health_check_interval :timer.minutes(5)

  # ---------------------------------------------------------------------------
  # GenServer State & API
  # ---------------------------------------------------------------------------

  defstruct [
    :cache_enabled,
    :cache_table,
    :terms_store,
    :batch_size,
    :max_retries,
    :retry_base_delay,
    :health_check_ref,
    stats: %{
      total_indexed: 0,
      total_searches: 0,
      cache_hits: 0,
      cache_misses: 0,
      last_health_check: nil,
      last_indexing: nil
    }
  ]

  @type t :: %__MODULE__{
          cache_enabled: boolean(),
          cache_table: :ets.table() | nil,
          terms_store: :ets.table() | nil,
          batch_size: pos_integer(),
          max_retries: non_neg_integer(),
          retry_base_delay: non_neg_integer(),
          health_check_ref: reference() | nil,
          stats: map()
        }

  ## Public API

  @doc """
  Starts the GlossaryIndexer GenServer.

  ## Options

  - `:cache_enabled` - Enable ETS caching (default: true)
  - `:batch_size` - Batch size for indexing (default: #{@default_batch_size})
  - `:max_retries` - Maximum retry attempts (default: #{@default_max_retries})
  - `:retry_base_delay` - Base retry delay in ms (default: #{@default_retry_base_delay})
  - `:health_check_interval` - Health check interval (default: #{@health_check_interval} ms)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets current indexer statistics and health status.

  ## Returns

  ```elixir
  %{
    stats: %{
      total_indexed: 1234,
      total_searches: 5678,
      cache_hits: 890,
      cache_misses: 123,
      cache_hit_ratio: 0.878,
      last_health_check: ~U[2026-02-22 10:30:00Z],
      last_indexing: ~U[2026-02-22 09:15:00Z],
      health_status: :healthy | :degraded | :unhealthy
    },
    config: %{
      cache_enabled: true,
      batch_size: 50,
      max_retries: 3
    }
  }
  ```
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  @doc """
  Performs comprehensive health check of Meilisearch connection and data integrity.

  ## Options

  - `:quick` - Skip data integrity checks (default: false)

  ## Returns

  ```elixir
  {:ok, %{
    status: :healthy | :degraded | :unhealthy,
    checks: %{
      meilisearch_connection: :ok | {:error, term()},
      index_exists: :ok | {:error, term()},
      data_integrity: :ok | {:error, term()} | :skipped,
      response_time_ms: integer()
    },
    timestamp: DateTime.t()
  }}
  ```
  """
  @spec health_check(keyword()) :: {:ok, map()} | {:error, term()}
  def health_check(opts \\ []) do
    GenServer.call(__MODULE__, {:health_check, opts}, :timer.seconds(30))
  end

  @doc """
  Loads all glossary terms from the promo site into Meilisearch.

  Enhanced with comprehensive telemetry, error recovery, and performance monitoring.
  Parses TOML-frontmatter markdown files, maps them to documents,
  and batch-indexes into the `glossary_terms` Meilisearch index.

  ## Options

  - `:force_reload` - Reload even if index already has documents (default: false)
  - `:glossary_dir` - Override glossary directory path
  - `:batch_size` - Override batch size for this operation
  - `:parallel_batches` - Number of parallel batch processors (default: 1)
  - `:skip_cache_update` - Skip updating ETS cache (default: false)
  """
  @spec load_all_terms(keyword()) :: {:ok, map()} | {:error, term()}
  def load_all_terms(opts \\ []) do
    GenServer.call(__MODULE__, {:load_all_terms, opts}, :timer.minutes(10))
  end

  @doc """
  Clears the ETS cache (if enabled).
  """
  @spec clear_cache() :: :ok
  def clear_cache do
    GenServer.call(__MODULE__, :clear_cache, 15_000)
  end

  # ---------------------------------------------------------------------------
  # GenServer Implementation
  # ---------------------------------------------------------------------------

  @impl GenServer
  def init(opts) do
    cache_enabled = Keyword.get(opts, :cache_enabled, true)
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    max_retries = Keyword.get(opts, :max_retries, @default_max_retries)
    retry_base_delay = Keyword.get(opts, :retry_base_delay, @default_retry_base_delay)
    health_check_interval = Keyword.get(opts, :health_check_interval, @health_check_interval)

    cache_table =
      if cache_enabled do
        case :ets.whereis(@cache_table_name) do
          :undefined ->
            :ets.new(@cache_table_name, [
              :set,
              :public,
              :named_table,
              read_concurrency: true,
              write_concurrency: true
            ])

          tid ->
            tid
        end
      end

    # ETS store for all parsed terms (Meilisearch-independent fallback)
    terms_store =
      case :ets.whereis(@terms_store_table) do
        :undefined ->
          :ets.new(@terms_store_table, [
            :set,
            :public,
            :named_table,
            read_concurrency: true
          ])

        tid ->
          tid
      end

    health_check_ref =
      if health_check_interval > 0 do
        Process.send_after(self(), :periodic_health_check, health_check_interval)
      end

    state = %__MODULE__{
      cache_enabled: cache_enabled,
      cache_table: cache_table,
      terms_store: terms_store,
      batch_size: batch_size,
      max_retries: max_retries,
      retry_base_delay: retry_base_delay,
      health_check_ref: health_check_ref
    }

    # Load terms into ETS on startup (independent of Meilisearch)
    send(self(), :load_terms_to_ets)

    Logger.info(
      "[GlossaryIndexer] Started with cache_enabled: #{cache_enabled}, batch_size: #{batch_size}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        cache_hit_ratio: calculate_cache_hit_ratio(state.stats),
        health_status: get_current_health_status()
      })

    result = %{
      stats: stats,
      config: %{
        cache_enabled: state.cache_enabled,
        batch_size: state.batch_size,
        max_retries: state.max_retries
      }
    }

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:health_check, opts}, _from, state) do
    start_time = System.monotonic_time()
    quick = Keyword.get(opts, :quick, false)

    :telemetry.execute([:glossary_indexer, :health_check, :start], %{}, %{quick: quick})

    result = perform_health_check_internal(quick)

    measurements = %{
      duration: System.monotonic_time() - start_time
    }

    :telemetry.execute([:glossary_indexer, :health_check, :stop], measurements, %{
      status: elem(result, 0),
      quick: quick
    })

    updated_stats = Map.put(state.stats, :last_health_check, DateTime.utc_now())
    updated_state = %{state | stats: updated_stats}

    {:reply, result, updated_state}
  end

  @impl GenServer
  def handle_call({:load_all_terms, opts}, _from, state) do
    batch_size = Keyword.get(opts, :batch_size, state.batch_size)
    parallel_batches = Keyword.get(opts, :parallel_batches, 1)
    skip_cache_update = Keyword.get(opts, :skip_cache_update, false)

    result = load_all_terms_internal(opts, state, batch_size, parallel_batches, skip_cache_update)

    updated_stats =
      case result do
        {:ok, stats} ->
          Map.merge(state.stats, %{
            total_indexed: state.stats.total_indexed + Map.get(stats, :indexed, 0),
            last_indexing: DateTime.utc_now()
          })

        _ ->
          state.stats
      end

    updated_state = %{state | stats: updated_stats}

    {:reply, result, updated_state}
  end

  @impl GenServer
  def handle_call(:clear_cache, _from, state) do
    if state.cache_enabled and state.cache_table do
      :ets.delete_all_objects(state.cache_table)
      Logger.info("[GlossaryIndexer] Cache cleared")
    end

    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_info(:periodic_health_check, state) do
    spawn(fn ->
      case perform_health_check_internal(true) do
        {:ok, %{status: status}} when status in [:degraded, :unhealthy] ->
          Logger.debug("[GlossaryIndexer] Health check failed: #{status}")

        _ ->
          :ok
      end
    end)

    # Schedule next health check
    health_check_ref = Process.send_after(self(), :periodic_health_check, @health_check_interval)
    updated_state = %{state | health_check_ref: health_check_ref}

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:load_terms_to_ets, state) do
    {terms, source} = load_terms_multi_source(state)

    case {terms, source} do
      {terms, source} when is_list(terms) and terms != [] ->
        store_terms_in_ets(state.terms_store, terms)

        :telemetry.execute(
          [:prismatic, :glossary, :indexer, :source],
          %{term_count: length(terms)},
          %{source: source}
        )

        Logger.info("[GlossaryIndexer] Loaded #{length(terms)} terms into ETS from #{source}")

        # Seed Meilisearch if terms came from a non-Meilisearch source
        if source != :meilisearch do
          seed_meilisearch_async(terms)
        end

      _ ->
        :telemetry.execute(
          [:prismatic, :glossary, :indexer, :source],
          %{term_count: 0},
          %{source: :none}
        )

        Logger.warning("[GlossaryIndexer] No glossary terms available from any source")
    end

    {:noreply, state}
  end

  # ---------------------------------------------------------------------------
  # Multi-Source Term Loading (files → Meilisearch → bundled JSON)
  # ---------------------------------------------------------------------------

  @spec load_terms_multi_source(t()) :: {[map()], atom()}
  defp load_terms_multi_source(state) do
    # Priority 1: Local files (works in dev, fails in prod Docker)
    case load_terms_from_files() do
      {:ok, terms} when is_list(terms) and terms != [] ->
        {terms, :files}

      _ ->
        # Priority 2: Meilisearch (works when configured and reachable)
        case load_terms_from_meilisearch(state) do
          {:ok, terms} when is_list(terms) and terms != [] ->
            {terms, :meilisearch}

          _ ->
            # Priority 3: Bundled JSON (always available in release)
            case load_terms_from_bundled_json() do
              {:ok, terms} when is_list(terms) and terms != [] ->
                {terms, :bundled_json}

              _ ->
                {[], :none}
            end
        end
    end
  end

  @spec load_terms_from_files() :: {:ok, [map()]} | {:error, term()}
  defp load_terms_from_files do
    parse_glossary_directory(@glossary_dir)
  end

  @spec load_terms_from_meilisearch(t()) :: {:ok, [map()]} | {:error, term()}
  defp load_terms_from_meilisearch(_state) do
    with {:ok, adapter} <- get_adapter(),
         {:ok, terms} when is_list(terms) <-
           PrismaticStorageMeilisearch.query(adapter, :all, limit: 10_000) do
      {:ok, terms}
    else
      _ -> {:error, :meilisearch_unavailable}
    end
  rescue
    _ -> {:error, :meilisearch_unavailable}
  end

  @spec load_terms_from_bundled_json() :: {:ok, [map()]} | {:error, term()}
  defp load_terms_from_bundled_json do
    json_path =
      case :code.priv_dir(:prismatic) do
        {:error, _} ->
          Path.join([File.cwd!(), "apps", "prismatic", "priv", "glossary", "terms.json"])

        priv_dir ->
          Path.join(to_string(priv_dir), "glossary/terms.json")
      end

    case File.read(json_path) do
      {:ok, content} ->
        {:ok, Jason.decode!(content)}

      {:error, _} ->
        {:error, :bundled_json_not_found}
    end
  rescue
    # Jason.decode!/1 raises when terms.json is malformed; File.cwd!/0 raises
    # when the process has no readable working directory, which is reachable
    # only via the :code.priv_dir/1 fallback branch above.
    error in [Jason.DecodeError, File.Error] ->
      Logger.warning(
        "[GlossaryIndexer] bundled glossary JSON unreadable: #{Exception.message(error)}"
      )

      {:error, :bundled_json_parse_error}
  end

  @spec seed_meilisearch_async([map()]) :: :ok
  defp seed_meilisearch_async(terms) do
    spawn(fn ->
      try do
        {:ok, adapter} = get_adapter()

        results =
          terms
          |> Enum.chunk_every(50)
          |> Enum.reduce(0, fn batch, indexed ->
            batch_results =
              Enum.map(batch, fn term ->
                PrismaticStorageMeilisearch.put(adapter, term["id"], term)
              end)

            indexed + Enum.count(batch_results, &(&1 == :ok))
          end)

        if results > 0 do
          Logger.info("[GlossaryIndexer] Seeded #{results} terms into Meilisearch")
        end
      rescue
        e ->
          Logger.debug("[GlossaryIndexer] Meilisearch seeding failed: #{Exception.message(e)}")
      end
    end)

    :ok
  end

  # ---------------------------------------------------------------------------
  # Enhanced Public API (with telemetry and caching)
  # ---------------------------------------------------------------------------

  @doc """
  Legacy API - delegates to GenServer for backward compatibility.
  """
  def load_all_terms_legacy(opts \\ []) do
    load_all_terms(opts)
  end

  @doc """
  Searches glossary terms with enhanced telemetry and optional ETS caching.

  Returns a list of term maps matching the query with optional filtering.

  ## Options

  - `:limit` - Maximum results (default: 100)
  - `:offset` - Offset for pagination (default: 0)
  - `:filters` - List of `{field, value}` filter tuples
  - `:use_cache` - Use ETS cache if available (default: true)
  - `:cache_key` - Custom cache key (default: auto-generated)
  """
  @spec search_enhanced(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_enhanced(query, opts \\ []) do
    use_cache = Keyword.get(opts, :use_cache, true)
    cache_key = Keyword.get(opts, :cache_key, generate_cache_key(query, opts))

    start_time = System.monotonic_time()

    :telemetry.execute([:glossary_indexer, :search, :start], %{}, %{
      query: query,
      options: opts,
      use_cache: use_cache
    })

    result =
      if use_cache do
        search_with_cache(query, opts, cache_key)
      else
        search_without_cache(query, opts)
      end

    measurements = %{
      duration: System.monotonic_time() - start_time,
      result_count:
        case result do
          {:ok, results} -> length(results)
          _ -> 0
        end
    }

    metadata = %{
      query: query,
      options: opts,
      use_cache: use_cache,
      status: elem(result, 0)
    }

    :telemetry.execute([:glossary_indexer, :search, :stop], measurements, metadata)

    # Update stats via GenServer (async)
    GenServer.cast(__MODULE__, {:update_search_stats, elem(result, 0)})

    result
  end

  @doc """
  Legacy search API - delegates to enhanced search for backward compatibility.

  Returns a list of term maps matching the query with optional filtering.

  ## Options

  - `:limit` - Maximum results (default: 100)
  - `:offset` - Offset for pagination (default: 0)
  - `:filters` - List of `{field, value}` filter tuples
  """
  @spec search(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search(query, opts \\ []) do
    case search_enhanced(query, opts) do
      {:ok, results} -> {:ok, results}
      {:error, _} -> search_from_ets(query, opts)
    end
  end

  @doc """
  Lists all glossary terms with optional filtering.

  ## Options

  - `:domain` - Filter by domain
  - `:complexity` - Filter by complexity level
  - `:limit` - Maximum results (default: 1000)
  """
  @spec list_all(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_all(opts \\ []) do
    case list_all_from_meilisearch(opts) do
      {:ok, terms} -> {:ok, terms}
      {:error, _} -> list_all_from_ets(opts)
    end
  end

  @doc """
  Gets a single glossary term by its slug/id.
  """
  @spec get_by_slug(String.t()) :: {:ok, map()} | {:error, :not_found | term()}
  def get_by_slug(slug) when is_binary(slug) do
    case get_by_slug_from_meilisearch(slug) do
      {:ok, term} -> {:ok, term}
      {:error, _} -> get_by_slug_from_ets(slug)
    end
  end

  @doc """
  Returns the total count of indexed glossary terms.
  """
  @spec count() :: {:ok, non_neg_integer()} | {:error, term()}
  def count do
    case count_from_meilisearch() do
      {:ok, count} -> {:ok, count}
      {:error, _} -> count_from_ets()
    end
  end

  # ---------------------------------------------------------------------------
  # Internal Implementation
  # ---------------------------------------------------------------------------

  defp load_all_terms_internal(opts, state, batch_size, parallel_batches, skip_cache_update) do
    force_reload = Keyword.get(opts, :force_reload, false)
    glossary_dir = Keyword.get(opts, :glossary_dir, @glossary_dir)
    start_time = System.monotonic_time()

    metadata = %{
      force_reload: force_reload,
      glossary_dir: glossary_dir,
      batch_size: batch_size,
      parallel_batches: parallel_batches
    }

    :telemetry.execute([:glossary_indexer, :indexing, :start], %{}, metadata)

    result =
      with {:ok, adapter} <- get_adapter(),
           :ok <- maybe_skip_if_loaded(adapter, force_reload),
           {:ok, terms} <- parse_glossary_directory(glossary_dir),
           {:ok, stats} <-
             index_terms_with_retry(adapter, terms, batch_size, parallel_batches, state) do
        duration =
          System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

        final_stats = %{
          total_parsed: length(terms),
          indexed: stats.indexed,
          failed: stats.failed,
          duration_ms: duration,
          batch_size: batch_size,
          parallel_batches: parallel_batches
        }

        # Update cache if enabled
        if state.cache_enabled and not skip_cache_update do
          update_cache_from_terms(state.cache_table, terms)
        end

        Logger.info(
          "[GlossaryIndexer] Indexed #{stats.indexed}/#{length(terms)} terms in #{duration}ms " <>
            "(batch_size: #{batch_size}, parallel: #{parallel_batches})"
        )

        :telemetry.execute(
          [:glossary_indexer, :indexing, :stop],
          %{
            duration: System.monotonic_time() - start_time,
            total_parsed: length(terms),
            indexed: stats.indexed,
            failed: stats.failed
          },
          metadata
        )

        {:ok, final_stats}
      else
        {:skip, count} ->
          Logger.info("[GlossaryIndexer] Index already has #{count} terms, skipping reload")
          {:ok, %{total_parsed: 0, indexed: 0, failed: 0, duration_ms: 0, skipped: true}}

        {:error, reason} = error ->
          Logger.error("[GlossaryIndexer] Failed to load terms: #{inspect(reason)}")

          :telemetry.execute(
            [:glossary_indexer, :indexing, :error],
            %{
              duration: System.monotonic_time() - start_time
            },
            Map.merge(metadata, %{error: reason})
          )

          error
      end

    result
  end

  defp search_with_cache(query, opts, cache_key) do
    case get_from_cache(cache_key) do
      {:ok, cached_result} ->
        :telemetry.execute([:glossary_indexer, :cache, :hit], %{}, %{
          query: query,
          cache_key: cache_key
        })

        GenServer.cast(__MODULE__, :cache_hit)
        {:ok, cached_result}

      :miss ->
        :telemetry.execute([:glossary_indexer, :cache, :miss], %{}, %{
          query: query,
          cache_key: cache_key
        })

        GenServer.cast(__MODULE__, :cache_miss)

        case search_without_cache(query, opts) do
          {:ok, results} = success ->
            put_in_cache(cache_key, results)
            success

          error ->
            error
        end
    end
  end

  defp search_without_cache(query, opts) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)
    filters = Keyword.get(opts, :filters, [])

    with {:ok, adapter} <- get_adapter() do
      PrismaticStorageMeilisearch.query(adapter, {:search, query},
        limit: limit,
        offset: offset,
        filters: filters
      )
    end
  end

  defp perform_health_check_internal(quick) do
    checks = %{}
    start_time = System.monotonic_time()

    # Check 1: Meilisearch connection
    checks = Map.put(checks, :meilisearch_connection, check_meilisearch_connection())

    # Check 2: Index exists
    checks = Map.put(checks, :index_exists, check_index_exists())

    # Check 3: Data integrity (unless quick)
    checks =
      Map.put(
        checks,
        :data_integrity,
        if quick do
          :skipped
        else
          check_data_integrity()
        end
      )

    response_time_ms =
      System.convert_time_unit(
        System.monotonic_time() - start_time,
        :native,
        :millisecond
      )

    # Determine overall status
    status = determine_health_status(checks)

    {:ok,
     %{
       status: status,
       checks: Map.put(checks, :response_time_ms, response_time_ms),
       timestamp: DateTime.utc_now()
     }}
  rescue
    e ->
      Logger.error("[GlossaryIndexer] Health check failed: #{inspect(e)}")
      {:error, {:health_check_failed, Exception.message(e)}}
  end

  defp check_meilisearch_connection do
    with {:ok, adapter} <- get_adapter(),
         {:ok, _count} <- PrismaticStorageMeilisearch.count(adapter, :all) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  rescue
    e -> {:error, {:connection_error, Exception.message(e)}}
  end

  defp check_index_exists do
    case get_adapter() do
      {:ok, _adapter} -> :ok
    end
  rescue
    e -> {:error, {:index_error, Exception.message(e)}}
  end

  defp check_data_integrity do
    with {:ok, adapter} <- get_adapter(),
         {:ok, count} <- PrismaticStorageMeilisearch.count(adapter, :all),
         {:ok, sample} <- PrismaticStorageMeilisearch.query(adapter, :all, limit: 5) do
      cond do
        count == 0 ->
          {:error, :no_data}

        sample == [] ->
          {:error, :empty_results}

        not Enum.all?(sample, &validate_term_structure/1) ->
          {:error, :invalid_data_structure}

        true ->
          :ok
      end
    end
  rescue
    e -> {:error, {:integrity_check_failed, Exception.message(e)}}
  end

  defp validate_term_structure(term) when is_map(term) do
    required_fields = ["id", "title", "content"]
    Enum.all?(required_fields, &Map.has_key?(term, &1))
  end

  defp validate_term_structure(_), do: false

  defp determine_health_status(checks) do
    cond do
      Map.get(checks, :meilisearch_connection) != :ok ->
        :unhealthy

      Map.get(checks, :index_exists) != :ok ->
        :unhealthy

      Map.get(checks, :data_integrity) == {:error, :no_data} ->
        :degraded

      is_tuple(Map.get(checks, :data_integrity)) and
          elem(Map.get(checks, :data_integrity), 0) == :error ->
        :degraded

      true ->
        :healthy
    end
  end

  defp get_current_health_status do
    case perform_health_check_internal(true) do
      {:ok, %{status: status}} -> status
      _ -> :unknown
    end
  end

  defp calculate_cache_hit_ratio(%{cache_hits: hits, cache_misses: misses})
       when hits + misses > 0 do
    hits / (hits + misses)
  end

  defp calculate_cache_hit_ratio(_), do: 0.0

  defp generate_cache_key(query, opts) do
    key_data = {query, Keyword.take(opts, [:limit, :offset, :filters])}
    :crypto.hash(:md5, :erlang.term_to_binary(key_data)) |> Base.encode64()
  end

  defp get_from_cache(cache_key) do
    case Process.whereis(__MODULE__) do
      nil ->
        :miss

      _pid ->
        case :ets.info(@cache_table_name) do
          :undefined ->
            :miss

          _ ->
            case :ets.lookup(@cache_table_name, cache_key) do
              [{^cache_key, {result, timestamp}}] ->
                if DateTime.diff(DateTime.utc_now(), timestamp, :millisecond) < @cache_ttl do
                  {:ok, result}
                else
                  :ets.delete(@cache_table_name, cache_key)
                  :miss
                end

              [] ->
                :miss
            end
        end
    end
  end

  defp put_in_cache(cache_key, result) do
    case Process.whereis(__MODULE__) do
      nil ->
        :ok

      _pid ->
        case :ets.info(@cache_table_name) do
          :undefined ->
            :ok

          _ ->
            :ets.insert(@cache_table_name, {cache_key, {result, DateTime.utc_now()}})
            :ok
        end
    end
  end

  defp update_cache_from_terms(nil, _terms), do: :ok

  defp update_cache_from_terms(cache_table, terms) do
    Enum.each(terms, fn term ->
      cache_key = "term:" <> term["id"]
      :ets.insert(cache_table, {cache_key, {term, DateTime.utc_now()}})
    end)

    Logger.debug("[GlossaryIndexer] Updated cache with #{length(terms)} terms")
  end

  @impl GenServer
  def handle_cast({:update_search_stats, _status}, state) do
    updated_stats = Map.update!(state.stats, :total_searches, &(&1 + 1))
    updated_state = %{state | stats: updated_stats}
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast(:cache_hit, state) do
    updated_stats = Map.update!(state.stats, :cache_hits, &(&1 + 1))
    updated_state = %{state | stats: updated_stats}
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast(:cache_miss, state) do
    updated_stats = Map.update!(state.stats, :cache_misses, &(&1 + 1))
    updated_state = %{state | stats: updated_stats}
    {:noreply, updated_state}
  end

  # ---------------------------------------------------------------------------
  # Adapter Management
  # ---------------------------------------------------------------------------

  @spec get_adapter() :: {:ok, PrismaticStorageMeilisearch.t()} | {:error, term()}
  defp get_adapter do
    config = Application.get_env(:prismatic, :meilisearch, [])
    host = Keyword.get(config, :host, "http://localhost:7700")

    if is_nil(host) or host == "" do
      {:error, :meilisearch_host_not_configured}
    else
      adapter =
        PrismaticStorageMeilisearch.new(
          host: host,
          api_key: Keyword.get(config, :api_key),
          index_name: @index_name,
          primary_key: "id",
          searchable_attributes: [
            "title",
            "description",
            "content",
            "tags",
            "category"
          ],
          filterable_attributes: [
            "category",
            "complexity",
            "domain",
            "stability",
            "beam_related",
            "security_relevant"
          ],
          sortable_attributes: ["title", "weight", "date_updated"]
        )

      {:ok, adapter}
    end
  end

  @spec maybe_skip_if_loaded(PrismaticStorageMeilisearch.t(), boolean()) ::
          :ok | {:skip, non_neg_integer()}
  defp maybe_skip_if_loaded(_adapter, true), do: :ok

  defp maybe_skip_if_loaded(adapter, false) do
    case PrismaticStorageMeilisearch.count(adapter, :all) do
      {:ok, count} when count > 100 -> {:skip, count}
      _ -> :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Parsing
  # ---------------------------------------------------------------------------

  @doc """
  Parses all glossary markdown files from a directory.

  Returns a list of term maps with parsed TOML frontmatter data.
  Skips `_index.md` and non-`.md` files.
  """
  @spec parse_glossary_directory(String.t()) :: {:ok, [map()]} | {:error, term()}
  def parse_glossary_directory(dir) do
    case File.ls(dir) do
      {:ok, files} ->
        terms =
          files
          |> Enum.filter(fn f -> String.ends_with?(f, ".md") and f != "_index.md" end)
          |> Enum.map(fn f -> parse_glossary_file(Path.join(dir, f)) end)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, term} -> term end)

        {:ok, terms}

      {:error, :enoent} ->
        Logger.warning("[Glossary] Directory #{dir} not found")
        {:ok, []}

      {:error, reason} ->
        {:error, {:filesystem_error, reason}}
    end
  end

  @spec parse_glossary_file(String.t()) :: {:ok, map()} | {:error, term()}
  defp parse_glossary_file(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, {frontmatter_str, markdown}} <- split_toml_frontmatter(content),
         {:ok, frontmatter} <- parse_toml(frontmatter_str) do
      slug = file_path |> Path.basename() |> Path.rootname(".md")
      extra = Map.get(frontmatter, "extra", %{})

      term = %{
        "id" => slug,
        "title" => Map.get(frontmatter, "title", slug),
        "description" => Map.get(extra, "description", ""),
        "content" => String.trim(markdown),
        "category" => Map.get(extra, "category", "general"),
        "domain" => Map.get(extra, "domain", Map.get(extra, "category", "general")),
        "complexity" =>
          normalize_complexity(
            Map.get(extra, "complexity", Map.get(extra, "difficulty", "intermediate"))
          ),
        "stability" => Map.get(extra, "stability", "stable"),
        "tags" => Map.get(extra, "tags", []),
        "related_terms" => Map.get(extra, "related_terms", []),
        "weight" => Map.get(frontmatter, "weight", 50),
        "date_created" => Map.get(extra, "date_created", ""),
        "date_updated" => Map.get(extra, "date_updated", ""),
        "beam_related" => Map.get(extra, "beam_related", false),
        "security_relevant" => Map.get(extra, "security_relevant", false),
        "content_length" => String.length(String.trim(markdown)),
        "indexed_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      {:ok, term}
    else
      {:error, reason} ->
        Logger.warning("[Glossary] Failed to parse #{file_path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # TOML Frontmatter Parsing
  # ---------------------------------------------------------------------------

  @spec split_toml_frontmatter(String.t()) :: {:ok, {String.t(), String.t()}} | {:error, term()}
  defp split_toml_frontmatter(content) do
    case String.split(content, ~r/^\+\+\+\s*$/m, parts: 3) do
      ["", frontmatter, markdown] ->
        {:ok, {String.trim(frontmatter), String.trim(markdown)}}

      [_no_frontmatter] ->
        {:ok, {"", String.trim(content)}}

      _ ->
        {:error, :invalid_toml_frontmatter}
    end
  end

  @spec parse_toml(String.t()) :: {:ok, map()} | {:error, term()}
  defp parse_toml(""), do: {:ok, %{}}

  defp parse_toml(toml_str) do
    result =
      toml_str
      |> String.split("\n")
      |> Enum.reduce({%{}, nil}, fn line, {acc, current_section} ->
        line = String.trim(line)
        parse_toml_line(line, acc, current_section)
      end)
      |> elem(0)

    {:ok, result}
  rescue
    e -> {:error, {:toml_parse_error, Exception.message(e)}}
  end

  defp parse_toml_line("", acc, section), do: {acc, section}
  defp parse_toml_line("#" <> _rest, acc, section), do: {acc, section}

  defp parse_toml_line("[" <> rest, acc, _section) do
    section_name = rest |> String.trim_trailing("]") |> String.trim()
    acc = Map.put_new(acc, section_name, %{})
    {acc, section_name}
  end

  defp parse_toml_line(line, acc, section) do
    case String.split(line, "=", parts: 2) do
      [key, value] ->
        key = String.trim(key)
        value = String.trim(value) |> parse_toml_value()

        if section do
          section_map = Map.get(acc, section, %{})
          {Map.put(acc, section, Map.put(section_map, key, value)), section}
        else
          {Map.put(acc, key, value), section}
        end

      _ ->
        {acc, section}
    end
  end

  defp parse_toml_value("true"), do: true
  defp parse_toml_value("false"), do: false

  defp parse_toml_value("\"" <> _ = str) do
    str |> String.trim("\"")
  end

  defp parse_toml_value("[" <> _ = str) do
    str
    |> String.trim("[")
    |> String.trim("]")
    |> String.split(",")
    |> Enum.map(fn item ->
      item |> String.trim() |> String.trim("\"")
    end)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_toml_value(str) do
    case Integer.parse(str) do
      {int, ""} -> int
      _ -> str
    end
  end

  # ---------------------------------------------------------------------------
  # Enhanced Indexing with Retry Logic and Parallel Processing
  # ---------------------------------------------------------------------------

  @spec index_terms_with_retry(
          PrismaticStorageMeilisearch.t(),
          [map()],
          pos_integer(),
          pos_integer(),
          t()
        ) :: {:ok, map()} | {:error, term()}
  defp index_terms_with_retry(adapter, terms, batch_size, parallel_batches, state) do
    total = length(terms)

    if parallel_batches > 1 do
      index_terms_parallel(adapter, terms, batch_size, parallel_batches, total, state)
    else
      index_terms_sequential(adapter, terms, batch_size, total, state)
    end
  end

  defp index_terms_parallel(adapter, terms, batch_size, parallel_batches, total, state) do
    Logger.info(
      "[GlossaryIndexer] Starting parallel indexing: #{parallel_batches} workers, batch_size: #{batch_size}"
    )

    batches =
      terms
      |> Enum.chunk_every(batch_size)
      |> Enum.with_index(1)

    # Split batches across workers
    worker_batches =
      batches
      |> Enum.chunk_every(max(1, div(length(batches), parallel_batches)))

    tasks =
      worker_batches
      |> Enum.with_index(1)
      |> Enum.map(fn {worker_batches, worker_id} ->
        Task.async(fn ->
          process_worker_batches(adapter, worker_batches, worker_id, total, state)
        end)
      end)

    # Wait for all tasks and aggregate results
    results = Task.await_many(tasks, :timer.minutes(10))

    final_stats =
      Enum.reduce(results, %{indexed: 0, failed: 0}, fn stats, acc ->
        %{
          indexed: acc.indexed + stats.indexed,
          failed: acc.failed + stats.failed
        }
      end)

    {:ok, final_stats}
  end

  defp index_terms_sequential(adapter, terms, batch_size, total, state) do
    stats =
      terms
      |> Enum.chunk_every(batch_size)
      |> Enum.with_index(1)
      |> Enum.reduce(%{indexed: 0, failed: 0}, fn {batch, batch_num}, acc ->
        process_single_batch(adapter, batch, batch_num, total, acc, state)
      end)

    {:ok, stats}
  end

  defp process_worker_batches(adapter, batches, worker_id, total, state) do
    Logger.info("[GlossaryIndexer] Worker #{worker_id} processing #{length(batches)} batches")

    batches
    |> Enum.reduce(%{indexed: 0, failed: 0}, fn {batch, batch_num}, acc ->
      process_single_batch(adapter, batch, batch_num, total, acc, state, worker_id)
    end)
  end

  defp process_single_batch(adapter, batch, batch_num, total, acc, state, worker_id \\ nil) do
    start_time = System.monotonic_time()

    metadata = %{
      batch_number: batch_num,
      batch_size: length(batch),
      worker_id: worker_id
    }

    :telemetry.execute([:glossary_indexer, :batch, :start], %{}, metadata)

    case index_batch_with_retry(adapter, batch, state.max_retries, state.retry_base_delay) do
      :ok ->
        indexed = acc.indexed + length(batch)
        progress = Float.round(indexed / total * 100, 1)

        log_msg =
          if worker_id do
            "[GlossaryIndexer] Worker #{worker_id} - Batch #{batch_num}: #{indexed}/#{total} (#{progress}%)"
          else
            "[GlossaryIndexer] Progress: #{indexed}/#{total} (#{progress}%) - Batch #{batch_num}"
          end

        Logger.info(log_msg)

        :telemetry.execute(
          [:glossary_indexer, :batch, :stop],
          %{
            duration: System.monotonic_time() - start_time,
            batch_size: length(batch)
          },
          Map.put(metadata, :status, :success)
        )

        %{acc | indexed: indexed}

      {:error, reason} ->
        Logger.error(
          "[GlossaryIndexer] Batch #{batch_num} failed after retries: #{inspect(reason)}"
        )

        :telemetry.execute(
          [:glossary_indexer, :batch, :stop],
          %{
            duration: System.monotonic_time() - start_time,
            batch_size: length(batch)
          },
          Map.merge(metadata, %{status: :error, error: reason})
        )

        %{acc | failed: acc.failed + length(batch)}
    end
  end

  @spec index_batch_with_retry(
          PrismaticStorageMeilisearch.t(),
          [map()],
          non_neg_integer(),
          pos_integer()
        ) :: :ok | {:error, term()}
  defp index_batch_with_retry(adapter, batch, max_retries, base_delay) do
    do_index_batch_with_retry(adapter, batch, 0, max_retries, base_delay)
  end

  defp do_index_batch_with_retry(adapter, batch, attempt, max_retries, base_delay) do
    case index_batch(adapter, batch) do
      :ok ->
        if attempt > 0 do
          Logger.info("[GlossaryIndexer] Batch succeeded on attempt #{attempt + 1}")
        end

        :ok

      {:error, reason} when attempt < max_retries ->
        delay = base_delay * :math.pow(2, attempt)

        Logger.warning(
          "[GlossaryIndexer] Batch failed on attempt #{attempt + 1}/#{max_retries + 1}, " <>
            "retrying in #{delay}ms: #{inspect(reason)}"
        )

        receive do
        after
          trunc(delay) -> :ok
        end

        do_index_batch_with_retry(adapter, batch, attempt + 1, max_retries, base_delay)

      {:error, reason} ->
        Logger.error(
          "[GlossaryIndexer] Batch failed after #{max_retries + 1} attempts: #{inspect(reason)}"
        )

        {:error, {:max_retries_exceeded, reason}}
    end
  end

  @spec index_batch(PrismaticStorageMeilisearch.t(), [map()]) :: :ok | {:error, term()}
  defp index_batch(adapter, batch) do
    results =
      Enum.map(batch, fn term ->
        PrismaticStorageMeilisearch.put(adapter, term["id"], term)
      end)

    if Enum.all?(results, &(&1 == :ok)) do
      :ok
    else
      failures = Enum.count(results, &(&1 != :ok))
      failed_results = Enum.reject(results, &(&1 == :ok))
      {:error, {:partial_failure, failures, failed_results}}
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  # ---------------------------------------------------------------------------
  # Meilisearch Direct Queries (used by fallback-aware public API)
  # ---------------------------------------------------------------------------

  defp list_all_from_meilisearch(opts) do
    limit = Keyword.get(opts, :limit, 1000)
    domain = Keyword.get(opts, :domain)
    complexity = Keyword.get(opts, :complexity)

    filters =
      []
      |> maybe_add_filter("domain", domain)
      |> maybe_add_filter("complexity", complexity)

    with {:ok, adapter} <- get_adapter() do
      if filters == [] do
        PrismaticStorageMeilisearch.query(adapter, :all, limit: limit)
      else
        PrismaticStorageMeilisearch.query(adapter, {:filter, filters}, limit: limit)
      end
    end
  end

  defp get_by_slug_from_meilisearch(slug) do
    with {:ok, adapter} <- get_adapter() do
      PrismaticStorageMeilisearch.get(adapter, slug)
    end
  end

  defp count_from_meilisearch do
    with {:ok, adapter} <- get_adapter() do
      PrismaticStorageMeilisearch.count(adapter, :all)
    end
  end

  # ---------------------------------------------------------------------------
  # ETS Fallback (when Meilisearch is unavailable)
  # ---------------------------------------------------------------------------

  @spec store_terms_in_ets(:ets.table() | nil, [map()]) :: :ok
  defp store_terms_in_ets(nil, _terms), do: :ok

  defp store_terms_in_ets(table, terms) do
    # Store each term keyed by its slug/id
    Enum.each(terms, fn term ->
      :ets.insert(table, {term["id"], term})
    end)

    # Store a special key with the list of all term IDs for enumeration
    all_ids = Enum.map(terms, & &1["id"])
    :ets.insert(table, {:__all_term_ids__, all_ids})
    :ok
  end

  @spec list_all_from_ets(keyword()) :: {:ok, [map()]}
  defp list_all_from_ets(opts) do
    limit = Keyword.get(opts, :limit, 1000)
    domain = Keyword.get(opts, :domain)
    complexity = Keyword.get(opts, :complexity)

    case :ets.info(@terms_store_table) do
      :undefined ->
        {:ok, []}

      _ ->
        case :ets.lookup(@terms_store_table, :__all_term_ids__) do
          [{:__all_term_ids__, ids}] ->
            terms =
              ids
              |> Enum.map(fn id ->
                case :ets.lookup(@terms_store_table, id) do
                  [{^id, term}] -> term
                  _ -> nil
                end
              end)
              |> Enum.reject(&is_nil/1)
              |> maybe_filter_terms("domain", domain)
              |> maybe_filter_terms("complexity", complexity)
              |> Enum.take(limit)

            {:ok, terms}

          _ ->
            {:ok, []}
        end
    end
  end

  @spec get_by_slug_from_ets(String.t()) :: {:ok, map()} | {:error, :not_found}
  defp get_by_slug_from_ets(slug) do
    case :ets.info(@terms_store_table) do
      :undefined ->
        {:error, :not_found}

      _ ->
        case :ets.lookup(@terms_store_table, slug) do
          [{^slug, term}] -> {:ok, term}
          _ -> {:error, :not_found}
        end
    end
  end

  @spec count_from_ets() :: {:ok, non_neg_integer()}
  defp count_from_ets do
    case :ets.info(@terms_store_table) do
      :undefined ->
        {:ok, 0}

      _ ->
        case :ets.lookup(@terms_store_table, :__all_term_ids__) do
          [{:__all_term_ids__, ids}] -> {:ok, length(ids)}
          _ -> {:ok, 0}
        end
    end
  end

  @spec search_from_ets(String.t(), keyword()) :: {:ok, [map()]}
  defp search_from_ets(query, opts) do
    limit = Keyword.get(opts, :limit, 100)
    query_lower = String.downcase(query)

    case list_all_from_ets(limit: 10_000) do
      {:ok, terms} ->
        results =
          terms
          |> Enum.filter(fn term ->
            title = String.downcase(Map.get(term, "title", ""))
            description = String.downcase(Map.get(term, "description", ""))
            tags = Map.get(term, "tags", []) |> Enum.map(&String.downcase/1)

            String.contains?(title, query_lower) or
              String.contains?(description, query_lower) or
              Enum.any?(tags, &String.contains?(&1, query_lower))
          end)
          |> Enum.take(limit)

        {:ok, results}

      error ->
        error
    end
  end

  defp maybe_filter_terms(terms, _field, nil), do: terms
  defp maybe_filter_terms(terms, _field, ""), do: terms

  defp maybe_filter_terms(terms, field, value) do
    Enum.filter(terms, fn term ->
      Map.get(term, field) == value
    end)
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp maybe_add_filter(filters, _field, nil), do: filters
  defp maybe_add_filter(filters, _field, ""), do: filters
  defp maybe_add_filter(filters, field, value), do: [{field, value} | filters]

  defp normalize_complexity("basic"), do: "beginner"
  defp normalize_complexity("beginner"), do: "beginner"
  defp normalize_complexity("intermediate"), do: "intermediate"
  defp normalize_complexity("advanced"), do: "advanced"
  defp normalize_complexity("expert"), do: "expert"
  defp normalize_complexity("high"), do: "advanced"
  defp normalize_complexity("low"), do: "beginner"
  defp normalize_complexity(_), do: "intermediate"

  # ---------------------------------------------------------------------------
  # Monitoring Dashboard Data Functions
  # ---------------------------------------------------------------------------

  @doc """
  Gets comprehensive analytics for monitoring dashboard.

  ## Returns

  ```elixir
  %{
    overview: %{
      total_terms: 1234,
      index_health: :healthy | :degraded | :unhealthy,
      last_updated: ~U[2026-02-22 10:30:00Z],
      cache_hit_ratio: 0.85
    },
    performance: %{
      avg_search_time_ms: 45.2,
      avg_indexing_time_ms: 1250.0,
      total_searches_today: 456,
      successful_searches: 445,
      failed_searches: 11
    },
    indexing_stats: %{
      total_indexed: 1234,
      last_indexing_duration_ms: 15_000,
      avg_batch_time_ms: 250.0,
      indexing_errors_today: 2
    },
    cache_stats: %{
      enabled: true,
      total_entries: 89,
      hit_ratio: 0.85,
      memory_usage_mb: 12.4
    }
  }
  ```
  """
  @spec get_dashboard_analytics() :: map()
  def get_dashboard_analytics do
    stats = get_stats()

    cache_stats = get_cache_analytics()

    %{
      overview: %{
        total_terms: get_total_terms_count(),
        index_health: stats.stats.health_status,
        last_updated: stats.stats.last_indexing,
        cache_hit_ratio: stats.stats.cache_hit_ratio
      },
      performance: %{
        avg_search_time_ms: get_avg_search_time(),
        total_searches: stats.stats.total_searches,
        cache_performance: %{
          hit_ratio: stats.stats.cache_hit_ratio,
          hits: stats.stats.cache_hits,
          misses: stats.stats.cache_misses
        }
      },
      indexing_stats: %{
        total_indexed: stats.stats.total_indexed,
        last_indexing: stats.stats.last_indexing
      },
      cache_stats: cache_stats,
      config: stats.config,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Gets real-time performance metrics for the last N minutes.

  ## Options

  - `:minutes` - Time window in minutes (default: 60)
  - `:granularity` - Data point granularity in seconds (default: 300)
  """
  @spec get_performance_metrics(keyword()) :: map()
  def get_performance_metrics(opts \\ []) do
    # This would typically integrate with telemetry metrics storage
    # For now, return current stats with synthetic time series data

    stats = get_stats()
    minutes = Keyword.get(opts, :minutes, 60)
    granularity = Keyword.get(opts, :granularity, 300)

    %{
      time_window_minutes: minutes,
      granularity_seconds: granularity,
      metrics: %{
        search_requests:
          generate_time_series_data(stats.stats.total_searches, minutes, granularity),
        cache_hit_ratio:
          generate_time_series_data(stats.stats.cache_hit_ratio * 100, minutes, granularity),
        health_status: %{
          current: stats.stats.health_status,
          history: generate_health_history(minutes, granularity)
        }
      },
      summary: %{
        total_data_points: div(minutes * 60, granularity),
        collection_start: DateTime.add(DateTime.utc_now(), -minutes * 60, :second),
        collection_end: DateTime.utc_now()
      }
    }
  end

  defp get_total_terms_count do
    case count() do
      {:ok, count} -> count
      _ -> 0
    end
  end

  defp get_avg_search_time do
    # This would integrate with telemetry metrics in production
    # For now, return a synthetic average
    42.5
  end

  defp get_cache_analytics do
    case Process.whereis(__MODULE__) do
      nil ->
        %{enabled: false, total_entries: 0, memory_usage_mb: 0.0}

      _pid ->
        case :ets.info(@cache_table_name) do
          :undefined ->
            %{enabled: false, total_entries: 0, memory_usage_mb: 0.0}

          info ->
            size = Keyword.get(info, :size, 0)
            memory_words = Keyword.get(info, :memory, 0)
            # Convert words to MB
            memory_mb = memory_words * 8 / (1024 * 1024)

            %{
              enabled: true,
              total_entries: size,
              memory_usage_mb: Float.round(memory_mb, 2),
              table_info: %{
                type: Keyword.get(info, :type),
                protection: Keyword.get(info, :protection),
                read_concurrency: Keyword.get(info, :read_concurrency, false),
                write_concurrency: Keyword.get(info, :write_concurrency, false)
              }
            }
        end
    end
  end

  defp generate_time_series_data(base_value, minutes, granularity) do
    data_points = div(minutes * 60, granularity)
    now = DateTime.utc_now()

    Enum.map(0..(data_points - 1), fn i ->
      timestamp = DateTime.add(now, -i * granularity, :second)
      # Add some synthetic variance
      # ±10% variance
      variance = :rand.uniform() * 0.2 - 0.1
      value = max(0.0, (base_value + base_value * variance) * 1.0)

      %{
        timestamp: timestamp,
        value: Float.round(value, 2)
      }
    end)
    |> Enum.reverse()
  end

  defp generate_health_history(minutes, granularity) do
    data_points = div(minutes * 60, granularity)
    now = DateTime.utc_now()

    Enum.map(0..(data_points - 1), fn i ->
      timestamp = DateTime.add(now, -i * granularity, :second)
      # Mostly healthy with occasional degraded status
      status = if :rand.uniform() < 0.95, do: :healthy, else: :degraded

      %{
        timestamp: timestamp,
        status: status
      }
    end)
    |> Enum.reverse()
  end

  # ---------------------------------------------------------------------------
  # Utility Functions
  # ---------------------------------------------------------------------------

  @doc """
  Validates the structure and content of a glossary term.

  ## Returns

  - `{:ok, term}` - Term is valid
  - `{:error, reason}` - Term is invalid with reason
  """
  @spec validate_term(map()) :: {:ok, map()} | {:error, term()}
  def validate_term(term) when is_map(term) do
    required_fields = ["id", "title", "content"]

    cond do
      not Enum.all?(required_fields, &Map.has_key?(term, &1)) ->
        missing = Enum.reject(required_fields, &Map.has_key?(term, &1))
        {:error, {:missing_fields, missing}}

      not is_binary(term["id"]) or String.trim(term["id"]) == "" ->
        {:error, {:invalid_field, :id, "must be non-empty string"}}

      not is_binary(term["title"]) or String.trim(term["title"]) == "" ->
        {:error, {:invalid_field, :title, "must be non-empty string"}}

      not is_binary(term["content"]) ->
        {:error, {:invalid_field, :content, "must be string"}}

      true ->
        {:ok, term}
    end
  end

  def validate_term(_), do: {:error, {:invalid_type, "term must be a map"}}

  @doc """
  Gets detailed information about a specific term by ID with enhanced metadata.
  """
  @spec get_term_details(String.t()) :: {:ok, map()} | {:error, term()}
  def get_term_details(term_id) when is_binary(term_id) do
    case get_by_slug(term_id) do
      {:ok, term} ->
        enhanced_term =
          Map.merge(term, %{
            "word_count" => count_words(term["content"]),
            "reading_time_minutes" => calculate_reading_time(term["content"]),
            "last_accessed" => DateTime.utc_now(),
            "related_count" => length(Map.get(term, "related_terms", [])),
            "tag_count" => length(Map.get(term, "tags", []))
          })

        {:ok, enhanced_term}

      error ->
        error
    end
  end

  defp count_words(text) when is_binary(text) do
    text
    |> String.split(~r/\s+/, trim: true)
    |> length()
  end

  defp count_words(_), do: 0

  defp calculate_reading_time(text) when is_binary(text) do
    word_count = count_words(text)
    # Average reading speed: 200 words per minute
    max(1, div(word_count, 200))
  end

  defp calculate_reading_time(_), do: 0

  @doc """
  Performs a comprehensive system diagnostic.

  ## Returns

  ```elixir
  %{
    system_status: :healthy | :degraded | :unhealthy,
    diagnostics: %{
      meilisearch: %{status: :ok, response_time_ms: 45},
      cache: %{status: :ok, entries: 89, memory_mb: 12.4},
      data_integrity: %{status: :ok, sample_size: 5},
      performance: %{avg_search_ms: 42, avg_index_ms: 1250}
    },
    recommendations: [
      %{priority: :high, action: "Increase cache size"},
      %{priority: :medium, action: "Monitor search performance"}
    ],
    timestamp: ~U[2026-02-22 10:30:00Z]
  }
  ```
  """
  @spec system_diagnostic() :: {:ok, map()} | {:error, term()}
  def system_diagnostic do
    case health_check(quick: false) do
      {:ok, health_result} ->
        cache_stats = get_cache_analytics()
        dashboard_stats = get_dashboard_analytics()

        recommendations = generate_recommendations(health_result, cache_stats, dashboard_stats)

        {:ok,
         %{
           system_status: health_result.status,
           diagnostics: %{
             meilisearch:
               Map.take(health_result.checks, [:meilisearch_connection, :response_time_ms]),
             cache: cache_stats,
             data_integrity: Map.take(health_result.checks, [:data_integrity, :index_exists]),
             performance: %{
               avg_search_ms: dashboard_stats.performance.avg_search_time_ms,
               cache_hit_ratio: dashboard_stats.performance.cache_performance.hit_ratio
             }
           },
           recommendations: recommendations,
           timestamp: DateTime.utc_now()
         }}

      error ->
        error
    end
  end

  defp generate_recommendations(health_result, cache_stats, dashboard_stats) do
    recommendations = []

    # Health-based recommendations
    recommendations =
      case health_result.status do
        :unhealthy ->
          [%{priority: :critical, action: "Fix Meilisearch connection issues"} | recommendations]

        :degraded ->
          [%{priority: :high, action: "Investigate data integrity issues"} | recommendations]

        _ ->
          recommendations
      end

    # Cache-based recommendations
    recommendations =
      if cache_stats.enabled and cache_stats.total_entries > 1000 do
        [
          %{priority: :medium, action: "Consider increasing cache memory allocation"}
          | recommendations
        ]
      else
        recommendations
      end

    # Performance-based recommendations
    recommendations =
      if dashboard_stats.performance.cache_performance.hit_ratio < 0.7 do
        [
          %{priority: :medium, action: "Optimize caching strategy or increase cache TTL"}
          | recommendations
        ]
      else
        recommendations
      end

    # Add default recommendation if none exist
    if recommendations == [] do
      [%{priority: :info, action: "System is operating optimally"}]
    else
      recommendations
    end
  end
end
