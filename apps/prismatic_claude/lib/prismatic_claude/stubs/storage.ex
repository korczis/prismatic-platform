# Stub modules for PrismaticStorageKuzuDB.* to resolve compilation warnings

defmodule PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter do
  @moduledoc """
  Stub implementation for PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.
  """

  @compile {:autoload, false}

  @spec new(list()) :: term()
  @doc """
  Executes new.

    iex> PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.new(arg_1)
    result

    iex> PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.new(arg_2)
    result

    iex> PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.new(arg_3)
    result
  """
  def new(_opts \\ []) do
    {:ok, %{type: :stub}}
  end

  @spec query(term(), term(), list()) :: term()
  @doc """
  Executes query.

    iex> PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.query(arg_1, arg_1, arg_1)
    result

    iex> PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.query(arg_2, arg_2, arg_2)
    result

    iex> PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.query(arg_3, arg_3, arg_3)
    result
  """
  def query(_adapter, _cypher, _opts \\ []) do
    {:ok, []}
  end
end
