defmodule Prismatic.ReferenceData.Cache do
  @moduledoc """
  ETS-based caching layer for reference data using the ETS package.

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
  @cleanup_interval :timer.minutes(15)

  # Logical table names map to physical ETS table names with 'reference_' prefix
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
    tbl_name = table_name(table)
    tbl = ETS.Set.wrap_existing!(tbl_name)

    case ETS.Set.get(tbl, key) do
      {:ok, {^key, value, expire_at}} ->
        if expired?(expire_at) do
          ETS.Set.delete(tbl, key)
          :miss
        else
          {:ok, value}
        end

      {:error, :key_not_found} ->
        :miss

      {:error, reason} ->
        Logger.warning("Cache table lookup failed: #{inspect(table)}, reason: #{inspect(reason)}")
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

    expire_at =
      case ttl do
        :infinity -> :infinity
        ttl when is_integer(ttl) -> System.monotonic_time(:millisecond) + ttl
        _ -> System.monotonic_time(:millisecond) + @default_ttl
      end

    tbl_name = table_name(table)
    tbl = ETS.Set.wrap_existing!(tbl_name)

    case ETS.Set.put(tbl, {key, value, expire_at}) do
      {:ok, _} ->
        :ok

      {:error, reason} ->
        Logger.error(
          "Failed to insert into cache table #{inspect(table)}, reason: #{inspect(reason)}"
        )

        :ok
    end
  end

  @doc """
  Delete a value from cache.
  """
  @spec delete(atom(), term()) :: :ok
  def delete(table, key) do
    tbl_name = table_name(table)
    tbl = ETS.Set.wrap_existing!(tbl_name)
    ETS.Set.delete(tbl, key)
    :ok
  end

  @doc """
  Clear all entries from a cache table.
  """
  @spec clear(atom()) :: :ok
  def clear(table) do
    tbl_name = table_name(table)
    tbl = ETS.Set.wrap_existing!(tbl_name)

    case ETS.Set.delete_all(tbl) do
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
    tbl = table_name(table)

    # Use raw :ets.info for stats as ETS package doesn't provide a wrapper
    try do
      size = :ets.info(tbl, :size) || 0
      memory = (:ets.info(tbl, :memory) || 0) * :erlang.system_info(:wordsize)
      %{size: size, memory: memory}
    rescue
      ArgumentError -> %{size: 0, memory: 0}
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
    # Create ETS tables using ETS package
    tables =
      @tables
      |> Enum.map(fn {logical_name, physical_name} ->
        # Create table with read_concurrency for better performance
        case ETS.Set.new(
               name: physical_name,
               read_concurrency: true,
               protection: :public
             ) do
          {:ok, _set} ->
            {logical_name, physical_name}

          {:error, reason} ->
            Logger.error(
              "Failed to create cache table #{inspect(physical_name)}: #{inspect(reason)}"
            )

            raise "Failed to initialize cache table #{inspect(physical_name)}"
        end
      end)
      |> Map.new()

    # Validate all tables were created successfully
    validate_tables!(tables)

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info(
      "Reference data cache initialized with #{map_size(tables)} tables: #{inspect(Map.keys(tables))}"
    )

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
      |> Enum.map(fn {logical_name, _physical_name} -> cleanup_expired(logical_name) end)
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
    Map.get(@tables, table, :"reference_#{table}")
  end

  defp validate_tables!(tables) do
    Enum.each(tables, fn {logical_name, physical_name} ->
      # Verify table exists by attempting a simple operation
      tbl = ETS.Set.wrap_existing!(physical_name)

      case ETS.Set.to_list(tbl) do
        {:ok, _list} ->
          Logger.debug(
            "Cache table #{inspect(logical_name)} (#{inspect(physical_name)}) validated successfully"
          )

        {:error, reason} ->
          Logger.error(
            "Cache table validation failed for #{inspect(logical_name)} (#{inspect(physical_name)}): #{inspect(reason)}"
          )

          raise "Cache table validation failed for #{inspect(logical_name)}"
      end
    end)

    :ok
  end

  defp expired?(expire_at) do
    System.monotonic_time(:millisecond) > expire_at
  end

  defp cleanup_expired(table) do
    tbl_name = table_name(table)
    tbl = ETS.Set.wrap_existing!(tbl_name)
    now = System.monotonic_time(:millisecond)

    # Get all entries and filter expired ones
    case ETS.Set.to_list(tbl) do
      {:ok, entries} ->
        expired_keys =
          entries
          |> Enum.filter(fn {_key, _value, expire_at} ->
            expire_at != :infinity and expire_at < now
          end)
          |> Enum.map(fn {key, _value, _expire_at} -> key end)

        # Delete expired entries
        Enum.each(expired_keys, fn key ->
          ETS.Set.delete(tbl, key)
        end)

        length(expired_keys)

      {:error, _reason} ->
        0
    end
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
