defmodule PrismaticHawkeye.DataCase do
  @moduledoc """
  Test case template for HAWKEYE tests requiring data layer access.

  Provides helpers for testing multi-tenant functionality including
  tenant isolation, schema management, and context propagation.
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      import PrismaticHawkeye.DataCase

      alias PrismaticHawkeye.Repo
    end
  end

  setup tags do
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(PrismaticHawkeye.Repo, shared: not tags[:async])
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)

    # Reset any in-memory tenant state
    reset_tenant_registry()

    :ok
  end

  @doc """
  Helper to extract errors from a changeset for testing.
  """
  def errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end

  @doc """
  Reset tenant registry for test isolation.
  """
  def reset_tenant_registry do
    # Clear any ETS tables or Agent state used for tenant tracking
    try do
      if :ets.whereis(:hawkeye_tenants) != :undefined do
        :ets.delete_all_objects(:hawkeye_tenants)
      end
    rescue
      _ -> :ok
    end

    :ok
  end
end
