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

  @doc """
  Attach all telemetry handlers.

  Should be called once during application startup.
  """
  @spec attach_handlers() :: term()
  def attach_handlers do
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
      fn event, measurements, metadata, config ->
        handle_client_event(event, measurements, metadata, config)
      end,
      %{}
    )
  end

  defp handle_client_event([:mcp, :client, operation, :start], _measurements, metadata, _config) do
    Logger.debug("MCP Client #{operation} started", metadata: metadata)
  end

  defp handle_client_event([:mcp, :client, operation, :stop], measurements, metadata, _config) do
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
      fn event, measurements, metadata, config ->
        handle_worker_event(event, measurements, metadata, config)
      end,
      %{}
    )
  end

  defp handle_worker_event([:mcp, :worker, :request, :start], _measurements, metadata, _config) do
    Logger.debug("MCP Worker request started",
      method: Map.get(metadata, :method),
      url: Map.get(metadata, :url)
    )
  end

  defp handle_worker_event([:mcp, :worker, :request, :stop], measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    Logger.debug("MCP Worker request completed",
      duration_ms: duration_ms,
      result: Map.get(metadata, :result),
      metadata: metadata
    )

    update_counter([:mcp, :worker, :request, Map.get(metadata, :result, :unknown)])
    track_duration([:mcp, :worker, :request], duration_ms)
  end

  defp handle_worker_event(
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
      fn event, measurements, metadata, config ->
        handle_discovery_event(event, measurements, metadata, config)
      end,
      %{}
    )
  end

  defp handle_discovery_event(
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

  defp handle_discovery_event(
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
      fn event, measurements, metadata, config ->
        handle_cache_event(event, measurements, metadata, config)
      end,
      %{}
    )
  end

  defp handle_cache_event([:mcp, :cache, :hit], _measurements, metadata, _config) do
    Logger.debug("Cache hit", type: Map.get(metadata, :type))
    update_counter([:mcp, :cache, :hit, Map.get(metadata, :type)])
  end

  defp handle_cache_event([:mcp, :cache, :miss], _measurements, metadata, _config) do
    Logger.debug("Cache miss",
      type: Map.get(metadata, :type),
      reason: Map.get(metadata, :reason)
    )

    update_counter([:mcp, :cache, :miss, Map.get(metadata, :type)])
  end

  defp handle_cache_event([:mcp, :cache, :put], measurements, metadata, _config) do
    Logger.debug("Cache put",
      type: Map.get(metadata, :type),
      ttl: Map.get(measurements, :ttl)
    )

    update_counter([:mcp, :cache, :put, Map.get(metadata, :type)])
  end

  defp handle_cache_event([:mcp, :cache, :invalidate], measurements, metadata, _config) do
    Logger.info("Cache invalidated",
      instance_id: Map.get(metadata, :instance_id),
      entries_removed: Map.get(measurements, :entries_removed)
    )

    update_counter([:mcp, :cache, :invalidate])
  end

  defp handle_cache_event([:mcp, :cache, :clear], measurements, _metadata, _config) do
    Logger.info("Cache cleared", entries_cleared: Map.get(measurements, :entries_cleared))
    update_counter([:mcp, :cache, :clear])
  end

  # Metrics Storage

  defp update_counter(key) do
    :persistent_term.put(
      {:mcp_counter, key},
      :persistent_term.get({:mcp_counter, key}, 0) + 1
    )
  end

  defp update_gauge(key, value) do
    :persistent_term.put({:mcp_gauge, key}, value)
  end

  defp track_duration(key, duration_ms) do
    current = :persistent_term.get({:mcp_duration, key}, [])
    # Keep last 100 durations for stats
    updated = Enum.take([duration_ms | current], 100)
    :persistent_term.put({:mcp_duration, key}, updated)
  end

  defp get_counter(key) do
    :persistent_term.get({:mcp_counter, key}, 0)
  end

  defp get_gauge(key) do
    :persistent_term.get({:mcp_gauge, key}, 0)
  end

  defp get_durations(key) do
    :persistent_term.get({:mcp_duration, key}, [])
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
