defmodule PrismaticWeb.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Store startup time for uptime calculation
    Application.put_env(:prismatic_web, :start_time, System.system_time(:second))

    # Initialize ETS tables for performance tracking (with existence checks)
    create_ets_table(:performance_metrics)
    create_ets_table(:route_statistics)
    create_ets_table(:apps_cache)
    create_ets_table(:system_health)

    # Initialize ETS tables for MCP inter-instance communication
    create_ets_table(:mcp_instances)
    create_ets_table(:mcp_subscriptions)
    # Note: :mcp_blackboard is created by Prismatic.MCP.Blackboard module

    children = [
      PrismaticWeb.Telemetry,
      PrismaticWeb.Repo,
      {Phoenix.PubSub, name: PrismaticWeb.PubSub},
      # User authentication ETS cache (10x performance improvement)
      PrismaticWeb.Accounts.UserCache,
      # Token cleanup background job (prevents DB bloat)
      PrismaticWeb.Accounts.TokenCleanup,
      # Rate Limiting ETS table manager
      # Authentication rate limiter (brute-force prevention)
      PrismaticWeb.Security.AuthRateLimiter,
      PrismaticWeb.Plugs.RateLimitStore,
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

  # Private helper to create ETS table only if it doesn't exist
  defp create_ets_table(table_name) do
    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:public, :named_table, :set, {:write_concurrency, true}, {:read_concurrency, true}])
      _ref ->
        # Table already exists, reuse it
        table_name
    end
  end
end
