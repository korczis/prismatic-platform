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
      # Finch HTTP client for LLM providers
      {Finch,
       name: PrismaticWeb.Finch,
       pools: %{
         :default => [size: 50, count: 2],
         "https://api.openai.com" => [size: 20, count: 2, conn_opts: [timeout: 60_000]]
       }},
      # Sync Manager for synchronization operations
      PrismaticWeb.SyncManager,
      # Apps Registry with ETS caching
      PrismaticWeb.Apps.Registry,
      # Cross-Domain Integration Components
      # PrismaticWeb.CrossDomainTelemetry,
      PrismaticWeb.CrossDomainPubSub,
      PrismaticWeb.CrossDomainCoordinator,
      # Link Analysis Case Store
      Prismatic.LinkAnalysis.CaseStore.DevImpl,
      # Block B - Observability/Telemetry/Alerts
      PrismaticWeb.Metrics.Collector,
      PrismaticWeb.Alerts.Engine,
      # Block D - Documentation Health Validator
      PrismaticWeb.Docs.HealthChecker,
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
