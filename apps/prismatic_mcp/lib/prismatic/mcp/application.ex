defmodule Prismatic.MCP.Application do
  @moduledoc """
  MCP Gateway Application - Phase 3 (with Auto-Boot Infrastructure).

  Supervises:
  - MCP Server: JSON-RPC 2.0 endpoint for agent coordination
  - Blackboard: ETS-based shared memory for agent coordination
  - Cache: ETS-based response caching
  - Context Manager: Shared state storage
  - Capability Registry: Feature discovery
  - Discovery Service: Instance registry with ETS backend
  - Connection Pool: Poolboy for external MCP endpoint connections
  - Server Manager: Individual MCP server lifecycle management
  - Health Aggregator: Unified health monitoring
  - Auto-Boot Orchestrator: 4-phase startup coordination
  """

  use Application

  @impl true
  @spec start(term(), term()) :: term()
  def start(type, args) do
    require Logger

    # Use new ProductGate for application gating
    if PrismaticKernel.ProductGate.should_start?(:prismatic_mcp) do
      do_start(type, args)
    else
      mode = PrismaticKernel.ProductGate.mode_description()
      Logger.warning("[Prismatic.MCP] Skipping Prismatic MCP startup - Running in #{mode}")
      Logger.info("[Prismatic.MCP] Starting noop supervisor to satisfy OTP Application contract")

      {:ok, pid} =
        Supervisor.start_link([], strategy: :one_for_one, name: Prismatic.MCP.NoopSupervisor)

      {:ok, pid}
    end
  end

  @doc """
  Check if the application should run in standalone mode.

  Returns true only when the STANDALONE environment variable is exactly `"true"` --
  the check is case-sensitive and is not trimmed. This previously documented `"1"`,
  `"yes"` and `"YES"` as also enabling it; that has never been true, because the
  function delegates to `PrismaticKernel.ProductGate.standalone_mode?/0`, which is
  `System.get_env("STANDALONE") == "true"`.

  @deprecated Use PrismaticKernel.ProductGate.should_start?/1 instead
  """
  def standalone_mode? do
    # Delegate to ProductGate for backward compatibility
    PrismaticKernel.ProductGate.standalone_mode?()
  end

  @impl true
  @spec stop(term()) :: :ok
  def stop(_state) do
    # Clean up telemetry handlers and ETS tables on shutdown
    Prismatic.MCP.Telemetry.detach_handlers()

    # Clean up reload history ETS table
    Prismatic.MCP.Tools.Reload.cleanup_reload_history()

    :ok
  end

  defp do_start(_type, _args) do
    # Note: :fuse is an Erlang application, not a supervisor child.
    # It's started via application dependencies, not as a supervisor child.
    # Circuit breakers are created via :fuse.install/2 calls, not via start_link.

    # Attach telemetry handlers before starting children
    Prismatic.MCP.Telemetry.attach_handlers()

    # ARCHER SUPREME FIX: Conditional PubSub to prevent "already started" conflicts
    # During umbrella tests, multiple apps may try to start PubSub causing crashes
    pubsub_spec =
      case Process.whereis(Prismatic.PubSub) do
        nil -> [{Phoenix.PubSub, [name: Prismatic.PubSub, adapter: Phoenix.PubSub.PG2]}]
        _pid -> []
      end

    # Why: when phx.server boots, kill any stale `mix mcp.stdio` processes
    # from this repo that survived prior crashed Claude Code sessions.
    # Each orphan holds a Postgres connection pool and after a few sessions
    # exhausts max_connections=100. SKIP this in stdio child mode (the child
    # would otherwise kill its sibling stdio processes from other Claude
    # sessions). One-shot Task spec; restart=:temporary so it never re-runs.
    orphan_reaper_spec =
      if System.get_env("MCP_STDIO_MODE") == "1" do
        []
      else
        [
          Supervisor.child_spec(
            {Task, fn -> Prismatic.MCP.OrphanReaper.reap_orphans() end},
            id: :prismatic_mcp_orphan_reaper,
            restart: :temporary
          )
        ]
      end

    children =
      pubsub_spec ++
        orphan_reaper_spec ++
        [
          # Audit Log - ETS-backed bounded execution record store
          {Prismatic.MCP.AuditLog, []},

          # MCP Server - JSON-RPC 2.0 endpoint for agent coordination
          {Prismatic.MCP.Server, []},

          # Note: AuthManager and RateLimiter removed - using simplified MCP integration

          # Blackboard - ETS-based shared memory for multi-agent coordination
          {Prismatic.MCP.Blackboard, []},

          # Claude Client - MCP tools for Claude Code integration
          {Prismatic.MCP.ClaudeClient, []},

          # Cache - ETS-based response caching
          {Prismatic.MCP.Cache, []},

          # Context Manager - Shared state storage (Phase 4)
          {Prismatic.MCP.Context, []},

          # Capability Registry - Feature discovery (Phase 5)
          {Prismatic.MCP.Capability, []},

          # Discovery Service - Instance registry (GenServer + ETS)
          {Prismatic.MCP.Discovery, []},

          # Health Checker - Periodic health monitoring for MCP instances
          {Prismatic.MCP.HealthChecker, []},

          # Cooperation Framework - Multi-agent coordination protocol
          {PrismaticMcp.Cooperation, []},

          # Connection Pool - HTTP client pool for external MCP servers
          connection_pool_spec(),

          # === Claude 4.6 Enhancement Layer ===

          # Claude 4.6 Capabilities - Multi-modal, computer use, 200K context
          {Prismatic.MCP.Claude46Capabilities, []},

          # Semantic Router - ML-based agent selection with hybrid 4-factor scoring
          {Prismatic.MCP.SemanticRouter, %{strategy: :hybrid}},

          # === Background Services (Sync/Coop Enhancement) ===

          # Background Task Queue - Priority-based async task processing
          {Prismatic.MCP.Background.TaskQueue, []},

          # Realtime Sync Engine - Event-driven synchronization
          {Prismatic.MCP.Background.RealtimeSync, []},

          # State Store - Persistent state management (ETS + DETS)
          {Prismatic.MCP.Background.StateStore, []},

          # Coordination Engine - Intelligent multi-agent coordination
          {Prismatic.MCP.Background.CoordinationEngine, []},

          # === Auto-Boot Infrastructure ===

          # Server Manager - Individual MCP server lifecycle management
          {Prismatic.MCP.ServerManager, []},

          # Health Aggregator - Unified health monitoring across all servers
          {Prismatic.MCP.HealthAggregator, []},

          # Stream Supervisor - DynamicSupervisor for collaboration streams
          {Prismatic.MCP.StreamSupervisor, []},

          # Auto-Boot Orchestrator - 4-phase startup coordination
          {Prismatic.MCP.AutoBootOrchestrator, []}
        ]

    opts = [strategy: :one_for_one, name: Prismatic.MCP.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp connection_pool_spec do
    pool_config = [
      name: {:local, :mcp_connection_pool},
      worker_module: Prismatic.MCP.Client.Worker,
      size: 10,
      max_overflow: 5
    ]

    :poolboy.child_spec(:mcp_connection_pool, pool_config)
  end
end
