defmodule PrismaticSystem.EventRouter do
  @moduledoc """
  Central event router for the Prismatic System monitoring infrastructure.

  The EventRouter serves as the thin, reliable message dispatcher that receives
  all system events (logs, crashes, supervisor reports, SASL, telemetry) and
  routes them to appropriate handlers:

  - StreamBroadcaster (real-time UI streaming)
  - PersistentStore (selective storage for analysis)
  - CrashIntelligence (classification and recovery suggestions)

  Architecture:
  ```
  OTP/Logger Events → EventRouter → [Stream | Persist | Intelligence] → Consumers
  ```

  This module is designed to be extremely reliable and lightweight - it should
  never crash or block, as it's a critical path for all system observability.
  """

  use GenServer
  require Logger

  alias PrismaticSystem.CrashIntelligence
  alias PrismaticSystem.Events.SystemEvent
  alias PrismaticSystem.PersistentStore
  alias PrismaticSystem.StreamBroadcaster

  @type route_target :: :stream | :persist | :classify

  # Public API

  @doc """
  Starts the EventRouter GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Routes a raw event through the system.

  This is the main entry point for all system events. Events are normalized
  to SystemEvent format and then dispatched to appropriate handlers.
  """
  @spec route(term()) :: :ok
  def route(event) do
    GenServer.cast(__MODULE__, {:route_event, event})
  end

  @doc """
  Routes a Logger event.
  """
  @spec route_logger(tuple()) :: :ok
  def route_logger(logger_event) do
    system_event = SystemEvent.from_logger(logger_event)
    GenServer.cast(__MODULE__, {:route_system_event, system_event})
  end

  @doc """
  Routes a crash report.
  """
  @spec route_crash(term()) :: :ok
  def route_crash(crash_report) do
    system_event = SystemEvent.from_crash_report(crash_report)
    GenServer.cast(__MODULE__, {:route_system_event, system_event})
  end

  @doc """
  Routes a supervisor report.
  """
  @spec route_supervisor(term()) :: :ok
  def route_supervisor(supervisor_report) do
    system_event = SystemEvent.from_supervisor_report(supervisor_report)
    GenServer.cast(__MODULE__, {:route_system_event, system_event})
  end

  @doc """
  Routes a SASL report.
  """
  @spec route_sasl(term()) :: :ok
  def route_sasl(sasl_report) do
    system_event = SystemEvent.from_sasl_report(sasl_report)
    GenServer.cast(__MODULE__, {:route_system_event, system_event})
  end

  @doc """
  Routes a telemetry event.
  """
  @spec route_telemetry(list(), map(), map(), term()) :: :ok
  def route_telemetry(event_name, measurements, metadata, config) do
    system_event = SystemEvent.from_telemetry(event_name, measurements, metadata, config)
    GenServer.cast(__MODULE__, {:route_system_event, system_event})
  end

  @doc """
  Gets current routing statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  @doc """
  Resets routing statistics.
  """
  @spec reset_stats() :: :ok
  def reset_stats do
    GenServer.call(__MODULE__, :reset_stats, 15_000)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    # Install Logger handler for automatic event capture
    install_logger_handler()

    # Install telemetry handlers for Phoenix/VM events
    install_telemetry_handlers()

    # Initialize statistics
    stats = %{
      events_routed: 0,
      events_streamed: 0,
      events_persisted: 0,
      events_classified: 0,
      errors: 0,
      last_reset: System.system_time(:millisecond)
    }

    {:ok, %{stats: stats, opts: opts}}
  end

  @impl GenServer
  def handle_cast({:route_event, raw_event}, state) do
    # Normalize event to SystemEvent format
    case normalize_event(raw_event) do
      {:ok, system_event} ->
        new_state = dispatch_system_event(system_event, state)
        {:noreply, new_state}

      {:error, reason} ->
        Logger.debug("Failed to normalize event: #{inspect(reason)}")
        new_stats = increment_stat(state.stats, :errors)
        {:noreply, %{state | stats: new_stats}}
    end
  end

  @impl GenServer
  def handle_cast({:route_system_event, system_event}, state) do
    new_state = dispatch_system_event(system_event, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl GenServer
  def handle_call(:reset_stats, _from, state) do
    new_stats = %{
      events_routed: 0,
      events_streamed: 0,
      events_persisted: 0,
      events_classified: 0,
      errors: 0,
      last_reset: System.system_time(:millisecond)
    }

    {:reply, :ok, %{state | stats: new_stats}}
  end

  @impl GenServer
  def handle_info({:logger_event, event}, state) do
    # Handle events from Logger handler
    system_event = SystemEvent.from_logger(event)
    new_state = dispatch_system_event(system_event, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def terminate(_reason, _state) do
    # Clean up handlers on shutdown
    uninstall_logger_handler()
    uninstall_telemetry_handlers()
    :ok
  end

  # Private Implementation

  defp dispatch_system_event(system_event, state) do
    # Update statistics
    stats = increment_stat(state.stats, :events_routed)

    # Dispatch to handlers based on event flags
    stats =
      if system_event.should_stream do
        StreamBroadcaster.broadcast(system_event)
        increment_stat(stats, :events_streamed)
      else
        stats
      end

    stats =
      if system_event.should_persist do
        PersistentStore.store(system_event)
        increment_stat(stats, :events_persisted)
      else
        stats
      end

    stats =
      if system_event.should_classify do
        CrashIntelligence.classify(system_event)
        increment_stat(stats, :events_classified)
      else
        stats
      end

    %{state | stats: stats}
  end

  defp normalize_event({_level, _gl, {Logger, _msg, _ts, _metadata}} = logger_event) do
    {:ok, SystemEvent.from_logger(logger_event)}
  end

  defp normalize_event({:crash_report, report}) do
    {:ok, SystemEvent.from_crash_report(report)}
  end

  defp normalize_event({:supervisor_report, report}) do
    {:ok, SystemEvent.from_supervisor_report(report)}
  end

  defp normalize_event({:sasl_report, report}) do
    {:ok, SystemEvent.from_sasl_report(report)}
  end

  defp normalize_event(%SystemEvent{} = event) do
    {:ok, event}
  end

  defp normalize_event(unknown) do
    {:error, {:unknown_event_format, unknown}}
  end

  defp increment_stat(stats, key) do
    Map.update!(stats, key, &(&1 + 1))
  end

  # Logger Handler Installation

  defp install_logger_handler do
    handler_config = %{
      id: :prismatic_system_router,
      level: :debug,
      filters: []
    }

    case :logger.add_handler(
           :prismatic_system_router,
           PrismaticSystem.LoggerHandler,
           handler_config
         ) do
      :ok ->
        Logger.debug("PrismaticSystem Logger handler installed")
        :ok

      {:error, {:already_exist, _}} ->
        Logger.debug("PrismaticSystem Logger handler already exists")
        :ok

      error ->
        Logger.warning("Failed to install PrismaticSystem Logger handler: #{inspect(error)}")
        error
    end
  end

  defp uninstall_logger_handler do
    case :logger.remove_handler(:prismatic_system_router) do
      :ok ->
        Logger.debug("PrismaticSystem Logger handler removed")
        :ok

      {:error, {:not_found, _}} ->
        :ok

      error ->
        Logger.warning("Failed to remove PrismaticSystem Logger handler: #{inspect(error)}")
        error
    end
  end

  # Telemetry Handler Installation

  defp install_telemetry_handlers do
    telemetry_events = [
      # Phoenix events
      [:phoenix, :endpoint, :start],
      [:phoenix, :endpoint, :stop],
      [:phoenix, :router_dispatch, :start],
      [:phoenix, :router_dispatch, :stop],
      [:phoenix, :router_dispatch, :exception],
      [:phoenix, :live_view, :mount, :start],
      [:phoenix, :live_view, :mount, :stop],
      [:phoenix, :live_view, :mount, :exception],

      # VM events
      [:vm, :memory],
      [:vm, :total_run_queue_lengths],

      # Custom Prismatic events
      [:prismatic, :system, :event],
      [:prismatic, :error, :crash],
      [:prismatic, :supervisor, :restart]
    ]

    Enum.each(telemetry_events, fn event ->
      :telemetry.attach(
        "prismatic-system-#{Enum.join(event, "-")}",
        event,
        &__MODULE__.handle_telemetry_event/4,
        nil
      )
    end)

    Logger.debug(
      "PrismaticSystem telemetry handlers installed for #{length(telemetry_events)} events"
    )
  end

  defp uninstall_telemetry_handlers do
    # Telemetry will automatically clean up handlers when the process dies
    :ok
  end

  @doc false
  def handle_telemetry_event(event_name, measurements, metadata, _config) do
    route_telemetry(event_name, measurements, metadata, nil)
  end
end
