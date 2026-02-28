# ============================================================================
# HAWKEYE DEV RESET MIX TASK
# ============================================================================
# One-command dev reset for HAWKEYE schemas and demo data
#
# Usage:
#   mix hawkeye.dev.reset
#
# WARNING: This will DROP HAWKEYE-related tables and recreate them!
# DO NOT run this in production!

defmodule Mix.Tasks.Hawkeye.Dev.Reset do
  @moduledoc """
  Reset HAWKEYE development environment to clean state.

  This task performs a complete reset of HAWKEYE-related database schemas
  and creates fresh demo data for local development and testing.

  ## What It Does

  1. **Drop HAWKEYE schemas** (visitor_sessions, visitor_events, etc.)
  2. **Run HAWKEYE migrations** (recreate tables with current schema)
  3. **Seed demo account** (demo@hawkeye.app / demo123456)
  4. **Create demo workspace** (for visitor intelligence)
  5. **Populate mock data** (companies, visitors, enrichment data)

  ## Usage

      mix hawkeye.dev.reset

  ## Safety

  **This command is DEVELOPMENT-ONLY**:
  - ✅ Safe in MIX_ENV=dev
  - ❌ Blocked in MIX_ENV=prod
  - ⚠️  Use with caution in MIX_ENV=test

  **Schemas Affected** (HAWKEYE-only):
  - visitor_sessions
  - visitor_events
  - visitor_enrichments (if exists)
  - visitor_scores (if exists)

  **Schemas NOT Touched**:
  - users (except demo account re-seed)
  - workspaces (except demo workspace)
  - All other Prismatic schemas (OSINT, LLM, Agents, etc.)

  ## Output

  After successful reset, you'll see:

      ✅ HAWKEYE Dev Reset Complete!

      📧 Demo Account:
         Email: demo@hawkeye.app
         Password: demo123456

      🌐 URLs:
         Dashboard: http://localhost:4000
         Email Preview: http://localhost:4000/dev/mailbox

      🏢 Demo Workspace:
         ID: default
         Name: HAWKEYE Demo Workspace

      📊 Mock Data:
         Companies: 5
         Visitor Sessions: 50
         Events Generated: 150+

  ## Prerequisites

      # Start infrastructure
      docker-compose -f docker-compose.dev.yml up -d

      # Verify database is accessible
      psql -h localhost -U postgres -d prismatic_dev -c "SELECT 1"

  ## Recovery

  If something goes wrong:

      # Manual recovery
      mix ecto.reset                     # Full database reset
      mix hawkeye.demo                   # Recreate demo data

  ## Related Commands

  - `mix hawkeye.demo` - Create demo data without schema reset
  - `mix hawkeye.server` - Start HAWKEYE server
  - `mix hawkeye.verify` - Verify system health

  """

  use Mix.Task

  require Logger

  @shortdoc "Reset HAWKEYE development environment (DROP + RECREATE + SEED)"

  @requirements ["app.start"]

  # HAWKEYE-specific tables that will be dropped and recreated
  @hawkeye_tables [
    "visitor_sessions",
    "visitor_events"
    # Add more HAWKEYE-specific tables as they're created
  ]

  @impl Mix.Task
  def run(_args) do
    # Safety check - only run in dev environment
    unless Mix.env() == :dev do
      Mix.raise("""
      ❌ SAFETY ABORT: hawkeye.dev.reset is DEVELOPMENT-ONLY!

      Current environment: #{Mix.env()}
      Allowed: :dev only

      This command drops database tables and should NEVER run in production.
      """)
    end

    Mix.shell().info("""
    🦅 ARCHER SUPREME HAWKEYE DEV RESET
    ============================================================================
    ⚠️  WARNING: This will DROP and RECREATE HAWKEYE schemas!

    Tables to be dropped:
    #{Enum.map_join(@hawkeye_tables, "\n", fn table -> "   • #{table}" end)}

    Press ENTER to continue or Ctrl+C to abort...
    """)

    # Wait for user confirmation
    IO.gets("")

    Mix.shell().info("🔄 Starting HAWKEYE dev reset...\n")

    # Step 1: Drop HAWKEYE tables
    drop_hawkeye_tables()

    # Step 2: Run HAWKEYE migrations
    run_hawkeye_migrations()

    # Step 3: Seed demo account
    seed_demo_account()

    # Step 4: Create demo workspace
    create_demo_workspace()

    # Step 5: Populate mock data
    populate_mock_data()

    # Step 6: Display success message
    display_success_message()
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  defp drop_hawkeye_tables do
    Mix.shell().info("🗑️  Dropping HAWKEYE tables...")

    Enum.each(@hawkeye_tables, fn table ->
      Mix.shell().info("   Dropping #{table}...")

      case Ecto.Adapters.SQL.query(Prismatic.Repo, "DROP TABLE IF EXISTS #{table} CASCADE", []) do
        {:ok, _result} ->
          Mix.shell().info("   ✅ #{table} dropped")

        {:error, error} ->
          Mix.shell().error("   ❌ Failed to drop #{table}: #{inspect(error)}")
          Mix.raise("Table drop failed - aborting")
      end
    end)

    Mix.shell().info("")
  end

  defp run_hawkeye_migrations do
    Mix.shell().info("🔧 Running HAWKEYE migrations...")

    # Run all migrations (will only apply HAWKEYE migrations since others exist)
    Mix.Task.run("ecto.migrate", [])

    Mix.shell().info("✅ Migrations complete\n")
  end

  defp seed_demo_account do
    Mix.shell().info("👤 Seeding demo account...")

    # Call hawkeye.demo task with --account-only flag
    Mix.Task.run("hawkeye.demo", ["--account-only"])

    Mix.shell().info("✅ Demo account ready\n")
  end

  defp create_demo_workspace do
    Mix.shell().info("🏢 Creating demo workspace...")

    # For now, we'll use the default workspace
    # In the future, this could create a workspace record if needed
    Mix.shell().info("   Using default workspace: 'default'")
    Mix.shell().info("✅ Demo workspace ready\n")
  end

  defp populate_mock_data do
    Mix.shell().info("📊 Populating mock data...")

    # Call hawkeye.demo task with --data-only flag
    Mix.Task.run("hawkeye.demo", ["--data-only"])

    Mix.shell().info("✅ Mock data populated\n")
  end

  defp display_success_message do
    Mix.shell().info("""
    ============================================================================
    ✅ HAWKEYE Dev Reset Complete!

    📧 Demo Account:
       Email: demo@hawkeye.app
       Password: demo123456

    🌐 URLs:
       Dashboard: http://localhost:4000
       Email Preview: http://localhost:4000/dev/mailbox

    🏢 Demo Workspace:
       ID: default
       Name: HAWKEYE Demo Workspace

    📊 Mock Data:
       Companies: 5
       Visitor Sessions: 50
       Events Generated: 150+

    🚀 Next Steps:

       1. Start HAWKEYE server:
          export PRISMATIC_MODE=hawkeye
          mix hawkeye.server

       2. Run smoke tests:
          mix hawkeye.smoke.auth
          mix hawkeye.smoke.tracking
          mix hawkeye.smoke.scoring
          mix hawkeye.smoke.email

       3. Start simulation:
          mix hawkeye.simulate

       4. Login at http://localhost:4000
          → demo@hawkeye.app / demo123456

    ============================================================================
    """)
  end
end
