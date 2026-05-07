# Trinity Telemetry - Observability and Metrics
#
# ARCHER SUPREME EXTRA MILE: Complete observability for Trinity integration
# Classification: COSMIC SUPREME AUTHORITY
# Doctrine: NO MERCY, NO DOUBTS

defmodule Prismatic.Integration.TrinityTelemetry do
  @moduledoc """
  Telemetry and observability module for the Trinity Integration System.

  Provides comprehensive metrics collection, event tracking, and health monitoring
  for all Trinity components.

  ## Telemetry Events

  The following telemetry events are emitted:

  ### Coordination Events
  - `[:trinity, :coordination, :start]` - Coordination cycle started
  - `[:trinity, :coordination, :stop]` - Coordination cycle completed
  - `[:trinity, :coordination, :exception]` - Coordination failed

  ### Component Events
  - `[:trinity, :component, :sync]` - Component synchronization
  - `[:trinity, :component, :health_check]` - Health check performed
  - `[:trinity, :component, :restart]` - Component restarted

  ### Git Hooks Events
  - `[:trinity, :hooks, :triggered]` - Git hook triggered
  - `[:trinity, :hooks, :completed]` - Git hook completed
  - `[:trinity, :hooks, :failed]` - Git hook failed

  ### Rigidity Events
  - `[:trinity, :rigidity, :score]` - Rigidity score calculated
  - `[:trinity, :rigidity, :degraded]` - Rigidity dropped below threshold
  - `[:trinity, :rigidity, :recovered]` - Rigidity recovered

  ## Metrics

  - `trinity.coordination.duration` - Time taken for coordination cycles
  - `trinity.component.sync_count` - Number of sync operations
  - `trinity.hooks.trigger_count` - Number of hook triggers
  - `trinity.rigidity.score` - Current rigidity score (0-10)

  ## Usage

      # Attach handlers for monitoring
      :telemetry.attach_many("trinity-logger", [
        [:trinity, :coordination, :start],
        [:trinity, :coordination, :stop],
        [:trinity, :rigidity, :score]
      ], &TrinityTelemetry.handle_event/4, nil)

  """

  use GenServer
  require Logger

  @type metric_type :: :counter | :gauge | :histogram | :summary
  @type event_name :: [atom()]

  # Metrics storage table
  @metrics_table :trinity_metrics
  @events_table :trinity_events

  # Configuration
  @max_events 1000
  @metrics_interval :timer.seconds(30)
  @rigidity_threshold 8

  # ===========================================================================
  # Client API
  # ===========================================================================

  @doc """
  Starts the Trinity Telemetry process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns the child specification for this GenServer.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent
    }
  end

  @doc """
  Records a telemetry event for Trinity operations.

  ## Examples

      TrinityTelemetry.record_event(:coordination_start, %{component: :gitlab})
      TrinityTelemetry.record_event(:hook_triggered, %{hook: "pre-commit"})

  """
  @spec record_event(atom(), map()) :: :ok
  def record_event(event_type, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_event, event_type, metadata})
  end

  @doc """
  Increments a counter metric.

  ## Examples

      TrinityTelemetry.increment(:coordination_cycles)
      TrinityTelemetry.increment(:hook_triggers, 1)

  """
  @spec increment(atom(), non_neg_integer()) :: :ok
  def increment(metric_name, amount \\ 1) do
    GenServer.cast(__MODULE__, {:increment, metric_name, amount})
  end

  @doc """
  Sets a gauge metric value.

  ## Examples

      TrinityTelemetry.gauge(:rigidity_score, 10)
      TrinityTelemetry.gauge(:active_coordinators, 3)

  """
  @spec gauge(atom(), number()) :: :ok
  def gauge(metric_name, value) do
    GenServer.cast(__MODULE__, {:gauge, metric_name, value})
  end

  @doc """
  Records a timing measurement.

  ## Examples

      TrinityTelemetry.timing(:coordination_duration, 150)

  """
  @spec timing(atom(), non_neg_integer()) :: :ok
  def timing(metric_name, duration_ms) do
    GenServer.cast(__MODULE__, {:timing, metric_name, duration_ms})
  end

  @doc """
  Measures the execution time of a function and records it.

  ## Examples

      result = TrinityTelemetry.measure(:coordination_duration, fn ->
        perform_coordination()
      end)

  """
  @spec measure(atom(), (-> any())) :: any()
  def measure(metric_name, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time(:millisecond)
    result = fun.()
    duration = System.monotonic_time(:millisecond) - start_time

    timing(metric_name, duration)
    result
  end

  @doc """
  Returns all current metrics.

  ## Examples

      {:ok, metrics} = TrinityTelemetry.get_metrics()
      # => {:ok, %{
      #   counters: %{coordination_cycles: 42, ...},
      #   gauges: %{rigidity_score: 10, ...},
      #   timings: %{coordination_duration: [150, 145, ...], ...}
      # }}

  """
  @spec get_metrics() :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Returns recent events (up to @max_events).

  ## Examples

      {:ok, events} = TrinityTelemetry.get_events()

  """
  @spec get_events(non_neg_integer()) :: {:ok, [map()]}
  def get_events(limit \\ 100) do
    GenServer.call(__MODULE__, {:get_events, limit}, 5_000)
  end

  @doc """
  Returns a summary report of Trinity health and metrics.

  ## Examples

      {:ok, report} = TrinityTelemetry.get_report()

  """
  @spec get_report() :: {:ok, map()}
  def get_report do
    GenServer.call(__MODULE__, :get_report, 5_000)
  end

  @doc """
  Resets all metrics and events.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  @doc """
  Emits a rigidity score telemetry event.
  """
  @spec emit_rigidity_score(non_neg_integer()) :: :ok
  def emit_rigidity_score(score) do
    :telemetry.execute(
      [:trinity, :rigidity, :score],
      %{score: score},
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )

    gauge(:rigidity_score, score)

    if score < @rigidity_threshold do
      :telemetry.execute(
        [:trinity, :rigidity, :degraded],
        %{score: score, threshold: @rigidity_threshold},
        %{}
      )

      Logger.warning(
        "[TrinityTelemetry] Rigidity degraded: #{score}/10 (threshold: #{@rigidity_threshold})"
      )
    end

    :ok
  end

  @doc """
  Telemetry event handler for external attachments.
  """
  @spec handle_event(event_name(), map(), map(), any()) :: :ok
  def handle_event(event, measurements, metadata, _config) do
    event_name = Enum.join(event, ".")

    Logger.debug(
      "[TrinityTelemetry] Event: #{event_name}, measurements: #{inspect(measurements)}, metadata: #{inspect(metadata)}"
    )

    :ok
  end

  # ===========================================================================
  # GenServer Callbacks
  # ===========================================================================

  @impl true
  def init(_opts) do
    Logger.info("[TrinityTelemetry] Starting Trinity telemetry...")

    # Create ETS tables for metrics storage
    :ets.new(@metrics_table, [:set, :named_table, :public])
    :ets.new(@events_table, [:ordered_set, :named_table, :public])

    # Initialize metrics
    :ets.insert(@metrics_table, {:counters, %{}})
    :ets.insert(@metrics_table, {:gauges, %{}})
    :ets.insert(@metrics_table, {:timings, %{}})

    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Schedule periodic metrics collection
    schedule_metrics_collection()

    state = %{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      event_counter: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:record_event, event_type, metadata}, state) do
    event_id = state.event_counter + 1

    event = %{
      id: event_id,
      type: event_type,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store event
    :ets.insert(@events_table, {event_id, event})

    # Cleanup old events if over limit
    cleanup_old_events()

    {:noreply, %{state | event_counter: event_id}}
  end

  @impl true
  def handle_cast({:increment, metric_name, amount}, state) do
    [{:counters, counters}] = :ets.lookup(@metrics_table, :counters)
    updated = Map.update(counters, metric_name, amount, &(&1 + amount))
    :ets.insert(@metrics_table, {:counters, updated})

    {:noreply, state}
  end

  @impl true
  def handle_cast({:gauge, metric_name, value}, state) do
    [{:gauges, gauges}] = :ets.lookup(@metrics_table, :gauges)
    updated = Map.put(gauges, metric_name, value)
    :ets.insert(@metrics_table, {:gauges, updated})

    {:noreply, state}
  end

  @impl true
  def handle_cast({:timing, metric_name, duration_ms}, state) do
    [{:timings, timings}] = :ets.lookup(@metrics_table, :timings)

    # Keep last 100 timings per metric
    existing = Map.get(timings, metric_name, [])
    updated_timings = Enum.take([duration_ms | existing], 100)
    updated = Map.put(timings, metric_name, updated_timings)

    :ets.insert(@metrics_table, {:timings, updated})

    {:noreply, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    [{:counters, counters}] = :ets.lookup(@metrics_table, :counters)
    [{:gauges, gauges}] = :ets.lookup(@metrics_table, :gauges)
    [{:timings, timings}] = :ets.lookup(@metrics_table, :timings)

    metrics = %{
      counters: counters,
      gauges: gauges,
      timings: compute_timing_stats(timings)
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call({:get_events, limit}, _from, state) do
    events =
      :ets.tab2list(@events_table)
      |> Enum.map(fn {_id, event} -> event end)
      |> Enum.sort_by(& &1.id, :desc)
      |> Enum.take(limit)

    {:reply, {:ok, events}, state}
  end

  @impl true
  def handle_call(:get_report, _from, state) do
    [{:counters, counters}] = :ets.lookup(@metrics_table, :counters)
    [{:gauges, gauges}] = :ets.lookup(@metrics_table, :gauges)
    [{:timings, timings}] = :ets.lookup(@metrics_table, :timings)

    # Get supervisor health
    supervisor_health =
      case Prismatic.Integration.TrinitySupervisor.health_check() do
        {:ok, health} -> health
        {:error, _} -> %{status: :unknown, components: [], rigidity_score: 0}
      end

    report = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      supervisor_health: supervisor_health,
      metrics: %{
        counters: counters,
        gauges: gauges,
        timing_stats: compute_timing_stats(timings)
      },
      event_count: :ets.info(@events_table, :size)
    }

    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(@metrics_table)
    :ets.delete_all_objects(@events_table)

    :ets.insert(@metrics_table, {:counters, %{}})
    :ets.insert(@metrics_table, {:gauges, %{}})
    :ets.insert(@metrics_table, {:timings, %{}})

    Logger.info("[TrinityTelemetry] Metrics and events reset")

    {:reply, :ok, %{state | event_counter: 0}}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    # Periodic metrics collection from Trinity components
    collect_component_metrics()

    schedule_metrics_collection()
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  defp attach_telemetry_handlers do
    events = [
      [:trinity, :coordination, :start],
      [:trinity, :coordination, :stop],
      [:trinity, :coordination, :exception],
      [:trinity, :component, :sync],
      [:trinity, :component, :health_check],
      [:trinity, :component, :restart],
      [:trinity, :hooks, :triggered],
      [:trinity, :hooks, :completed],
      [:trinity, :hooks, :failed],
      [:trinity, :rigidity, :score],
      [:trinity, :rigidity, :degraded],
      [:trinity, :rigidity, :recovered]
    ]

    :telemetry.attach_many(
      "trinity-telemetry-handler",
      events,
      &__MODULE__.handle_event/4,
      nil
    )
  rescue
    _ ->
      Logger.warning("[TrinityTelemetry] Failed to attach telemetry handlers")
  end

  defp schedule_metrics_collection do
    Process.send_after(self(), :collect_metrics, @metrics_interval)
  end

  defp collect_component_metrics do
    # Collect rigidity score
    case Prismatic.Integration.TrinitySupervisor.health_check() do
      {:ok, %{rigidity_score: score, status: status}} ->
        gauge(:rigidity_score, score)
        gauge(:health_status, status_to_number(status))

      {:error, _} ->
        gauge(:rigidity_score, 0)
        gauge(:health_status, 0)
    end
  rescue
    _ -> :ok
  end

  defp status_to_number(:healthy), do: 4
  defp status_to_number(:degraded), do: 3
  defp status_to_number(:unhealthy), do: 2
  defp status_to_number(:critical), do: 1
  defp status_to_number(_), do: 0

  defp compute_timing_stats(timings) do
    Map.new(timings, fn {metric, values} ->
      stats =
        if Enum.empty?(values) do
          %{min: 0, max: 0, avg: 0, count: 0}
        else
          values_count = Enum.count(values)

          %{
            min: Enum.min(values),
            max: Enum.max(values),
            avg: round(Enum.sum(values) / values_count),
            count: values_count
          }
        end

      {metric, stats}
    end)
  end

  defp cleanup_old_events do
    current_size = :ets.info(@events_table, :size)

    if current_size > @max_events do
      # Get oldest events to delete
      to_delete = current_size - @max_events

      :ets.tab2list(@events_table)
      |> Enum.sort_by(fn {id, _} -> id end)
      |> Enum.take(to_delete)
      |> Enum.each(fn {id, _} -> :ets.delete(@events_table, id) end)
    end
  end
end
