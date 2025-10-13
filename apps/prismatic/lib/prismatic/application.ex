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

      # OSINT Investigation Orchestrator - AI-powered investigation coordination
      Prismatic.OSINT.InvestigationOrchestrator,

      # Data Sources Registry - connector registry for investigations
      Prismatic.DataSources.Registry,

      # MCP Rate Limiter - ETS-based sliding window rate limiting
      Prismatic.MCP.RateLimiter,

      # MCP Exec Server - GenServer for tool execution with queue management
      Prismatic.MCP.Exec.Server,

      # MCP Introspection - Runtime code introspection with hot reload detection
      Prismatic.MCP.Introspection,

      # MCP SSE Connections Registry - For tracking SSE client connections
      {Registry, keys: :unique, name: :sse_connections_registry},

      # MCP SSE Supervisor - DynamicSupervisor for Server-Sent Events connections
      Prismatic.MCP.Events.SSESupervisor,

      # MCP Core - JSON-RPC 2.0 Server
      Prismatic.MCP.Server,

      # MCP Blackboard - Shared memory for Claude instance coordination
      Prismatic.MCP.Blackboard,

      # Blackboard - Shared reasoning space for agent collaboration
      Prismatic.Blackboard,

      # Vector Memory EventHandler - Automatic indexing of MCP/Societies/LLM events
      Prismatic.Search.EventHandler,

      # Societies Runtime - Agent society coordination
      {Registry, keys: :unique, name: :society_registry},
      Prismatic.Societies.Runtime.SocietySupervisor,
      Prismatic.Societies.Runtime.Router,

      # Crawler Worker - Periodic web crawler for idner.cz
      Prismatic.Crawler.Worker,

      # Prompt Engine - Prompt execution with LLM integration
      Prismatic.PromptEngine.Registry,
      Prismatic.PromptEngine.ResultStore,

      # Audio Processing - STT/TTS adapters for Voice I/O
      Prismatic.Audio.Supervisor,

      # NEW: ChatSession Registry (for per-conversation processes)
      {Registry, keys: :unique, name: PrismaticWeb.LLM.ChatRegistry},

      # NEW: Domain Supervisors (Phase 1.1 - OTP Supervision Trees)
      # Order is important: Storage must start before LLM (dependency)
      Prismatic.Storage.Supervisor,
      # Storage adapters, telemetry, analytics

      # Analytics Telemetry Aggregator - Real-time metrics collection
      Prismatic.Analytics.TelemetryAggregator,
      # NOTE: LLM, Crawler, PropertyIntelligence supervisors commented out for MCP demo
      # They have dependencies on PrismaticWeb modules which causes circular dependency
      # Prismatic.LLM.Supervisor,
      # Prismatic.Crawler.Supervisor,
      # Prismatic.PropertyIntelligence.Supervisor,

      # Social Agents: Traits & Modalities Loaders (200/200 + 270/270)
      # Loads personality traits and operational modalities from registry into PostgreSQL
      # with idempotent UPSERT, drift detection, telemetry, and version tracking
      Prismatic.Social.Loaders.LoadersSupervisor,

      # Due Diligence Society - M&A Quick Scan orchestrator
      Prismatic.Agents.Societies.DueDiligenceSociety,
      # Note: CrossDomain.Supervisor is managed by PrismaticWeb.Application (references PrismaticWeb modules)

      # ADR Orchestrator - Architecture Decision Record execution pipeline
      Prismatic.ADR.Orchestrator,

      # Prismatization: SelfTestAdapter for system health introspection/evidence
      Prismatic.Core.SelfTestAdapter
    ]

    # Start periodic cleanup for chat sessions (commented out for MCP demo)
    # Prismatic.LLM.ChatSessionSupervisor.start_cleanup_task(
    #   cleanup_interval_minutes: 30,
    #   max_idle_minutes: 60
    # )

    # Warm .claude MCP caches (commands and agents registry)
    Task.start(fn ->
      Prismatic.MCP.Claude.Commands.warm_cache()
      Prismatic.MCP.Claude.Agents.warm_cache()
    end)

    Supervisor.start_link(children, strategy: :one_for_one, name: Prismatic.Supervisor)
  end
end
