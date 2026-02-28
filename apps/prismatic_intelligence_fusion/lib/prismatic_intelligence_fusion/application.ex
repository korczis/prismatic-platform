defmodule PrismaticIntelligenceFusion.Application do
  @moduledoc """
  OTP Application for the Intelligence Fusion system.

  Starts the supervision tree for session coordination, registry,
  and PubSub integration services.
  """

  use Application

  alias PrismaticIntelligenceFusion.{
    SessionRegistry,
    SessionSupervisor,
    PubSubBridge
  }

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting PrismaticIntelligenceFusion application")

    children = [
      # Session registry for managing active sessions
      {SessionRegistry, []},

      # Dynamic supervisor for session coordinator processes
      {SessionSupervisor, []},

      # PubSub bridge for cross-system event coordination
      {PubSubBridge, []},

      # Task supervisor for async operations
      {Task.Supervisor, name: PrismaticIntelligenceFusion.TaskSupervisor}
    ]

    opts = [strategy: :one_for_one, name: PrismaticIntelligenceFusion.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("PrismaticIntelligenceFusion application started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("Failed to start PrismaticIntelligenceFusion application: #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("Stopping PrismaticIntelligenceFusion application")
    :ok
  end
end