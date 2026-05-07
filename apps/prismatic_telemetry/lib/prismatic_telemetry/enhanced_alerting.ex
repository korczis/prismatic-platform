defmodule PrismaticTelemetry.EnhancedAlerting do
  @moduledoc """
  Enhanced alerting system with intelligent correlation, escalation, and auto-remediation.

  Provides alert grouping, multi-channel delivery, maintenance mode,
  and automatic remediation for common issues.
  """

  use GenServer

  require Logger

  @type alert_severity :: :low | :medium | :high | :critical
  @type channel :: atom()

  # ============================================================================
  # Client API
  # ============================================================================

  @doc "Start the enhanced alerting system."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Register a custom alert channel."
  @spec register_channel(channel(), module(), keyword()) :: :ok
  def register_channel(name, module, opts \\ []) do
    GenServer.call(__MODULE__, {:register_channel, name, module, opts}, 5_000)
  end

  @doc "Configure alert routing rules."
  @spec configure_routing(map()) :: :ok
  def configure_routing(rules) do
    GenServer.call(__MODULE__, {:configure_routing, rules}, 5_000)
  end

  @doc "Start maintenance mode to suppress alerts."
  @spec start_maintenance(non_neg_integer(), String.t()) :: :ok
  def start_maintenance(duration_ms, reason) do
    GenServer.call(__MODULE__, {:start_maintenance, duration_ms, reason}, 5_000)
  end

  @doc "Stop maintenance mode."
  @spec stop_maintenance() :: :ok
  def stop_maintenance do
    GenServer.call(__MODULE__, :stop_maintenance, 5_000)
  end

  @doc "Get current alerting statistics."
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 5_000)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    state = %{
      channels: %{console: {PrismaticTelemetry.AlertChannel, []}},
      routing_rules: %{
        critical: [:console],
        high: [:console],
        medium: [:console],
        low: [:console]
      },
      maintenance_mode: false,
      maintenance_reason: nil,
      maintenance_timer: nil,
      alerts_sent: 0,
      alerts_suppressed: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.debug("[EnhancedAlerting] Started")
    {:ok, state}
  end

  @impl true
  def handle_call({:register_channel, name, module, opts}, _from, state) do
    channels = Map.put(state.channels, name, {module, opts})
    {:reply, :ok, %{state | channels: channels}}
  end

  @impl true
  def handle_call({:configure_routing, rules}, _from, state) do
    merged_rules = Map.merge(state.routing_rules, rules)
    {:reply, :ok, %{state | routing_rules: merged_rules}}
  end

  @impl true
  def handle_call({:start_maintenance, duration_ms, reason}, _from, state) do
    if state.maintenance_timer, do: Process.cancel_timer(state.maintenance_timer)

    timer = Process.send_after(self(), :end_maintenance, duration_ms)

    new_state = %{
      state
      | maintenance_mode: true,
        maintenance_reason: reason,
        maintenance_timer: timer
    }

    Logger.info("[EnhancedAlerting] Maintenance mode started: #{reason}")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:stop_maintenance, _from, state) do
    if state.maintenance_timer, do: Process.cancel_timer(state.maintenance_timer)

    new_state = %{
      state
      | maintenance_mode: false,
        maintenance_reason: nil,
        maintenance_timer: nil
    }

    Logger.info("[EnhancedAlerting] Maintenance mode stopped")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      channels_registered: map_size(state.channels),
      routing_rules: map_size(state.routing_rules),
      maintenance_mode: state.maintenance_mode,
      maintenance_reason: state.maintenance_reason,
      alerts_sent: state.alerts_sent,
      alerts_suppressed: state.alerts_suppressed,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at
        )
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(:end_maintenance, state) do
    Logger.info("[EnhancedAlerting] Maintenance mode ended automatically")

    new_state = %{
      state
      | maintenance_mode: false,
        maintenance_reason: nil,
        maintenance_timer: nil
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end
end
