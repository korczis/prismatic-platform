defmodule Prismatic.ReferenceData.Cache do
  @moduledoc """
  ETS-based caching layer for reference data.

  Provides fast in-memory lookups with TTL support for frequently accessed data.

  ## Cache Tables

  - `:reference_country_info` - Country metadata (ISO codes, capitals, etc.)
  - `:reference_ip_geolocation` - IP address geolocation results
  - `:reference_statistics` - Country statistics from Factbook

  ## Examples

      iex> Cache.put(:country_info, "CZ", %{name: "Czech Republic", capital: "Prague"})
      :ok

      iex> Cache.get(:country_info, "CZ")
      {:ok, %{name: "Czech Republic", capital: "Prague"}}

      iex> Cache.get(:country_info, "XX")
      :miss
  """

  use GenServer
  require Logger

  @default_ttl :timer.hours(1)
  @cleanup_interval :timer.minutes(15)

  @tables [
    {:reference_country_info, [:set, :public, read_concurrency: true]},
    {:reference_ip_geolocation, [:set, :public, read_concurrency: true]},
    {:reference_statistics, [:set, :public, read_concurrency: true]},
    {:reference_metadata, [:set, :protected]}
  ]

  # Client API

  @doc """
  Start the cache GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get a value from cache by table and key.

  Returns `{:ok, value}` if found and not expired, `:miss` otherwise.
  """
  @spec get(atom(), term()) :: {:ok, term()} | :miss
  def get(table, key) do
    tbl = table_name(table)

    case :ets.lookup(tbl, key) do
      [{^key, value, expire_at}] ->
        if expired?(expire_at) do
          :ets.delete(tbl, key)
          :miss
        else
          {:ok, value}
        end

      [] ->
        :miss
    end
  rescue
    ArgumentError ->
      Logger.warning("Cache table #{inspect(table)} not found")
      :miss
  end

  @doc """
  Put a value into cache with optional TTL.

  ## Options

  - `:ttl` - Time to live in milliseconds (default: 1 hour)
  """
  @spec put(atom(), term(), term(), keyword()) :: :ok
  def put(table, key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)

    expire_at =
      case ttl do
        :infinity -> :infinity
        ttl when is_integer(ttl) -> System.monotonic_time(:millisecond) + ttl
        _ -> System.monotonic_time(:millisecond) + @default_ttl
      end

    tbl = table_name(table)

    :ets.insert(tbl, {key, value, expire_at})
    :ok
  rescue
    ArgumentError ->
      Logger.error("Failed to insert into cache table #{inspect(table)}")
      :ok
  end

  @doc """
  Delete a value from cache.
  """
  @spec delete(atom(), term()) :: :ok
  def delete(table, key) do
    tbl = table_name(table)
    :ets.delete(tbl, key)
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Clear all entries from a cache table.
  """
  @spec clear(atom()) :: :ok
  def clear(table) do
    tbl = table_name(table)
    :ets.delete_all_objects(tbl)
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Get cache statistics for a table.

  Returns a map with:
  - `:size` - Number of entries
  - `:memory` - Memory usage in bytes
  """
  @spec stats(atom()) :: map()
  def stats(table) do
    tbl = table_name(table)

    %{
      size: :ets.info(tbl, :size),
      memory: :ets.info(tbl, :memory) * :erlang.system_info(:wordsize)
    }
  rescue
    ArgumentError -> %{size: 0, memory: 0}
  end

  @doc """
  Get statistics for all cache tables.
  """
  @spec all_stats() :: map()
  def all_stats do
    @tables
    |> Enum.map(fn {table, _opts} -> {table, stats(table)} end)
    |> Map.new()
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    tables =
      @tables
      |> Enum.map(fn {name, opts} ->
        full_name = table_name(name)
        :ets.new(full_name, [:named_table | opts])
        {name, full_name}
      end)
      |> Map.new()

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("Reference data cache initialized with #{map_size(tables)} tables")

    {:ok,
     %{
       tables: tables,
       hit_count: 0,
       miss_count: 0,
       cleanup_count: 0
     }}
  end

  @impl true
  def handle_info(:cleanup, state) do
    Logger.debug("Running cache cleanup")

    expired_count =
      @tables
      |> Enum.map(fn {table, _} -> cleanup_expired(table) end)
      |> Enum.sum()

    schedule_cleanup()

    new_state = %{
      state
      | cleanup_count: state.cleanup_count + 1
    }

    if expired_count > 0 do
      Logger.debug("Cleaned up #{expired_count} expired cache entries")
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp table_name(table) when is_atom(table) do
    :"#{table}"
  end

  defp expired?(expire_at) do
    System.monotonic_time(:millisecond) > expire_at
  end

  defp cleanup_expired(table) do
    tbl = table_name(table)
    now = System.monotonic_time(:millisecond)

    # Select all expired entries
    match_spec = [
      {{:"$1", :"$2", :"$3"}, [{:<, :"$3", now}], [:"$1"]}
    ]

    expired_keys = :ets.select(tbl, match_spec)

    # Delete them
    Enum.each(expired_keys, fn key ->
      :ets.delete(tbl, key)
    end)

    length(expired_keys)
  rescue
    ArgumentError -> 0
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
