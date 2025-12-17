# Test helper for PrismaticVisitorIntelligence

ExUnit.start(capture_log: true)

# Ensure Prismatic application (and Repo) is started
{:ok, _} = Application.ensure_all_started(:prismatic)

# Configure test environment
Application.put_env(:prismatic_visitor_intelligence, :test_mode, true)
Application.put_env(:prismatic_visitor_intelligence, :enable_enrichment, false)

# Set up Ecto sandbox for database isolation
Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)

# Load Mox for mock support
Application.ensure_all_started(:mox)

# Load test support files
Code.require_file("support/mocks.ex", __DIR__)
Code.require_file("support/test_helpers.exs", __DIR__)
Code.require_file("support/data_case.ex", __DIR__)

# Set up ETS tables for all tests (if helper exists)
if Code.ensure_loaded?(PrismaticVisitorIntelligence.TestHelpers) and
   function_exported?(PrismaticVisitorIntelligence.TestHelpers, :setup_test_tables, 0) do
  PrismaticVisitorIntelligence.TestHelpers.setup_test_tables()
end

# Ensure Cache GenServer is started once for all tests (idempotent)
# This prevents "already_started" errors when individual tests try to start_supervised!(Cache)
if Code.ensure_loaded?(PrismaticVisitorIntelligence.TestHelpers) and
   function_exported?(PrismaticVisitorIntelligence.TestHelpers, :ensure_cache_started, 0) do
  PrismaticVisitorIntelligence.TestHelpers.ensure_cache_started()
end