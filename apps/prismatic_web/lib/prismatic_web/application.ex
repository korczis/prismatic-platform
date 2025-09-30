defmodule PrismaticWeb.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticWeb.Telemetry,
      PrismaticWeb.Repo,
      {Phoenix.PubSub, name: PrismaticWeb.PubSub},
      # Cross-Domain Integration Components
      # PrismaticWeb.CrossDomainTelemetry,
      PrismaticWeb.CrossDomainPubSub,
      PrismaticWeb.CrossDomainCoordinator,
      # Link Analysis Case Store
      Prismatic.LinkAnalysis.CaseStore.DevImpl,
      # OSINT Sources Initializer - loads 27K+ sources into Meilisearch at startup
      PrismaticWeb.OSINT.SourcesInitializer,
      # Start to serve requests, typically the last entry
      PrismaticWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    PrismaticWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
