defmodule PrismaticPresales.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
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
  end
end
