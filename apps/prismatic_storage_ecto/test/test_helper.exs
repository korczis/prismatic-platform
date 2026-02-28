ExUnit.start()

# Load shared test support modules from umbrella root (if they exist)
# These are only needed for integration tests with real backends
# Unit tests will work without them
try do
  Code.require_file("../../../test/support/real_backends.ex", __DIR__)
  Code.require_file("../../../test/support/storage_factory.ex", __DIR__)
rescue
  _ -> :ok  # Skip if dependencies not available
end

# Start required applications for testing
Application.ensure_all_started(:postgrex)
Application.ensure_all_started(:ecto_sql)

defmodule TestRepo do
  @moduledoc """
  Test repository for PrismaticStorageEcto testing.
  Uses an in-memory database for fast test execution.
  """
  use Ecto.Repo,
    otp_app: :prismatic_storage_ecto,
    adapter: Ecto.Adapters.Postgres

  def init(_type, _config) do
    # Use test database configuration
    config = [
      database: "prismatic_storage_ecto_test",
      username: System.get_env("PGUSER", "postgres"),
      password: System.get_env("PGPASSWORD", "postgres"),
      hostname: "localhost",
      pool: Ecto.Adapters.SQL.Sandbox,
      pool_size: 2,  # Reduced from 10 to prevent pool exhaustion
      telemetry_prefix: [:test_repo]
    ]
    {:ok, config}
  end
end

# Create database if it doesn't exist (ignore errors if it exists)
try do
  System.cmd("createdb", [
    "prismatic_storage_ecto_test",
    "-h", "localhost",
    "-U", System.get_env("PGUSER", "postgres")
  ], stderr_to_stdout: true)
rescue
  _ -> :ok  # Database might already exist
end

# Start the test repo
case TestRepo.start_link() do
  {:ok, _} -> :ok
  {:error, {:already_started, _}} -> :ok
  {:error, reason} ->
    IO.puts("Failed to start TestRepo: #{inspect(reason)}")
    IO.puts("Ensure PostgreSQL is running and database exists")
    System.halt(1)
end

# Set up Ecto Sandbox for parallel test execution
Ecto.Adapters.SQL.Sandbox.mode(TestRepo, :manual)

defmodule TestHelpers do
  @moduledoc """
  Test helper functions for PrismaticStorageEcto tests.
  """

  def setup_sandbox(_context) do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(TestRepo)
    create_test_table()
  end

  def create_test_table(repo \\ TestRepo, table_name \\ "prismatic_storage") do
    repo.query!("""
    CREATE TABLE IF NOT EXISTS #{table_name} (
      key VARCHAR(255) PRIMARY KEY,
      value JSONB NOT NULL,
      inserted_at TIMESTAMP WITHOUT TIME ZONE NOT NULL,
      updated_at TIMESTAMP WITHOUT TIME ZONE NOT NULL
    )
    """)
  end

  def drop_test_table(repo \\ TestRepo, table_name \\ "prismatic_storage") do
    repo.query!("DROP TABLE IF EXISTS #{table_name}")
  end

  def clean_test_table(repo \\ TestRepo, table_name \\ "prismatic_storage") do
    repo.query!("DELETE FROM #{table_name}")
  end
end
