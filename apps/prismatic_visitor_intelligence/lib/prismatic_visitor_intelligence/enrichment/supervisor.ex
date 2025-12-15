defmodule PrismaticVisitorIntelligence.Enrichment.Supervisor do
  @moduledoc """
  Supervisor for enrichment provider processes.
  """

  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Multi-layer cache system
      {PrismaticVisitorIntelligence.Cache.MultiLayer, []},

      # Enrichment providers
      {PrismaticVisitorIntelligence.Enrichment.IPIntelligence, []},
      {PrismaticVisitorIntelligence.Enrichment.IPInfoClient, []},
      {PrismaticVisitorIntelligence.Enrichment.CompanyLookup, []},
      {PrismaticVisitorIntelligence.Enrichment.DomainIntelligence, []},
      {PrismaticVisitorIntelligence.Enrichment.ReverseDNS, []},
      {PrismaticVisitorIntelligence.Enrichment.GeoIntelligence, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
