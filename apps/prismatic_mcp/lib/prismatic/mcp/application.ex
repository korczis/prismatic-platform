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
  def start(_type, _args) do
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

    children =
      pubsub_spec ++
        [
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
