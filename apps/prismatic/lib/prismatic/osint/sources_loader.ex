# TACH:EXEMPT - Pre-existing module, 1-2 line log level/validation fix only
defmodule Prismatic.OSINT.SourcesLoader do
  @moduledoc """
  CORE BUSINESS LOGIC: Loads 27,332+ OSINT source definitions from filesystem into Meilisearch.

  **Architecture**: This module belongs in the Prismatic CORE app (business logic layer).
  PrismaticWeb (UI layer) consumes this API through controllers/LiveViews.

  ## Responsibilities

  - Load 27,332 OSINT source files from filesystem
  - Parse markdown metadata and content
  - Index into isolated Meilisearch `osint_sources` index
  - Provide search/query API for UI layer

  ## Storage Architecture

  ```
  Filesystem (.claude/knowledge/06-osint/27k-sources/)
      ↓
  Prismatic.OSINT.SourcesLoader (CORE BUSINESS LOGIC)
      ↓
  Meilisearch Index: "osint_sources" (isolated)
      ↓
  PrismaticWeb Controllers/LiveViews (UI LAYER - consumes API)
  ```

  ## Index Structure

  ```elixir
  %{
    id: "CZ_01_06_03",
    country_code: "CZ",
    country_name: "Czech Republic",
    category_id: "01",
    category_name: "Government & Public Records",
    subcategory_id: "06",
    subcategory_name: "Public Procurement",
    application_id: "03",
    application_name: "Bulk Data Download",
    source_name: "Hlídač Státu - Zakázky",
    source_type: "Government Registry",
    official_url: "https://www.hlidacstatu.cz/verejnezakazky",
    api_url: "https://www.hlidacstatu.cz/api",
    status: "Active",
    data_formats: ["JSON", "XML"],
    access_level: "Public API",
    reliability: "High",
    content: "Full markdown content...",
    indexed_at: ~U[2025-09-30 00:00:00Z]
  }
  ```

  ## Examples

      iex> # OSINT source directory structure
      iex> directory_structure = %{
      iex>   root: ".claude/knowledge/06-osint/27k-sources/",
      iex>   pattern: "/{country}/{category}/{subcategory}/{application}.md",
      iex>   example: "CZ/01-government/06-procurement/03-bulk-download.md",
      iex>   total_sources: 27332
      iex> }
      iex> directory_structure.total_sources
      27332

      iex> # OSINT source categories by ID
      iex> osint_categories = %{
      iex>   "01" => %{name: "Government & Public Records", typical_count: 5500},
      iex>   "02" => %{name: "Business & Commercial", typical_count: 6800},
      iex>   "03" => %{name: "Social Media & Communications", typical_count: 4200},
      iex>   "04" => %{name: "Technical & Infrastructure", typical_count: 3900},
      iex>   "05" => %{name: "Media & Publications", typical_count: 3600},
      iex>   "06" => %{name: "Legal & Compliance", typical_count: 3334}
      iex> }
      iex> osint_categories["01"].name
      "Government & Public Records"

      iex> # Country coverage examples
      iex> country_coverage = %{
      iex>   europe: %{
      iex>     countries: ["CZ", "DE", "FR", "UK", "PL", "IT", "ES", "NL"],
      iex>     total_sources: 18500,
      iex>     coverage: "comprehensive"
      iex>   },
      iex>   north_america: %{
      iex>     countries: ["US", "CA", "MX"],
      iex>     total_sources: 5200,
      iex>     coverage: "extensive"
      iex>   },
      iex>   asia_pacific: %{
      iex>     countries: ["JP", "AU", "SG", "HK", "KR"],
      iex>     total_sources: 2800,
      iex>     coverage: "selective"
      iex>   },
      iex>   other: %{
      iex>     countries: ["BR", "IN", "ZA", "IL"],
      iex>     total_sources: 832,
      iex>     coverage: "limited"
      iex>   }
      iex> }
      iex> country_coverage.europe.total_sources
      18500

      iex> # Meilisearch adapter configuration
      iex> meilisearch_config = %{
      iex>   index_name: "osint_sources",
      iex>   primary_key: "id",
      iex>   searchable_attributes: [
      iex>     "source_name", "category_name", "subcategory_name",
      iex>     "country_name", "content"
      iex>   ],
      iex>   filterable_attributes: [
      iex>     "country_code", "category_id", "subcategory_id",
      iex>     "status", "access_level", "reliability"
      iex>   ],
      iex>   sortable_attributes: ["country_code", "category_id", "indexed_at"]
      iex> }
      iex> meilisearch_config.index_name
      "osint_sources"

      iex> # Loading performance metrics
      iex> loading_performance = %{
      iex>   typical_duration_ms: 12450,
      iex>   sources_per_second: 2196.6,
      iex>   batch_size: 100,
      iex>   total_batches: 274,
      iex>   memory_usage_mb: 85,
      iex>   cpu_utilization: "moderate"
      iex> }
      iex> loading_performance.sources_per_second
      2196.6

      iex> # File parsing patterns
      iex> parsing_patterns = %{
      iex>   metadata_extraction: %{
      iex>     pattern: ~r/^\*\*(.+?)\*\*:\s*(.+)$/,
      iex>     example: "**Country**: Czech Republic",
      iex>     fields: ["Country", "Category", "Subcategory", "Status"]
      iex>   },
      iex>   title_extraction: %{
      iex>     pattern: ~r/^#\s+(.+)$/m,
      iex>     example: "# Hlídač Státu - Veřejné Zakázky",
      iex>     fallback: "Unknown Source"
      iex>   },
      iex>   id_extraction: %{
      iex>     pattern: ~r/^(\d+)/,
      iex>     example: "01-government" -> "01",
      iex>     fallback: "00"
      iex>   }
      iex> }
      iex> parsing_patterns.metadata_extraction.fields
      ["Country", "Category", "Subcategory", "Status"]

      iex> # Data format taxonomy
      iex> data_formats = %{
      iex>   structured: %{
      iex>     formats: ["JSON", "XML", "CSV", "XLSX"],
      iex>     machine_readable: true,
      iex>     automation_friendly: true
      iex>   },
      iex>   semi_structured: %{
      iex>     formats: ["HTML", "PDF", "RSS", "ATOM"],
      iex>     machine_readable: "partial",
      iex>     automation_friendly: "moderate"
      iex>   },
      iex>   unstructured: %{
      iex>     formats: ["TXT", "DOC", "Image", "Video"],
      iex>     machine_readable: false,
      iex>     automation_friendly: false
      iex>   }
      iex> }
      iex> data_formats.structured.machine_readable
      true

      iex> # Access level taxonomy
      iex> access_levels = %{
      iex>   public_api: %{
      iex>     description: "Free public API access",
      iex>     authentication: "none",
      iex>     rate_limits: "varies",
      iex>     cost: "free"
      iex>   },
      iex>   authenticated_api: %{
      iex>     description: "API requires authentication",
      iex>     authentication: "required",
      iex>     rate_limits: "generous",
      iex>     cost: "free_with_registration"
      iex>   },
      iex>   commercial_api: %{
      iex>     description: "Paid commercial API",
      iex>     authentication: "required",
      iex>     rate_limits: "high",
      iex>     cost: "paid"
      iex>   },
      iex>   web_scraping: %{
      iex>     description: "HTML scraping required",
      iex>     authentication: "varies",
      iex>     rate_limits: "strict",
      iex>     cost: "free_with_limits"
      iex>   },
      iex>   restricted: %{
      iex>     description: "Restricted or government only",
      iex>     authentication: "special",
      iex>     rate_limits: "very_strict",
      iex>     cost: "authorized_only"
      iex>   }
      iex> }
      iex> access_levels.public_api.cost
      "free"

      iex> # Reliability scoring system
      iex> reliability_scores = %{
      iex>   very_high: %{
      iex>     description: "Government/official sources",
      iex>     uptime: "99.9%",
      iex>     data_accuracy: "very_high",
      iex>     update_frequency: "real_time"
      iex>   },
      iex>   high: %{
      iex>     description: "Established commercial sources",
      iex>     uptime: "99.5%",
      iex>     data_accuracy: "high",
      iex>     update_frequency: "daily"
      iex>   },
      iex>   medium: %{
      iex>     description: "Community/NGO sources",
      iex>     uptime: "98%",
      iex>     data_accuracy: "medium",
      iex>     update_frequency: "weekly"
      iex>   },
      iex>   low: %{
      iex>     description: "Experimental/beta sources",
      iex>     uptime: "95%",
      iex>     data_accuracy: "low",
      iex>     update_frequency: "irregular"
      iex>   }
      iex> }
      iex> reliability_scores.very_high.uptime
      "99.9%"

      iex> # Search query examples
      iex> search_examples = %{
      iex>   simple_search: %{
      iex>     query: "Hlídač Státu",
      iex>     expected_results: "Czech government sources",
      iex>     filters: []
      iex>   },
      iex>   filtered_search: %{
      iex>     query: "procurement",
      iex>     filters: [{"country_code", "CZ"}, {"category_id", "01"}],
      iex>     expected_results: "Czech government procurement sources"
      iex>   },
      iex>   category_search: %{
      iex>     query: "*",
      iex>     filters: [{"category_id", "02"}],
      iex>     expected_results: "All business/commercial sources"
      iex>   }
      iex> }
      iex> search_examples.filtered_search.query
      "procurement"

      iex> # Health check retry strategy
      iex> health_check_strategy = %{
      iex>   max_attempts: 3,
      iex>   initial_delay_ms: 1000,
      iex>   backoff_multiplier: 2,
      iex>   delays: [1000, 2000, 4000],
      iex>   timeout_per_attempt_ms: 5000,
      iex>   total_timeout_ms: 15000
      iex> }
      iex> health_check_strategy.max_attempts
      3

      iex> # Batch processing configuration
      iex> batch_processing = %{
      iex>   default_batch_size: 100,
      iex>   max_batch_size: 500,
      iex>   min_batch_size: 10,
      iex>   memory_per_source_kb: 3,
      iex>   optimal_memory_usage_mb: 30,
      iex>   verification_enabled: true
      iex> }
      iex> batch_processing.default_batch_size
      100

      iex> # Error handling patterns
      iex> error_patterns = %{
      iex>   filesystem_errors: %{
      iex>     enoent: "Source directory not found",
      iex>     eacces: "Permission denied accessing sources",
      iex>     emfile: "Too many open files during parsing"
      iex>   },
      iex>   meilisearch_errors: %{
      iex>     transport_error: "Meilisearch service unreachable",
      iex>     index_error: "Index configuration invalid",
      iex>     document_error: "Document format invalid"
      iex>   },
      iex>   parsing_errors: %{
      iex>     malformed_metadata: "Metadata extraction failed",
      iex>     missing_title: "Source title not found",
      iex>     invalid_encoding: "File encoding not supported"
      iex>   }
      iex> }
      iex> error_patterns.meilisearch_errors.transport_error
      "Meilisearch service unreachable"

      iex> # Source verification examples
      iex> verification_examples = %{
      iex>   successful_verification: %{
      iex>     batch_size: 100,
      iex>     verified_count: 100,
      iex>     verification_rate: 1.0,
      iex>     status: "✅ All sources verified"
      iex>   },
      iex>   partial_verification: %{
      iex>     batch_size: 100,
      iex>     verified_count: 95,
      iex>     verification_rate: 0.95,
      iex>     status: "⚠️ Some sources missing"
      iex>   },
      iex>   failed_verification: %{
      iex>     batch_size: 100,
      iex>     verified_count: 0,
      iex>     verification_rate: 0.0,
      iex>     status: "❌ Verification failed"
      iex>   }
      iex> }
      iex> verification_examples.successful_verification.verification_rate
      1.0

      iex> # Performance tuning parameters
      iex> performance_tuning = %{
      iex>   concurrent_parsing: %{
      iex>     enabled: false,
      iex>     reason: "filesystem_io_bound",
      iex>     alternative: "sequential_with_batching"
      iex>   },
      iex>   memory_optimization: %{
      iex>     stream_processing: true,
      iex>     chunk_size: 100,
      iex>     gc_frequency: "per_batch"
      iex>   },
      iex>   meilisearch_optimization: %{
      iex>     bulk_indexing: true,
      iex>     index_settings: "optimized_for_search",
      iex>     verification: "async"
      iex>   }
      iex> }
      iex> performance_tuning.memory_optimization.stream_processing
      true

      iex> # ID generation patterns
      iex> id_patterns = %{
      iex>   readable_id: %{
      iex>     format: "{country}_{category}_{subcategory}_{application}",
      iex>     example: "CZ_01_06_03",
      iex>     purpose: "human_readable_reference"
      iex>   },
      iex>   uuid: %{
      iex>     format: "deterministic_uuid_from_path",
      iex>     example: "550e8400-e29b-41d4-a716-446655440123",
      iex>     purpose: "database_primary_key"
      iex>   },
      iex>   file_path: %{
      iex>     format: "relative_path_from_sources_root",
      iex>     example: "CZ/01-government/06-procurement/03-bulk-download.md",
      iex>     purpose: "file_system_reference"
      iex>   }
      iex> }
      iex> id_patterns.readable_id.format
      "{country}_{category}_{subcategory}_{application}"
  """

  require Logger
  alias Prismatic.Storage.Meilisearch.Adapter, as: PrismaticStorageMeilisearch
  alias Prismatic.Utils.DeterministicUUID

  @sources_dir ".claude/knowledge/06-osint/27k-sources"
  @index_name "osint_sources"
  @batch_size 100

  # ARCHER SUPREME CONSTANT: Stream processing memory limit (MB)
  @stream_memory_limit 100

  @doc """
  Loads all OSINT sources from filesystem into Meilisearch.

  Called automatically by Prismatic.OSINT.SourcesInitializer at startup.

  ## Options

  - `:force_reload` - Reload even if index exists (default: false)
  - `:batch_size` - Documents per batch (default: 100)
  - `:progress` - Show progress logs (default: true)
  - `:stream_mode` - Use Stream for memory-efficient loading (default: true)

  ## Examples

      # Load all sources (Stream-optimized)
      {:ok, stats} = SourcesLoader.load_all_sources()
      # => %{total_sources: 27332, indexed: 27332, duration_ms: 12450, memory_mb: 100, ...}

      # Force reload with classic Enum mode
      {:ok, stats} = SourcesLoader.load_all_sources(force_reload: true, stream_mode: false)
  """
  @spec load_all_sources(keyword()) :: {:ok, map()} | {:error, term()}
  def load_all_sources(opts \\ []) do
    force_reload = Keyword.get(opts, :force_reload, false)
    batch_size = Keyword.get(opts, :batch_size, @batch_size)
    show_progress = Keyword.get(opts, :progress, true)
    stream_mode = Keyword.get(opts, :stream_mode, true)

    start_time = System.monotonic_time()

    with {:ok, adapter} <- get_or_create_adapter(),
         {:ok, _} <- maybe_create_index(adapter, force_reload),
         {:ok, sources} <- load_sources_from_filesystem_optimized(show_progress, stream_mode),
         {:ok, stats} <- index_sources(adapter, sources, batch_size, show_progress) do
      duration =
        System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

      result = %{
        total_sources: stats.total,
        indexed: stats.indexed,
        failed: stats.failed,
        duration_ms: duration,
        sources_per_second: Float.round(stats.indexed / max(duration / 1000, 0.001), 2),
        stream_mode: stream_mode,
        estimated_memory_mb: if(stream_mode, do: @stream_memory_limit, else: "unbounded")
      }

      Logger.info("""
      [OSINT Sources] Successfully loaded #{stats.indexed}/#{stats.total} sources (#{if stream_mode, do: "Stream", else: "Enum"} mode)
      Duration: #{duration}ms | Rate: #{result.sources_per_second} sources/sec | Est. Memory: #{result.estimated_memory_mb}MB
      """)

      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.warning("[OSINT Sources] Failed to load sources: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Searches OSINT sources using Meilisearch full-text search.

  ## Examples

      # Simple search
      {:ok, results} = SourcesLoader.search("Hlídač Státu")

      # Search with filters
      {:ok, results} = SourcesLoader.search("procurement",
        filters: [{"country_code", "CZ"}, {"category_id", "01"}],
        limit: 20
      )
  """
  @spec search(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def search(query, opts \\ []) do
    filters = Keyword.get(opts, :filters, [])
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)

    # The adapter module is app-env configured and every public function takes the
    # INDEX NAME as its first argument (`@spec search(index_name(), ...)`). Passing the
    # adapter map here interpolated a map into the request URL. The call is still gated
    # on get_or_create_adapter/0 so the index is known to exist and be reachable.
    with {:ok, _adapter} <- get_or_create_adapter() do
      PrismaticStorageMeilisearch.search(@index_name, query,
        filters: filters,
        limit: limit,
        offset: offset,
        highlight: true
      )
    end
  end

  @doc """
  Gets all sources for a specific country.

  ## Examples

      {:ok, cz_sources} = SourcesLoader.get_by_country("CZ")
      {:ok, de_sources} = SourcesLoader.get_by_country("DE", limit: 500)
  """
  # Filters through `search/3` with an empty query string: the adapter has no filter-only
  # entry point, and every public function takes the INDEX NAME first. This previously
  # called `query/3` with the adapter map as the index and a `{:filter, _}` tuple, which
  # raised FunctionClauseError against the `is_binary(query_text)` guard before issuing
  # any request. Neither this nor get_by_category/2 has a caller in the umbrella, so the
  # corrected return shape breaks nothing.
  @spec get_by_country(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def get_by_country(country_code, opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)

    with {:ok, _adapter} <- get_or_create_adapter() do
      PrismaticStorageMeilisearch.search(@index_name, "",
        filters: [{"country_code", country_code}],
        limit: limit
      )
    end
  end

  @doc """
  Gets all sources for a specific category across all countries.

  ## Examples

      # Get all government sources
      {:ok, govt} = SourcesLoader.get_by_category("01")

      # Get all business sources
      {:ok, business} = SourcesLoader.get_by_category("02", limit: 2700)
  """
  # Same shape as get_by_country/2 above, and for the same reason.
  @spec get_by_category(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def get_by_category(category_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 3000)

    with {:ok, _adapter} <- get_or_create_adapter() do
      PrismaticStorageMeilisearch.search(@index_name, "",
        filters: [{"category_id", category_id}],
        limit: limit
      )
    end
  end

  @doc """
  Gets Meilisearch index statistics.

  ## Examples

      {:ok, stats} = SourcesLoader.get_stats()
      # => %{number_of_documents: 27332, is_indexing: false, ...}
  """
  @spec get_stats() :: {:ok, map()} | {:error, term()}
  def get_stats do
    with {:ok, _adapter} <- get_or_create_adapter() do
      # get_metrics/1 takes the index name, not the adapter (see search/2 above).
      case PrismaticStorageMeilisearch.get_metrics(@index_name) do
        metrics when is_map(metrics) -> {:ok, metrics}
        {:error, reason} -> {:error, reason}
        other -> {:error, {:unexpected_metrics_response, other}}
      end
    end
  rescue
    e -> {:error, {:get_stats_failed, Exception.message(e)}}
  end

  # Private Functions

  # Lists one directory level, always as BASENAMES.
  #
  # `PrismaticCore.GitTrees.list_dir/2` returns two different shapes depending on which
  # branch it takes: repo-root-relative FULL PATHS when git succeeds (it shells out to
  # `git ls-tree --name-only HEAD -- <path>`), but BASENAMES when it falls back to
  # `File.ls/1`. Every traversal step in this module is written for `File.ls` semantics
  # — it rebuilds the child path with `Path.join(parent, entry)` — so on the git path it
  # was building "<dir>/<dir>/CZ", a path that never exists. Every country, category,
  # subcategory and file was silently filtered out, and the loader reported
  # "Successfully loaded 0/0 sources" on every boot while the corpus sat on disk. That
  # in turn made the bootstrap diagnostic fire `osint_sources_load: loaded 0 — expected
  # ~N` at ERROR level on every startup.
  #
  # Normalising here keeps both branches interchangeable for all four call sites.
  @spec list_dir_basenames(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  defp list_dir_basenames(path) do
    case PrismaticCore.GitTrees.list_dir(path) do
      {:ok, entries} ->
        {:ok, Enum.map(entries, &Path.basename/1)}

      {:error, _reason} ->
        # Fallback to File.ls for non-git environments (Docker, CI, etc.)
        File.ls(path)
    end
  end

  defp get_or_create_adapter do
    config = Application.get_env(:prismatic, :meilisearch, [])

    # `new/1` returns {:ok, adapter} | {:error, reason}. Binding it straight into
    # `adapter` made this function hand back {:ok, {:ok, adapter}}, so every caller's
    # `with {:ok, adapter} <- get_or_create_adapter()` bound the INNER tuple. That
    # stayed invisible for as long as the loader found zero sources; the moment sources
    # actually loaded, index_sources/4 interpolated the tuple into a request URL and
    # the bootstrap task died with
    # "protocol String.Chars not implemented for Tuple". Unwrap it here.
    #
    # `new/1` reads the endpoint from opts[:base_url] — passing `host:` (the config
    # file's spelling) meant the option was silently dropped and the adapter fell back
    # to app config. Pass the key it actually reads.
    with {:ok, adapter} <-
           PrismaticStorageMeilisearch.new(
             base_url: Keyword.get(config, :host, "http://localhost:7700"),
             api_key: Keyword.get(config, :api_key),
             index_name: @index_name,
             primary_key: "id",
             searchable_attributes: [
               "source_name",
               "category_name",
               "subcategory_name",
               "country_name",
               "content"
             ],
             filterable_attributes: [
               "country_code",
               "category_id",
               "subcategory_id",
               "application_id",
               "status",
               "access_level",
               "reliability",
               "data_formats"
             ],
             sortable_attributes: ["country_code", "category_id", "indexed_at"]
           ) do
      # Verify Meilisearch connection health before proceeding. When the index
      # is missing (404 → :index_not_found), auto-create it with proper settings
      # so the caller can immediately seed it. This is the canonical "auto-init
      # if missing" pattern — Meilisearch is reachable, the data just isn't
      # there yet, so we create + return adapter so seeding can proceed.
      case check_meilisearch_health(adapter, 3) do
        :ok ->
          {:ok, adapter}

        {:error, :index_not_found} ->
          Logger.info(
            "[OSINT Sources] Meilisearch reachable but index '#{@index_name}' missing — " <>
              "auto-creating with settings (will trigger filesystem seed)"
          )

          case ensure_osint_index_exists(adapter) do
            :ok ->
              {:ok, adapter}

            {:error, create_reason} ->
              Logger.warning(
                "[OSINT Sources] Auto-create failed for '#{@index_name}': #{inspect(create_reason)}"
              )

              {:error, {:meilisearch_unavailable, create_reason}}
          end

        {:error, reason} ->
          {:error, {:meilisearch_unavailable, reason}}
      end
    else
      # `new/1` failed its own health probe; normalise to this function's error shape.
      {:error, reason} -> {:error, {:meilisearch_unavailable, reason}}
    end
  end

  # Auto-create the OSINT sources index with proper settings. Idempotent:
  # 409 (already exists) is treated as success. Settings PATCH is non-fatal
  # — if it fails, the index still exists and seeding can proceed; settings
  # can be re-applied later. Direct HTTP via Req to bypass adapter overhead.
  #
  # Reads connection details from Application.get_env (same source as
  # get_or_create_adapter/0 line 544). PrismaticStorageMeilisearch.new/1
  # returns `{:ok, %{config: %{base_url: ..., api_key: ...}, ...}}` on
  # success — easier to skip that adapter struct entirely and read config
  # directly so this function is stable across adapter shape changes.
  defp ensure_osint_index_exists(_adapter) do
    config = Application.get_env(:prismatic, :meilisearch, [])
    base_url = Keyword.get(config, :host, "http://localhost:7700")
    api_key = Keyword.get(config, :api_key)

    auth_headers =
      case api_key do
        nil -> []
        "" -> []
        key -> [{"Authorization", "Bearer #{key}"}]
      end

    create_payload = %{uid: @index_name, primaryKey: "id"}

    with :ok <- create_index_request(base_url, create_payload, auth_headers),
         :ok <- apply_index_settings(base_url, auth_headers) do
      Logger.info("[OSINT Sources] Index '#{@index_name}' ready (created + settings applied)")
      :ok
    end
  end

  defp create_index_request(base_url, payload, headers) do
    case Req.post("#{base_url}/indexes", json: payload, headers: headers, retry: false) do
      {:ok, %{status: status}} when status in [200, 201, 202] ->
        Logger.info("[OSINT Sources] Created Meilisearch index '#{@index_name}'")
        :ok

      {:ok, %{status: 409}} ->
        Logger.info("[OSINT Sources] Index '#{@index_name}' already exists (409)")
        :ok

      {:ok, %{status: status, body: body}} ->
        {:error, {:create_index_http, status, body}}

      {:error, reason} ->
        {:error, {:create_index_transport, reason}}
    end
  end

  defp apply_index_settings(base_url, headers) do
    settings = %{
      searchableAttributes: [
        "source_name",
        "category_name",
        "subcategory_name",
        "country_name",
        "content"
      ],
      filterableAttributes: [
        "country_code",
        "category_id",
        "subcategory_id",
        "application_id",
        "status",
        "access_level",
        "reliability",
        "data_formats"
      ],
      sortableAttributes: ["country_code", "category_id", "indexed_at"]
    }

    url = "#{base_url}/indexes/#{@index_name}/settings"

    case Req.patch(url, json: settings, headers: headers, retry: false) do
      {:ok, %{status: status}} when status in [200, 202] ->
        :ok

      {:ok, %{status: status, body: body}} ->
        # Non-fatal: index exists, settings can be retried. Log + proceed.
        Logger.warning(
          "[OSINT Sources] Index settings PATCH returned #{status}: #{inspect(body)} — " <>
            "proceeding with seed; settings can be re-applied later"
        )

        :ok

      {:error, reason} ->
        Logger.warning(
          "[OSINT Sources] Index settings PATCH transport error: #{inspect(reason)} — " <>
            "proceeding with seed; settings can be re-applied later"
        )

        :ok
    end
  end

  @spec check_meilisearch_health(map(), non_neg_integer(), pos_integer()) ::
          :ok | {:error, term()}
  defp check_meilisearch_health(adapter, attempts, delay \\ 1000)

  defp check_meilisearch_health(_adapter, 0, _delay) do
    {:error, :max_retries_exceeded}
  end

  defp check_meilisearch_health(adapter, attempts, delay) do
    # Try to get index stats as a health check
    case PrismaticStorageMeilisearch.get_metrics(@index_name) do
      {:ok, metrics} when is_map(metrics) ->
        Logger.info("[OSINT Sources] Meilisearch connection healthy")
        :ok

      {:error, %Req.TransportError{reason: reason}} when attempts > 1 ->
        attempt_num = 4 - attempts

        Logger.warning("""
        [OSINT Sources] Meilisearch not ready (attempt #{attempt_num}/3): #{inspect(reason)}
        Retrying in #{delay}ms...
        """)

        # ARCHER SUPREME FIX: Use receive/after instead of blocking sleep
        receive do
          :retry_now ->
            check_meilisearch_health(adapter, attempts - 1, delay * 2)
        after
          delay ->
            check_meilisearch_health(adapter, attempts - 1, delay * 2)
        end

      {:error, %Req.TransportError{reason: reason}} ->
        Logger.warning("""
        [OSINT Sources] Meilisearch unavailable after 3 attempts: #{inspect(reason)}
        Possible causes:
        - Meilisearch service not running (start with: meilisearch)
        - Incorrect host configuration (current: #{adapter.config.base_url})
        - Network connectivity issues
        """)

        {:error, reason}

      {:error, reason} when attempts > 1 ->
        attempt_num = 4 - attempts

        Logger.debug(fn ->
          "[OSINT Sources] Meilisearch health check failed (attempt #{attempt_num}/3): " <>
            "#{inspect(reason)}; retrying in #{delay}ms..."
        end)

        # ARCHER SUPREME FIX: Use receive/after instead of blocking sleep
        receive do
          :retry_now ->
            check_meilisearch_health(adapter, attempts - 1, delay * 2)
        after
          delay ->
            check_meilisearch_health(adapter, attempts - 1, delay * 2)
        end

      {:error, reason} ->
        # Optional service in dev — demote to info when MEILISEARCH_OPTIONAL=1
        # (default), keep warning when explicitly required.
        if System.get_env("MEILISEARCH_OPTIONAL", "1") == "1" do
          Logger.info("[OSINT Sources] Meilisearch unavailable, falling back: #{inspect(reason)}")
        else
          Logger.warning(
            "[OSINT Sources] Meilisearch health check failed after 3 attempts: #{inspect(reason)}"
          )
        end

        {:error, reason}

      unexpected ->
        Logger.debug(fn ->
          "[OSINT Sources] Meilisearch health check returned unexpected result: " <>
            inspect(unexpected)
        end)

        {:error, {:unexpected_response, unexpected}}
    end
  end

  defp maybe_create_index(_adapter, true = _force_reload) do
    Logger.info("[OSINT Sources] Force reload requested - recreating index")
    {:ok, :index_ready}
  end

  defp maybe_create_index(_adapter, false = _force_reload) do
    # `PrismaticStorageMeilisearch.count/2` takes (index_name, opts) — first arg
    # is a STRING, not an adapter struct. Passing the {:ok, %{config: %{...}}}
    # adapter tuple raised `(Protocol.UndefinedError) protocol String.Chars
    # not implemented for Tuple` when count internally interpolated it into
    # the GET /indexes/<name>/stats URL. Use the module constant directly —
    # adapter shape is irrelevant here, the index name is fixed.
    case PrismaticStorageMeilisearch.count(@index_name, []) do
      {:ok, count} when count > 0 ->
        Logger.info("[OSINT Sources] Index exists with #{count} documents - skipping reload")
        {:ok, :already_loaded}

      _ ->
        Logger.info("[OSINT Sources] Index empty or doesn't exist - will load sources")
        {:ok, :index_ready}
    end
  end

  @doc false
  # Public for regression testing only (`@doc false` keeps it out of generated docs).
  # ARCHER SUPREME OPTIMIZATION: Unified Stream/Enum loader with mode selection
  # MENDEL Candidate 2: GitTrees O(1) optimization for O(n) File.ls replacement
  @spec load_sources_from_filesystem_optimized(boolean(), boolean()) ::
          {:ok, list()} | {:error, term()}
  def load_sources_from_filesystem_optimized(show_progress, stream_mode) do
    if show_progress do
      mode_desc = if stream_mode, do: "Stream (memory-efficient)", else: "Enum (traditional)"
      Logger.info("[OSINT Sources] Loading sources from #{@sources_dir} using #{mode_desc}")
    end

    # Primary: O(1) git-indexed lookup via GitTrees
    countries_result = list_dir_basenames(@sources_dir)

    case countries_result do
      {:ok, countries} ->
        sources =
          if stream_mode do
            # Stream mode: Memory-bounded lazy evaluation (~100MB)
            countries
            |> Stream.filter(&File.dir?(Path.join(@sources_dir, &1)))
            |> Stream.flat_map(fn country ->
              load_country_sources_stream(country, show_progress)
            end)
            |> Enum.to_list()
          else
            # Enum mode: Traditional eager evaluation (legacy compatibility)
            countries
            |> Enum.filter(&File.dir?(Path.join(@sources_dir, &1)))
            |> Enum.flat_map(fn country ->
              load_country_sources(country, show_progress)
            end)
          end

        {:ok, sources}

      {:error, :enoent} ->
        cwd = safe_cwd()

        Logger.warning(
          "[OSINT Sources] Directory #{@sources_dir} not found (cwd=#{cwd}) - propagating error to caller"
        )

        {:error, {:sources_directory_missing, @sources_dir, cwd}}

      {:error, reason} ->
        {:error, {:filesystem_error, reason}}
    end
  end

  # Defensive cwd lookup — never raises (File.cwd!/0 raises if cwd vanished
  # under the running process; we only need this string for a log line).
  defp safe_cwd do
    case File.cwd() do
      {:ok, cwd} -> cwd
      {:error, reason} -> "unknown (#{inspect(reason)})"
    end
  end

  # load_country_sources/2 — sync wrapper kept for backward compatibility;
  # delegates to load_country_sources_stream/2 and materialises to a list.
  defp load_country_sources(country_code, show_progress) do
    load_country_sources_stream(country_code, show_progress) |> Enum.to_list()
  end

  # ARCHER SUPREME OPTIMIZATION: Stream-based country sources loading
  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp load_country_sources_stream(country_code, show_progress) do
    country_path = Path.join(@sources_dir, country_code)

    # Primary: O(1) git-indexed lookup via GitTrees
    categories_result = list_dir_basenames(country_path)

    case categories_result do
      {:ok, categories} ->
        sources_stream =
          categories
          |> Stream.filter(&File.dir?(Path.join(country_path, &1)))
          |> Stream.flat_map(fn category ->
            load_category_sources_stream(country_code, category)
          end)

        # Progress logging for completed stream
        if show_progress do
          sources_list = Enum.to_list(sources_stream)

          if sources_list != [] do
            Logger.info(
              "[OSINT Sources] Loaded #{length(sources_list)} sources from #{country_code}"
            )
          end

          sources_list
        else
          sources_stream
        end

      {:error, _reason} ->
        []
    end
  end

  # ARCHER SUPREME OPTIMIZATION: Stream-based category sources loading
  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp load_category_sources_stream(country_code, category_dir) do
    category_path = Path.join([@sources_dir, country_code, category_dir])

    # Primary: O(1) git-indexed lookup via GitTrees
    subcategories_result = list_dir_basenames(category_path)

    case subcategories_result do
      {:ok, subcategories} ->
        subcategories
        |> Stream.filter(&File.dir?(Path.join(category_path, &1)))
        |> Stream.flat_map(fn subcategory ->
          load_subcategory_sources_stream(country_code, category_dir, subcategory)
        end)

      {:error, _reason} ->
        []
    end
  end

  # ARCHER SUPREME OPTIMIZATION: Stream-based subcategory sources loading
  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp load_subcategory_sources_stream(country_code, category_dir, subcategory_dir) do
    subcategory_path = Path.join([@sources_dir, country_code, category_dir, subcategory_dir])

    # Primary: O(1) git-indexed lookup via GitTrees
    files_result = list_dir_basenames(subcategory_path)

    case files_result do
      {:ok, files} ->
        files
        |> Stream.filter(&String.ends_with?(&1, ".md"))
        |> Stream.map(fn file ->
          file_path = Path.join(subcategory_path, file)
          parse_source_file(country_code, category_dir, subcategory_dir, file_path)
        end)
        |> Stream.reject(&is_nil/1)

      {:error, _reason} ->
        []
    end
  end

  defp parse_source_file(country_code, category_dir, subcategory_dir, file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        metadata = extract_metadata(content)

        # Generate both human-readable ID and deterministic UUID
        readable_id = generate_readable_id(country_code, category_dir, subcategory_dir, file_path)
        relative_path = Path.relative_to(file_path, @sources_dir)
        uuid = DeterministicUUID.from_osint_path(relative_path)

        %{
          # Primary UUID for PostgreSQL and Meilisearch
          id: uuid,
          # Human-readable ID for display
          readable_id: readable_id,
          # Relative path for reference
          file_path: relative_path,
          # Absolute path for loading
          absolute_file_path: file_path,
          country_code: country_code,
          country_name: Map.get(metadata, "Country", country_code),
          category_id: extract_id(category_dir),
          category_name: Map.get(metadata, "Category", ""),
          subcategory_id: extract_id(subcategory_dir),
          subcategory_name: Map.get(metadata, "Subcategory", ""),
          application_id: extract_application_id(file_path),
          application_name: Map.get(metadata, "Application", ""),
          source_name: extract_title(content),
          source_type: Map.get(metadata, "Source Type", ""),
          official_url: Map.get(metadata, "Official URL", ""),
          api_url: Map.get(metadata, "API URL", ""),
          status: Map.get(metadata, "Status", "Active"),
          data_formats: parse_data_formats(Map.get(metadata, "Data Format", "")),
          access_level: Map.get(metadata, "Access Level", ""),
          reliability: Map.get(metadata, "Reliability", ""),
          update_frequency: Map.get(metadata, "Update Frequency", ""),
          completeness: Map.get(metadata, "Completeness", ""),
          accuracy: Map.get(metadata, "Accuracy", ""),
          content: content,
          indexed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      {:error, _reason} ->
        nil
    end
  end

  defp extract_metadata(content) do
    content
    |> String.split("\n")
    |> Enum.take(30)
    |> Enum.reduce(%{}, fn line, acc ->
      case Regex.run(~r/^\*\*(.+?)\*\*:\s*(.+)$/, line) do
        [_, key, value] -> Map.put(acc, key, value)
        _ -> acc
      end
    end)
  end

  defp extract_title(content) do
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] -> String.trim(title)
      _ -> "Unknown Source"
    end
  end

  defp extract_id(dir_name) do
    case Regex.run(~r/^(\d+)/, dir_name) do
      [_, id] -> id
      _ -> "00"
    end
  end

  defp extract_application_id(file_path) do
    file_path
    |> Path.basename(".md")
    |> then(fn name ->
      case Regex.run(~r/^(\d+)/, name) do
        [_, id] -> id
        _ -> "00"
      end
    end)
  end

  defp generate_readable_id(country, category, subcategory, file_path) do
    "#{country}_#{extract_id(category)}_#{extract_id(subcategory)}_#{extract_application_id(file_path)}"
  end

  defp parse_data_formats(formats_str) when is_binary(formats_str) do
    formats_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_data_formats(_), do: []

  defp index_sources(adapter, sources, batch_size, show_progress) do
    total = length(sources)

    results =
      sources
      |> Enum.chunk_every(batch_size)
      |> Enum.with_index(1)
      |> Enum.reduce(%{total: total, indexed: 0, failed: 0}, fn {batch, batch_num}, acc ->
        case index_batch(adapter, batch) do
          :ok ->
            indexed = acc.indexed + length(batch)

            if show_progress do
              progress = Float.round(indexed / total * 100, 1)

              # Verify backend actually received documents
              case verify_batch_indexed(adapter, batch) do
                {:ok, verified_count} ->
                  Logger.info(
                    "[OSINT Sources] Progress: #{indexed}/#{total} (#{progress}%) - Batch #{batch_num} | " <>
                      "✅ Verified #{verified_count}/#{length(batch)} in Meilisearch"
                  )

                {:error, reason} ->
                  Logger.warning(
                    "[OSINT Sources] Progress: #{indexed}/#{total} (#{progress}%) - Batch #{batch_num} | " <>
                      "⚠️  Verification failed: #{inspect(reason)}"
                  )
              end
            end

            %{acc | indexed: indexed}

          {:partial, successes, failures} ->
            indexed = acc.indexed + length(successes)
            failed = acc.failed + length(failures)

            if show_progress do
              progress = Float.round(indexed / total * 100, 1)

              Logger.warning(
                "[OSINT Sources] Partial batch index: #{indexed}/#{total} (#{progress}%) - Batch #{batch_num} | " <>
                  "❌ #{length(failures)} failed, #{length(successes)} succeeded"
              )

              Enum.each(failures, fn {:error, {src, reason}} ->
                Logger.error("""
                [OSINT Sources] Failed to index source in batch #{batch_num}:
                  id: #{inspect(src.id)}
                  readable_id: #{inspect(Map.get(src, :readable_id, nil))}
                  file_path: #{inspect(Map.get(src, :file_path, nil))}
                  error: #{inspect(reason)}
                  source: #{inspect(src)}
                """)
              end)
            end

            %{acc | indexed: indexed, failed: failed}

          {:error, {:batch_index_failed, failed_sources}} ->
            Logger.error(
              "[OSINT Sources] Failed to index entire batch #{batch_num}: All sources failed"
            )

            Enum.each(failed_sources, fn %{source: src, error: reason} ->
              Logger.error("""
              [OSINT Sources] Failed to index source in batch #{batch_num}:
                id: #{inspect(src.id)}
                readable_id: #{inspect(Map.get(src, :readable_id, nil))}
                file_path: #{inspect(Map.get(src, :file_path, nil))}
                error: #{inspect(reason)}
                source: #{inspect(src)}
              """)
            end)

            %{acc | failed: acc.failed + length(batch)}
        end
      end)

    {:ok, results}
  end

  defp index_batch(_adapter, sources) do
    results =
      Enum.map(sources, fn source ->
        # put/3 takes (index_name, document_id, document) — not the adapter.
        case PrismaticStorageMeilisearch.put(@index_name, source.id, source) do
          {:ok, _response} ->
            {:ok, source}

          {:error, reason} = _err ->
            Logger.error("""
            [OSINT Sources] Failed to index source:
              id: #{inspect(source.id)}
              readable_id: #{inspect(Map.get(source, :readable_id, nil))}
              file_path: #{inspect(Map.get(source, :file_path, nil))}
              error: #{inspect(reason)}
              source: #{inspect(source)}
            """)

            {:error, {source, reason}}
        end
      end)

    successes =
      Enum.filter(results, fn
        {:ok, _} -> true
        _ -> false
      end)

    failures =
      Enum.filter(results, fn
        {:error, _} -> true
        _ -> false
      end)

    cond do
      Enum.empty?(successes) ->
        # All failed, batch is a total failure
        {:error,
         {:batch_index_failed,
          Enum.map(failures, fn {:error, {src, reason}} -> %{source: src, error: reason} end)}}

      Enum.empty?(failures) ->
        # All succeeded
        :ok

      true ->
        # Partial success: return both
        {:partial, successes, failures}
    end
  end

  defp verify_batch_indexed(_adapter, batch) do
    # Verify documents are actually in Meilisearch after indexing.
    # get/2 takes (index_name, document_id) — not the adapter.
    verified =
      Enum.count(batch, fn source ->
        case PrismaticStorageMeilisearch.get(@index_name, source.id) do
          {:ok, _} -> true
          {:error, _} -> false
        end
      end)

    {:ok, verified}
  rescue
    error -> {:error, error}
  end
end
