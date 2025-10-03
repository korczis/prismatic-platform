defmodule Prismatic.ReferenceData.Cache do
  @moduledoc """
  Cachex-based caching layer for reference data with automatic TTL management.

  Provides fast in-memory lookups with TTL support for frequently accessed data.

  ## Cache Tables

  - `:reference_country_info` - Country metadata (ISO codes, capitals, etc.)
  - `:reference_ip_geolocation` - IP address geolocation results
  - `:reference_statistics` - Country statistics from Factbook
  - `:reference_metadata` - Internal metadata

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

  # Logical cache names (Cachex caches)
  @caches [:reference_country_info, :reference_ip_geolocation, :reference_statistics, :reference_metadata]

  # Mapping for backwards compatibility
  @tables %{
    country_info: :reference_country_info,
    ip_geolocation: :reference_ip_geolocation,
    statistics: :reference_statistics,
    metadata: :reference_metadata
  }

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
    cache_name = table_name(table)

    case Cachex.get(cache_name, key) do
      {:ok, nil} ->
        :miss

      {:ok, value} ->
        {:ok, value}

      {:error, reason} ->
        Logger.warning("Cache lookup failed: #{inspect(table)}, reason: #{inspect(reason)}")
        :miss
    end
  end

  @doc """
  Put a value into cache with optional TTL.

  ## Options

  - `:ttl` - Time to live in milliseconds (default: 1 hour)
  """
  @spec put(atom(), term(), term(), keyword()) :: :ok
  def put(table, key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    cache_name = table_name(table)

    case Cachex.put(cache_name, key, value, ttl: ttl) do
      {:ok, true} ->
        :ok

      {:error, reason} ->
        Logger.error("Failed to insert into cache #{inspect(table)}, reason: #{inspect(reason)}")
        :ok
    end
  end

  @doc """
  Delete a value from cache.
  """
  @spec delete(atom(), term()) :: :ok
  def delete(table, key) do
    cache_name = table_name(table)
    Cachex.del(cache_name, key)
    :ok
  end

  @doc """
  Clear all entries from a cache table.
  """
  @spec clear(atom()) :: :ok
  def clear(table) do
    cache_name = table_name(table)

    case Cachex.clear(cache_name) do
      {:ok, _} -> :ok
      {:error, _} -> :ok
    end
  end

  @doc """
  Get cache statistics for a table.

  Returns a map with:
  - `:size` - Number of entries
  - `:memory` - Memory usage in bytes
  """
  @spec stats(atom()) :: map()
  def stats(table) do
    cache_name = table_name(table)

    case Cachex.stats(cache_name) do
      {:ok, stats} ->
        %{
          size: Map.get(stats, :count, 0),
          memory: Map.get(stats, :memory, 0),
          hits: Map.get(stats, :hit_rate, 0),
          misses: Map.get(stats, :miss_rate, 0)
        }

      {:error, _} ->
        %{size: 0, memory: 0, hits: 0, misses: 0}
    end
  end

  @doc """
  Get statistics for all cache tables.
  """
  @spec all_stats() :: map()
  def all_stats do
    @tables
    |> Enum.map(fn {logical_name, _physical_name} -> {logical_name, stats(logical_name)} end)
    |> Map.new()
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Start Cachex caches
    caches =
      @caches
      |> Enum.map(fn cache_name ->
        {:ok, _pid} =
          Cachex.start_link(cache_name,
            limit: 10_000,
            stats: true,
            expiration: [
              default: @default_ttl,
              interval: :timer.minutes(1)
            ]
          )

        Logger.debug("Started Cachex cache: #{inspect(cache_name)}")
        cache_name
      end)

    Logger.info(
      "Reference data cache initialized with #{length(caches)} Cachex caches: #{inspect(caches)}"
    )

    {:ok, %{caches: caches}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp table_name(table) when is_atom(table) do
    Map.get(@tables, table, :"reference_#{table}")
  end
end
