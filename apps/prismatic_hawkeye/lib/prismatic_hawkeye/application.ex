defmodule PrismaticHawkeye.Application do
  @moduledoc false

  use Application
  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

    iex> PrismaticHawkeye.Application.start(arg_1, arg_1)
    result

    iex> PrismaticHawkeye.Application.start(arg_2, arg_2)
    result

    iex> PrismaticHawkeye.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    Logger.info("[PrismaticHawkeye] Starting Hawkeye domain application")

    # Supervision tree for Hawkeye domain
    children = [
      # Database repository for Hawkeye hard isolation
      PrismaticHawkeye.Repo,

      # Process registry for named processes
      {Registry, keys: :unique, name: PrismaticHawkeye.Registry},

      # Billing integration for enrichments
      {Hawkeye.Billing.EnrichmentUsage, []},

      # Enrichment services
      {PrismaticHawkeye.Enrichment.IPInfoServer, []},

      # Enrichment monitor
      {PrismaticHawkeye.Enrichment.Monitor, [interval: 5000]}
    ]

    opts = [strategy: :one_for_one, name: PrismaticHawkeye.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
