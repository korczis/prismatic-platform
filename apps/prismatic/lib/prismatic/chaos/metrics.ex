defmodule Prismatic.Chaos.Metrics do
  @moduledoc """
  Chaos metrics collector and telemetry aggregator.

  The Metrics GenServer tracks key performance indicators for chaos engineering:

  - **Resilience Score**: System-wide and per-layer resilience metrics
  - **MTTD**: Mean Time To Detect faults (lower is better)
  - **MTTR**: Mean Time To Recover from faults (lower is better)
  - **Impact Distribution**: Isolated vs localized vs cascading faults
  - **Budget Utilization**: Entropy budget consumption patterns

  ## Telemetry Events

  The Metrics module emits telemetry events compatible with Phoenix Telemetry:

  - `[:prismatic, :chaos, :event, :start]` - Chaos event injected
  - `[:prismatic, :chaos, :event, :stop]` - Chaos event resolved
  - `[:prismatic, :chaos, :resilience, :score]` - Resilience score computed
  - `[:prismatic, :chaos, :budget, :consumed]` - Entropy budget consumed
  - `[:prismatic, :chaos, :emergency_stop]` - Emergency stop activated

  ## Integration

  Metrics can be exported to:
  - Phoenix LiveDashboard custom pages
  - Prometheus/Grafana
  - StatsD/DataDog
  - Custom telemetry handlers

  ## Examples

      # Record a chaos event
      Metrics.record_event(event)

      # Get current metrics
      {:ok, metrics} = Metrics.get_metrics()
      metrics.mean_resilience_score #=> 0.87
      metrics.mttd_ms #=> 245
      metrics.mttr_ms #=> 2103
  """

  use GenServer

  require Logger

  alias Prismatic.Chaos.Types

  @table_name :chaos_metrics

  # Client API

  @doc """
  Starts the Metrics GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a chaos event for metrics aggregation.

  ## Parameters

  - `event` - ChaosEvent map to record
  """
  @spec record_event(Types.chaos_event()) :: :ok
  def record_event(event) do
    GenServer.cast(__MODULE__, {:record_event, event})
  end

  @doc """
  Gets current aggregated metrics.

  ## Returns

      {:ok, %{
        total_events: 1247,
        mean_resilience_score: 0.87,
        mttd_ms: 245,
        mttr_ms: 2103,
        impact_distribution: %{isolated: 0.72, localized: 0.21, cascading: 0.07},
        events_per_layer: %{process_kill: 423, data_corrupt: 312, ...},
        budget_utilization: 0.63
      }}
  """
  @spec get_metrics() :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  @doc """
  Gets metrics for a specific time window.

  ## Parameters

  - `duration_seconds` - Time window duration (default: 3600 = 1 hour)

  ## Returns

  - `{:ok, metrics_map}` for the specified window
  """
  @spec get_window_metrics(pos_integer()) :: {:ok, map()}
  def get_window_metrics(duration_seconds \\ 3600) do
    GenServer.call(__MODULE__, {:get_window_metrics, duration_seconds}, 30_000)
  end

  @doc """
  Resets all metrics (for testing).
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for metrics storage
    table = :ets.new(@table_name, [:set, :named_table, :public, read_concurrency: true])

    # Initialize metric counters
    :ets.insert(table, {:total_events, 0})
    :ets.insert(table, {:resilience_scores, []})
    :ets.insert(table, {:detection_latencies, []})
    :ets.insert(table, {:recovery_latencies, []})
    :ets.insert(table, {:impact_scopes, []})
    :ets.insert(table, {:events_by_layer, %{}})

    Logger.info(
      "[Chaos Metrics] Initialized",
      chaos: true,
      table: @table_name,
      event: :metrics_initialized
    )

    state = %{
      table: table
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:record_event, event}, state) do
    # Increment total counter
    :ets.update_counter(state.table, :total_events, {2, 1})

    # Record resilience score (if available)
    if event.resilience_score do
      [{:resilience_scores, scores}] = :ets.lookup(state.table, :resilience_scores)
      :ets.insert(state.table, {:resilience_scores, [event.resilience_score | scores]})

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :chaos, :resilience, :score],
        %{score: event.resilience_score},
        %{layer: event.type}
      )
    end

    # Record detection latency (if detected)
    if event.detected_at do
      latency_ms = DateTime.diff(event.detected_at, event.inserted_at, :millisecond)
      [{:detection_latencies, latencies}] = :ets.lookup(state.table, :detection_latencies)
      :ets.insert(state.table, {:detection_latencies, [latency_ms | latencies]})
    end

    # Record recovery latency (if resolved)
    if event.resolved_at && event.detected_at do
      latency_ms = DateTime.diff(event.resolved_at, event.detected_at, :millisecond)
      [{:recovery_latencies, latencies}] = :ets.lookup(state.table, :recovery_latencies)
      :ets.insert(state.table, {:recovery_latencies, [latency_ms | latencies]})
    end

    # Record impact scope (if available in metadata)
    if impact_scope = get_in(event.metadata, [:impact_scope]) do
      [{:impact_scopes, scopes}] = :ets.lookup(state.table, :impact_scopes)
      :ets.insert(state.table, {:impact_scopes, [impact_scope | scopes]})
    end

    # Update events by layer
    [{:events_by_layer, by_layer}] = :ets.lookup(state.table, :events_by_layer)
    updated_by_layer = Map.update(by_layer, event.type, 1, &(&1 + 1))
    :ets.insert(state.table, {:events_by_layer, updated_by_layer})

    # Emit telemetry for event lifecycle
    telemetry_event =
      if event.resolved_at,
        do: [:prismatic, :chaos, :event, :stop],
        else: [:prismatic, :chaos, :event, :start]

    :telemetry.execute(
      telemetry_event,
      %{count: 1},
      %{
        layer: event.type,
        outcome: event.outcome,
        target: event.target
      }
    )

    Logger.debug(
      "[Chaos Metrics] Event recorded",
      chaos: true,
      event_id: event.id,
      event_type: event.type,
      event: :event_recorded
    )

    {:noreply, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = compute_metrics(state.table)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call({:get_window_metrics, _duration_seconds}, _from, state) do
    # For Phase 1, return current metrics (window filtering in Phase 2)
    metrics = compute_metrics(state.table)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.insert(state.table, {:total_events, 0})
    :ets.insert(state.table, {:resilience_scores, []})
    :ets.insert(state.table, {:detection_latencies, []})
    :ets.insert(state.table, {:recovery_latencies, []})
    :ets.insert(state.table, {:impact_scopes, []})
    :ets.insert(state.table, {:events_by_layer, %{}})

    Logger.warning(
      "[Chaos Metrics] Metrics reset",
      chaos: true,
      event: :metrics_reset
    )

    {:reply, :ok, state}
  end

  # Private Functions

  @spec compute_metrics(atom()) :: map()
  defp compute_metrics(table) do
    [{:total_events, total}] = :ets.lookup(table, :total_events)
    [{:resilience_scores, scores}] = :ets.lookup(table, :resilience_scores)
    [{:detection_latencies, detect_latencies}] = :ets.lookup(table, :detection_latencies)
    [{:recovery_latencies, recover_latencies}] = :ets.lookup(table, :recovery_latencies)
    [{:impact_scopes, scopes}] = :ets.lookup(table, :impact_scopes)
    [{:events_by_layer, by_layer}] = :ets.lookup(table, :events_by_layer)

    %{
      total_events: total,
      mean_resilience_score: calculate_mean(scores),
      mttd_ms: calculate_mean(detect_latencies),
      mttr_ms: calculate_mean(recover_latencies),
      impact_distribution: calculate_impact_distribution(scopes, total),
      events_per_layer: by_layer,
      budget_utilization: calculate_budget_utilization()
    }
  end

  @spec calculate_mean([number()]) :: float()
  defp calculate_mean([]), do: 0.0

  defp calculate_mean(values) do
    sum = Enum.sum(values)
    count = length(values)
    Float.round(sum / count, 2)
  end

  @spec calculate_impact_distribution([Types.impact_scope()], non_neg_integer()) :: map()
  defp calculate_impact_distribution([], _total),
    do: %{isolated: 0.0, localized: 0.0, cascading: 0.0}

  defp calculate_impact_distribution(scopes, total) do
    counts =
      Enum.reduce(scopes, %{isolated: 0, localized: 0, cascading: 0}, fn scope, acc ->
        Map.update(acc, scope, 1, &(&1 + 1))
      end)

    %{
      isolated: Float.round(counts.isolated / total, 2),
      localized: Float.round(counts.localized / total, 2),
      cascading: Float.round(counts.cascading / total, 2)
    }
  end

  @spec calculate_budget_utilization() :: float()
  defp calculate_budget_utilization do
    case Process.whereis(Prismatic.Chaos.EntropyBudget) do
      nil ->
        0.0

      _pid ->
        try do
          {:ok, budget} = Prismatic.Chaos.EntropyBudget.check_budget()
          consumed = budget.total - budget.remaining
          Float.round(consumed / budget.total, 2)
        catch
          :exit, _ -> 0.0
        end
    end
  end
end
