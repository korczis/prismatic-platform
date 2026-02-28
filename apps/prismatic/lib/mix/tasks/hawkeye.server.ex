# ============================================================================
# HAWKEYE SERVER MIX TASK
# ============================================================================
# Starts HAWKEYE Visitor Intelligence in isolated mode
#
# Usage:
#   mix hawkeye.server
#
# Environment:
#   HAWKEYE_WORKSPACE_ID - Workspace ID (default: "default")
#   HAWKEYE_MAX_QUEUE_SIZE - Broadway queue size (default: "10000")
#   HAWKEYE_ENRICHMENT_ENABLED - Enable enrichment (default: "true")
#   HAWKEYE_INFERENCE_ENABLED - Enable inference (default: "true")

defmodule Mix.Tasks.Hawkeye.Server do
  @moduledoc """
  Start HAWKEYE Visitor Intelligence server in isolated mode.

  This task starts ONLY the HAWKEYE subsystem without booting the full
  Prismatic umbrella application. It provides a lightweight development
  environment focused on visitor intelligence features.

  ## Usage

      mix hawkeye.server

  ## What Starts

  **Core Infrastructure**:
  - Prismatic.Repo (PostgreSQL connection pool)
  - Phoenix.PubSub (Real-time event broadcasting)
  - Req.Finch (HTTP client for API calls)
  - DNSCluster (Service discovery)

  **HAWKEYE Components**:
  - Prismatic.FeatureFlagsServer (Feature flag management)
  - Prismatic.VisitorIntelligence.Supervisor (Broadway pipeline)
    - Validation stage
    - Enrichment stage (MaxMind GeoIP2, Hunter.io)
    - Scoring stage (Lead qualification)
    - Inference stage (Intent detection)

  **NOT Started** (Full Prismatic only):
  - OSINT sources and crawlers
  - LLM orchestration and chat sessions
  - Agent coordination and societies
  - MCP servers and execution
  - Mycelium network
  - All other Prismatic services

  ## Environment Configuration

  ```bash
  # Optional: Customize HAWKEYE configuration
  export HAWKEYE_WORKSPACE_ID="my-workspace"
  export HAWKEYE_MAX_QUEUE_SIZE="50000"
  export HAWKEYE_ENRICHMENT_ENABLED="true"
  export HAWKEYE_INFERENCE_ENABLED="true"

  # Start server
  mix hawkeye.server
  ```

  ## Development Workflow

  ```bash
  # Terminal 1: Start infrastructure
  docker-compose -f docker-compose.dev.yml up -d

  # Terminal 2: Start HAWKEYE
  export PRISMATIC_MODE=hawkeye
  mix hawkeye.server

  # Terminal 3: Run smoke tests
  mix hawkeye.smoke.auth
  mix hawkeye.smoke.tracking
  ```

  ## Access

  - Web dashboard: http://localhost:4000
  - Email preview: http://localhost:4000/dev/mailbox
  - Login: demo@hawkeye.app / demo123456

  ## Troubleshooting

  If HAWKEYE doesn't start in isolated mode:
  - Verify PRISMATIC_MODE=hawkeye is set
  - Check Prismatic.Application logs for HAWKEYE mode confirmation
  - Ensure database is migrated: mix ecto.migrate
  - Verify demo account exists: mix hawkeye.demo --account-only

  ## Related Tasks

  - `mix hawkeye.demo` - Create demo account and mock data
  - `mix hawkeye.dev.reset` - Reset HAWKEYE database schemas
  - `mix hawkeye.verify` - Verify system health
  - `mix hawkeye.simulate` - Generate visitor events
  """

  use Mix.Task

  @shortdoc "Start HAWKEYE Visitor Intelligence server (isolated mode)"

  @requirements ["app.config"]

  @impl Mix.Task
  def run(_args) do
    Mix.shell().info("""
    🦅 ARCHER SUPREME HAWKEYE SERVER
    ============================================================================
    Starting HAWKEYE Visitor Intelligence in ISOLATED mode
    """)

    # Set HAWKEYE-only mode
    System.put_env("PRISMATIC_MODE", "hawkeye")

    # Display configuration
    display_configuration()

    # Display startup components
    display_startup_components()

    Mix.shell().info("""
    ============================================================================
    🚀 Starting HAWKEYE server...

    Press Ctrl+C twice to stop
    """)

    # Start Phoenix server (which will respect PRISMATIC_MODE=hawkeye)
    Mix.Task.run("phx.server")
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  defp display_configuration do
    workspace_id = System.get_env("HAWKEYE_WORKSPACE_ID", "default")
    max_queue_size = System.get_env("HAWKEYE_MAX_QUEUE_SIZE", "10000")
    enrichment_enabled = System.get_env("HAWKEYE_ENRICHMENT_ENABLED", "true")
    inference_enabled = System.get_env("HAWKEYE_INFERENCE_ENABLED", "true")

    Mix.shell().info("""
    📊 Configuration:
       Workspace ID: #{workspace_id}
       Queue Size: #{max_queue_size} events
       Enrichment: #{if enrichment_enabled == "true", do: "✅ Enabled", else: "❌ Disabled"}
       Inference: #{if inference_enabled == "true", do: "✅ Enabled", else: "❌ Disabled"}
    """)
  end

  defp display_startup_components do
    Mix.shell().info("""
    🔧 Components Starting:
       ✅ Prismatic.Repo (PostgreSQL)
       ✅ Phoenix.PubSub (Event bus)
       ✅ Req.Finch (HTTP client)
       ✅ Prismatic.FeatureFlagsServer
       ✅ Prismatic.VisitorIntelligence.Supervisor
          ↳ Broadway Pipeline (4 stages)
          ↳ Dead Letter Queue
          ↳ Circuit Breakers
          ↳ Cost Tracker

    ❌ NOT Starting (Full Prismatic only):
       • OSINT sources and crawlers
       • LLM orchestration
       • Agent coordination
       • MCP servers
       • Mycelium network
       • All other services
    """)
  end
end
