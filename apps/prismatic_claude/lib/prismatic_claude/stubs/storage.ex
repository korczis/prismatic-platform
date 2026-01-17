# Stub modules for PrismaticStorageKuzuDB.* to resolve compilation warnings

defmodule PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter do
  @moduledoc """
  Stub implementation for PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.
  """

  @compile {:autoload, false}

  @spec new(list()) :: term()
  def new(_opts \\ []) do
    {:ok, %{type: :stub}}
  end

  @spec query(term(), term(), list()) :: term()
  def query(_adapter, _cypher, _opts \\ []) do
    {:ok, []}
  end
end
