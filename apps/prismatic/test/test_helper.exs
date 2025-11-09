# Configure ExUnit first (before starting app)
ExUnit.start()

# MINIMAL TEST ENVIRONMENT SETUP
# DO NOT start full :prismatic application - it has worker processes that crash
# Instead, start only the essential services needed for E2E tests

IO.puts("🔧 Setting up minimal test environment (skipping full app)...")

# Start Phoenix.PubSub FIRST - required for all mycelial event tests
case Process.whereis(Prismatic.PubSub) do
  nil ->
    {:ok, _} =
      Supervisor.start_link(
        [{Phoenix.PubSub, name: Prismatic.PubSub}],
        strategy: :one_for_one,
        name: Prismatic.Test.PubSubSupervisor
      )

    IO.puts("✅ Started Prismatic.PubSub for event tests")

  _pid ->
    IO.puts("✅ Prismatic.PubSub already running")
end

# Configure Ecto Sandbox for concurrent test isolation (if Repo is available)
if Code.ensure_loaded?(Prismatic.Repo) do
  try do
    Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)
    IO.puts("✅ Database sandbox configured for Prismatic.Repo")
  rescue
    e in RuntimeError ->
      IO.puts("⚠️  Skipping database sandbox - Repo not started: #{inspect(e)}")
  end
else
  IO.puts("ℹ️  Prismatic.Repo not available - skipping database sandbox")
end

# Start Embeddings Cache for Vector Memory tests (if available)
if Code.ensure_loaded?(Prismatic.Embeddings.Cache) do
  case Prismatic.Embeddings.Cache.start_link() do
    {:ok, _} -> IO.puts("✅ Embeddings Cache started")
    {:error, {:already_started, _}} -> IO.puts("ℹ️  Embeddings Cache already running")
    {:error, reason} -> IO.puts("⚠️  Embeddings Cache start skipped: #{inspect(reason)}")
  end
else
  IO.puts("ℹ️  Embeddings Cache not available - skipping")
end

# Start Agent Registry for agent tests
case Registry.start_link(keys: :unique, name: Prismatic.AgentRegistry) do
  {:ok, _} -> IO.puts("✅ Agent Registry started")
  {:error, {:already_started, _}} -> IO.puts("ℹ️  Agent Registry already running")
  {:error, reason} -> IO.puts("⚠️  Agent Registry start failed: #{inspect(reason)}")
end

# Start MCP Coordinator Registry for MCP tests
case Registry.start_link(keys: :unique, name: Prismatic.MCP.CoordinatorRegistry) do
  {:ok, _} -> IO.puts("✅ MCP Coordinator Registry started")
  {:error, {:already_started, _}} -> IO.puts("ℹ️  MCP Coordinator Registry already running")
  {:error, reason} -> IO.puts("⚠️  MCP Coordinator Registry start failed: #{inspect(reason)}")
end

# Start Eliminator Agent Registry for eliminator supervisor tests
case Registry.start_link(keys: :unique, name: Prismatic.Agents.Eliminator.Registry) do
  {:ok, _} -> IO.puts("✅ Eliminator Agent Registry started")
  {:error, {:already_started, _}} -> IO.puts("ℹ️  Eliminator Agent Registry already running")
  {:error, reason} -> IO.puts("⚠️  Eliminator Agent Registry start failed: #{inspect(reason)}")
end

# Start Society Registry for society coordinator tests
case Registry.start_link(keys: :unique, name: :society_registry) do
  {:ok, _} -> IO.puts("✅ Society Registry started")
  {:error, {:already_started, _}} -> IO.puts("ℹ️  Society Registry already running")
  {:error, reason} -> IO.puts("⚠️  Society Registry start failed: #{inspect(reason)}")
end

# Verify PubSub is still available (sanity check)
case Process.whereis(Prismatic.PubSub) do
  nil -> IO.puts("⚠️  WARNING: Prismatic.PubSub disappeared - tests may fail")
  _pid -> IO.puts("✅ Prismatic.PubSub verified available for tests")
end

# Load test support modules
Code.require_file("test/support/llm_test_config.exs", File.cwd!())

# Test helper module for database management
defmodule PrismaticTest.DatabaseHelpers do
  @moduledoc """
  Helpers for managing test database state and isolation.
  """

  alias Ecto.Adapters.SQL.Sandbox

  @doc """
  Sets up database sandbox for a test.

  ## Usage

      setup :setup_database
  """
  def setup_database(_context) do
    :ok = Sandbox.checkout(Prismatic.Repo)
    {:ok, []}
  end

  @doc """
  Sets up database sandbox with async mode.

  ## Usage

      setup :setup_database_async
  """
  def setup_database_async(_context) do
    :ok = Sandbox.checkout(Prismatic.Repo)
    Sandbox.mode(Prismatic.Repo, {:shared, self()})
    {:ok, []}
  end

  @doc """
  Truncates all tables in the test database.

  Useful for cleanup between test suites.
  """
  def truncate_all_tables do
    Ecto.Adapters.SQL.query!(
      Prismatic.Repo,
      """
      DO $$ DECLARE
        r RECORD;
      BEGIN
        FOR r IN (SELECT tablename FROM pg_tables WHERE schemaname = 'public') LOOP
          EXECUTE 'TRUNCATE TABLE ' || quote_ident(r.tablename) || ' CASCADE';
        END LOOP;
      END $$;
      """
    )
  end

  @doc """
  Resets the database to a clean state.

  Useful for integration tests or cleanup after failed tests.
  """
  def reset_database do
    import Ecto.Query
    Prismatic.Repo.delete_all(from(t in "storage_data"))
  end
end
