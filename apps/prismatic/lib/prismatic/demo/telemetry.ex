defmodule Prismatic.Demo.Telemetry do
  @moduledoc """
  Telemetry handler for demo mode observability.

  Attaches to all demo-related telemetry events and provides
  aggregated metrics for the public observability dashboard.

  ## Events Tracked

  - `[:prismatic, :demo, :simulation]` - SimulationEngine executions
  - `[:prismatic, :demo, :guard]` - Demo guard activations
  - `[:prismatic, :demo, :blocked]` - Blocked operations
  - `[:prismatic, :demo, :route_blocked]` - Blocked route accesses

  ## Metrics Available

  - Total simulations executed
  - Average simulation duration
  - Operations blocked count
  - Routes blocked count
  - Simulation breakdown by operation type
  """

  use GenServer

  require Logger

  @ets_table :demo_telemetry_metrics

  # Client API

  @doc """
  Start the demo telemetry handler.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current demo metrics snapshot.

  ## Examples

      iex> Prismatic.Demo.Telemetry.metrics()
      %{
        simulations_total: 42,
        simulations_avg_duration_us: 150,
        operations_blocked: 3,
        routes_blocked: 7,
        by_operation: %{osint_email: 20, dd_company: 15, agent_decision: 7}
      }
  """
  @spec metrics() :: map()
  def metrics do
    case :ets.whereis(@ets_table) do
      :undefined ->
        empty_metrics()

      _ref ->
        %{
          simulations_total: get_counter(:simulations_total),
          simulations_avg_duration_us: get_avg(:simulation_duration),
          operations_blocked: get_counter(:operations_blocked),
          routes_blocked: get_counter(:routes_blocked),
          guards_activated: get_counter(:guards_activated),
          by_operation: get_operation_breakdown(),
          uptime_seconds: get_uptime()
        }
    end
  end

  @doc """
  Reset all demo metrics (for testing).
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    table = :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Initialize counters
    :ets.insert(table, {:simulations_total, 0})
    :ets.insert(table, {:operations_blocked, 0})
    :ets.insert(table, {:routes_blocked, 0})
    :ets.insert(table, {:guards_activated, 0})
    :ets.insert(table, {:simulation_duration_sum, 0})
    :ets.insert(table, {:simulation_duration_count, 0})
    :ets.insert(table, {:started_at, System.monotonic_time(:second)})

    # Attach telemetry handlers
    attach_handlers()

    Logger.info("Demo.Telemetry started - tracking demo mode metrics")

    {:ok, %{table: table}}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.insert(state.table, {:simulations_total, 0})
    :ets.insert(state.table, {:operations_blocked, 0})
    :ets.insert(state.table, {:routes_blocked, 0})
    :ets.insert(state.table, {:guards_activated, 0})
    :ets.insert(state.table, {:simulation_duration_sum, 0})
    :ets.insert(state.table, {:simulation_duration_count, 0})
    {:reply, :ok, state}
  end

  # Telemetry Handlers

  @doc false
  def handle_simulation_event(
        _event_name,
        %{duration: duration} = _measurements,
        %{operation: operation} = _metadata,
        _config
      ) do
    increment_counter(:simulations_total)
    increment_counter({:operation, operation})
    add_to_sum(:simulation_duration_sum, duration)
    increment_counter(:simulation_duration_count)
  end

  @doc false
  def handle_guard_event(_event_name, _measurements, _metadata, _config) do
    increment_counter(:guards_activated)
  end

  @doc false
  def handle_blocked_event(_event_name, _measurements, _metadata, _config) do
    increment_counter(:operations_blocked)
  end

  @doc false
  def handle_route_blocked_event(_event_name, _measurements, _metadata, _config) do
    increment_counter(:routes_blocked)
  end

  # Private Helpers

  defp attach_handlers do
    :telemetry.attach(
      "demo-simulation",
      [:prismatic, :demo, :simulation],
      &__MODULE__.handle_simulation_event/4,
      nil
    )

    :telemetry.attach(
      "demo-guard",
      [:prismatic, :demo, :guard],
      &__MODULE__.handle_guard_event/4,
      nil
    )

    :telemetry.attach(
      "demo-blocked",
      [:prismatic, :demo, :blocked],
      &__MODULE__.handle_blocked_event/4,
      nil
    )

    :telemetry.attach(
      "demo-route-blocked",
      [:prismatic, :demo, :route_blocked],
      &__MODULE__.handle_route_blocked_event/4,
      nil
    )
  end

  defp increment_counter(key) do
    :ets.update_counter(@ets_table, key, {2, 1}, {key, 0})
  rescue
    ArgumentError -> :ok
  end

  defp add_to_sum(key, value) do
    :ets.update_counter(@ets_table, key, {2, value}, {key, 0})
  rescue
    ArgumentError -> :ok
  end

  defp get_counter(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  rescue
    ArgumentError -> 0
  end

  defp get_avg(:simulation_duration) do
    sum = get_counter(:simulation_duration_sum)
    count = get_counter(:simulation_duration_count)
    if count > 0, do: div(sum, count), else: 0
  end

  defp get_operation_breakdown do
    @ets_table
    |> :ets.tab2list()
    |> Enum.filter(fn
      {{:operation, _}, _} -> true
      _ -> false
    end)
    |> Enum.map(fn {{:operation, op}, count} -> {op, count} end)
    |> Map.new()
  rescue
    ArgumentError -> %{}
  end

  defp get_uptime do
    case :ets.lookup(@ets_table, :started_at) do
      [{:started_at, started}] -> System.monotonic_time(:second) - started
      [] -> 0
    end
  rescue
    ArgumentError -> 0
  end

  defp empty_metrics do
    %{
      simulations_total: 0,
      simulations_avg_duration_us: 0,
      operations_blocked: 0,
      routes_blocked: 0,
      guards_activated: 0,
      by_operation: %{},
      uptime_seconds: 0
    }
  end
end
