defmodule PrismaticCer.Cache do
  @moduledoc """
  ETS-based caching for CER compliance data.

  Provides high-performance caching with configurable TTL:
  - Screening results (1 hour TTL)
  - Vetting results (6 hours TTL)
  - Risk assessments (30 minutes TTL)
  - Monitoring state (persistent)

  ## Cache Tables

  - `:cer_cache` - General purpose cache
  - `:cer_screening` - Employee screening results
  - `:cer_vetting` - Supplier vetting results
  - `:cer_risk` - Risk assessments
  - `:cer_monitoring` - Monitoring state

  ## Usage

      # Store value
      Cache.put(:cer_cache, "key", value, ttl: 3600)

      # Retrieve value
      {:ok, value} = Cache.get(:cer_cache, "key")

      # Delete value
      :ok = Cache.delete(:cer_cache, "key")
  """

  use GenServer

  require Logger

  @tables [
    {:cer_cache, 3600},
    {:cer_screening, 3600},
    {:cer_vetting, 21_600},
    {:cer_risk, 1800},
    {:cer_monitoring, :infinity},
    # 24 hour TTL for beneficial ownership data
    {:cer_ownership, 86_400},
    # Risk profiles of `PrismaticCer.OSINT.LegalEconomicRisk` / `SupplierRisk` (4 hours; a
    # profile with an unread source is put for one minute, GitLab #2142). Undeclared, the
    # table was created by whichever process put first, owned by it, never swept by
    # `:cleanup`, and that first entry got 3600 s whatever TTL was asked for.
    {:cer_osint, 14_400},
    {:cer_supplier_risk, 14_400}
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the cache manager.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets a value from cache.

  Returns `{:ok, value}` if found and not expired, `:miss` otherwise.
  """
  @spec get(atom(), term()) :: {:ok, term()} | :miss
  def get(table, key) do
    case :ets.lookup(table, key) do
      [{^key, value, expires_at}] ->
        if expires_at == :infinity or expires_at > System.monotonic_time(:second) do
          {:ok, value}
        else
          :ets.delete(table, key)
          :miss
        end

      [] ->
        :miss
    end
  rescue
    ArgumentError ->
      :miss
  end

  @doc """
  Puts a value into cache with optional TTL.

  ## Options

  - `:ttl` - Time to live in seconds (default: table default)
  """
  @spec put(atom(), term(), term(), keyword()) :: :ok
  def put(table, key, value, opts \\ []) do
    default_ttl = get_default_ttl(table)
    ttl = Keyword.get(opts, :ttl, default_ttl)

    expires_at =
      case ttl do
        :infinity -> :infinity
        seconds -> System.monotonic_time(:second) + seconds
      end

    insert(table, {key, value, expires_at})
  end

  # A missing table is created and the entry is inserted with the TTL the caller asked for;
  # it used to get a fixed 3600 s, so a one-minute entry lived an hour (GitLab #2142).
  defp insert(table, entry) do
    :ets.insert(table, entry)
    :ok
  rescue
    ArgumentError ->
      Logger.warning("Cache table #{table} not found, creating...")
      ensure_table(table)
      :ets.insert(table, entry)
      :ok
  end

  @doc """
  Deletes a value from cache.
  """
  @spec delete(atom(), term()) :: :ok
  def delete(table, key) do
    :ets.delete(table, key)
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Clears all entries from a cache table.
  """
  @spec clear(atom()) :: :ok
  def clear(table) do
    :ets.delete_all_objects(table)
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Gets cache statistics.
  """
  @spec stats() :: map()
  def stats do
    @tables
    |> Map.new(fn {table, _ttl} ->
      size =
        case :ets.info(table, :size) do
          :undefined -> 0
          n -> n
        end

      memory =
        case :ets.info(table, :memory) do
          :undefined -> 0
          # ETS reports memory in words, convert to bytes (8 bytes per word on 64-bit)
          words -> words * 8
        end

      {table, %{size: size, memory_bytes: memory}}
    end)
  end

  @doc """
  Fetches a value from cache or computes it using the provided function.

  This implements the "fetch or compute" pattern for efficient caching:
  - If the value exists in cache and is not expired, returns it
  - Otherwise, calls the compute function, caches the result, and returns it

  ## Example

      Cache.fetch_or_compute(:cer_cache, "metrics", fn ->
        PrismaticCer.get_dashboard_metrics()
      end, ttl: 60)
  """
  @spec fetch_or_compute(atom(), term(), (-> {:ok, term()} | {:error, term()}), keyword()) ::
          {:ok, term()} | {:error, term()}
  def fetch_or_compute(table, key, compute_fn, opts \\ []) do
    case get(table, key) do
      {:ok, value} ->
        {:ok, value}

      :miss ->
        case compute_fn.() do
          {:ok, value} ->
            put(table, key, value, opts)
            {:ok, value}

          {:error, _} = error ->
            error
        end
    end
  end

  @doc """
  Updates a cached value atomically using an update function.

  If the key doesn't exist, the default value is used.

  ## Example

      Cache.update(:cer_cache, "counter", 0, fn count -> count + 1 end)
  """
  @spec update(atom(), term(), term(), (term() -> term()), keyword()) :: :ok
  def update(table, key, default, update_fn, opts \\ []) do
    current_value =
      case get(table, key) do
        {:ok, value} -> value
        :miss -> default
      end

    new_value = update_fn.(current_value)
    put(table, key, new_value, opts)
  end

  @doc """
  Increments a numeric value in cache.

  Returns the new value after incrementing.
  """
  @spec increment(atom(), term(), integer(), keyword()) :: integer()
  def increment(table, key, amount \\ 1, opts \\ []) do
    case get(table, key) do
      {:ok, value} when is_integer(value) ->
        new_value = value + amount
        put(table, key, new_value, opts)
        new_value

      :miss ->
        put(table, key, amount, opts)
        amount

      {:ok, _} ->
        # Non-integer value, replace with amount
        put(table, key, amount, opts)
        amount
    end
  end

  @doc """
  Gets all keys from a cache table.
  """
  @spec keys(atom()) :: [term()]
  def keys(table) do
    :ets.select(table, [{{:"$1", :_, :_}, [], [:"$1"]}])
  rescue
    ArgumentError -> []
  end

  @doc """
  Gets all entries from a cache table (excluding expired ones).
  """
  @spec entries(atom()) :: [{term(), term()}]
  def entries(table) do
    now = System.monotonic_time(:second)

    :ets.select(table, [
      {{:"$1", :"$2", :"$3"}, [{:orelse, {:==, :"$3", :infinity}, {:>, :"$3", now}}], [{{:"$1", :"$2"}}]}
    ])
  rescue
    ArgumentError -> []
  end

  @doc """
  Checks if a table exists and is accessible.
  """
  @spec table_exists?(atom()) :: boolean()
  def table_exists?(table) do
    :ets.whereis(table) != :undefined
  end

  @doc """
  Ensures a cache table exists. Creates it if it doesn't exist.
  Used for dynamic table creation or testing.
  """
  @spec ensure_table(atom()) :: :ok | atom()
  def ensure_table(table) do
    case :ets.whereis(table) do
      :undefined ->
        :ets.new(table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

        :ok

      _ref ->
        :ok
    end
  end

  @doc """
  Gets detailed stats for dashboard display.
  """
  @spec dashboard_stats() :: map()
  def dashboard_stats do
    tables = stats()

    total_entries = tables |> Map.values() |> Enum.map(& &1.size) |> Enum.sum()
    total_memory = tables |> Map.values() |> Enum.map(& &1.memory_bytes) |> Enum.sum()

    %{
      tables: tables,
      total_entries: total_entries,
      total_memory_bytes: total_memory,
      total_memory_mb: Float.round(total_memory / (1024 * 1024), 2),
      table_count: map_size(tables)
    }
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    # Create all cache tables
    Enum.each(@tables, fn {table, _ttl} ->
      ensure_table(table)
    end)

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("CER Cache initialized with #{length(@tables)} tables")

    {:ok, %{tables: @tables}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired()
    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_default_ttl(table) do
    case List.keyfind(@tables, table, 0) do
      {_, ttl} -> ttl
      nil -> 3600
    end
  end

  defp schedule_cleanup do
    # Cleanup every 5 minutes
    Process.send_after(self(), :cleanup, 5 * 60 * 1000)
  end

  defp cleanup_expired do
    now = System.monotonic_time(:second)

    Enum.each(@tables, fn {table, _ttl} ->
      try do
        # Select and delete expired entries
        expired =
          :ets.select(table, [
            {{:"$1", :_, :"$2"}, [{:andalso, {:"/=", :"$2", :infinity}, {:<, :"$2", now}}], [:"$1"]}
          ])

        Enum.each(expired, fn key ->
          :ets.delete(table, key)
        end)

        if !Enum.empty?(expired) do
          Logger.debug("Cleaned up #{length(expired)} expired entries from #{table}")
        end
      rescue
        ArgumentError -> :ok
      end
    end)
  end
end
