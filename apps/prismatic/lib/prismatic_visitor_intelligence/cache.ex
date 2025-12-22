defmodule PrismaticVisitorIntelligence.Cache do
  @moduledoc """
  Stub module for Visitor Intelligence cache operations.

  This module provides a simple in-memory cache interface for rate limiting
  and other caching needs in the Visitor Intelligence subsystem.

  ## Implementation

  Uses ETS for in-memory caching with TTL support via expiration timestamps.
  """

  @table_name :vi_cache

  @doc """
  Initializes the cache ETS table if not already created.
  """
  def init do
    if :ets.whereis(@table_name) == :undefined do
      :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])
    end

    :ok
  end

  @doc """
  Gets a value from the cache.

  Returns `{:ok, value}` if found and not expired, `{:error, :not_found}` otherwise.
  """
  @spec get(atom(), term()) :: {:ok, term()} | {:error, :not_found}
  def get(_namespace, key) do
    ensure_table_exists()

    case :ets.lookup(@table_name, key) do
      [{^key, value, expires_at}] ->
        if System.monotonic_time(:millisecond) < expires_at do
          {:ok, value}
        else
          :ets.delete(@table_name, key)
          {:error, :not_found}
        end

      [] ->
        {:error, :not_found}
    end
  rescue
    _ -> {:error, :not_found}
  end

  @doc """
  Puts a value in the cache with optional TTL.

  ## Options
    * `:ttl` - Time to live in milliseconds (default: 60_000)
  """
  @spec put(atom(), term(), term(), keyword()) :: :ok
  def put(_namespace, key, value, opts \\ []) do
    ensure_table_exists()
    ttl = Keyword.get(opts, :ttl, 60_000)
    expires_at = System.monotonic_time(:millisecond) + ttl
    :ets.insert(@table_name, {key, value, expires_at})
    :ok
  rescue
    _ -> :ok
  end

  @doc """
  Deletes a value from the cache.
  """
  @spec delete(atom(), term()) :: :ok
  def delete(_namespace, key) do
    ensure_table_exists()
    :ets.delete(@table_name, key)
    :ok
  rescue
    _ -> :ok
  end

  defp ensure_table_exists do
    if :ets.whereis(@table_name) == :undefined do
      init()
    end
  end
end
