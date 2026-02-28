defmodule PrismaticWeb.DevTools.PerformanceMonitor do
  @moduledoc """
  Performance monitoring for DevTools operations.

  Tracks:
  - Response times (sub-100ms target)
  - Memory usage
  - Error rates
  - Call frequencies
  - Performance trends
  """

  use GenServer

  require Logger

  @performance_table :dev_tool_performance
  @performance_history_table :dev_tool_performance_history
  @max_history_entries 1000

  @type performance_metric :: %{
          tool_slug: String.t(),
          operation: atom(),
          duration_us: non_neg_integer(),
          memory_bytes: non_neg_integer(),
          result: :ok | :error,
          timestamp: DateTime.t()
        }

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Public API

  @spec record_operation(module(), atom(), non_neg_integer(), term()) :: :ok
  def record_operation(tool_module, operation, duration_us, result) do
    case GenServer.whereis(__MODULE__) do
      nil -> :ok
      _pid -> GenServer.cast(__MODULE__, {:record_operation, tool_module, operation, duration_us, result})
    end
  end

  @spec get_tool_metrics(String.t()) :: map()
  def get_tool_metrics(tool_slug) when is_binary(tool_slug) do
    case :ets.whereis(@performance_table) do
      :undefined ->
        default_metrics()

      _ref ->
        case :ets.lookup(@performance_table, tool_slug) do
          [{^tool_slug, metrics}] -> metrics
          [] -> default_metrics()
        end
    end
  end

  @spec get_performance_summary() :: map()
  def get_performance_summary do
    case :ets.whereis(@performance_table) do
      :undefined ->
        %{total_tools: 0, avg_response_time: 0, total_calls: 0, error_rate: 0.0}

      _ref ->
        all_metrics = :ets.tab2list(@performance_table)

        if all_metrics == [] do
          %{total_tools: 0, avg_response_time: 0, total_calls: 0, error_rate: 0.0}
        else
          calculate_summary(all_metrics)
        end
    end
  end

  @spec get_performance_history(String.t(), non_neg_integer()) :: [performance_metric()]
  def get_performance_history(tool_slug, limit \\ 100) do
    case :ets.whereis(@performance_history_table) do
      :undefined ->
        []

      _ref ->
        @performance_history_table
        |> :ets.match({{tool_slug, :"$1"}, :"$2"})
        |> Enum.sort_by(fn [timestamp, _metric] -> timestamp end, :desc)
        |> Enum.take(limit)
        |> Enum.map(fn [_timestamp, metric] -> metric end)
    end
  end

  @spec get_slow_operations(non_neg_integer()) :: [performance_metric()]
  def get_slow_operations(threshold_ms \\ 100) do
    threshold_us = threshold_ms * 1000

    case :ets.whereis(@performance_history_table) do
      :undefined ->
        []

      _ref ->
        @performance_history_table
        |> :ets.tab2list()
        |> Enum.map(fn {_key, metric} -> metric end)
        |> Enum.filter(fn metric -> metric.duration_us > threshold_us end)
        |> Enum.sort_by(& &1.duration_us, :desc)
        |> Enum.take(50)
    end
  end

  @spec reset_metrics(String.t()) :: :ok
  def reset_metrics(tool_slug) do
    GenServer.cast(__MODULE__, {:reset_metrics, tool_slug})
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    init_tables()
    schedule_cleanup()
    {:ok, %{}}
  end

  @impl true
  def handle_cast({:record_operation, tool_module, operation, duration_us, result}, state) do
    tool_slug = extract_tool_slug(tool_module)
    memory_usage = :erlang.memory(:processes)

    # Record individual metric
    metric = %{
      tool_slug: tool_slug,
      operation: operation,
      duration_us: duration_us,
      memory_bytes: memory_usage,
      result: normalize_result(result),
      timestamp: DateTime.utc_now()
    }

    # Store in history
    history_key = {tool_slug, System.monotonic_time()}
    :ets.insert(@performance_history_table, {history_key, metric})

    # Update aggregated metrics
    update_aggregated_metrics(tool_slug, metric)

    # Alert on slow operations
    # > 100ms
    if duration_us > 100_000 do
      Logger.warning("[PerformanceMonitor] Slow operation: #{tool_slug}.#{operation} took #{duration_us / 1000}ms")
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:reset_metrics, tool_slug}, state) do
    :ets.delete(@performance_table, tool_slug)

    # Remove from history
    pattern = {{tool_slug, :"$1"}, :"$2"}
    :ets.match_delete(@performance_history_table, pattern)

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_old_entries, state) do
    cleanup_old_entries()
    schedule_cleanup()
    {:noreply, state}
  end

  # Private functions

  defp init_tables do
    for table <- [@performance_table, @performance_history_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:named_table, :public, :set, {:read_concurrency, true}])

        _ref ->
          table
      end
    end
  end

  defp extract_tool_slug(tool_module) do
    tool_module
    |> Module.split()
    |> List.last()
    |> Macro.underscore()
  end

  defp normalize_result({:ok, _}), do: :ok
  defp normalize_result({:error, _}), do: :error
  defp normalize_result(:ok), do: :ok
  defp normalize_result(_), do: :error

  defp update_aggregated_metrics(tool_slug, metric) do
    current_metrics = get_tool_metrics(tool_slug)

    new_total_calls = current_metrics.total_calls + 1
    new_total_duration = current_metrics.total_duration_us + metric.duration_us
    new_avg_response_time = div(new_total_duration, new_total_calls)

    error_count =
      if metric.result == :error do
        current_metrics.error_count + 1
      else
        current_metrics.error_count
      end

    new_error_rate = error_count / new_total_calls * 100

    updated_metrics = %{
      tool_slug: tool_slug,
      total_calls: new_total_calls,
      total_duration_us: new_total_duration,
      avg_response_time: new_avg_response_time,
      error_count: error_count,
      error_rate: Float.round(new_error_rate, 2),
      last_called: DateTime.utc_now(),
      peak_duration_us: max(current_metrics.peak_duration_us, metric.duration_us),
      memory_usage_bytes: metric.memory_bytes
    }

    :ets.insert(@performance_table, {tool_slug, updated_metrics})
  end

  defp default_metrics do
    %{
      tool_slug: "",
      total_calls: 0,
      total_duration_us: 0,
      avg_response_time: 0,
      error_count: 0,
      error_rate: 0.0,
      last_called: nil,
      peak_duration_us: 0,
      memory_usage_bytes: 0
    }
  end

  defp calculate_summary(all_metrics) do
    {total_calls, total_duration, total_errors} =
      Enum.reduce(all_metrics, {0, 0, 0}, fn {_tool, metrics}, {calls, duration, errors} ->
        {
          calls + metrics.total_calls,
          duration + metrics.total_duration_us,
          errors + metrics.error_count
        }
      end)

    avg_response_time = if total_calls > 0, do: div(total_duration, total_calls), else: 0
    error_rate = if total_calls > 0, do: total_errors / total_calls * 100, else: 0.0

    %{
      total_tools: length(all_metrics),
      avg_response_time: avg_response_time,
      total_calls: total_calls,
      error_rate: Float.round(error_rate, 2)
    }
  end

  defp schedule_cleanup do
    # 5 minutes
    Process.send_after(self(), :cleanup_old_entries, 300_000)
  end

  defp cleanup_old_entries do
    # Keep last hour
    cutoff = DateTime.add(DateTime.utc_now(), -3600)

    @performance_history_table
    |> :ets.tab2list()
    |> Enum.each(fn {{_tool_slug, timestamp}, metric} ->
      if DateTime.before?(metric.timestamp, cutoff) do
        :ets.delete(@performance_history_table, {metric.tool_slug, timestamp})
      end
    end)

    # Also limit total entries
    total_entries = :ets.info(@performance_history_table, :size)

    if total_entries > @max_history_entries do
      excess = total_entries - @max_history_entries

      @performance_history_table
      |> :ets.tab2list()
      |> Enum.sort_by(fn {{_tool_slug, timestamp}, _metric} -> timestamp end)
      |> Enum.take(excess)
      |> Enum.each(fn {key, _metric} ->
        :ets.delete(@performance_history_table, key)
      end)
    end
  end
end
