defmodule Prismatic.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Core Infrastructure
      Prismatic.Repo,
      {DNSCluster, query: Application.get_env(:prismatic, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Prismatic.PubSub},

      # Reference Data - Country metadata, IP geolocation, etc.
      Prismatic.ReferenceData.Cache,
      Prismatic.ReferenceData.Loader,

      # OSINT Sources Initializer - loads 27K+ sources into Meilisearch at startup
      # CORE BUSINESS LOGIC: Belongs in Prismatic app, NOT PrismaticWeb
      Prismatic.OSINT.SourcesInitializer,

      # Data Sources Registry - connector registry for investigations
      Prismatic.DataSources.Registry,

      # MCP Rate Limiter - ETS-based sliding window rate limiting
      Prismatic.MCP.RateLimiter,

      # MCP Exec Server - GenServer for tool execution with queue management
      Prismatic.MCP.Exec.Server,

      # MCP SSE Connections Registry - For tracking SSE client connections
      {Registry, keys: :unique, name: :sse_connections_registry},

      # MCP SSE Supervisor - DynamicSupervisor for Server-Sent Events connections
      Prismatic.MCP.Events.SSESupervisor,

      # NEW: ChatSession Registry (for per-conversation processes)
      {Registry, keys: :unique, name: PrismaticWeb.LLM.ChatRegistry},

      # NEW: Domain Supervisors (Phase 1.1 - OTP Supervision Trees)
      # Order is important: Storage must start before LLM (dependency)
      Prismatic.Storage.Supervisor,
      # Storage adapters, telemetry, analytics
      Prismatic.LLM.Supervisor,
      # LLM orchestrator, memory, chat sessions
      Prismatic.Crawler.Supervisor,
      # Web crawlers with state management
      Prismatic.PropertyIntelligence.Supervisor,
      # Property data crawlers with rate limiting

      # Due Diligence Society - M&A Quick Scan orchestrator
      Prismatic.Agents.Societies.DueDiligenceSociety
      # Note: CrossDomain.Supervisor is managed by PrismaticWeb.Application (references PrismaticWeb modules)
    ]

    # Start periodic cleanup for chat sessions
    Prismatic.LLM.ChatSessionSupervisor.start_cleanup_task(
      cleanup_interval_minutes: 30,
      max_idle_minutes: 60
    )

    Supervisor.start_link(children, strategy: :one_for_one, name: Prismatic.Supervisor)
  end
end
