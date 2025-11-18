# Configure ExUnit first (before starting app)
# E2E tests are excluded by default - run with: mix test --include e2e
ExUnit.start()
ExUnit.configure(exclude: [:e2e], timeout: 60_000)

# TEST ENVIRONMENT SETUP
# Start :prismatic application with env: :test configuration
# This skips problematic workers (Runtime.Coordinator, etc.) while starting Repo
IO.puts("🔧 Starting Prismatic application in test mode...")

# Start Prismatic application (includes Repo, PubSub, and test-safe workers)
case Application.ensure_all_started(:prismatic) do
  {:ok, _apps} ->
    IO.puts("✅ Prismatic application started successfully")

<<<<<<< HEAD
    # Wait for Repo to be fully registered (max 5 seconds)
    # This prevents "Repo not started" errors during test setup
    repo_ready =
      Enum.reduce_while(1..50, false, fn _attempt, _acc ->
        case Process.whereis(Prismatic.Repo) do
          nil ->
            Process.sleep(100)
            {:cont, false}

          _pid ->
            # Double-check Repo is registered in Ecto.Repo.Registry
            try do
              _meta = Ecto.Repo.Registry.lookup(Prismatic.Repo)
              {:halt, true}
            rescue
              _ ->
                Process.sleep(100)
                {:cont, false}
            end
        end
      end)

    if repo_ready do
      # Configure Ecto Sandbox for concurrent test isolation
      Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)
      IO.puts("✅ Database sandbox configured for Prismatic.Repo")
    else
      IO.puts("⚠️  Timeout waiting for Prismatic.Repo to start")
      IO.puts("   Tests requiring database access may fail")
    end

=======
    # Configure Ecto Sandbox for concurrent test isolation
    if Code.ensure_loaded?(Prismatic.Repo) do
      Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)
      IO.puts("✅ Database sandbox configured for Prismatic.Repo")
    end

>>>>>>> origin/feat/rc1-siege-G1toG3
  {:error, {app, reason}} ->
    IO.puts("⚠️  Failed to start #{app}: #{inspect(reason)}")
    IO.puts("   Some tests may fail without full application")
end

# Start Investigations Registry for RunCoordinator tests (not in application.ex)
case Registry.start_link(keys: :unique, name: Prismatic.Investigations.Registry) do
  {:ok, _} -> IO.puts("✅ Investigations Registry started")
  {:error, {:already_started, _}} -> IO.puts("ℹ️  Investigations Registry already running")
  {:error, reason} -> IO.puts("⚠️  Investigations Registry start failed: #{inspect(reason)}")
<<<<<<< HEAD
end

# Start AgentRegistry for NanoPubSub benchmark tests (agent discovery)
case Registry.start_link(keys: :unique, name: Prismatic.AgentRegistry) do
  {:ok, _} -> IO.puts("✅ AgentRegistry started for NanoPubSub tests")
  {:error, {:already_started, _}} -> IO.puts("ℹ️  AgentRegistry already running")
  {:error, reason} -> IO.puts("⚠️  AgentRegistry start failed: #{inspect(reason)}")
=======
>>>>>>> origin/feat/rc1-siege-G1toG3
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
