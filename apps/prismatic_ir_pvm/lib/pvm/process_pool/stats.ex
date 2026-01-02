defmodule PVM.ProcessPool.Stats do
  @moduledoc """
  Statistics collection and analysis for process pools.

  Provides comprehensive metrics collection, analysis, and reporting
  for pool performance optimization.
  """

  use GenServer

  require Logger

  defmodule State do
    @moduledoc false

    defstruct [
      :pool_name,
      :execution_stats,
      :performance_history,
      :aggregated_metrics,
      :collection_interval
    ]

    @type t :: %__MODULE__{
      pool_name: atom(),
      execution_stats: map(),
      performance_history: list(),
      aggregated_metrics: map(),
      collection_interval: pos_integer()
    }
  end

  @type execution_type :: :single | :batch | :pipeline
  @type execution_result :: :success | :error

  @default_collection_interval 60_000  # 1 minute

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result
  """
  def start_link(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    GenServer.start_link(__MODULE__, opts, name: :"#{pool_name}.Stats")
  end

  @spec record_execution(atom(), execution_type(), non_neg_integer()) :: :ok
  @doc """
  Executes record execution.

    iex> State.record_execution("name_1", arg_1, arg_1)
    result

    iex> State.record_execution("name_2", arg_2, arg_2)
    result

    iex> State.record_execution("name_3", arg_3, arg_3)
    result
  """
  def record_execution(pool_name, execution_type, duration_us) do
    record_execution(pool_name, execution_type, duration_us, :success, 1)
  end

  @spec record_execution(atom(), execution_type(), non_neg_integer(), execution_result()) :: :ok
  def record_execution(pool_name, execution_type, duration_us, result) do
    record_execution(pool_name, execution_type, duration_us, result, 1)
  end

  @spec record_execution(atom(), execution_type(), non_neg_integer(), execution_result(), pos_integer()) :: :ok
  def record_execution(pool_name, execution_type, duration_us, result, batch_size) do
    stats_server = :"#{pool_name}.Stats"
    GenServer.cast(stats_server, {:record_execution, execution_type, duration_us, result, batch_size})
  end

  @spec record_worker_termination(atom(), String.t(), map()) :: :ok
  @doc """
  Executes record worker termination.

    iex> State.record_worker_termination("name_1", "id_1", arg_1)
    result

    iex> State.record_worker_termination("name_2", "id_2", arg_2)
    result

    iex> State.record_worker_termination("name_3", "id_3", arg_3)
    result
  """
  def record_worker_termination(pool_name, worker_id, worker_stats) do
    stats_server = :"#{pool_name}.Stats"
    GenServer.cast(stats_server, {:record_worker_termination, worker_id, worker_stats})
  end

  @spec get_stats(atom()) :: map()
  @doc """
  Gets stats given pool name.

    iex> State.get_stats("name_1")
    {:ok, result}

    iex> State.get_stats("name_2")
    {:ok, result}

    iex> State.get_stats("name_3")
    {:ok, result}
  """
  def get_stats(pool_name) do
    stats_server = :"#{pool_name}.Stats"
    GenServer.call(stats_server, :get_stats)
  end

  @spec get_performance_summary(atom()) :: map()
  @doc """
  Gets performance summary given pool name.

    iex> State.get_performance_summary("name_1")
    {:ok, result}

    iex> State.get_performance_summary("name_2")
    {:ok, result}

    iex> State.get_performance_summary("name_3")
    {:ok, result}
  """
  def get_performance_summary(pool_name) do
    stats_server = :"#{pool_name}.Stats"
    GenServer.call(stats_server, :get_performance_summary)
  end

  @spec get_performance_history(atom()) :: list()
  @doc """
  Gets performance history given pool name.

    iex> State.get_performance_history("name_1")
    {:ok, result}

    iex> State.get_performance_history("name_2")
    {:ok, result}

    iex> State.get_performance_history("name_3")
    {:ok, result}
  """
  def get_performance_history(pool_name) do
    stats_server = :"#{pool_name}.Stats"
    GenServer.call(stats_server, :get_performance_history)
  end

  @spec reset_stats(atom()) :: :ok
  @doc """
  Executes reset stats.

    iex> State.reset_stats("name_1")
    result

    iex> State.reset_stats("name_2")
    result

    iex> State.reset_stats("name_3")
    result
  """
  def reset_stats(pool_name) do
    stats_server = :"#{pool_name}.Stats"
    GenServer.cast(stats_server, :reset_stats)
  end

  # GenServer Callbacks

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> State.init([])
    result

    iex> State.init([])
    result

    iex> State.init([])
    result
  """
  def init(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    collection_interval = Keyword.get(opts, :collection_interval, @default_collection_interval)

    state = %State{
      pool_name: pool_name,
      execution_stats: initial_execution_stats(),
      performance_history: [],
      aggregated_metrics: initial_aggregated_metrics(),
      collection_interval: collection_interval
    }

    # Schedule first collection
    schedule_collection(collection_interval)

    Logger.debug("Stats collector started for pool #{pool_name}")

    {:ok, state}
  end

  @impl GenServer
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> State.handle_call(:value, arg_1, %{})
    result

    iex> State.handle_call(:value, arg_2, %{})
    result

    iex> State.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    current_stats = calculate_current_stats(state)
    {:reply, current_stats, state}
  end

  @impl true
  def handle_call(:get_performance_summary, _from, state) do
    summary = calculate_performance_summary(state)
    {:reply, summary, state}
  end

  @impl true
  def handle_call(:get_performance_history, _from, state) do
    {:reply, state.performance_history, state}
  end

  @impl GenServer
  def handle_cast({:record_execution, execution_type, duration_us, result, batch_size}, state) do
    new_stats = update_execution_stats(state.execution_stats, execution_type, duration_us, result, batch_size)
    new_state = %{state | execution_stats: new_stats}

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_worker_termination, worker_id, worker_stats}, state) do
    Logger.debug("Recording worker termination: #{worker_id}")

    # Aggregate worker stats into overall metrics
    new_aggregated = aggregate_worker_stats(state.aggregated_metrics, worker_stats)
    new_state = %{state | aggregated_metrics: new_aggregated}

    {:noreply, new_state}
  end

  @impl true
  @spec handle_cast(tuple(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast from 5-element tuple and given state.

    iex> State.handle_cast({1, 1, 1, 1, 1}, %{})
    result

    iex> State.handle_cast({2, 2, 2, 2, 2}, %{})
    result

    iex> State.handle_cast({3, 3, 3, 3, 3}, %{})
    result
  """
  def handle_cast(:reset_stats, state) do
    new_state = %{state |
      execution_stats: initial_execution_stats(),
      performance_history: [],
      aggregated_metrics: initial_aggregated_metrics()
    }

    Logger.info("Stats reset for pool #{state.pool_name}")

    {:noreply, new_state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result
  """
  def handle_info(:collect_performance_metrics, state) do
    # Create performance snapshot
    snapshot = create_performance_snapshot(state)

    # Add to history (keep last 100 snapshots)
    new_history = [snapshot | Enum.take(state.performance_history, 99)]

    new_state = %{state | performance_history: new_history}

    # Schedule next collection
    schedule_collection(state.collection_interval)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(message, state) do
    Logger.debug("Stats received unexpected message: #{inspect(message)}")
    {:noreply, state}
  end

  # Private Implementation

  defp initial_execution_stats do
    %{
      single: initial_execution_type_stats(),
      batch: initial_execution_type_stats(),
      pipeline: initial_execution_type_stats()
    }
  end

  defp initial_execution_type_stats do
    %{
      total_count: 0,
      success_count: 0,
      error_count: 0,
      total_duration_us: 0,
      min_duration_us: nil,
      max_duration_us: 0,
      duration_samples: [],
      batch_sizes: []
    }
  end

  defp initial_aggregated_metrics do
    %{
      worker_count: 0,
      total_worker_executions: 0,
      total_cache_hits: 0,
      total_cache_misses: 0,
      total_worker_uptime_ms: 0
    }
  end

  defp update_execution_stats(stats, execution_type, duration_us, result, batch_size) do
    type_stats = Map.get(stats, execution_type, initial_execution_type_stats())

    updated_type_stats = type_stats
    |> Map.update!(:total_count, &(&1 + 1))
    |> Map.update!(:total_duration_us, &(&1 + duration_us))
    |> Map.update!(:max_duration_us, &max(&1, duration_us))
    |> Map.put(:min_duration_us, min(type_stats.min_duration_us || duration_us, duration_us))
    |> update_duration_samples(duration_us)
    |> update_batch_sizes(batch_size)

    updated_type_stats = case result do
      :success ->
        Map.update!(updated_type_stats, :success_count, &(&1 + 1))
      :error ->
        Map.update!(updated_type_stats, :error_count, &(&1 + 1))
    end

    Map.put(stats, execution_type, updated_type_stats)
  end

  defp update_duration_samples(type_stats, duration_us) do
    # Keep only last 1000 samples for percentile calculations
    new_samples = [duration_us | Enum.take(type_stats.duration_samples, 999)]
    Map.put(type_stats, :duration_samples, new_samples)
  end

  defp update_batch_sizes(type_stats, batch_size) when batch_size > 1 do
    # Track batch sizes for batch operations
    new_sizes = [batch_size | Enum.take(type_stats.batch_sizes, 99)]
    Map.put(type_stats, :batch_sizes, new_sizes)
  end

  defp update_batch_sizes(type_stats, _batch_size), do: type_stats

  defp aggregate_worker_stats(aggregated, worker_stats) do
    worker_executions = Map.get(worker_stats, :executions, 0)
    cache_hits = Map.get(worker_stats, :cache_hits, 0)
    cache_misses = Map.get(worker_stats, :cache_misses, 0)

    uptime_ms = case Map.get(worker_stats, :started_at) do
      nil -> 0
      started_at ->
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), started_at, :millisecond)
    end

    aggregated
    |> Map.update!(:worker_count, &(&1 + 1))
    |> Map.update!(:total_worker_executions, &(&1 + worker_executions))
    |> Map.update!(:total_cache_hits, &(&1 + cache_hits))
    |> Map.update!(:total_cache_misses, &(&1 + cache_misses))
    |> Map.update!(:total_worker_uptime_ms, &(&1 + uptime_ms))
  end

  defp calculate_current_stats(state) do
    execution_stats_with_computed = state.execution_stats
    |> Enum.map(fn {execution_type, stats} ->
      computed_stats = add_computed_stats(stats)
      {execution_type, computed_stats}
    end)
    |> Enum.into(%{})

    %{
      pool_name: state.pool_name,
      execution_stats: execution_stats_with_computed,
      aggregated_metrics: add_aggregated_computed_metrics(state.aggregated_metrics),
      collection_interval_ms: state.collection_interval,
      history_count: length(state.performance_history)
    }
  end

  defp add_computed_stats(stats) do
    avg_duration = if stats.total_count > 0 do
      stats.total_duration_us / stats.total_count
    else
      0
    end

    success_rate = if stats.total_count > 0 do
      stats.success_count / stats.total_count
    else
      0
    end

    percentiles = calculate_percentiles(stats.duration_samples)

    throughput_per_second = if stats.total_duration_us > 0 do
      (stats.total_count * 1_000_000) / stats.total_duration_us
    else
      0
    end

    avg_batch_size = if stats.batch_sizes != [] do
      Enum.sum(stats.batch_sizes) / length(stats.batch_sizes)
    else
      1
    end

    Map.merge(stats, %{
      avg_duration_us: avg_duration,
      success_rate: success_rate,
      throughput_per_second: throughput_per_second,
      avg_batch_size: avg_batch_size,
      percentiles: percentiles
    })
  end

  defp add_aggregated_computed_metrics(metrics) do
    avg_worker_uptime_ms = if metrics.worker_count > 0 do
      metrics.total_worker_uptime_ms / metrics.worker_count
    else
      0
    end

    total_cache_requests = metrics.total_cache_hits + metrics.total_cache_misses
    cache_hit_rate = if total_cache_requests > 0 do
      metrics.total_cache_hits / total_cache_requests
    else
      0
    end

    avg_executions_per_worker = if metrics.worker_count > 0 do
      metrics.total_worker_executions / metrics.worker_count
    else
      0
    end

    Map.merge(metrics, %{
      avg_worker_uptime_ms: avg_worker_uptime_ms,
      cache_hit_rate: cache_hit_rate,
      avg_executions_per_worker: avg_executions_per_worker
    })
  end

  defp calculate_percentiles([]), do: %{p50: 0, p95: 0, p99: 0}

  defp calculate_percentiles(samples) do
    sorted_samples = Enum.sort(samples)
    count = length(sorted_samples)

    %{
      p50: percentile_at(sorted_samples, count, 0.50),
      p95: percentile_at(sorted_samples, count, 0.95),
      p99: percentile_at(sorted_samples, count, 0.99)
    }
  end

  defp percentile_at(sorted_samples, count, percentile) do
    index = trunc(count * percentile)
    Enum.at(sorted_samples, min(index, count - 1), 0)
  end

  defp calculate_performance_summary(state) do
    current_stats = calculate_current_stats(state)

    # Calculate trends from history
    trends = calculate_trends(state.performance_history)

    # Overall pool performance metrics
    total_executions = state.execution_stats
    |> Map.values()
    |> Enum.sum_by(& &1.total_count)

    total_duration_us = state.execution_stats
    |> Map.values()
    |> Enum.sum_by(& &1.total_duration_us)

    overall_avg_duration = if total_executions > 0 do
      total_duration_us / total_executions
    else
      0
    end

    overall_throughput = if total_duration_us > 0 do
      (total_executions * 1_000_000) / total_duration_us
    else
      0
    end

    %{
      current_stats: current_stats,
      trends: trends,
      overall_metrics: %{
        total_executions: total_executions,
        overall_avg_duration_us: overall_avg_duration,
        overall_throughput_per_second: overall_throughput,
        uptime_seconds: calculate_uptime_seconds(state.performance_history)
      }
    }
  end

  defp calculate_trends(history) when length(history) < 2, do: %{}

  defp calculate_trends(history) do
    recent_snapshots = Enum.take(history, 10)

    if length(recent_snapshots) >= 2 do
      [latest | older] = recent_snapshots
      oldest = List.last(older)

      throughput_trend = calculate_trend(
        oldest.overall_throughput_per_second,
        latest.overall_throughput_per_second
      )

      avg_duration_trend = calculate_trend(
        oldest.overall_avg_duration_us,
        latest.overall_avg_duration_us
      )

      %{
        throughput_trend: throughput_trend,
        avg_duration_trend: avg_duration_trend,
        sample_period_seconds: DateTime.diff(latest.timestamp, oldest.timestamp)
      }
    else
      %{}
    end
  end

  defp calculate_trend(old_value, new_value) when old_value > 0 do
    ((new_value - old_value) / old_value) * 100
  end

  defp calculate_trend(_old_value, _new_value), do: 0

  defp calculate_uptime_seconds([]), do: 0

  defp calculate_uptime_seconds(history) do
    oldest_snapshot = List.last(history)
    latest_snapshot = hd(history)

    DateTime.diff(latest_snapshot.timestamp, oldest_snapshot.timestamp)
  end

  defp create_performance_snapshot(state) do
    total_executions = state.execution_stats
    |> Map.values()
    |> Enum.sum_by(& &1.total_count)

    total_duration_us = state.execution_stats
    |> Map.values()
    |> Enum.sum_by(& &1.total_duration_us)

    overall_avg_duration = if total_executions > 0 do
      total_duration_us / total_executions
    else
      0
    end

    overall_throughput = if total_duration_us > 0 do
      (total_executions * 1_000_000) / total_duration_us
    else
      0
    end

    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      total_executions: total_executions,
      overall_avg_duration_us: overall_avg_duration,
      overall_throughput_per_second: overall_throughput,
      worker_count: state.aggregated_metrics.worker_count,
      cache_hit_rate: state.aggregated_metrics.total_cache_hits /
        max(1, state.aggregated_metrics.total_cache_hits + state.aggregated_metrics.total_cache_misses)
    }
  end

  defp schedule_collection(interval) do
    Process.send_after(self(), :collect_performance_metrics, interval)
  end
end
