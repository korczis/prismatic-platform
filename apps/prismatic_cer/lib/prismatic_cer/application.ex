defmodule PrismaticCer.Application do
  @moduledoc """
  OTP Application for Prismatic CER Compliance Platform.

  Supervises:
  - ETS cache management
  - Monitoring scheduler
  - Background job processing
  - Telemetry handlers
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    children = [
      # HTTP client pool (required for Req library)
      {Finch, name: Req.Finch},
      # ETS cache manager
      PrismaticCer.Cache,
      # Registry for monitoring processes
      {Registry, keys: :unique, name: PrismaticCer.MonitorRegistry},
      # Monitoring supervisor
      PrismaticCer.Monitoring.Supervisor,
      # Telemetry handlers
      PrismaticCer.Telemetry
    ]

    opts = [strategy: :one_for_one, name: PrismaticCer.Supervisor]

    Logger.info("Starting Prismatic CER Compliance Platform")

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("Prismatic CER started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("Failed to start Prismatic CER: #{inspect(reason)}")
        error
    end
  end
end
