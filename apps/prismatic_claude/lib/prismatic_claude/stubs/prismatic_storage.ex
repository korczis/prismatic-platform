# Stub module for PrismaticStorage to resolve compilation warnings

defmodule PrismaticStorage do
  @moduledoc """
  Stub implementation for PrismaticStorage.

  This module exists solely to resolve compilation warnings in prismatic_claude.
  All functions return empty results or `:not_implemented` errors.
  """

  @compile {:autoload, false}

  def get(_adapter, _key, _opts \\ []) do
    {:error, :not_found}
  end

  def put(_adapter, _key, _value, _opts \\ []) do
    {:error, :not_implemented}
  end

  def delete(_adapter, _key, _opts \\ []) do
    :ok
  end

  def list(_adapter, _opts \\ []) do
    {:ok, []}
  end

  def stream(_adapter, _opts \\ []) do
    []
  end

  def transaction(_adapter, _fun, _opts \\ []) do
    {:error, :not_implemented}
  end

  def migrate(_from_adapter, _to_adapter, _keys, _opts \\ []) do
    {:ok, %{migrated: 0, failed: 0}}
  end
end
