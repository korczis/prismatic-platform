defmodule Prismatic.Performance.PerformanceMonitor do
  @moduledoc """
  Central performance monitoring and telemetry collection.

  Aggregates performance metrics from all optimization components:
  - Investigation execution times
  - Cache hit rates and performance
  - Query performance statistics
  - Browser pool utilization
  - Agent execution metrics

  ## Telemetry Events

  Attaches to:
  - `[:prismatic, :performance, :investigation, :complete]`
  - `[:prismatic, :performance, :agent, :complete]`
  - `[:prismatic, :performance, :query, :execute]`
  - `[:prismatic, :performance, :cache, :access]`

  ## Metrics Export

  Exposes metrics in multiple formats:
  - Prometheus format for monitoring systems
  - JSON API for dashboards
  - Real-time LiveView updates

  ## Examples

      # Record investigation completion
      PerformanceMonitor.record_investigation(%{
        investigation_id: "inv-123",
        duration: 12_500,
        cached: false
      })

      # Get current metrics
      {:ok, metrics} = PerformanceMonitor.get_metrics()
      # => %{
      #   investigations: %{
      #     total: 1250,
      #     avg_duration: 12_300,
      #     p50: 11_000,
      #     p95: 18_000,
      #     p99: 25_000
      #   },
      #   cache: %{hit_rate: 92.5, ...},
      #   queries: %{avg_duration: 45, ...}
      # }
  """

  use GenServer
  require Logger

  @metrics_window :timer.minutes(10)

  ## Client API

  @doc """
  Start the performance monitor GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record investigation execution metrics.
  """
  @spec record_investigation(map()) :: :ok
  def record_investigation(metrics) do
    GenServer.cast(__MODULE__, {:record_investigation, metrics})
  end

  @doc """
  Record agent execution metrics.
  """
  @spec record_agent(atom(), map()) :: :ok
  def record_agent(agent_name, metrics) do
    GenServer.cast(__MODULE__, {:record_agent, agent_name, metrics})
  end

  @doc """
  Get comprehensive performance metrics.
  """
  @spec get_metrics() :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  @doc """
  Get metrics in Prometheus format.
  """
  @spec get_prometheus_metrics() :: {:ok, String.t()}
  def get_prometheus_metrics do
    GenServer.call(__MODULE__, :get_prometheus_metrics, 30_000)
  end

  @doc """
  Reset all metrics (useful for testing).
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Create ETS tables for metrics storage
    investigations_table =
      :ets.new(:performance_investigations, [
        :ordered_set,
        :public,
        :named_table,
        write_concurrency: true
      ])

    agents_table =
      :ets.new(:performance_agents, [
        :bag,
        :public,
        :named_table,
        write_concurrency: true
      ])

    queries_table =
      :ets.new(:performance_queries, [
        :ordered_set,
        :public,
        :named_table,
        write_concurrency: true
      ])

    state = %{
      investigations_table: investigations_table,
      agents_table: agents_table,
      queries_table: queries_table,
      start_time: System.monotonic_time(:millisecond),
      investigation_count: 0,
      agent_count: 0,
      query_count: 0
    }

    Logger.info("Performance monitor initialized")
    {:ok, state}
  end

  @impl true
  def handle_cast({:record_investigation, metrics}, state) do
    timestamp = System.monotonic_time(:millisecond)

    :ets.insert(state.investigations_table, {
      timestamp,
      metrics.investigation_id,
      metrics.duration,
      Map.get(metrics, :cached, false),
      Map.get(metrics, :success, true)
    })

    # Cleanup old metrics outside window
    cleanup_old_metrics(state.investigations_table, timestamp)

    new_state = %{state | investigation_count: state.investigation_count + 1}
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_agent, agent_name, metrics}, state) do
    timestamp = System.monotonic_time(:millisecond)

    :ets.insert(state.agents_table, {
      agent_name,
      timestamp,
      Map.get(metrics, :duration, 0),
      Map.get(metrics, :success, true)
    })

    new_state = %{state | agent_count: state.agent_count + 1}
    {:noreply, new_state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      investigations: calculate_investigation_metrics(state),
      agents: calculate_agent_metrics(state),
      queries: calculate_query_metrics(state),
      system: calculate_system_metrics(state),
      uptime_ms: System.monotonic_time(:millisecond) - state.start_time
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call(:get_prometheus_metrics, _from, state) do
    {:ok, metrics} =
      handle_call(:get_metrics, nil, state)
      |> elem(1)

    prometheus_format = format_prometheus_metrics(metrics)
    {:reply, {:ok, prometheus_format}, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(state.investigations_table)
    :ets.delete_all_objects(state.agents_table)
    :ets.delete_all_objects(state.queries_table)

    new_state = %{
      state
      | start_time: System.monotonic_time(:millisecond),
        investigation_count: 0,
        agent_count: 0,
        query_count: 0
    }

    {:reply, :ok, new_state}
  end

  ## Private Functions - Metrics Calculation

  defp calculate_investigation_metrics(state) do
    investigations = :ets.tab2list(state.investigations_table)

    if Enum.empty?(investigations) do
      %{
        total: 0,
        avg_duration: 0,
        p50: 0,
        p95: 0,
        p99: 0,
        cache_hit_rate: 0.0,
        success_rate: 0.0
      }
    else
      durations =
        Enum.map(investigations, fn {_ts, _id, duration, _cached, _success} ->
          duration
        end)

      cached_count =
        Enum.count(investigations, fn {_ts, _id, _dur, cached, _success} ->
          cached
        end)

      successful_count =
        Enum.count(investigations, fn {_ts, _id, _dur, _cached, success} ->
          success
        end)

      %{
        total: length(investigations),
        avg_duration: trunc(Enum.sum(durations) / length(durations)),
        p50: calculate_percentile(durations, 50),
        p95: calculate_percentile(durations, 95),
        p99: calculate_percentile(durations, 99),
        cache_hit_rate: Float.round(cached_count / length(investigations) * 100, 2),
        success_rate: Float.round(successful_count / length(investigations) * 100, 2)
      }
    end
  end

  defp calculate_agent_metrics(state) do
    agents = :ets.tab2list(state.agents_table)

    # Group by agent name
    agent_groups = Enum.group_by(agents, fn {name, _ts, _dur, _success} -> name end)

    agent_stats =
      Enum.map(agent_groups, fn {agent_name, executions} ->
        durations = Enum.map(executions, fn {_name, _ts, duration, _success} -> duration end)
        successes = Enum.count(executions, fn {_name, _ts, _dur, success} -> success end)

        {agent_name,
         %{
           executions: length(executions),
           avg_duration:
             if(durations != [],
               do: trunc(Enum.sum(durations) / length(durations)),
               else: 0
             ),
           p95: calculate_percentile(durations, 95),
           success_rate: Float.round(successes / length(executions) * 100, 2)
         }}
      end)
      |> Map.new()

    %{
      total_executions: length(agents),
      by_agent: agent_stats
    }
  end

  defp calculate_query_metrics(_state) do
    # Integrate with QueryOptimizer stats
    case Prismatic.Performance.QueryOptimizer.stats() do
      {:ok, stats} -> stats
      {:error, _} -> %{total_queries: 0, cache_hit_rate: 0.0}
    end
  end

  defp calculate_system_metrics(_state) do
    %{
      memory_total: :erlang.memory(:total),
      memory_processes: :erlang.memory(:processes),
      memory_ets: :erlang.memory(:ets),
      process_count: :erlang.system_info(:process_count),
      run_queue: :erlang.statistics(:run_queue)
    }
  end

  defp calculate_percentile(values, percentile) when is_list(values) and length(values) > 0 do
    sorted = Enum.sort(values)
    index = trunc(length(sorted) * percentile / 100)
    Enum.at(sorted, index, 0)
  end

  defp calculate_percentile(_values, _percentile), do: 0

  defp cleanup_old_metrics(table, current_timestamp) do
    cutoff = current_timestamp - @metrics_window
    :ets.select_delete(table, [{{:"$1", :_, :_, :_, :_}, [{:<, :"$1", cutoff}], [true]}])
  end

  ## Telemetry Integration

  defp attach_telemetry_handlers do
    events = [
      [:prismatic, :performance, :investigation, :complete],
      [:prismatic, :performance, :agent, :complete],
      [:prismatic, :performance, :query, :execute]
    ]

    :telemetry.attach_many(
      "performance-monitor-handler",
      events,
      &handle_telemetry_event/4,
      nil
    )

    Logger.debug("Attached telemetry handlers for performance monitoring")
  end

  @doc false
  def handle_telemetry_event(
         [:prismatic, :performance, :investigation, :complete],
         measurements,
         metadata,
         _config
       ) do
    record_investigation(%{
      investigation_id: Map.get(metadata, :investigation_id),
      duration: Map.get(measurements, :duration),
      cached: Map.get(metadata, :cached),
      success: Map.get(metadata, :success)
    })
  end

  def handle_telemetry_event(
         [:prismatic, :performance, :agent, :complete],
         measurements,
         metadata,
         _config
       ) do
    record_agent(Map.get(metadata, :agent), %{
      duration: Map.get(measurements, :duration),
      success: Map.get(metadata, :success)
    })
  end

  def handle_telemetry_event(
         [:prismatic, :performance, :query, :execute],
         measurements,
         _metadata,
         _config
       ) do
    # Query metrics handled by QueryOptimizer directly
    Logger.debug("Query executed in #{Map.get(measurements, :duration)}ms")
  end

  def handle_telemetry_event(_event, _measurements, _metadata, _config) do
    :ok
  end

  ## Prometheus Format

  defp format_prometheus_metrics(metrics) do
    """
    # HELP prismatic_investigations_total Total number of investigations
    # TYPE prismatic_investigations_total counter
    prismatic_investigations_total #{metrics.investigations.total}

    # HELP prismatic_investigation_duration_milliseconds Investigation duration
    # TYPE prismatic_investigation_duration_milliseconds summary
    prismatic_investigation_duration_milliseconds{quantile="0.5"} #{metrics.investigations.p50}
    prismatic_investigation_duration_milliseconds{quantile="0.95"} #{metrics.investigations.p95}
    prismatic_investigation_duration_milliseconds{quantile="0.99"} #{metrics.investigations.p99}
    prismatic_investigation_duration_milliseconds_sum #{metrics.investigations.total * metrics.investigations.avg_duration}
    prismatic_investigation_duration_milliseconds_count #{metrics.investigations.total}

    # HELP prismatic_cache_hit_rate Cache hit rate percentage
    # TYPE prismatic_cache_hit_rate gauge
    prismatic_cache_hit_rate #{metrics.investigations.cache_hit_rate}

    # HELP prismatic_success_rate Investigation success rate percentage
    # TYPE prismatic_success_rate gauge
    prismatic_success_rate #{metrics.investigations.success_rate}

    # HELP prismatic_memory_bytes Memory usage in bytes
    # TYPE prismatic_memory_bytes gauge
    prismatic_memory_bytes{type="total"} #{metrics.system.memory_total}
    prismatic_memory_bytes{type="processes"} #{metrics.system.memory_processes}
    prismatic_memory_bytes{type="ets"} #{metrics.system.memory_ets}
    """
  end
end
