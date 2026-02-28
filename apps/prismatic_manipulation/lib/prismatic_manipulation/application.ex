defmodule PrismaticManipulation.Application do
  @moduledoc """
  OTP Application for Prismatic Manipulation system.

  Starts and supervises the manipulation detection infrastructure:
  - Detection engine
  - Safety gate
  - Telemetry handlers
  - Cache layer
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    children = [
      # Safety gate must start first
      PrismaticManipulation.Safety.Gate,

      # Detection engine
      PrismaticManipulation.Detection.Engine,

      # Cache layer
      {PrismaticManipulation.Cache, []},

      # Telemetry handlers
      {PrismaticManipulation.Telemetry.Handlers, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticManipulation.Supervisor]

    Logger.info("[PrismaticManipulation] Starting manipulation detection system")

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticManipulation] System started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[PrismaticManipulation] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[PrismaticManipulation] Shutting down manipulation detection system")
    :ok
  end
end
