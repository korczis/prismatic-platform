defmodule PrismaticAcademy.AIContentGenerator.ContentCache do
  @moduledoc """
  ETS-backed cache for generated AI content with TTL expiration.

  Provides fast in-memory caching for generated learning content to
  ensure sub-500ms response times on repeat access. Cache entries
  expire after a configurable TTL (default 30 minutes).

  ## Design

  Uses a single ETS table with `{key, value, expires_at}` tuples.
  Expired entries are cleaned up lazily on read and periodically
  via a scheduled cleanup sweep.
  """

  use GenServer

  @table_name :prismatic_academy_content_cache
  @default_ttl_ms :timer.minutes(30)
  @cleanup_interval_ms :timer.minutes(5)

  # Client API

  @doc """
  Start the cache process and create the ETS table.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get a cached value by key.

  Returns `{:ok, value}` if found and not expired, `:miss` otherwise.

  ## Examples

      iex> PrismaticAcademy.AIContentGenerator.ContentCache.get("nonexistent")
      :miss
  """
  @spec get(String.t()) :: {:ok, map()} | :miss
  def get(key) when is_binary(key) do
    case safe_lookup(key) do
      [{^key, value, expires_at}] ->
        if System.monotonic_time(:millisecond) < expires_at do
          {:ok, value}
        else
          delete(key)
          :miss
        end

      _ ->
        :miss
    end
  end

  @doc """
  Store a value in the cache with the default TTL.

  ## Examples

      iex> PrismaticAcademy.AIContentGenerator.ContentCache.put("key", %{data: "value"})
      :ok
  """
  @spec put(String.t(), map()) :: :ok
  def put(key, value) when is_binary(key) and is_map(value) do
    put(key, value, @default_ttl_ms)
  end

  @doc """
  Store a value in the cache with a custom TTL in milliseconds.
  """
  @spec put(String.t(), map(), non_neg_integer()) :: :ok
  def put(key, value, ttl_ms) when is_binary(key) and is_map(value) and is_integer(ttl_ms) do
    expires_at = System.monotonic_time(:millisecond) + ttl_ms
    safe_insert(key, value, expires_at)
    :ok
  end

  @doc """
  Delete a specific cache entry.
  """
  @spec delete(String.t()) :: :ok
  def delete(key) when is_binary(key) do
    safe_delete(key)
    :ok
  end

  @doc """
  Clear all cache entries.
  """
  @spec clear() :: :ok
  def clear do
    safe_delete_all()
    :ok
  end

  @doc """
  Get cache statistics.

  Returns total entries, expired entries count, and memory usage.
  """
  @spec stats() :: %{total_entries: non_neg_integer(), memory_bytes: non_neg_integer()}
  def stats do
    if table_exists?() do
      info = :ets.info(@table_name)

      %{
        total_entries: Keyword.get(info, :size, 0),
        memory_bytes: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize)
      }
    else
      %{total_entries: 0, memory_bytes: 0}
    end
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    ttl_ms = Keyword.get(opts, :ttl_ms, @default_ttl_ms)

    table =
      :ets.new(@table_name, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    schedule_cleanup()

    {:ok, %{table: table, ttl_ms: ttl_ms, cleanups_performed: 0}}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    expired_count = cleanup_expired_entries()
    schedule_cleanup()

    if expired_count > 0 do
      :telemetry.execute(
        [:prismatic_academy, :content_cache, :cleanup],
        %{expired_count: expired_count},
        %{}
      )
    end

    {:noreply, %{state | cleanups_performed: state.cleanups_performed + 1}}
  end

  # Private helpers

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_expired, @cleanup_interval_ms)
  end

  defp cleanup_expired_entries do
    now = System.monotonic_time(:millisecond)

    if table_exists?() do
      expired_keys =
        :ets.foldl(
          fn {key, _value, expires_at}, acc ->
            if now >= expires_at, do: [key | acc], else: acc
          end,
          [],
          @table_name
        )

      Enum.each(expired_keys, fn key -> :ets.delete(@table_name, key) end)
      length(expired_keys)
    else
      0
    end
  end

  defp table_exists? do
    :ets.whereis(@table_name) != :undefined
  end

  defp safe_lookup(key) do
    if table_exists?() do
      :ets.lookup(@table_name, key)
    else
      []
    end
  end

  defp safe_insert(key, value, expires_at) do
    if table_exists?() do
      :ets.insert(@table_name, {key, value, expires_at})
    end
  end

  defp safe_delete(key) do
    if table_exists?() do
      :ets.delete(@table_name, key)
    end
  end

  defp safe_delete_all do
    if table_exists?() do
      :ets.delete_all_objects(@table_name)
    end
  end
end
