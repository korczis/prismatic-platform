# Test helper for PrismaticVisitorIntelligence

ExUnit.start(capture_log: true)

# Ensure Prismatic application (and Repo) is started
{:ok, _} = Application.ensure_all_started(:prismatic)

# Configure test environment
Application.put_env(:prismatic_visitor_intelligence, :test_mode, true)
Application.put_env(:prismatic_visitor_intelligence, :enable_enrichment, false)

# Set up Ecto sandbox for database isolation
Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)

# Set up ETS tables for all tests
PrismaticVisitorIntelligence.TestHelpers.setup_test_tables()

# Ensure Cache GenServer is started once for all tests (idempotent)
# This prevents "already_started" errors when individual tests try to start_supervised!(Cache)
PrismaticVisitorIntelligence.TestHelpers.ensure_cache_started()