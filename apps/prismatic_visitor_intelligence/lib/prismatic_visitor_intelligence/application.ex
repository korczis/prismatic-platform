defmodule PrismaticVisitorIntelligence.Application do
  @moduledoc """
  HAWKEYE Visitor Intelligence Application

  Starts the supervision tree for the visitor intelligence system including:
  - ETS cache tables for sessions and companies
  - Telemetry supervisor for metrics
  - Broadway pipeline for event ingestion (optional)
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    if not auto_start_enabled?() do
      Logger.info(
        "[PrismaticVisitorIntelligence] Skipping auto-start (set " <>
          "START_PRISMATIC_VISITOR_INTELLIGENCE=true or " <>
          "config :prismatic_visitor_intelligence, :auto_start, true to enable)"
      )

      Supervisor.start_link([],
        strategy: :one_for_one,
        name: PrismaticVisitorIntelligence.Supervisor
      )
    else
      children = [
        # Cache manager - starts ETS tables
        %{
          id: PrismaticVisitorIntelligence.Cache,
          start: {PrismaticVisitorIntelligence.Cache, :start_link, [[]]},
          type: :worker,
          restart: :permanent
        },

        # Telemetry supervisor
        PrismaticVisitorIntelligence.TelemetrySupervisor
      ]

      opts = [strategy: :one_for_one, name: PrismaticVisitorIntelligence.Supervisor]

      Logger.info("[HAWKEYE] Starting Visitor Intelligence System")

      Supervisor.start_link(children, opts)
    end
  end

  defp auto_start_enabled? do
    System.get_env("START_PRISMATIC_VISITOR_INTELLIGENCE") == "true" or
      Application.get_env(:prismatic_visitor_intelligence, :auto_start, true) == true
  end
end
