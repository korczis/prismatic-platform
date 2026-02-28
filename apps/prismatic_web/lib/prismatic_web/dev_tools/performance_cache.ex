defmodule PrismaticWeb.DevTools.PerformanceCache do
  @moduledoc """
  High-performance ETS-based cache for dashboard performance optimization.

  Eliminates 60+ individual queries by pre-aggregating all dashboard data
  into a single ETS table with sub-millisecond access times.

  Features:
  - Aggregated dashboard data in single query
  - Background refresh every 30 seconds
  - Version-based cache invalidation
  - Circuit breaker for failed operations
  - Telemetry events for monitoring
  """

  use GenServer

  require Logger

  @cache_table :dev_tools_performance_cache
  # 30 seconds
  @refresh_interval 30_000
  @circuit_breaker_threshold 3
  # 1 minute
  @circuit_breaker_timeout 60_000

  @type cache_key ::
          :dashboard_summary
          | :doc_stats
          | :test_stats
          | :coverage_stats
          | :performance_summary
          | :tools_with_summaries

  @type cache_entry :: %{
          key: cache_key(),
          data: any(),
          version: String.t(),
          timestamp: DateTime.t(),
          ttl: non_neg_integer()
        }

  defstruct [
    :table,
    :refresh_timer,
    circuit_breaker_failures: 0,
    circuit_breaker_open: false,
    circuit_breaker_reset_timer: nil,
    stats: %{
      cache_hits: 0,
      cache_misses: 0,
      refresh_count: 0,
      error_count: 0
    }
  ]

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Public API

  @spec get_dashboard_data() :: {:ok, map()} | {:error, term()}
  def get_dashboard_data do
    case get_cached(:dashboard_summary) do
      {:ok, data} ->
        {:ok, data}

      {:error, :cache_miss} ->
        # Fallback to building data on-demand (slower path)
        build_dashboard_data()

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_doc_stats() :: {:ok, map()} | {:error, term()}
  def get_doc_stats do
    case get_cached(:doc_stats) do
      {:ok, data} -> {:ok, data}
      {:error, :cache_miss} -> fallback_doc_stats()
      {:error, reason} -> {:error, reason}
    end
  end

  @spec get_tools_with_summaries() :: {:ok, [map()]} | {:error, term()}
  def get_tools_with_summaries do
    case get_cached(:tools_with_summaries) do
      {:ok, data} -> {:ok, data}
      {:error, :cache_miss} -> fallback_tools_with_summaries()
      {:error, reason} -> {:error, reason}
    end
  end

  @spec force_refresh() :: :ok
  def force_refresh do
    GenServer.cast(__MODULE__, :force_refresh)
  end

  @spec get_cache_stats() :: map()
  def get_cache_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @spec invalidate(cache_key() | :all) :: :ok
  def invalidate(key_or_all) do
    GenServer.cast(__MODULE__, {:invalidate, key_or_all})
  end

  # Private API

  defp get_cached(key) do
    case :ets.whereis(@cache_table) do
      :undefined ->
        {:error, :cache_not_available}

      _ref ->
        case :ets.lookup(@cache_table, key) do
          [{^key, entry}] ->
            if cache_entry_valid?(entry) do
              emit_telemetry(:cache_hit, %{key: key})
              GenServer.cast(__MODULE__, {:increment_hit})
              {:ok, entry.data}
            else
              emit_telemetry(:cache_expired, %{key: key})
              GenServer.cast(__MODULE__, {:increment_miss})
              {:error, :cache_miss}
            end

          [] ->
            emit_telemetry(:cache_miss, %{key: key})
            GenServer.cast(__MODULE__, {:increment_miss})
            {:error, :cache_miss}
        end
    end
  end

  defp cache_entry_valid?(%{timestamp: timestamp, ttl: ttl}) do
    DateTime.diff(DateTime.utc_now(), timestamp, :millisecond) < ttl
  end

  defp build_dashboard_data do
    with {:ok, doc_stats} <- safe_get_doc_stats(),
         {:ok, tools_with_summaries} <- safe_get_tools_with_summaries() do
      data = %{
        doc_stats: doc_stats,
        tools: tools_with_summaries,
        timestamp: DateTime.utc_now()
      }

      {:ok, data}
    else
      {:error, reason} ->
        Logger.warning("[PerformanceCache] Failed to build dashboard data: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp safe_get_doc_stats do
    stats = PrismaticWeb.DevTools.DocBrowser.get_stats()

    spec_coverage =
      if stats.total_functions > 0 do
        Float.round(stats.specs_count / stats.total_functions * 100.0, 1)
      else
        0.0
      end

    {:ok, Map.put(stats, :spec_coverage, spec_coverage)}
  rescue
    error ->
      Logger.warning("[PerformanceCache] DocBrowser.get_stats failed: #{inspect(error)}")
      {:error, :doc_stats_failed}
  end

  defp safe_get_tools_with_summaries do
    tools = PrismaticWeb.DevTools.Registry.list_tools()

    # Use parallel Task.async_stream for tool summaries
    tools_with_summaries =
      tools
      |> Task.async_stream(
        fn tool ->
          summary =
            case tool.module.get_summary() do
              {:ok, s} -> s
              _ -> %{}
            end

          Map.put(tool, :summary, summary)
        end,
        max_concurrency: System.schedulers_online() * 2,
        timeout: 5_000,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, :timeout} -> %{error: :timeout}
      end)
      |> Enum.reject(&Map.has_key?(&1, :error))

    {:ok, tools_with_summaries}
  rescue
    error ->
      Logger.warning("[PerformanceCache] Tools with summaries failed: #{inspect(error)}")
      {:error, :tools_summaries_failed}
  end

  defp fallback_doc_stats do
    case safe_get_doc_stats() do
      {:ok, data} ->
        {:ok, data}

      {:error, _} ->
        {:ok,
         %{
           total_modules: 0,
           documented_modules: 0,
           total_functions: 0,
           specs_count: 0,
           total_apps: 0,
           spec_coverage: 0.0
         }}
    end
  end

  defp fallback_tools_with_summaries do
    case safe_get_tools_with_summaries() do
      {:ok, data} -> {:ok, data}
      {:error, _} -> {:ok, []}
    end
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_web, :dev_tools, :performance_cache, event],
      %{count: 1},
      metadata
    )
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    # Create ETS table with optimized settings
    table =
      :ets.new(@cache_table, [
        :named_table,
        :public,
        :set,
        {:read_concurrency, true},
        {:write_concurrency, false}
      ])

    # Schedule initial refresh
    Process.send_after(self(), :initial_refresh, 1000)

    state = %__MODULE__{table: table}

    Logger.info("[PerformanceCache] Started with table #{inspect(table)}")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      circuit_breaker_open: state.circuit_breaker_open,
      circuit_breaker_failures: state.circuit_breaker_failures,
      cache_entries: :ets.info(@cache_table, :size),
      stats: state.stats
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast(:force_refresh, state) do
    send(self(), :refresh_cache)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:increment_hit}, state) do
    new_stats = Map.update!(state.stats, :cache_hits, &(&1 + 1))
    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def handle_cast({:increment_miss}, state) do
    new_stats = Map.update!(state.stats, :cache_misses, &(&1 + 1))
    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def handle_cast({:invalidate, :all}, state) do
    :ets.delete_all_objects(@cache_table)
    send(self(), :refresh_cache)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:invalidate, key}, state) do
    :ets.delete(@cache_table, key)
    {:noreply, state}
  end

  @impl true
  def handle_info(:initial_refresh, state) do
    send(self(), :refresh_cache)
    {:noreply, state}
  end

  @impl true
  def handle_info(:refresh_cache, %{circuit_breaker_open: true} = state) do
    # Circuit breaker is open - skip refresh
    schedule_next_refresh()
    {:noreply, state}
  end

  @impl true
  def handle_info(:refresh_cache, state) do
    start_time = System.monotonic_time(:millisecond)

    case perform_cache_refresh() do
      :ok ->
        duration = System.monotonic_time(:millisecond) - start_time
        emit_telemetry(:refresh_success, %{duration_ms: duration})

        new_stats = Map.update!(state.stats, :refresh_count, &(&1 + 1))
        schedule_next_refresh()

        # Reset circuit breaker on success
        new_state = %{state | stats: new_stats, circuit_breaker_failures: 0, circuit_breaker_open: false}

        if state.circuit_breaker_reset_timer do
          Process.cancel_timer(state.circuit_breaker_reset_timer)
        end

        {:noreply, %{new_state | circuit_breaker_reset_timer: nil}}

      {:error, reason} ->
        duration = System.monotonic_time(:millisecond) - start_time
        emit_telemetry(:refresh_error, %{duration_ms: duration, reason: reason})

        failures = state.circuit_breaker_failures + 1
        new_stats = Map.update!(state.stats, :error_count, &(&1 + 1))

        new_state = %{state | circuit_breaker_failures: failures, stats: new_stats}

        if failures >= @circuit_breaker_threshold do
          Logger.warning("[PerformanceCache] Circuit breaker opened after #{failures} failures")

          reset_timer = Process.send_after(self(), :reset_circuit_breaker, @circuit_breaker_timeout)

          {:noreply, %{new_state | circuit_breaker_open: true, circuit_breaker_reset_timer: reset_timer}}
        else
          schedule_next_refresh()
          {:noreply, new_state}
        end
    end
  end

  @impl true
  def handle_info(:reset_circuit_breaker, state) do
    Logger.info("[PerformanceCache] Circuit breaker reset - attempting refresh")
    send(self(), :refresh_cache)

    {:noreply, %{state | circuit_breaker_open: false, circuit_breaker_failures: 0, circuit_breaker_reset_timer: nil}}
  end

  defp perform_cache_refresh do
    version = generate_version()
    current_time = DateTime.utc_now()

    cache_operations = [
      {:doc_stats, fn -> safe_get_doc_stats() end, 60_000},
      {:tools_with_summaries, fn -> safe_get_tools_with_summaries() end, 60_000},
      {:dashboard_summary, fn -> build_dashboard_data() end, 30_000}
    ]

    # Execute all cache operations in parallel
    results =
      cache_operations
      |> Task.async_stream(
        fn {key, operation, ttl} ->
          case operation.() do
            {:ok, data} ->
              entry = %{
                key: key,
                data: data,
                version: version,
                timestamp: current_time,
                ttl: ttl
              }

              {key, entry}

            {:error, reason} ->
              {:error, {key, reason}}
          end
        end,
        max_concurrency: length(cache_operations),
        timeout: 10_000,
        on_timeout: :kill_task
      )
      |> Enum.to_list()

    # Process results
    {successes, errors} =
      Enum.reduce(results, {[], []}, fn
        {:ok, {key, entry}}, {succ, err} ->
          :ets.insert(@cache_table, {key, entry})
          {[{key, :ok} | succ], err}

        {:ok, {:error, {key, reason}}}, {succ, err} ->
          {succ, [{key, reason} | err]}

        {:exit, :timeout}, {succ, err} ->
          {succ, [{:timeout, :cache_refresh_timeout} | err]}
      end)

    if length(errors) > 0 do
      Logger.warning("[PerformanceCache] Cache refresh had #{length(errors)} errors: #{inspect(errors)}")
    end

    if length(successes) > 0 do
      Logger.debug("[PerformanceCache] Successfully refreshed #{length(successes)} cache entries")
      :ok
    else
      {:error, {:all_operations_failed, errors}}
    end
  end

  defp schedule_next_refresh do
    Process.send_after(self(), :refresh_cache, @refresh_interval)
  end

  defp generate_version do
    [:positive, :monotonic]
    |> System.unique_integer()
    |> Integer.to_string()
  end
end
