defmodule PrismaticTrinityNexus.Application do
  @moduledoc """
  Trinity Nexus Application - Real-time AI-first investigation platform.

  Coordinates 4 core systems:
  1. OSINT Engine - Real-time aggregation from 27K+ sources
  2. AI Pipeline - Streaming analysis with Claude/GPT-4 integration
  3. Investigation Dashboard - Zero-latency LiveView interface
  4. Agent Orchestrator - Multi-agent coordination system
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # PubSub for real-time communication
      {Phoenix.PubSub, name: PrismaticTrinityNexus.PubSub},

      # Real-time OSINT aggregation engine
      PrismaticTrinityNexus.OSINTEngine.Supervisor,

      # Streaming AI analysis pipeline
      PrismaticTrinityNexus.AIPipeline.Supervisor,

      # Agent orchestration system
      PrismaticTrinityNexus.AgentOrchestrator.Supervisor,

      # Investigation state management
      {Registry, keys: :unique, name: PrismaticTrinityNexus.InvestigationRegistry},

      # HTTP client pool for OSINT sources
      {Finch, name: PrismaticTrinityNexus.Finch, pools: %{
        default: [size: 100, count: 8]
      }},

      # Rate limiting for source queries
      PrismaticTrinityNexus.RateLimiter,

      # Telemetry supervision
      PrismaticTrinityNexus.Telemetry
    ]

    opts = [strategy: :one_for_one, name: PrismaticTrinityNexus.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
