defmodule PerimeterStandalone.DataCase do
  @moduledoc """
  Test case for database-related tests.

  Sets up Ecto SQL Sandbox for transactional tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      alias PerimeterStandalone.Repo

      import Ecto
      import Ecto.Changeset
      import Ecto.Query
      import PerimeterStandalone.DataCase
    end
  end

  setup tags do
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(PerimeterStandalone.Repo, shared: not tags[:async])
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)

    :ok
  end
end
