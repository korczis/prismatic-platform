defmodule PrismaticPropertyIntelligence.Storage do
  @moduledoc """
  Storage interface for property intelligence data.

  Provides unified API for caching and persisting property data
  across multiple storage backends.

  ## Supported Storage Backends

  - ETS (in-memory cache)
  - PostgreSQL (persistent storage via Ecto)
  - Redis (distributed cache)
  - Meilisearch (full-text search)

  ## Usage

      # Store property data
      :ok = Storage.put({:property, "LV12345"}, property_data, ttl: :timer.hours(24))

      # Retrieve property data
      {:ok, property_data} = Storage.get({:property, "LV12345"})

      # Delete property data
      :ok = Storage.delete({:property, "LV12345"})

  """

  @doc """
  Stores data with optional TTL.

  ## Parameters

    * `key` - Storage key (tuple)
    * `value` - Data to store
    * `opts` - Options:
      * `:ttl` - Time to live in milliseconds

  ## Returns

    * `:ok` - Success
    * `{:error, reason}` - Failure

  """
  @spec put(tuple(), term(), keyword()) :: :ok | {:error, term()}
  def put(key, value, opts \\ []) do
    # For now, use simple ETS storage
    # In production, this would delegate to PrismaticStorage
    table_name = ensure_table()

    ttl = Keyword.get(opts, :ttl, :infinity)
    expires_at = if ttl == :infinity, do: :infinity, else: System.monotonic_time(:millisecond) + ttl

    :ets.insert(table_name, {key, value, expires_at})
    :ok
  rescue
    error ->
      {:error, error}
  end

  @doc """
  Retrieves data from storage.

  ## Parameters

    * `key` - Storage key (tuple)

  ## Returns

    * `{:ok, value}` - Data found
    * `{:ok, nil}` - Data not found or expired
    * `{:error, reason}` - Error occurred

  """
  @spec get(tuple()) :: {:ok, term() | nil} | {:error, term()}
  def get(key) do
    table_name = ensure_table()

    case :ets.lookup(table_name, key) do
      [{^key, value, expires_at}] ->
        if expired?(expires_at) do
          :ets.delete(table_name, key)
          {:ok, nil}
        else
          {:ok, value}
        end

      [] ->
        {:ok, nil}
    end
  rescue
    error ->
      {:error, error}
  end

  @doc """
  Deletes data from storage.

  ## Parameters

    * `key` - Storage key (tuple)

  ## Returns

    * `:ok` - Success (even if key didn't exist)

  """
  @spec delete(tuple()) :: :ok
  def delete(key) do
    table_name = ensure_table()
    :ets.delete(table_name, key)
    :ok
  end

  @doc """
  Lists all keys matching a pattern.

  ## Parameters

    * `pattern` - Match pattern (tuple with wildcards)

  ## Returns

    * `{:ok, [key]}` - List of matching keys

  """
  @spec list(tuple()) :: {:ok, [tuple()]}
  def list(pattern) do
    table_name = ensure_table()

    keys =
      :ets.match(table_name, {pattern, :_, :_})
      |> Enum.map(&List.first/1)

    {:ok, keys}
  end

  # Private functions

  defp ensure_table do
    table_name = :property_intelligence_cache

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:named_table, :set, :public, read_concurrency: true])
        table_name

      _ref ->
        table_name
    end
  end

  defp expired?(:infinity), do: false

  defp expired?(expires_at) do
    System.monotonic_time(:millisecond) > expires_at
  end
end
