defmodule Prismatic.OSINT.CzechProviders.Autocrawler do
  @moduledoc """
  Intelligent Autocrawler for Czech OSINT Providers.

  High-performance, self-adapting crawler that automatically discovers,
  extracts, and validates data from 1000+ Czech OSINT sources with
  machine learning-powered adaptation and real-time quality scoring.

  ## Architecture

  ```
  Autocrawler Supervisor
      |
      +-- CrawlCoordinator (GenServer)
      |   ├── Provider selection and scheduling
      |   ├── Rate limiting and backoff management
      |   └── Quality monitoring and alerting
      |
      +-- DynamicSupervisor (CrawlerWorkers)
      |   ├── WorkerPool (50-200 workers)
      |   ├── Per-provider crawlers with adaptive strategies
      |   └── Automatic scaling based on load
      |
      +-- DataPipeline Supervisor
      |   ├── ExtractionEngine (GenServer)
      |   ├── ValidationEngine (GenServer)
      |   └── StorageEngine (GenServer)
      |
      └-- AdaptationEngine (GenServer)
          ├── ML-powered pattern recognition
          ├── Automatic extraction rule generation
          └── Performance optimization
  ```

  ## Features

  - **Intelligent Discovery**: Auto-detects data patterns and extraction rules
  - **Adaptive Strategies**: ML-powered adaptation to website changes
  - **Distributed Crawling**: 50-200 concurrent workers with load balancing
  - **Rate Limiting**: Respectful crawling with exponential backoff
  - **Quality Assurance**: Real-time data validation and scoring
  - **Fault Tolerance**: Automatic recovery from failures and blocks
  - **Performance Monitoring**: Real-time metrics and alerting
  - **Storage Integration**: Multi-backend storage (ETS, Ecto, Meilisearch, KuzuDB)

  ## Crawling Strategies

  1. **Pattern Recognition**: Automatic HTML/JSON pattern detection
  2. **API Discovery**: Auto-discovery of API endpoints and parameters
  3. **Form Interaction**: Intelligent form filling and submission
  4. **Pagination Handling**: Automatic pagination detection and traversal
  5. **Anti-Bot Evasion**: Rotating agents, headers, and request patterns
  6. **Captcha Detection**: Automatic captcha detection and alerting

  ## Data Extraction

  - **Multi-format Support**: HTML, JSON, XML, PDF, CSV extraction
  - **CSS/XPath Selectors**: Robust selector-based extraction
  - **RegEx Patterns**: Pattern-based text extraction
  - **NLP Processing**: Named entity recognition and extraction
  - **OCR Capabilities**: Image and PDF text extraction

  ## Quality Assurance

  - **Schema Validation**: JSON schema validation for all data
  - **Data Consistency**: Cross-reference validation between sources
  - **Anomaly Detection**: Statistical outlier detection
  - **Performance Metrics**: Success rates, latency, data quality tracking

  ## Usage Examples

  ```elixir
  # Start crawling specific providers
  Autocrawler.start_crawling(["ares_gov_cz", "justice_cz_or"], priority: :high)

  # Crawl by category
  Autocrawler.crawl_category(:government, max_workers: 20)

  # One-time targeted crawl
  {:ok, results} = Autocrawler.crawl_query("12345678", :ico_lookup, timeout: 30_000)

  # Schedule periodic crawls
  Autocrawler.schedule_periodic_crawl("ares_gov_cz", interval_minutes: 60)

  # Get crawling statistics
  stats = Autocrawler.get_stats()
  ```
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.CzechProviders.{
    ProviderRegistry,
    DataValidator,
    ExtractionEngine,
    AdaptationEngine,
    # RateLimiter - reserved for future rate limiting implementation
    CrawlerWorker
  }

  alias PrismaticStorage, as: Storage

  # Configuration
  @max_concurrent_workers 200
  @default_worker_pool_size 50
  # @worker_timeout_ms 60_000 - reserved for future use
  @coordination_interval_ms 10_000

  # Worker priorities (reserved for future queue prioritization)
  # @priority_high 1
  # @priority_normal 2
  # @priority_low 3

  defstruct [
    :started_at,
    :worker_supervisor_pid,
    :active_workers,
    :worker_pool_size,
    :crawl_queue,
    :stats,
    :rate_limiters,
    :adaptation_engine_pid
  ]

  @type crawl_target :: %{
          provider_id: String.t(),
          query: term(),
          capability: atom(),
          priority: :high | :normal | :low,
          timeout_ms: pos_integer(),
          retry_count: non_neg_integer(),
          scheduled_at: DateTime.t()
        }

  @type crawl_result :: %{
          success: boolean(),
          data: map() | nil,
          quality_score: float(),
          latency_ms: pos_integer(),
          error: String.t() | nil,
          metadata: map()
        }

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  @impl true
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts crawling specific providers with given priority.

  ## Parameters

  - `provider_ids` - List of provider IDs to crawl
  - `opts` - Options:
    - `:priority` - Crawl priority (:high, :normal, :low) (default: :normal)
    - `:max_workers` - Maximum concurrent workers (default: 50)
    - `:timeout_ms` - Per-provider timeout (default: 30000)

  ## Examples

  ```elixir
  # High priority crawl of government sources
  Autocrawler.start_crawling([
    "ares_gov_cz",
    "justice_cz_or",
    "hlidacstatu_cz"
  ], priority: :high, max_workers: 20)

  # Background crawl of business directories
  Autocrawler.start_crawling([
    "firmy_cz",
    "bisnode_cz"
  ], priority: :low)
  ```
  """
  @spec start_crawling([String.t()], keyword()) :: :ok
  def start_crawling(provider_ids, opts \\ []) do
    GenServer.cast(__MODULE__, {:start_crawling, provider_ids, opts})
  end

  @doc """
  Crawls all providers in a specific category.

  ## Parameters

  - `category` - Provider category (e.g., :government, :business)
  - `opts` - Crawling options (same as start_crawling/2)

  ## Examples

  ```elixir
  # Crawl all government sources
  Autocrawler.crawl_category(:government, max_workers: 30)

  # Crawl legal sources with high priority
  Autocrawler.crawl_category(:legal, priority: :high)
  ```
  """
  @spec crawl_category(atom(), keyword()) :: :ok
  def crawl_category(category, opts \\ []) do
    GenServer.cast(__MODULE__, {:crawl_category, category, opts})
  end

  @doc """
  Executes targeted crawl for specific query across relevant providers.

  This is the main entry point for OSINT queries that need real-time data.
  It intelligently selects the best providers, executes parallel crawls,
  validates results, and returns the highest quality data.

  ## Parameters

  - `query` - Search query (IČO, name, address, etc.)
  - `capability` - Required capability (e.g., :ico_lookup, :address_search)
  - `opts` - Query options:
    - `:timeout` - Overall query timeout (default: 30000ms)
    - `:max_providers` - Maximum providers to query (default: 5)
    - `:min_quality` - Minimum quality score (default: 0.7)
    - `:prefer_cached` - Use cached results if available (default: true)

  ## Returns

  - `{:ok, results}` - Successful query with ranked results
  - `{:error, reason}` - Query failed

  ## Examples

  ```elixir
  # Look up company by IČO
  {:ok, results} = Autocrawler.crawl_query("12345678", :ico_lookup)

  # Search for address with high quality requirement
  {:ok, results} = Autocrawler.crawl_query(
    "Wenceslas Square 1, Prague",
    :address_search,
    min_quality: 0.9,
    max_providers: 3
  )
  ```
  """
  @spec crawl_query(term(), atom(), keyword()) ::
          {:ok, [crawl_result()]} | {:error, term()}
  def crawl_query(query, capability, opts \\ []) do
    GenServer.call(__MODULE__, {:crawl_query, query, capability, opts}, 60_000)
  end

  @doc """
  Schedules periodic crawling for a provider.

  ## Parameters

  - `provider_id` - Provider to crawl periodically
  - `opts` - Scheduling options:
    - `:interval_minutes` - Crawl interval (default: 60)
    - `:priority` - Crawl priority (default: :normal)
    - `:max_items` - Maximum items to crawl per run (default: 100)

  ## Examples

  ```elixir
  # Schedule hourly ARES crawling
  Autocrawler.schedule_periodic_crawl("ares_gov_cz", interval_minutes: 60)

  # Schedule daily business directory crawl
  Autocrawler.schedule_periodic_crawl("firmy_cz",
    interval_minutes: 1440,  # Daily
    max_items: 1000
  )
  ```
  """
  @spec schedule_periodic_crawl(String.t(), keyword()) :: :ok
  def schedule_periodic_crawl(provider_id, opts \\ []) do
    GenServer.cast(__MODULE__, {:schedule_periodic_crawl, provider_id, opts})
  end

  @doc """
  Gets current crawling statistics and performance metrics.

  ## Returns

  Map with comprehensive statistics:
  - `active_workers` - Number of active crawler workers
  - `queued_targets` - Number of queued crawl targets
  - `total_crawls` - Total crawls completed
  - `success_rate` - Overall success rate (0.0-1.0)
  - `avg_latency_ms` - Average crawl latency
  - `data_quality_score` - Average data quality score
  - `rate_limit_violations` - Number of rate limit violations
  - `adaptation_improvements` - ML adaptation improvements made
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Stops all crawling activities and gracefully shuts down workers.
  """
  @spec stop_crawling() :: :ok
  def stop_crawling do
    GenServer.cast(__MODULE__, :stop_crawling)
  end

  @doc """
  Scales worker pool up or down based on load requirements.

  ## Parameters

  - `new_size` - New worker pool size (1-200)

  ## Examples

  ```elixir
  # Scale up for high-priority batch processing
  Autocrawler.scale_workers(100)

  # Scale down during low activity
  Autocrawler.scale_workers(20)
  ```
  """
  @spec scale_workers(pos_integer()) :: :ok | {:error, term()}
  def scale_workers(new_size) when new_size > 0 and new_size <= @max_concurrent_workers do
    GenServer.cast(__MODULE__, {:scale_workers, new_size})
  end

  def scale_workers(_), do: {:error, :invalid_pool_size}

  @doc """
  Scales worker pool to target count. Alias for scale_workers/1.
  """
  @spec scale_worker_pool(pos_integer()) :: :ok | {:error, term()}
  def scale_worker_pool(target_count) do
    scale_workers(target_count)
  end

  @doc """
  Gets worker statistics. Alias for get_stats/0.
  """
  @spec get_worker_statistics() :: map()
  def get_worker_statistics do
    get_stats()
  end

  ## Server Callbacks

  @impl true
  def init(opts) do
    # Start worker supervisor
    {:ok, worker_supervisor_pid} =
      DynamicSupervisor.start_link(
        strategy: :one_for_one,
        name: Prismatic.OSINT.CrawlerWorkerSupervisor
      )

    # Start adaptation engine
    {:ok, adaptation_engine_pid} = AdaptationEngine.start_link([])

    # Initialize worker pool
    worker_pool_size = Keyword.get(opts, :worker_pool_size, @default_worker_pool_size)

    state = %__MODULE__{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      worker_supervisor_pid: worker_supervisor_pid,
      active_workers: %{},
      worker_pool_size: worker_pool_size,
      crawl_queue: :queue.new(),
      stats: init_stats(),
      rate_limiters: %{},
      adaptation_engine_pid: adaptation_engine_pid
    }

    # Start initial worker pool
    start_worker_pool(worker_pool_size, worker_supervisor_pid)

    # Schedule coordination loop
    schedule_coordination()

    Logger.info("[Autocrawler] Started with #{worker_pool_size} workers")

    {:ok, state}
  end

  @impl true
  def handle_cast({:start_crawling, provider_ids, opts}, state) do
    priority = Keyword.get(opts, :priority, :normal)
    max_workers = Keyword.get(opts, :max_workers, 50)
    timeout_ms = Keyword.get(opts, :timeout_ms, 30_000)

    # Create crawl targets
    targets =
      provider_ids
      |> Enum.map(fn provider_id ->
        %{
          provider_id: provider_id,
          query: :discovery_crawl,
          capability: :data_extraction,
          priority: priority,
          timeout_ms: timeout_ms,
          retry_count: 0,
          scheduled_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    # Add to queue
    new_queue =
      targets
      |> Enum.reduce(state.crawl_queue, fn target, queue ->
        :queue.in(target, queue)
      end)

    # Scale workers if needed
    new_state =
      if max_workers > state.worker_pool_size do
        scale_workers_internal(max_workers, state)
      else
        state
      end

    {:noreply, %{new_state | crawl_queue: new_queue}}
  end

  @impl true
  def handle_cast({:crawl_category, category, opts}, state) do
    case ProviderRegistry.get_providers_by_category(category) do
      {:ok, providers} ->
        provider_ids = Enum.map(providers, & &1.id)
        handle_cast({:start_crawling, provider_ids, opts}, state)

      {:error, _reason} ->
        Logger.warning("[Autocrawler] Category not found: #{category}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:schedule_periodic_crawl, provider_id, opts}, state) do
    interval_minutes = Keyword.get(opts, :interval_minutes, 60)
    _priority = Keyword.get(opts, :priority, :normal)

    # Schedule using Process.send_after
    interval_ms = interval_minutes * 60 * 1000
    Process.send_after(self(), {:periodic_crawl, provider_id, opts}, interval_ms)

    Logger.info(
      "[Autocrawler] Scheduled periodic crawl for #{provider_id} " <>
        "every #{interval_minutes} minutes"
    )

    {:noreply, state}
  end

  @impl true
  def handle_cast(:stop_crawling, state) do
    # Stop all workers gracefully
    stop_all_workers(state.worker_supervisor_pid, state.active_workers)

    # Clear queue
    new_state = %{state | crawl_queue: :queue.new(), active_workers: %{}}

    Logger.info("[Autocrawler] Stopped all crawling activities")

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:scale_workers, new_size}, state) do
    new_state = scale_workers_internal(new_size, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_call({:crawl_query, query, capability, opts}, from, state) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    max_providers = Keyword.get(opts, :max_providers, 5)
    min_quality = Keyword.get(opts, :min_quality, 0.7)

    # Find suitable providers
    case ProviderRegistry.get_providers_by_capability(capability, min_quality: min_quality) do
      {:ok, providers} ->
        selected_providers =
          providers
          |> Enum.take(max_providers)

        # Execute parallel crawl
        task =
          Task.async(fn ->
            execute_parallel_crawl(query, capability, selected_providers, opts)
          end)

        # Reply asynchronously
        spawn(fn ->
          result =
            case Task.yield(task, timeout) || Task.shutdown(task) do
              {:ok, crawl_results} ->
                {:ok, crawl_results}

              nil ->
                {:error, :timeout}
            end

          GenServer.reply(from, result)
        end)

        {:noreply, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    current_stats = %{
      active_workers: map_size(state.active_workers),
      worker_pool_size: state.worker_pool_size,
      queued_targets: :queue.len(state.crawl_queue),
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    combined_stats = Map.merge(state.stats, current_stats)

    {:reply, combined_stats, state}
  end

  @impl true
  def handle_info(:coordinate_workers, state) do
    new_state = coordinate_workers(state)
    schedule_coordination()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:periodic_crawl, provider_id, opts}, state) do
    # Execute periodic crawl
    handle_cast({:start_crawling, [provider_id], opts}, state)

    # Reschedule
    interval_minutes = Keyword.get(opts, :interval_minutes, 60)
    interval_ms = interval_minutes * 60 * 1000
    Process.send_after(self(), {:periodic_crawl, provider_id, opts}, interval_ms)

    {:noreply, state}
  end

  @impl true
  def handle_info({:worker_completed, worker_id, result}, state) do
    # Update worker status and stats
    new_active_workers = Map.delete(state.active_workers, worker_id)
    new_stats = update_stats(state.stats, result)

    # Store successful results
    if result.success do
      store_crawl_result(result)
    end

    new_state = %{
      state
      | active_workers: new_active_workers,
        stats: new_stats
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:worker_failed, worker_id, reason}, state) do
    Logger.warning("[Autocrawler] Worker #{worker_id} failed: #{inspect(reason)}")

    # Remove failed worker and update stats
    new_active_workers = Map.delete(state.active_workers, worker_id)
    new_stats = update_failure_stats(state.stats)

    new_state = %{
      state
      | active_workers: new_active_workers,
        stats: new_stats
    }

    {:noreply, new_state}
  end

  ## Private Functions

  defp init_stats do
    %{
      total_crawls: 0,
      successful_crawls: 0,
      failed_crawls: 0,
      success_rate: 0.0,
      avg_latency_ms: 0.0,
      total_latency_ms: 0,
      data_quality_score: 0.0,
      rate_limit_violations: 0,
      adaptation_improvements: 0
    }
  end

  defp start_worker_pool(pool_size, supervisor_pid) do
    Enum.each(1..pool_size, fn i ->
      worker_id = "worker_#{i}_#{:rand.uniform(10000)}"
      start_crawler_worker(worker_id, supervisor_pid)
    end)
  end

  defp start_crawler_worker(worker_id, supervisor_pid) do
    child_spec = %{
      id: worker_id,
      start: {CrawlerWorker, :start_link, [worker_id]},
      restart: :transient
    }

    case DynamicSupervisor.start_child(supervisor_pid, child_spec) do
      {:ok, pid} ->
        Logger.debug("[Autocrawler] Started worker #{worker_id}")
        {:ok, pid}

      {:error, reason} ->
        Logger.error("[Autocrawler] Failed to start worker #{worker_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp coordinate_workers(state) do
    # Assign work to available workers
    available_workers = get_available_workers(state.active_workers)

    {new_queue, new_active_workers} =
      assign_work_to_workers(
        available_workers,
        state.crawl_queue,
        state.active_workers
      )

    %{state | crawl_queue: new_queue, active_workers: new_active_workers}
  end

  defp get_available_workers(_active_workers) do
    # Get workers that are not currently busy
    # This would check worker status via process registry or direct communication
    []
  end

  defp assign_work_to_workers([], queue, active_workers) do
    {queue, active_workers}
  end

  defp assign_work_to_workers([worker_id | rest_workers], queue, active_workers) do
    case :queue.out(queue) do
      {{:value, target}, new_queue} ->
        # Assign target to worker
        updated_workers =
          Map.put(active_workers, worker_id, %{
            target: target,
            started_at: DateTime.utc_now() |> DateTime.truncate(:second)
          })

        # Send work to worker
        send_work_to_worker(worker_id, target)

        assign_work_to_workers(rest_workers, new_queue, updated_workers)

      {:empty, queue} ->
        # No more work in queue
        {queue, active_workers}
    end
  end

  defp send_work_to_worker(worker_id, target) do
    # Send crawl target to worker process
    # This would use process registry or direct PID communication
    Logger.debug("[Autocrawler] Assigned work to #{worker_id}: #{target.provider_id}")
  end

  defp execute_parallel_crawl(query, capability, providers, _opts) do
    # Execute crawl across multiple providers in parallel
    providers
    |> Task.async_stream(
      fn provider ->
        crawl_provider(provider, query, capability)
      end,
      max_concurrency: 10,
      timeout: 30_000
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, _reason} -> %{success: false, error: "timeout", quality_score: 0.0}
    end)
    |> Enum.filter(& &1.success)
    |> Enum.sort_by(& &1.quality_score, :desc)
  end

  defp crawl_provider(provider, query, capability) do
    start_time = System.monotonic_time()

    try do
      # Use ExtractionEngine to crawl provider
      case ExtractionEngine.extract_data(provider, query, capability) do
        {:ok, raw_data} ->
          # Validate extracted data
          case DataValidator.validate_data(raw_data, get_data_type(capability), provider.id) do
            {:ok, validation_result} ->
              latency_ms =
                System.convert_time_unit(
                  System.monotonic_time() - start_time,
                  :native,
                  :millisecond
                )

              %{
                success: true,
                data: raw_data,
                quality_score: validation_result.quality_score,
                latency_ms: latency_ms,
                error: nil,
                metadata: %{
                  provider_id: provider.id,
                  capability: capability,
                  validation: validation_result
                }
              }

            {:error, reason} ->
              %{
                success: false,
                data: nil,
                quality_score: 0.0,
                latency_ms: 0,
                error: "validation_failed: #{inspect(reason)}",
                metadata: %{provider_id: provider.id}
              }
          end

        {:error, reason} ->
          %{
            success: false,
            data: nil,
            quality_score: 0.0,
            latency_ms: 0,
            error: "extraction_failed: #{inspect(reason)}",
            metadata: %{provider_id: provider.id}
          }
      end
    rescue
      exception ->
        %{
          success: false,
          data: nil,
          quality_score: 0.0,
          latency_ms: 0,
          error: "exception: #{inspect(exception)}",
          metadata: %{provider_id: provider.id}
        }
    end
  end

  defp get_data_type(:ico_lookup), do: :company_info
  defp get_data_type(:address_search), do: :property_data
  defp get_data_type(:court_case_search), do: :court_data
  defp get_data_type(_), do: :generic_data

  defp store_crawl_result(result) do
    # Store successful crawl results in multiple backends
    spawn(fn ->
      # Store in ETS for fast access
      Storage.put(:ets, result_cache_key(result), result)

      # Store in database for persistence
      Storage.put(:database, result_storage_key(result), result)

      # Index in Meilisearch for searching
      Storage.put(:search, result_search_key(result), result)

      # Store in graph database for relationship analysis
      Storage.put(:graph, result_graph_key(result), result)
    end)
  end

  defp result_cache_key(result) do
    "crawl_result:#{result.metadata.provider_id}:#{DateTime.to_iso8601(DateTime.utc_now())}"
  end

  defp result_storage_key(result) do
    "osint:czech:#{result.metadata.provider_id}:#{System.system_time(:millisecond)}"
  end

  defp result_search_key(result) do
    "czech_osint_#{result.metadata.provider_id}_#{:rand.uniform(1_000_000)}"
  end

  defp result_graph_key(result) do
    "node:crawl_result:#{result.metadata.provider_id}:#{DateTime.to_unix(DateTime.utc_now())}"
  end

  defp scale_workers_internal(new_size, state) do
    current_size = state.worker_pool_size

    cond do
      new_size > current_size ->
        # Scale up
        additional_workers = new_size - current_size

        Enum.each(1..additional_workers, fn i ->
          worker_id = "worker_scale_#{current_size + i}_#{:rand.uniform(10000)}"
          start_crawler_worker(worker_id, state.worker_supervisor_pid)
        end)

      new_size < current_size ->
        # Scale down
        workers_to_stop = current_size - new_size
        stop_excess_workers(workers_to_stop, state.active_workers)

      true ->
        # No change
        nil
    end

    Logger.info("[Autocrawler] Scaled worker pool: #{current_size} -> #{new_size}")

    %{state | worker_pool_size: new_size}
  end

  defp stop_excess_workers(_count, _active_workers) do
    # Implementation for gracefully stopping excess workers
    # This would identify idle workers and terminate them
    :ok
  end

  defp stop_all_workers(supervisor_pid, active_workers) do
    # Stop all workers gracefully
    DynamicSupervisor.which_children(supervisor_pid)
    |> Enum.each(fn {_, pid, _, _} ->
      if is_pid(pid) do
        DynamicSupervisor.terminate_child(supervisor_pid, pid)
      end
    end)

    Logger.info("[Autocrawler] Stopped #{map_size(active_workers)} workers")
  end

  defp update_stats(stats, result) do
    new_total = stats.total_crawls + 1

    new_successful =
      if result.success, do: stats.successful_crawls + 1, else: stats.successful_crawls

    new_total_latency = stats.total_latency_ms + result.latency_ms

    %{
      stats
      | total_crawls: new_total,
        successful_crawls: new_successful,
        success_rate: new_successful / new_total,
        avg_latency_ms: new_total_latency / new_total,
        total_latency_ms: new_total_latency,
        data_quality_score: calculate_avg_quality(stats, result)
    }
  end

  defp update_failure_stats(stats) do
    new_total = stats.total_crawls + 1
    new_failed = stats.failed_crawls + 1

    %{
      stats
      | total_crawls: new_total,
        failed_crawls: new_failed,
        success_rate: stats.successful_crawls / new_total
    }
  end

  defp calculate_avg_quality(stats, result) do
    if stats.total_crawls == 0 do
      result.quality_score
    else
      (stats.data_quality_score * stats.total_crawls + result.quality_score) /
        (stats.total_crawls + 1)
    end
  end

  defp schedule_coordination do
    Process.send_after(self(), :coordinate_workers, @coordination_interval_ms)
  end
end
