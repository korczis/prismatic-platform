defmodule TestRepo do
  @moduledoc """
  Test Ecto repo for doctests and testing purposes.
  """

  def __pool__, do: nil

  def get(_schema, _id, _opts \\ []), do: nil
  def get!(_schema, _id, _opts \\ []), do: raise(Ecto.NoResultsError, queryable: nil)
  def get_by(_schema, _clauses, _opts \\ []), do: nil
  def get_by!(_schema, _clauses, _opts \\ []), do: raise(Ecto.NoResultsError, queryable: nil)
  def all(_queryable, _opts \\ []), do: []
  def one(_queryable, _opts \\ []), do: nil
  def one!(_queryable, _opts \\ []), do: raise(Ecto.NoResultsError, queryable: nil)
  def stream(_queryable, _opts \\ []), do: []
  def insert(_struct_or_changeset, _opts \\ []), do: {:ok, %{}}
  def insert!(_struct_or_changeset, _opts \\ []), do: %{}
  def update(_changeset, _opts \\ []), do: {:ok, %{}}
  def update!(_changeset, _opts \\ []), do: %{}
  def delete(_struct_or_changeset, _opts \\ []), do: {:ok, %{}}
  def delete!(_struct_or_changeset, _opts \\ []), do: %{}
  def delete_all(_queryable, _opts \\ []), do: {0, nil}
  def insert_or_update(_changeset, _opts \\ []), do: {:ok, %{}}
  def insert_or_update!(_changeset, _opts \\ []), do: %{}
  def query(_sql, _params \\ [], _opts \\ []), do: {:ok, %{}}
  def query!(_sql, _params \\ [], _opts \\ []), do: %{}
  def transaction(fun_or_multi, _opts \\ [])
  def transaction(fun, _opts) when is_function(fun), do: {:ok, fun.()}
  def transaction(_multi, _opts), do: {:ok, :ok}
  def rollback(_value), do: :ok
  def aggregate(_queryable, _aggregate, _field, _opts \\ []), do: 0
end

defmodule PrismaticStorageEctoTest do
  use ExUnit.Case

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageEcto,
    adapter_opts: [repo: TestRepo],
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  doctest PrismaticStorageEcto

  # Note: These tests would require a real database connection
  # For now we include contract testing which validates the interface

  describe "ecto specific functionality" do
    @tag :skip
    test "database connection required tests" do
      # These tests would require setting up a test database
      # Could be implemented with a test repo configuration
      assert true
    end
  end
end
