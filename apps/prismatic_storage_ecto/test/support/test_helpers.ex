defmodule TestHelpers do
  @moduledoc """
  Shared setup helpers for prismatic_storage_ecto's Postgres-backed tests.
  """

  alias Ecto.Adapters.SQL.Sandbox

  @doc """
  Checks out a sandboxed connection on TestRepo for the current test process.

  The `prismatic_storage` table itself is created once, non-transactionally,
  in test_helper.exs so it survives every test's sandbox rollback.
  """
  def setup_sandbox(_tags) do
    :ok = Sandbox.checkout(TestRepo)
    :ok
  end

  @doc "Removes all rows from the storage table between tests."
  def clean_test_table do
    Ecto.Adapters.SQL.query!(TestRepo, "DELETE FROM prismatic_storage", [])
    :ok
  end
end
