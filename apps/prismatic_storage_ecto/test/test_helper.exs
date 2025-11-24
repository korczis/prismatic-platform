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
      username: "postgres",
      password: "postgres",
      hostname: "localhost",
      pool: Ecto.Adapters.SQL.Sandbox,
      pool_size: 10,
      telemetry_prefix: [:test_repo]
    ]
    {:ok, config}
  end
end

# Start the test repo
{:ok, _} = TestRepo.start_link()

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
