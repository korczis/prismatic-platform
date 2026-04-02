defmodule PrismaticHawkeye.Application do
  @moduledoc false

  use Application
  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    Logger.info("[PrismaticHawkeye] Starting Hawkeye domain application")

    # Core children that don't need a database
    base_children = [
      # Process registry for named processes
      {Registry, keys: :unique, name: PrismaticHawkeye.Registry},

      # Billing integration for enrichments
      {Hawkeye.Billing.EnrichmentUsage, []},

      # Enrichment services
      {PrismaticHawkeye.Enrichment.IPInfoServer, []},

      # Enrichment monitor
      {PrismaticHawkeye.Enrichment.Monitor, [interval: 5000]}
    ]

    # Only start Repo if HAWKEYE_DATABASE_URL is explicitly configured
    children =
      if hawkeye_repo_configured?() do
        [PrismaticHawkeye.Repo | base_children]
      else
        Logger.warning("[PrismaticHawkeye] No HAWKEYE_DATABASE_URL - starting without Repo")
        base_children
      end

    opts = [strategy: :one_for_one, name: PrismaticHawkeye.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @spec hawkeye_repo_configured?() :: boolean()
  defp hawkeye_repo_configured? do
    config = Application.get_env(:prismatic_hawkeye, PrismaticHawkeye.Repo, [])

    cond do
      Keyword.has_key?(config, :hostname) -> true
      Keyword.has_key?(config, :url) ->
        url = Keyword.get(config, :url, "")
        not String.contains?(url, "localhost")
      true -> false
    end
  end
end
