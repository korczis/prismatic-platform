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
      {PrismaticVisitorIntelligence.Enrichment.IPIntelligence, []},
      {PrismaticVisitorIntelligence.Enrichment.CompanyLookup, []},
      {PrismaticVisitorIntelligence.Enrichment.DomainIntelligence, []},
      {PrismaticVisitorIntelligence.Enrichment.ReverseDNS, []},
      {PrismaticVisitorIntelligence.Enrichment.GeoIntelligence, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
