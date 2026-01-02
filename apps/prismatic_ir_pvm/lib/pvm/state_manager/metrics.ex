defmodule PVM.StateManager.Metrics do
  @moduledoc """
  Performance metrics collection for StateManager.

  Tracks operation latencies, cache performance, and resource utilization
  to provide insights for optimization.
  """

  require Logger

  @metrics_table :pvm_state_manager_metrics

  @doc """
  Initializes metrics for an execution.
  """
  @spec init(String.t()) :: map()
  @doc """
  Initializes  given execution id.

    iex> PVM.StateManager.Metrics.init("id_1")
    result

    iex> PVM.StateManager.Metrics.init("id_2")
    result

    iex> PVM.StateManager.Metrics.init("id_3")
    result
  """
  def init(execution_id) do
    ensure_metrics_table()

    initial_metrics = %{
      execution_id: execution_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      operations: %{
        read: %{count: 0, total_time_us: 0, avg_time_us: 0, min_time_us: nil, max_time_us: 0},
        write: %{count: 0, total_time_us: 0, avg_time_us: 0, min_time_us: nil, max_time_us: 0},
        batch: %{count: 0, total_time_us: 0, avg_time_us: 0, min_time_us: nil, max_time_us: 0},
        snapshot: %{count: 0, total_time_us: 0, avg_time_us: 0, min_time_us: nil, max_time_us: 0},
        restore: %{count: 0, total_time_us: 0, avg_time_us: 0, min_time_us: nil, max_time_us: 0}
      },
      cache: %{
        hits: 0,
        misses: 0,
        hit_ratio: 0.0
      }
    }

    :ets.insert(@metrics_table, {execution_id, initial_metrics})

    initial_metrics
  end

  @doc """
  Records an operation metric.
  """
  @spec record_operation(String.t(), atom(), integer()) :: :ok
  @doc """
  Executes record operation.

    iex> PVM.StateManager.Metrics.record_operation("id_1", arg_1, arg_1)
    result

    iex> PVM.StateManager.Metrics.record_operation("id_2", arg_2, arg_2)
    result

    iex> PVM.StateManager.Metrics.record_operation("id_3", arg_3, arg_3)
    result
  """
  def record_operation(execution_id, operation, duration_us) do
    ensure_metrics_table()

    case :ets.lookup(@metrics_table, execution_id) do
      [{^execution_id, metrics}] ->
        updated_metrics = update_operation_metrics(metrics, operation, duration_us)
        :ets.insert(@metrics_table, {execution_id, updated_metrics})

      [] ->
        # Initialize if not found
        metrics = init(execution_id)
        updated_metrics = update_operation_metrics(metrics, operation, duration_us)
        :ets.insert(@metrics_table, {execution_id, updated_metrics})
    end

    :ok
  end

  @doc """
  Records cache metrics.
  """
  @spec record_cache(String.t(), atom()) :: :ok
  @doc """
  Executes record cache.

    iex> PVM.StateManager.Metrics.record_cache("id_1", arg_1)
    result

    iex> PVM.StateManager.Metrics.record_cache("id_2", arg_2)
    result

    iex> PVM.StateManager.Metrics.record_cache("id_3", arg_3)
    result
  """
  def record_cache(execution_id, hit_or_miss) do
    ensure_metrics_table()

    case :ets.lookup(@metrics_table, execution_id) do
      [{^execution_id, metrics}] ->
        updated_metrics = update_cache_metrics(metrics, hit_or_miss)
        :ets.insert(@metrics_table, {execution_id, updated_metrics})

      [] ->
        # Initialize if not found
        metrics = init(execution_id)
        updated_metrics = update_cache_metrics(metrics, hit_or_miss)
        :ets.insert(@metrics_table, {execution_id, updated_metrics})
    end

    :ok
  end

  @doc """
  Gets current metrics for an execution.
  """
  @spec get_current(String.t()) :: map()
  @doc """
  Gets current given execution id.

    iex> PVM.StateManager.Metrics.get_current("id_1")
    {:ok, result}

    iex> PVM.StateManager.Metrics.get_current("id_2")
    {:ok, result}

    iex> PVM.StateManager.Metrics.get_current("id_3")
    {:ok, result}
  """
  def get_current(execution_id) do
    ensure_metrics_table()

    case :ets.lookup(@metrics_table, execution_id) do
      [{^execution_id, metrics}] ->
        add_computed_metrics(metrics)

      [] ->
        %{error: :not_found}
    end
  end

  @doc """
  Gets all metrics for all executions.
  """
  @spec get_all() :: list(map())
  def get_all do
    ensure_metrics_table()

    @metrics_table
    |> :ets.tab2list()
    |> Enum.map(fn {_execution_id, metrics} -> add_computed_metrics(metrics) end)
  end

  @doc """
  Cleans up metrics for an execution.
  """
  @spec cleanup(String.t()) :: :ok
  @doc """
  Executes cleanup.

    iex> PVM.StateManager.Metrics.cleanup("id_1")
    result

    iex> PVM.StateManager.Metrics.cleanup("id_2")
    result

    iex> PVM.StateManager.Metrics.cleanup("id_3")
    result
  """
  def cleanup(execution_id) do
    if :ets.info(@metrics_table) != :undefined do
      :ets.delete(@metrics_table, execution_id)
    end

    :ok
  end

  @doc """
  Gets performance summary across all executions.
  """
  @spec get_performance_summary() :: map()
  def get_performance_summary do
    all_metrics = get_all()

    %{
      total_executions: length(all_metrics),
      aggregate_operations: aggregate_operation_metrics(all_metrics),
      aggregate_cache: aggregate_cache_metrics(all_metrics),
      performance_percentiles: calculate_percentiles(all_metrics)
    }
  end

  # Private Implementation

  defp ensure_metrics_table do
    case :ets.info(@metrics_table) do
      :undefined ->
        :ets.new(@metrics_table, [
          :set,
          :public,
          :named_table,
          {:read_concurrency, true},
          {:write_concurrency, true}
        ])

      _ ->
        @metrics_table
    end
  end

  defp update_operation_metrics(metrics, operation, duration_us) do
    operation_metrics = get_in(metrics, [:operations, operation])

    updated_operation_metrics = %{
      count: operation_metrics.count + 1,
      total_time_us: operation_metrics.total_time_us + duration_us,
      avg_time_us: calculate_avg_time(operation_metrics.total_time_us + duration_us, operation_metrics.count + 1),
      min_time_us: calculate_min_time(operation_metrics.min_time_us, duration_us),
      max_time_us: max(operation_metrics.max_time_us, duration_us)
    }

    put_in(metrics, [:operations, operation], updated_operation_metrics)
  end

  defp update_cache_metrics(metrics, hit_or_miss) do
    cache_metrics = metrics.cache

    updated_cache_metrics = case hit_or_miss do
      :hit ->
        new_hits = cache_metrics.hits + 1
        %{cache_metrics | hits: new_hits, hit_ratio: calculate_hit_ratio(new_hits, cache_metrics.misses)}

      :miss ->
        new_misses = cache_metrics.misses + 1
        %{cache_metrics | misses: new_misses, hit_ratio: calculate_hit_ratio(cache_metrics.hits, new_misses)}
    end

    %{metrics | cache: updated_cache_metrics}
  end

  defp calculate_avg_time(total_time, count) when count > 0 do
    total_time / count
  end

  defp calculate_avg_time(_total_time, _count), do: 0

  defp calculate_min_time(nil, duration_us), do: duration_us
  defp calculate_min_time(current_min, duration_us), do: min(current_min, duration_us)

  defp calculate_hit_ratio(hits, misses) do
    total = hits + misses

    if total > 0 do
      hits / total
    else
      0.0
    end
  end

  defp add_computed_metrics(metrics) do
    Map.merge(metrics, %{
      uptime_ms: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), metrics.started_at, :millisecond),
      total_operations: calculate_total_operations(metrics.operations),
      avg_latency_us: calculate_avg_latency(metrics.operations),
      operations_per_second: calculate_ops_per_second(metrics)
    })
  end

  defp calculate_total_operations(operations) do
    operations
    |> Map.values()
    |> Enum.sum_by(& &1.count)
  end

  defp calculate_avg_latency(operations) do
    total_time = operations |> Map.values() |> Enum.sum_by(& &1.total_time_us)
    total_ops = calculate_total_operations(operations)

    if total_ops > 0 do
      total_time / total_ops
    else
      0
    end
  end

  defp calculate_ops_per_second(metrics) do
    uptime_seconds = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), metrics.started_at, :millisecond) / 1000.0
    total_ops = calculate_total_operations(metrics.operations)

    if uptime_seconds > 0 do
      total_ops / uptime_seconds
    else
      0
    end
  end

  defp aggregate_operation_metrics(all_metrics) do
    all_metrics
    |> Enum.flat_map(fn metrics -> Map.values(metrics.operations) end)
    |> Enum.reduce(%{count: 0, total_time_us: 0}, fn op_metrics, acc ->
      %{
        count: acc.count + op_metrics.count,
        total_time_us: acc.total_time_us + op_metrics.total_time_us
      }
    end)
  end

  defp aggregate_cache_metrics(all_metrics) do
    all_metrics
    |> Enum.reduce(%{hits: 0, misses: 0}, fn metrics, acc ->
      %{
        hits: acc.hits + metrics.cache.hits,
        misses: acc.misses + metrics.cache.misses
      }
    end)
    |> then(fn aggregated ->
      Map.put(aggregated, :hit_ratio, calculate_hit_ratio(aggregated.hits, aggregated.misses))
    end)
  end

  defp calculate_percentiles(all_metrics) do
    latencies = all_metrics
    |> Enum.flat_map(fn metrics ->
      metrics.operations
      |> Map.values()
      |> Enum.map(& &1.avg_time_us)
      |> Enum.filter(& &1 > 0)
    end)
    |> Enum.sort()

    case latencies do
      [] ->
        %{p50: 0, p95: 0, p99: 0}

      sorted_latencies ->
        len = length(sorted_latencies)
        %{
          p50: Enum.at(sorted_latencies, trunc(len * 0.5)),
          p95: Enum.at(sorted_latencies, trunc(len * 0.95)),
          p99: Enum.at(sorted_latencies, trunc(len * 0.99))
        }
    end
  end
end
