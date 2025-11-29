defmodule Prismatic.Telemetry.M3 do
  @moduledoc """
  Telemetry instrumentation and metrics collection for M3 OSINT infrastructure.

  Tracks performance, errors, and usage metrics for:
  - WebFetch.Fetcher (HTTP client)
  - WebCrawl.MicroCrawler (web crawler)
  - HtmlExtract.Extractor (content extraction)
  - WebCrawl.MeilisearchIndexer (search indexing)
  - WebCrawl.SearchQuery (search queries)
  - WebCrawl.WebDocument (document storage)

  ## Telemetry Events

  ### WebFetch Events
  - `[:prismatic, :web_fetch, :request, :start]` - HTTP request started
  - `[:prismatic, :web_fetch, :request, :stop]` - HTTP request completed
  - `[:prismatic, :web_fetch, :request, :exception]` - HTTP request failed
  - `[:prismatic, :web_fetch, :rate_limit, :hit]` - Rate limit triggered
  - `[:prismatic, :web_fetch, :cache, :hit]` - Request deduplication cache hit

  ### WebCrawl Events
  - `[:prismatic, :web_crawl, :crawl, :start]` - Crawl started
  - `[:prismatic, :web_crawl, :crawl, :stop]` - Crawl completed
  - `[:prismatic, :web_crawl, :crawl, :exception]` - Crawl failed
  - `[:prismatic, :web_crawl, :page, :fetched]` - Individual page fetched
  - `[:prismatic, :web_crawl, :links, :discovered]` - Links discovered

  ### HtmlExtract Events
  - `[:prismatic, :html_extract, :extract, :start]` - Extraction started
  - `[:prismatic, :html_extract, :extract, :stop]` - Extraction completed
  - `[:prismatic, :html_extract, :extract, :exception]` - Extraction failed

  ### Meilisearch Events
  - `[:prismatic, :meilisearch, :index, :start]` - Indexing started
  - `[:prismatic, :meilisearch, :index, :stop]` - Indexing completed
  - `[:prismatic, :meilisearch, :index, :exception]` - Indexing failed
  - `[:prismatic, :meilisearch, :search, :start]` - Search started
  - `[:prismatic, :meilisearch, :search, :stop]` - Search completed

  ### WebDocument Events
  - `[:prismatic, :web_document, :save, :start]` - Document save started
  - `[:prismatic, :web_document, :save, :stop]` - Document save completed
  - `[:prismatic, :web_document, :duplicate, :detected]` - Duplicate detected via hash

  ## Usage

      # Attach telemetry handlers on application startup
      Prismatic.Telemetry.M3.attach_handlers()

      # Get current metrics summary
      Prismatic.Telemetry.M3.metrics()

      # Get detailed performance metrics
      Prismatic.Telemetry.M3.performance_metrics()
  """

  require Logger

  @doc """
  Attaches all M3 telemetry handlers.

  Should be called during application startup (typically in Application.start/2).
  """
  @spec attach_handlers() :: :ok
  def attach_handlers do
    handlers = [
      # WebFetch handlers
      {:m3_web_fetch_request, [:prismatic, :web_fetch, :request, :stop],
       &__MODULE__.handle_web_fetch_request/4, %{}},
      {:m3_web_fetch_exception, [:prismatic, :web_fetch, :request, :exception],
       &__MODULE__.handle_web_fetch_exception/4, %{}},
      {:m3_web_fetch_rate_limit, [:prismatic, :web_fetch, :rate_limit, :hit],
       &__MODULE__.handle_rate_limit/4, %{}},

      # WebCrawl handlers
      {:m3_web_crawl_stop, [:prismatic, :web_crawl, :crawl, :stop],
       &__MODULE__.handle_web_crawl_stop/4, %{}},
      {:m3_web_crawl_exception, [:prismatic, :web_crawl, :crawl, :exception],
       &__MODULE__.handle_web_crawl_exception/4, %{}},

      # HtmlExtract handlers
      {:m3_html_extract_stop, [:prismatic, :html_extract, :extract, :stop],
       &__MODULE__.handle_html_extract_stop/4, %{}},
      {:m3_html_extract_exception, [:prismatic, :html_extract, :extract, :exception],
       &__MODULE__.handle_html_extract_exception/4, %{}},

      # Meilisearch handlers
      {:m3_meilisearch_index, [:prismatic, :meilisearch, :index, :stop],
       &__MODULE__.handle_meilisearch_index/4, %{}},
      {:m3_meilisearch_search, [:prismatic, :meilisearch, :search, :stop],
       &__MODULE__.handle_meilisearch_search/4, %{}},

      # WebDocument handlers
      {:m3_web_document_save, [:prismatic, :web_document, :save, :stop],
       &__MODULE__.handle_web_document_save/4, %{}}
    ]

    Enum.each(handlers, fn {id, event, handler, config} ->
      :telemetry.attach(id, event, handler, config)
    end)

    Logger.info("M3 telemetry handlers attached successfully")
    :ok
  end

  @doc """
  Detaches all M3 telemetry handlers.
  """
  @spec detach_handlers() :: :ok
  def detach_handlers do
    handler_ids = [
      :m3_web_fetch_request,
      :m3_web_fetch_exception,
      :m3_web_fetch_rate_limit,
      :m3_web_crawl_stop,
      :m3_web_crawl_exception,
      :m3_html_extract_stop,
      :m3_html_extract_exception,
      :m3_meilisearch_index,
      :m3_meilisearch_search,
      :m3_web_document_save
    ]

    Enum.each(handler_ids, &:telemetry.detach/1)
    Logger.info("M3 telemetry handlers detached")
    :ok
  end

  @doc """
  Returns current M3 metrics summary.
  """
  @spec metrics() :: map()
  def metrics do
    %{
      web_fetch: web_fetch_metrics(),
      web_crawl: web_crawl_metrics(),
      html_extract: html_extract_metrics(),
      meilisearch: meilisearch_metrics(),
      web_document: web_document_metrics()
    }
  end

  @doc """
  Returns detailed performance metrics for M3 infrastructure.
  """
  @spec performance_metrics() :: map()
  def performance_metrics do
    %{
      request_latency_p50: get_metric(:web_fetch_latency_p50, 0),
      request_latency_p95: get_metric(:web_fetch_latency_p95, 0),
      request_latency_p99: get_metric(:web_fetch_latency_p99, 0),
      crawl_throughput: get_metric(:crawl_pages_per_second, 0.0),
      extraction_speed: get_metric(:extraction_words_per_second, 0.0),
      index_throughput: get_metric(:index_documents_per_second, 0.0),
      error_rate: get_metric(:error_rate_percent, 0.0),
      cache_hit_rate: get_metric(:cache_hit_rate_percent, 0.0)
    }
  end

  ## Event Handlers

  @doc false
  @spec handle_web_fetch_request(term(), term(), term(), term()) :: term()
  def handle_web_fetch_request(_event, measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    increment_metric(:web_fetch_requests_total)
    increment_metric(:web_fetch_requests_success)
    update_latency(:web_fetch_latency, duration_ms)

    if Map.get(metadata, :cache_hit) do
      increment_metric(:web_fetch_cache_hits)
    end

    if duration_ms > 5000 do
      Logger.warning("Slow WebFetch request: #{Map.get(metadata, :url)} took #{duration_ms}ms")
    end
  end

  @doc false
  @spec handle_web_fetch_exception(term(), term(), term(), term()) :: term()
  def handle_web_fetch_exception(_event, _measurements, metadata, _config) do
    increment_metric(:web_fetch_requests_total)
    increment_metric(:web_fetch_requests_error)

    Logger.error(
      "WebFetch error: #{Map.get(metadata, :url)} - #{inspect(Map.get(metadata, :reason))}"
    )
  end

  @doc false
  @spec handle_rate_limit(term(), term(), term(), term()) :: term()
  def handle_rate_limit(_event, _measurements, metadata, _config) do
    increment_metric(:web_fetch_rate_limits)

    Logger.debug("Rate limit hit for domain: #{Map.get(metadata, :domain)}")
  end

  @doc false
  @spec handle_web_crawl_stop(term(), term(), term(), term()) :: term()
  def handle_web_crawl_stop(_event, measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)
    pages_crawled = Map.get(metadata, :pages_crawled, 0)

    increment_metric(:web_crawl_total)
    increment_metric(:web_crawl_success)
    add_to_metric(:web_crawl_pages_total, pages_crawled)
    update_latency(:web_crawl_duration, duration_ms)

    if pages_crawled > 0 do
      throughput = pages_crawled / (duration_ms / 1000.0)
      update_metric(:crawl_pages_per_second, throughput)
    end

    Logger.info(
      "Crawl completed: #{Map.get(metadata, :url)} - #{pages_crawled} pages in #{duration_ms}ms"
    )
  end

  @doc false
  @spec handle_web_crawl_exception(term(), term(), term(), term()) :: term()
  def handle_web_crawl_exception(_event, _measurements, metadata, _config) do
    increment_metric(:web_crawl_total)
    increment_metric(:web_crawl_error)

    Logger.error(
      "Crawl error: #{Map.get(metadata, :url)} - #{inspect(Map.get(metadata, :reason))}"
    )
  end

  @doc false
  @spec handle_html_extract_stop(term(), term(), term(), term()) :: term()
  def handle_html_extract_stop(_event, measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)
    word_count = Map.get(metadata, :word_count, 0)

    increment_metric(:html_extract_total)
    increment_metric(:html_extract_success)
    update_latency(:html_extract_duration, duration_ms)

    if word_count > 0 do
      words_per_second = word_count / (duration_ms / 1000.0)
      update_metric(:extraction_words_per_second, words_per_second)
    end
  end

  @doc false
  @spec handle_html_extract_exception(term(), term(), term(), term()) :: term()
  def handle_html_extract_exception(_event, _measurements, metadata, _config) do
    increment_metric(:html_extract_total)
    increment_metric(:html_extract_error)

    Logger.error(
      "HTML extract error: #{Map.get(metadata, :url)} - #{inspect(Map.get(metadata, :reason))}"
    )
  end

  @doc false
  @spec handle_meilisearch_index(term(), term(), term(), term()) :: term()
  def handle_meilisearch_index(_event, measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)
    documents = Map.get(metadata, :document_count, 0)

    increment_metric(:meilisearch_index_total)
    increment_metric(:meilisearch_index_success)
    add_to_metric(:meilisearch_documents_indexed, documents)
    update_latency(:meilisearch_index_duration, duration_ms)

    if documents > 0 do
      throughput = documents / (duration_ms / 1000.0)
      update_metric(:index_documents_per_second, throughput)
    end
  end

  @doc false
  @spec handle_meilisearch_search(term(), term(), term(), term()) :: term()
  def handle_meilisearch_search(_event, measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    increment_metric(:meilisearch_search_total)
    update_latency(:meilisearch_search_duration, duration_ms)

    if duration_ms > 1000 do
      Logger.warning("Slow Meilisearch query: #{Map.get(metadata, :query)} took #{duration_ms}ms")
    end
  end

  @doc false
  @spec handle_web_document_save(term(), term(), term(), term()) :: term()
  def handle_web_document_save(_event, measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    increment_metric(:web_document_saves_total)

    if Map.get(metadata, :duplicate_detected) do
      increment_metric(:web_document_duplicates)
    else
      increment_metric(:web_document_saves_success)
    end

    update_latency(:web_document_save_duration, duration_ms)
  end

  ## Private Helper Functions

  defp web_fetch_metrics do
    total = get_metric(:web_fetch_requests_total, 0)
    success = get_metric(:web_fetch_requests_success, 0)
    errors = get_metric(:web_fetch_requests_error, 0)
    cache_hits = get_metric(:web_fetch_cache_hits, 0)
    rate_limits = get_metric(:web_fetch_rate_limits, 0)

    %{
      total_requests: total,
      successful: success,
      errors: errors,
      error_rate: if(total > 0, do: errors / total * 100, else: 0.0),
      cache_hits: cache_hits,
      cache_hit_rate: if(total > 0, do: cache_hits / total * 100, else: 0.0),
      rate_limits: rate_limits,
      avg_latency_ms: get_metric(:web_fetch_latency_avg, 0),
      p95_latency_ms: get_metric(:web_fetch_latency_p95, 0)
    }
  end

  defp web_crawl_metrics do
    total = get_metric(:web_crawl_total, 0)
    success = get_metric(:web_crawl_success, 0)
    errors = get_metric(:web_crawl_error, 0)
    pages = get_metric(:web_crawl_pages_total, 0)

    %{
      total_crawls: total,
      successful: success,
      errors: errors,
      error_rate: if(total > 0, do: errors / total * 100, else: 0.0),
      total_pages: pages,
      avg_pages_per_crawl: if(total > 0, do: pages / total, else: 0.0),
      avg_duration_ms: get_metric(:web_crawl_duration_avg, 0)
    }
  end

  defp html_extract_metrics do
    total = get_metric(:html_extract_total, 0)
    success = get_metric(:html_extract_success, 0)
    errors = get_metric(:html_extract_error, 0)

    %{
      total_extractions: total,
      successful: success,
      errors: errors,
      error_rate: if(total > 0, do: errors / total * 100, else: 0.0),
      avg_duration_ms: get_metric(:html_extract_duration_avg, 0)
    }
  end

  defp meilisearch_metrics do
    index_total = get_metric(:meilisearch_index_total, 0)
    index_success = get_metric(:meilisearch_index_success, 0)
    documents = get_metric(:meilisearch_documents_indexed, 0)
    search_total = get_metric(:meilisearch_search_total, 0)

    %{
      total_index_operations: index_total,
      successful_indexes: index_success,
      total_documents_indexed: documents,
      total_searches: search_total,
      avg_index_duration_ms: get_metric(:meilisearch_index_duration_avg, 0),
      avg_search_duration_ms: get_metric(:meilisearch_search_duration_avg, 0)
    }
  end

  defp web_document_metrics do
    total = get_metric(:web_document_saves_total, 0)
    success = get_metric(:web_document_saves_success, 0)
    duplicates = get_metric(:web_document_duplicates, 0)

    %{
      total_saves: total,
      successful: success,
      duplicates: duplicates,
      duplicate_rate: if(total > 0, do: duplicates / total * 100, else: 0.0),
      avg_save_duration_ms: get_metric(:web_document_save_duration_avg, 0)
    }
  end

  # Metrics storage using ETS (simple in-memory)
  # In production, consider using a proper metrics backend like StatsD, Prometheus, etc.

  defp increment_metric(key) do
    :ets.update_counter(:m3_metrics, key, {2, 1}, {key, 0})
  end

  defp add_to_metric(key, value) do
    :ets.update_counter(:m3_metrics, key, {2, value}, {key, 0})
  end

  defp update_metric(key, value) do
    :ets.insert(:m3_metrics, {key, value})
  end

  defp get_metric(key, default) do
    case :ets.lookup(:m3_metrics, key) do
      [{^key, value}] -> value
      [] -> default
    end
  end

  defp update_latency(key, duration_ms) do
    # Simple moving average (for production, use proper percentile tracking)
    current_avg = get_metric(:"#{key}_avg", 0)
    count = get_metric(:"#{key}_count", 0)

    new_count = count + 1
    new_avg = (current_avg * count + duration_ms) / new_count

    update_metric(:"#{key}_avg", new_avg)
    update_metric(:"#{key}_count", new_count)

    # Update p95 estimate (simplified)
    current_p95 = get_metric(:"#{key}_p95", 0)
    new_p95 = max(current_p95, duration_ms)
    update_metric(:"#{key}_p95", new_p95)
  end

  @doc """
  Initializes the M3 metrics ETS table.

  Should be called during application startup.
  """
  @spec init_metrics_table() :: :ok
  def init_metrics_table do
    :ets.new(:m3_metrics, [:set, :public, :named_table, read_concurrency: true])
    Logger.info("M3 metrics table initialized")
    :ok
  rescue
    ArgumentError ->
      # Table already exists
      Logger.debug("M3 metrics table already exists")
      :ok
  end
end
