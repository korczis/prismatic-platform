defmodule PrismaticPresales.Application do
  @moduledoc false

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    if auto_start_enabled?() do
      children = [
        # Opportunity scoring engine
        PrismaticPresales.OpportunityScorer,
        # Competitive intelligence engine
        PrismaticPresales.CompetitiveIntelligence,
        # Case manager
        PrismaticPresales.CaseManager,
        # Pricing engine
        PrismaticPresales.PricingEngine
      ]

      opts = [strategy: :one_for_one, name: PrismaticPresales.Supervisor]
      Supervisor.start_link(children, opts)
    else
      Logger.info(
        "[PrismaticPresales] Skipping auto-start (set START_PRISMATIC_PRESALES=true or " <>
          "config :prismatic_presales, :auto_start, true to enable)"
      )

      Supervisor.start_link([], strategy: :one_for_one, name: PrismaticPresales.Supervisor)
    end
  end

  defp auto_start_enabled? do
    System.get_env("START_PRISMATIC_PRESALES") == "true" or
      Application.get_env(:prismatic_presales, :auto_start, true) == true
  end
end
