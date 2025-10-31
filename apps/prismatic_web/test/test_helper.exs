# Start applications to ensure Repos are available
Application.ensure_all_started(:prismatic)
Application.ensure_all_started(:prismatic_web)

# Configure ExUnit
ExUnit.start()

# Configure Mox for mocking
Mox.defmock(PrismaticWeb.Test.AgentRegistryMock, for: PrismaticWeb.Test.AgentRegistryBehavior)

# Configure Ecto Sandbox for concurrent test isolation
Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)
Ecto.Adapters.SQL.Sandbox.mode(PrismaticWeb.Repo, :manual)

# Test helper module for database management
defmodule PrismaticWebTest.DatabaseHelpers do
  @moduledoc """
  Helpers for managing test database state and isolation.
  """

  import Ecto.Query

  alias Ecto.Adapters.SQL.Sandbox

  @doc """
  Sets up database sandbox for both repos in a test.

  ## Usage

      setup :setup_database
  """
  def setup_database(_context) do
    :ok = Sandbox.checkout(Prismatic.Repo)
    :ok = Sandbox.checkout(PrismaticWeb.Repo)
    {:ok, []}
  end

  @doc """
  Sets up database sandbox with async mode for both repos.

  ## Usage

      setup :setup_database_async
  """
  def setup_database_async(_context) do
    :ok = Sandbox.checkout(Prismatic.Repo)
    :ok = Sandbox.checkout(PrismaticWeb.Repo)
    Sandbox.mode(Prismatic.Repo, {:shared, self()})
    Sandbox.mode(PrismaticWeb.Repo, {:shared, self()})
    {:ok, []}
  end

  @doc """
  Resets all databases to a clean state.

  Useful for integration tests or cleanup after failed tests.
  """
  def reset_all_databases do
    Prismatic.Repo.delete_all(from(t in "storage_data", select: t), [])
    # Add any prismatic_web specific cleanup here
  end
end
