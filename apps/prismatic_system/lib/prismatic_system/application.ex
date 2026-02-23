defmodule PrismaticSystem.Application do
  @moduledoc """
  Application module for the PrismaticSystem monitoring and recovery infrastructure.

  This application provides comprehensive system event monitoring, classification,
  and manual recovery capabilities for the Prismatic Platform. It starts several
  interconnected GenServers in a carefully orchestrated supervision tree:

  ## Supervision Strategy

  The application uses a `:rest_for_one` strategy to ensure proper startup order
  and cascading restart behavior when failures occur. The order is critical:

  1. **PersistentStore** - Must start first as other components depend on it
  2. **CrashIntelligence** - Depends on PersistentStore for pattern storage
  3. **StreamBroadcaster** - Independent but benefits from classification data
  4. **EventRouter** - Central hub that dispatches to all other components
  5. **AutoHeal** - Recovery system that uses intelligence from other components

  ## Configuration

  The following configuration options are supported:

      config :prismatic_system,
        # StreamBroadcaster settings
        stream_buffer_size: 500,
        stream_rate_limit: 10,
        stream_grouping_window: 1000,

        # PersistentStore settings
        persistent_backend: :ets,
        persistent_max_events: 10_000,
        persistent_cleanup_interval: 300_000,

        # CrashIntelligence settings
        intelligence_learning_window: 86_400_000,

        # AutoHeal settings
        autoheal_safety_checks: true,

        # EventRouter settings
        router_telemetry_enabled: true

  ## System Health

  All GenServers are designed to be extremely fault-tolerant. If any component
  fails, the `:rest_for_one` strategy ensures dependent components are restarted
  in the correct order while maintaining system consistency.
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting PrismaticSystem application...")

    # Get configuration
    config = Application.get_all_env(:prismatic_system)

    # Define child processes in dependency order
    children = [
      # 1. PersistentStore - Foundation for event storage
      {PrismaticSystem.PersistentStore,
       [
         backend: get_config(config, :persistent_backend, :ets),
         max_events: get_config(config, :persistent_max_events, 10_000),
         cleanup_interval: get_config(config, :persistent_cleanup_interval, 300_000)
       ]},

      # 2. CrashIntelligence - Pattern recognition and classification
      {PrismaticSystem.CrashIntelligence,
       [
         learning_window: get_config(config, :intelligence_learning_window, 86_400_000)
       ]},

      # 3. StreamBroadcaster - Real-time event streaming
      {PrismaticSystem.StreamBroadcaster,
       [
         buffer_size: get_config(config, :stream_buffer_size, 500),
         rate_limit: get_config(config, :stream_rate_limit, 10),
         grouping_window: get_config(config, :stream_grouping_window, 1000)
       ]},

      # 4. EventRouter - Central event dispatcher
      {PrismaticSystem.EventRouter,
       [
         telemetry_enabled: get_config(config, :router_telemetry_enabled, true)
       ]},

      # 5. AutoHeal - Manual recovery system
      {PrismaticSystem.AutoHeal,
       [
         safety_checks_enabled: get_config(config, :autoheal_safety_checks, true)
       ]}
    ]

    # Use rest_for_one strategy for proper dependency management
    opts = [
      strategy: :rest_for_one,
      name: PrismaticSystem.Supervisor,
      max_restarts: 10,
      max_seconds: 60
    ]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("PrismaticSystem application started successfully")
        {:ok, pid}

      {:error, reason} ->
        Logger.error("Failed to start PrismaticSystem application: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("Stopping PrismaticSystem application...")
    :ok
  end

  # Private helper for configuration access
  defp get_config(config, key, default) do
    Keyword.get(config, key, default)
  end
end
