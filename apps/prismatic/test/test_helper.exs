# Configure ExUnit
ExUnit.start()

# Configure Ecto Sandbox for concurrent test isolation
Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)

# Start Embeddings Cache for Vector Memory tests
{:ok, _} = Prismatic.Embeddings.Cache.start_link()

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
