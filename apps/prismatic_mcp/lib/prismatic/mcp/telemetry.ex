defmodule Prismatic.MCP.Telemetry do
  @moduledoc """
  Telemetry event handlers and metrics for MCP Gateway - Phase 2.

  Provides centralized telemetry handling with support for:
  - Prometheus/StatsD metric export
  - Console logging for development
  - Metric aggregation and statistics
  - Dashboard integration

  ## Metrics Tracked

  ### Client Metrics
  - Tool execution duration and success rate
  - Tool list request latency
  - Server description request latency
  - Cache hit/miss ratios

  ### Worker Metrics
  - HTTP request duration and success rate
  - Circuit breaker state changes
  - Connection pool utilization
  - Request timeout rate

  ### Discovery Metrics
  - Instance registration count
  - Health check success/failure rate
  - Instance availability
  - Round-robin distribution fairness

  ### Cache Metrics
  - Hit/miss ratio
  - Cache size and entry count
  - Eviction rate
  - TTL effectiveness

  ## Event Structure

  All telemetry events follow the pattern:
  - Event name: `[:mcp, :component, :operation, :phase]`
  - Measurements: `%{duration: native_time, count: integer}`
  - Metadata: `%{key: value}` specific to the event

  ## Usage

  Attach handlers on application start:

      Prismatic.MCP.Telemetry.attach_handlers()

  Get current metrics snapshot:

      Prismatic.MCP.Telemetry.metrics()
  """

  require Logger

  @counters_table :mcp_telemetry_counters
  @gauges_table :mcp_telemetry_gauges
  @durations_table :mcp_telemetry_durations
  @max_durations 100

  @doc """
  Attach all telemetry handlers.

  Should be called once during application startup.
  Initializes ETS tables for lock-free metrics storage.
  """
  @spec attach_handlers() :: term()
  def attach_handlers do
    init_metrics_tables()

    attach_client_handlers()
    attach_worker_handlers()
    attach_discovery_handlers()
    attach_cache_handlers()

    Logger.info("MCP Gateway telemetry handlers attached")
  end

  @doc """
  Detach all telemetry handlers.

  Used for cleanup or testing.
  """
  @spec detach_handlers() :: term()
  def detach_handlers do
    :telemetry.detach("mcp-client-handler")
    :telemetry.detach("mcp-worker-handler")
    :telemetry.detach("mcp-discovery-handler")
    :telemetry.detach("mcp-cache-handler")

    cleanup_metrics_tables()

    Logger.info("MCP Gateway telemetry handlers detached")
  end

  @doc """
  Get current metrics snapshot.

  Returns aggregated metrics across all components.
  """
  @spec metrics() :: term()
  def metrics do
    %{
      client: client_metrics(),
      worker: worker_metrics(),
      discovery: discovery_metrics(),
      cache: cache_metrics(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # Client Handlers

  defp attach_client_handlers do
    events = [
      [:mcp, :client, :execute_tool, :start],
      [:mcp, :client, :execute_tool, :stop],
      [:mcp, :client, :list_tools, :start],
      [:mcp, :client, :list_tools, :stop],
      [:mcp, :client, :describe, :start],
      [:mcp, :client, :describe, :stop]
    ]

    :telemetry.attach_many(
      "mcp-client-handler",
      events,
      &__MODULE__.handle_client_event/4,
      %{}
    )
  end

  @doc """
  Handles MCP client telemetry events for both start and stop phases.

  - **Start events**: Logs debug information when a client operation begins
  - **Stop events**: Logs debug information with duration, caches result status,
    and tracks duration metrics for monitoring

  ## Event Types

  - `[:mcp, :client, :execute_tool, :start | :stop]` - Tool execution events
  - `[:mcp, :client, :list_tools, :start | :stop]` - Tool listing events
  - `[:mcp, :client, :describe, :start | :stop]` - Server description events

  ## Parameters

  - `event_name` - The telemetry event name
  - `measurements` - Contains `:duration` (stop events) in native time units
  - `metadata` - Event metadata including `:result` and `:cached` status
  - `config` - Handler configuration (unused)

  """
  @spec handle_client_event(list(), map(), map(), map()) :: :ok
  def handle_client_event(event_name, measurements, metadata, config)

  def handle_client_event([:mcp, :client, operation, :start], _measurements, metadata, _config) do
    Logger.debug("MCP Client #{operation} started", metadata: metadata)
  end

  def handle_client_event([:mcp, :client, operation, :stop], measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    Logger.debug("MCP Client #{operation} completed",
      duration_ms: duration_ms,
      result: Map.get(metadata, :result),
      cached: Map.get(metadata, :cached),
      metadata: metadata
    )

    # Update metrics counter
    update_counter([:mcp, :client, operation, Map.get(metadata, :result, :unknown)])

    # Track duration distribution
    track_duration([:mcp, :client, operation], duration_ms)
  end

  # Worker Handlers

  defp attach_worker_handlers do
    events = [
      [:mcp, :worker, :request, :start],
      [:mcp, :worker, :request, :stop],
      [:mcp, :worker, :circuit_breaker, :success],
      [:mcp, :worker, :circuit_breaker, :failure],
      [:mcp, :worker, :circuit_breaker, :open]
    ]

    :telemetry.attach_many(
      "mcp-worker-handler",
      events,
      &__MODULE__.handle_worker_event/4,
      %{}
    )
  end

  @doc """
  Handles MCP worker telemetry events for HTTP requests and circuit breaker state.

  ## Event Types

  - `[:mcp, :worker, :request, :start]` - HTTP request started
  - `[:mcp, :worker, :request, :stop]` - HTTP request completed
  - `[:mcp, :worker, :circuit_breaker, :success | :failure | :open]` - Circuit breaker state changes

  ## Parameters

  - `event_name` - The telemetry event name
  - `measurements` - Contains `:duration` for stop events (native time units)
  - `metadata` - Contains `:method`, `:url`, `:result`, `:fuse` depending on event
  - `config` - Handler configuration (unused)

  ## Circuit Breaker States

  - `:success` - Request succeeded, circuit remains closed
  - `:failure` - Request failed, failure count incremented
  - `:open` - Circuit opened due to failure threshold, requests will fail-fast

  """
  @spec handle_worker_event(list(), map(), map(), map()) :: :ok
  def handle_worker_event(event_name, measurements, metadata, config)

  def handle_worker_event([:mcp, :worker, :request, :start], _measurements, metadata, _config) do
    Logger.debug("MCP Worker request started",
      method: Map.get(metadata, :method),
      url: Map.get(metadata, :url)
    )
  end

  def handle_worker_event([:mcp, :worker, :request, :stop], measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    Logger.debug("MCP Worker request completed",
      duration_ms: duration_ms,
      result: Map.get(metadata, :result),
      metadata: metadata
    )

    update_counter([:mcp, :worker, :request, Map.get(metadata, :result, :unknown)])
    track_duration([:mcp, :worker, :request], duration_ms)
  end

  def handle_worker_event(
        [:mcp, :worker, :circuit_breaker, state],
        _measurements,
        metadata,
        _config
      ) do
    Logger.info("Circuit breaker #{state}",
      fuse: Map.get(metadata, :fuse),
      url: Map.get(metadata, :url)
    )

    update_counter([:mcp, :worker, :circuit_breaker, state])
  end

  # Discovery Handlers

  defp attach_discovery_handlers do
    events = [
      [:mcp, :discovery, :instance, :registered],
      [:mcp, :discovery, :health_check, :success],
      [:mcp, :discovery, :health_check, :failure]
    ]

    :telemetry.attach_many(
      "mcp-discovery-handler",
      events,
      &__MODULE__.handle_discovery_event/4,
      %{}
    )
  end

  @doc """
  Handles MCP discovery telemetry events for instance registration and health checks.

  ## Event Types

  - `[:mcp, :discovery, :instance, :registered]` - New instance registered
  - `[:mcp, :discovery, :health_check, :success | :failure]` - Health check results

  ## Parameters

  - `event_name` - The telemetry event name
  - `measurements` - Contains `:total_instances` for registration events
  - `metadata` - Contains `:instance_id`, `:url`, and `:status`
  - `config` - Handler configuration (unused)

  """
  @spec handle_discovery_event(list(), map(), map(), map()) :: :ok
  def handle_discovery_event(event_name, measurements, metadata, config)

  def handle_discovery_event(
        [:mcp, :discovery, :instance, :registered],
        measurements,
        metadata,
        _config
      ) do
    Logger.info("MCP instance registered",
      instance_id: Map.get(metadata, :instance_id),
      url: Map.get(metadata, :url),
      total_instances: Map.get(measurements, :total_instances)
    )

    update_counter([:mcp, :discovery, :instance, :registered])
    update_gauge([:mcp, :discovery, :total_instances], Map.get(measurements, :total_instances))
  end

  def handle_discovery_event(
        [:mcp, :discovery, :health_check, result],
        _measurements,
        metadata,
        _config
      ) do
    Logger.debug("Health check #{result}",
      instance_id: Map.get(metadata, :instance_id),
      status: Map.get(metadata, :status)
    )

    update_counter([:mcp, :discovery, :health_check, result])
  end

  # Cache Handlers

  defp attach_cache_handlers do
    events = [
      [:mcp, :cache, :hit],
      [:mcp, :cache, :miss],
      [:mcp, :cache, :put],
      [:mcp, :cache, :invalidate],
      [:mcp, :cache, :clear]
    ]

    :telemetry.attach_many(
      "mcp-cache-handler",
      events,
      &__MODULE__.handle_cache_event/4,
      %{}
    )
  end

  @doc """
  Handles cache telemetry events for hit, miss, put, invalidate, and clear operations.

  Logs appropriate debug or info messages and updates metrics counters
  for cache monitoring and analysis.

  ## Event Types

  - `[:mcp, :cache, :hit]` - Cache lookup succeeded, logs debug with `:type`
  - `[:mcp, :cache, :miss]` - Cache lookup failed, logs debug with `:type` and `:reason`
  - `[:mcp, :cache, :put]` - Item stored in cache, logs debug with `:type` and `:ttl`
  - `[:mcp, :cache, :invalidate]` - Cache entries invalidated, logs info with `:instance_id` and `:entries_removed`
  - `[:mcp, :cache, :clear]` - Entire cache cleared, logs info with `:entries_cleared`

  ## Parameters

  - `event_name` - Telemetry event name list
  - `measurements` - Event measurements (varies by event type)
  - `metadata` - Event metadata (varies by event type)
  - `config` - Handler configuration (unused)

  """
  @spec handle_cache_event(list(), map(), map(), map()) :: :ok
  def handle_cache_event(event_name, measurements, metadata, config)

  def handle_cache_event([:mcp, :cache, :hit], _measurements, metadata, _config) do
    Logger.debug("Cache hit", type: Map.get(metadata, :type))
    update_counter([:mcp, :cache, :hit, Map.get(metadata, :type)])
  end

  def handle_cache_event([:mcp, :cache, :miss], _measurements, metadata, _config) do
    Logger.debug("Cache miss",
      type: Map.get(metadata, :type),
      reason: Map.get(metadata, :reason)
    )

    update_counter([:mcp, :cache, :miss, Map.get(metadata, :type)])
  end

  def handle_cache_event([:mcp, :cache, :put], measurements, metadata, _config) do
    Logger.debug("Cache put",
      type: Map.get(metadata, :type),
      ttl: Map.get(measurements, :ttl)
    )

    update_counter([:mcp, :cache, :put, Map.get(metadata, :type)])
  end

  def handle_cache_event([:mcp, :cache, :invalidate], measurements, metadata, _config) do
    Logger.info("Cache invalidated",
      instance_id: Map.get(metadata, :instance_id),
      entries_removed: Map.get(measurements, :entries_removed)
    )

    update_counter([:mcp, :cache, :invalidate])
  end

  def handle_cache_event([:mcp, :cache, :clear], measurements, _metadata, _config) do
    Logger.info("Cache cleared", entries_cleared: Map.get(measurements, :entries_cleared))
    update_counter([:mcp, :cache, :clear])
  end

  # Metrics Storage
  #
  # Uses ETS tables with write_concurrency for lock-free concurrent updates.
  # Previous implementation used :persistent_term.put for counters, which
  # triggers a global GC copy across all schedulers on every write -- O(N)
  # where N = total persistent_term entries. ETS :update_counter is O(1)
  # and lock-free with write_concurrency enabled.

  defp init_metrics_tables do
    unless ets_table_exists?(@counters_table) do
      :ets.new(@counters_table, [
        :set,
        :public,
        :named_table,
        write_concurrency: true,
        read_concurrency: true
      ])
    end

    unless ets_table_exists?(@gauges_table) do
      :ets.new(@gauges_table, [
        :set,
        :public,
        :named_table,
        read_concurrency: true
      ])
    end

    unless ets_table_exists?(@durations_table) do
      :ets.new(@durations_table, [
        :set,
        :public,
        :named_table,
        write_concurrency: true,
        read_concurrency: true
      ])
    end

    :ok
  end

  defp cleanup_metrics_tables do
    for table <- [@counters_table, @gauges_table, @durations_table] do
      if ets_table_exists?(table), do: :ets.delete(table)
    end

    :ok
  end

  defp ets_table_exists?(table) do
    :ets.whereis(table) != :undefined
  end

  defp update_counter(key) do
    :ets.update_counter(@counters_table, key, {2, 1}, {key, 0})
  rescue
    ArgumentError -> :ok
  end

  defp update_gauge(key, value) do
    :ets.insert(@gauges_table, {key, value})
  rescue
    ArgumentError -> :ok
  end

  defp track_duration(key, duration_ms) do
    case :ets.lookup(@durations_table, key) do
      [{^key, durations}] ->
        updated = Enum.take([duration_ms | durations], @max_durations)
        :ets.insert(@durations_table, {key, updated})

      [] ->
        :ets.insert(@durations_table, {key, [duration_ms]})
    end
  rescue
    ArgumentError -> :ok
  end

  defp get_counter(key) do
    case :ets.lookup(@counters_table, key) do
      [{^key, count}] -> count
      [] -> 0
    end
  rescue
    ArgumentError -> 0
  end

  defp get_gauge(key) do
    case :ets.lookup(@gauges_table, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  rescue
    ArgumentError -> 0
  end

  defp get_durations(key) do
    case :ets.lookup(@durations_table, key) do
      [{^key, durations}] -> durations
      [] -> []
    end
  rescue
    ArgumentError -> []
  end

  # Metrics Aggregation

  defp client_metrics do
    %{
      execute_tool: %{
        total:
          get_counter([:mcp, :client, :execute_tool, :success]) +
            get_counter([:mcp, :client, :execute_tool, :error]),
        success: get_counter([:mcp, :client, :execute_tool, :success]),
        error: get_counter([:mcp, :client, :execute_tool, :error]),
        avg_duration_ms: avg_duration([:mcp, :client, :execute_tool])
      },
      list_tools: %{
        total:
          get_counter([:mcp, :client, :list_tools, :success]) +
            get_counter([:mcp, :client, :list_tools, :error]),
        success: get_counter([:mcp, :client, :list_tools, :success]),
        error: get_counter([:mcp, :client, :list_tools, :error]),
        avg_duration_ms: avg_duration([:mcp, :client, :list_tools])
      },
      describe: %{
        total:
          get_counter([:mcp, :client, :describe, :success]) +
            get_counter([:mcp, :client, :describe, :error]),
        success: get_counter([:mcp, :client, :describe, :success]),
        error: get_counter([:mcp, :client, :describe, :error]),
        avg_duration_ms: avg_duration([:mcp, :client, :describe])
      }
    }
  end

  defp worker_metrics do
    %{
      requests: %{
        total:
          get_counter([:mcp, :worker, :request, :success]) +
            get_counter([:mcp, :worker, :request, :error]) +
            get_counter([:mcp, :worker, :request, :circuit_open]),
        success: get_counter([:mcp, :worker, :request, :success]),
        error: get_counter([:mcp, :worker, :request, :error]),
        circuit_open: get_counter([:mcp, :worker, :request, :circuit_open]),
        avg_duration_ms: avg_duration([:mcp, :worker, :request])
      },
      circuit_breaker: %{
        success: get_counter([:mcp, :worker, :circuit_breaker, :success]),
        failure: get_counter([:mcp, :worker, :circuit_breaker, :failure]),
        open: get_counter([:mcp, :worker, :circuit_breaker, :open])
      }
    }
  end

  defp discovery_metrics do
    %{
      instances: %{
        total: get_gauge([:mcp, :discovery, :total_instances]),
        registered: get_counter([:mcp, :discovery, :instance, :registered])
      },
      health_checks: %{
        success: get_counter([:mcp, :discovery, :health_check, :success]),
        failure: get_counter([:mcp, :discovery, :health_check, :failure])
      }
    }
  end

  defp cache_metrics do
    hit_tool = get_counter([:mcp, :cache, :hit, :tool_execution])
    hit_tools = get_counter([:mcp, :cache, :hit, :tool_list])
    hit_desc = get_counter([:mcp, :cache, :hit, :description])

    miss_tool = get_counter([:mcp, :cache, :miss, :tool_execution])
    miss_tools = get_counter([:mcp, :cache, :miss, :tool_list])
    miss_desc = get_counter([:mcp, :cache, :miss, :description])

    total_hits = hit_tool + hit_tools + hit_desc
    total_misses = miss_tool + miss_tools + miss_desc
    total = total_hits + total_misses

    hit_ratio = if total > 0, do: Float.round(total_hits / total, 3), else: 0.0

    %{
      hit_ratio: hit_ratio,
      hits: total_hits,
      misses: total_misses,
      by_type: %{
        tool_execution: %{hits: hit_tool, misses: miss_tool},
        tool_list: %{hits: hit_tools, misses: miss_tools},
        description: %{hits: hit_desc, misses: miss_desc}
      },
      invalidations: get_counter([:mcp, :cache, :invalidate]),
      clears: get_counter([:mcp, :cache, :clear])
    }
  end

  defp avg_duration(key) do
    durations = get_durations(key)

    if Enum.empty?(durations) do
      0.0
    else
      (Enum.sum(durations) / length(durations))
      |> Float.round(2)
    end
  end
end
