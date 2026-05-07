defmodule Prismatic.Performance.Optimizer do
  @moduledoc """
  Comprehensive performance optimization orchestrator.

  Coordinates platform-wide performance improvements including:
  - Investigation result caching with Redis
  - Parallel agent execution with Task.async_stream
  - Database query optimization
  - Browser pool scaling
  - Telemetry and monitoring

  ## Performance Targets

  - Investigation time: <15 seconds (from 15-45s baseline)
  - Browser throughput: 60-100 req/min (from 10-15 baseline)
  - Cache hit rate: >90%
  - Database queries: <50ms (from ~100ms baseline)

  ## Architecture

  ```
  Optimizer (Supervisor)
  ├── ResultCache (GenServer) - Redis-backed investigation cache
  ├── ParallelCoordinator (GenServer) - Parallel agent execution
  ├── QueryOptimizer (GenServer) - Database query optimization
  └── PerformanceMonitor (GenServer) - Telemetry collection
  ```

  ## Examples

      # Enable optimization for investigation
      {:ok, investigation_id} = Optimizer.optimize_investigation("12345678", %{
        entity_type: :company,
        entity_name: "Example s.r.o."
      })

      # Check optimization metrics
      {:ok, metrics} = Optimizer.metrics()
      # => %{
      #   cache_hit_rate: 0.92,
      #   avg_investigation_time: 12_500,
      #   parallel_speedup: 3.2,
      #   query_time_p95: 45
      # }
  """

  use Supervisor
  require Logger

  alias Prismatic.Performance.{
    ParallelCoordinator,
    PerformanceMonitor,
    QueryOptimizer,
    ResultCache
  }

  @type optimization_opts :: [
          enable_cache: boolean(),
          parallel_degree: pos_integer(),
          cache_ttl: pos_integer(),
          query_timeout: pos_integer()
        ]

  ## Client API

  @doc """
  Start the performance optimizer supervisor.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute optimized investigation with caching and parallelization.

  ## Options

  - `:enable_cache` - Use result caching (default: true)
  - `:parallel_degree` - Number of parallel agents (default: 4)
  - `:cache_ttl` - Cache TTL in seconds (default: 3600)
  - `:force_refresh` - Bypass cache (default: false)

  ## Returns

  - `{:ok, investigation_id}` - Investigation started
  - `{:error, reason}` - Optimization failed
  """
  @spec optimize_investigation(String.t(), map(), optimization_opts()) ::
          {:ok, String.t()} | {:error, term()}
  @spec optimize_investigation(term(), term(), term()) :: term()
  def optimize_investigation(entity_id, context, opts \\ []) do
    opts = Keyword.merge(default_opts(), opts)

    start_time = System.monotonic_time(:millisecond)

    with {:ok, cached?} <- check_cache(entity_id, opts),
         {:ok, investigation_id} <- execute_investigation(entity_id, context, cached?, opts),
         :ok <- record_metrics(investigation_id, start_time, cached?) do
      {:ok, investigation_id}
    end
  end

  @doc """
  Get current performance metrics.

  Returns comprehensive metrics including:
  - Cache hit rate and size
  - Average investigation time (p50, p95, p99)
  - Parallel execution speedup factor
  - Database query performance
  """
  @spec metrics() :: {:ok, map()} | {:error, term()}
  def metrics do
    PerformanceMonitor.get_metrics()
  end

  @doc """
  Clear all performance caches.

  Useful for testing or when data freshness is required.
  """
  @spec clear_caches() :: :ok
  def clear_caches do
    ResultCache.clear_all()
  end

  @doc """
  Get cache statistics.
  """
  @spec cache_stats() :: {:ok, map()}
  def cache_stats do
    ResultCache.stats()
  end

  ## Supervisor Callbacks

  @impl true
  def init(_opts) do
    children = [
      # Result caching with Redis fallback to ETS
      {ResultCache, []},

      # Parallel agent coordination
      {ParallelCoordinator, []},

      # Database query optimization
      {QueryOptimizer, []},

      # Performance telemetry and monitoring
      {PerformanceMonitor, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  ## Private Functions

  defp default_opts do
    [
      enable_cache: true,
      parallel_degree: 4,
      cache_ttl: 3600,
      force_refresh: false,
      query_timeout: 30_000
    ]
  end

  defp check_cache(entity_id, opts) do
    if Keyword.get(opts, :enable_cache) and not Keyword.get(opts, :force_refresh) do
      case ResultCache.get(entity_id) do
        {:ok, cached_result} ->
          Logger.info("Cache HIT for entity #{entity_id}")
          {:ok, {:cached, cached_result}}

        :miss ->
          Logger.debug("Cache MISS for entity #{entity_id}")
          {:ok, :miss}
      end
    else
      {:ok, :bypass}
    end
  end

  defp execute_investigation(_entity_id, _context, {:cached, result}, _opts) do
    # Return cached investigation ID
    {:ok, result.investigation_id}
  end

  defp execute_investigation(entity_id, context, _cache_status, opts) do
    # Execute optimized investigation with parallel agents
    case ParallelCoordinator.execute(entity_id, context, opts) do
      {:ok, investigation_id} = result ->
        # Cache successful result
        if Keyword.get(opts, :enable_cache) do
          ResultCache.put(
            entity_id,
            %{
              investigation_id: investigation_id,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
              context: context
            },
            ttl: Keyword.get(opts, :cache_ttl)
          )
        end

        result

      {:error, _reason} = error ->
        error
    end
  end

  defp record_metrics(investigation_id, start_time, cached?) do
    duration = System.monotonic_time(:millisecond) - start_time

    PerformanceMonitor.record_investigation(%{
      investigation_id: investigation_id,
      duration: duration,
      cached: cached? == {:cached, :_},
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    :ok
  end
end
