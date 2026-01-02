defmodule PrismaticIrPvm.Cache do
  @moduledoc """
  ETS-based caching layer for LiveView performance optimization.

  Provides high-performance in-memory caching with TTL support and automatic cleanup.
  Uses ETS for fast, concurrent read/write operations without Redis dependency.

  ## Features

  - Microsecond-latency access (ETS in-process)
  - TTL-based expiration
  - Automatic cleanup of expired entries
  - Pattern-based invalidation
  - Fetch-with-fallback pattern
  - Thread-safe concurrent access

  ## Performance

  - Read operations: <1μs
  - Write operations: <10μs
  - Cleanup interval: 60 seconds
  - Default TTL: 5 minutes

  ## Examples

      # Simple get/put
      Cache.put(:workflow, "key", value)
      {:ok, value} = Cache.get(:workflow, "key")

      # Fetch with fallback
      value = Cache.fetch(:workflow, "key", fn ->
        # Expensive database query here
        CaseStore.get_case!(id, tenant_id)
      end)

      # Pattern-based invalidation
      Cache.invalidate_pattern({:workflow, tenant_id, :_})
  """

  use GenServer
  require Logger

  @table_name :ir_pvm_cache
  @default_ttl :timer.minutes(5)
  @cleanup_interval :timer.minutes(1)

  # Client API

  @doc """
  Starts the cache GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticIrPvm.Cache.start_link(arg_1)
    result

    iex> PrismaticIrPvm.Cache.start_link(arg_2)
    result

    iex> PrismaticIrPvm.Cache.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets a value from cache.

  Returns `{:ok, value}` if found and not expired, `{:error, reason}` otherwise.

  ## Examples

      iex> Cache.put(:workflow, "key", "value")
      :ok
      iex> Cache.get(:workflow, "key")
      {:ok, "value"}

      iex> Cache.get(:workflow, "nonexistent")
      {:error, :not_found}
  """
  @spec get(atom(), term()) :: {:ok, term()} | {:error, :not_found | :expired}
  def get(namespace, key) do
    cache_key = make_cache_key(namespace, key)

    case :ets.lookup(@table_name, cache_key) do
      [{^cache_key, value, expires_at}] ->
        if DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), expires_at) == :lt do
          {:ok, value}
        else
          delete(namespace, key)
          {:error, :expired}
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Puts a value in cache with optional TTL.

  ## Examples

      iex> Cache.put(:workflow, "key", "value")
      :ok

      iex> Cache.put(:workflow, "key", "value", :timer.minutes(10))
      :ok
  """
  @spec put(atom(), term(), term(), non_neg_integer()) :: :ok
  def put(namespace, key, value, ttl \\ @default_ttl) do
    cache_key = make_cache_key(namespace, key)
    expires_at = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(ttl, :millisecond)
    :ets.insert(@table_name, {cache_key, value, expires_at})
    :ok
  end

  @doc """
  Deletes a value from cache.

  ## Examples

      iex> Cache.delete(:workflow, "key")
      :ok
  """
  @spec delete(atom(), term()) :: :ok
  def delete(namespace, key) do
    cache_key = make_cache_key(namespace, key)
    :ets.delete(@table_name, cache_key)
    :ok
  end

  @doc """
  Gets or fetches a value with a fallback function.

  If the value exists in cache and is not expired, returns it immediately.
  Otherwise, calls the fallback function, caches the result, and returns it.

  ## Examples

      # Fetch with fallback - returns cached value or calls fallback
      Cache.fetch(:workflow, "case-123", fn ->
        # Expensive database query
        CaseStore.get_case!("case-123", "tenant-456")
      end)

  """
  @spec fetch(atom(), term(), (-> term()), non_neg_integer()) :: term()
  @doc """
  Executes fetch.

    iex> PrismaticIrPvm.Cache.fetch("name_1", arg_1, arg_1, arg_1)
    result

    iex> PrismaticIrPvm.Cache.fetch("name_2", arg_2, arg_2, arg_2)
    result

    iex> PrismaticIrPvm.Cache.fetch("name_3", arg_3, arg_3, arg_3)
    result
  """
  def fetch(namespace, key, fallback_fn, ttl \\ @default_ttl) do
    case get(namespace, key) do
      {:ok, value} ->
        value

      {:error, _} ->
        value = fallback_fn.()
        put(namespace, key, value, ttl)
        value
    end
  end

  @doc """
  Invalidates all cache entries matching a pattern.

  Uses Erlang pattern matching for efficient bulk invalidation.

  ## Examples

      # Invalidate all workflows for a tenant
      iex> Cache.invalidate_pattern({:workflow, "tenant-123", :_})
      :ok

      # Invalidate all executions
      iex> Cache.invalidate_pattern({:execution, :_, :_})
      :ok
  """
  @spec invalidate_pattern(tuple()) :: :ok
  def invalidate_pattern(pattern) do
    match_spec = [{pattern, :_, :_}]
    :ets.match_delete(@table_name, List.to_tuple(match_spec))
    :ok
  end

  @doc """
  Clears all cache entries.

  ## Examples

      iex> Cache.clear()
      :ok
  """
  @spec clear() :: :ok
  def clear do
    :ets.delete_all_objects(@table_name)
    :ok
  end

  @doc """
  Returns cache statistics.

  ## Examples

      iex> Cache.stats()
      %{
        size: 1234,
        memory_bytes: 50000,
        expired_count: 42
      }
  """
  @spec stats() :: map()
  def stats do
    info = :ets.info(@table_name)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    expired_count =
      :ets.select_count(@table_name, [
        {{:_, :_, :"$1"}, [{:<, :"$1", {:const, now}}], [true]}
      ])

    %{
      size: Keyword.get(info, :size, 0),
      memory_bytes: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize),
      expired_count: expired_count
    }
  end

  # Server callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticIrPvm.Cache.init([])
    result

    iex> PrismaticIrPvm.Cache.init([])
    result

    iex> PrismaticIrPvm.Cache.init([])
    result
  """
  def init(_opts) do
    table_opts = [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ]

    :ets.new(@table_name, table_opts)
    schedule_cleanup()

    Logger.info("[Cache] Started with cleanup interval #{@cleanup_interval}ms")

    {:ok, %{}}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticIrPvm.Cache.handle_info(:value, %{})
    result

    iex> PrismaticIrPvm.Cache.handle_info(:value, %{})
    result

    iex> PrismaticIrPvm.Cache.handle_info(:value, %{})
    result
  """
  def handle_info(:cleanup, state) do
    cleanup_expired()
    schedule_cleanup()
    {:noreply, state}
  end

  # Private helpers

  @spec make_cache_key(atom(), term()) :: tuple()
  defp make_cache_key(namespace, key) when is_atom(namespace) do
    {namespace, key}
  end

  @spec schedule_cleanup() :: reference()
  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  @spec cleanup_expired() :: :ok
  defp cleanup_expired do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    deleted =
      :ets.select_delete(@table_name, [
        {{:_, :_, :"$1"}, [{:<, :"$1", {:const, now}}], [true]}
      ])

    if deleted > 0 do
      Logger.debug("[Cache] Cleaned up #{deleted} expired entries")
    end

    :ok
  end
end
