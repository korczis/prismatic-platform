defmodule PrismaticHawkeyeWeb.ConnCase do
  @moduledoc """
  This module defines the test case to be used by
  tests that require setting up a connection for Hawkeye Visitor Intelligence.

  Such tests rely on `Phoenix.ConnTest` and also
  import other functionality to make it easier
  to build common data structures and query the data layer.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use PrismaticHawkeyeWeb.ConnCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      # Import conveniences for testing with connections
      import Phoenix.ConnTest
      import Plug.Conn
      import PrismaticHawkeyeWeb.ConnCase

      # The default endpoint for testing
      @endpoint PrismaticHawkeyeWeb.Endpoint
    end
  end

  setup tags do
    # Setup database sandbox if repo is available and test requires it
    if !Map.get(tags, :skip_db) do
      if repo_available?(PrismaticHawkeye.Repo) do
        # Use shared mode when allow_spawned is set (for background workers)
        is_async = Map.get(tags, :async, false)
        allow_spawned = Map.get(tags, :allow_spawned, false)
        shared_mode = not is_async or allow_spawned

        pid = Sandbox.start_owner!(PrismaticHawkeye.Repo, shared: shared_mode)
        on_exit(fn -> Sandbox.stop_owner(pid) end)
      end
    end

    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end

  # Check if a repo is available (started and registered)
  defp repo_available?(repo) do
    Code.ensure_loaded?(repo) and Process.whereis(repo) != nil
  end
end
