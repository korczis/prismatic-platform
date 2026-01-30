defmodule PrismaticEvil.PatternCache do
  @moduledoc """
  ETS-based cache for pattern detection results with TTL support.

  Caches expensive pattern analysis results to avoid recomputation.
  Implements automatic expiration and cleanup.

  ## Usage

      # Store analysis result
      PatternCache.put("content_hash", %{patterns: [...], confidence: 0.8})

      # Retrieve cached result
      case PatternCache.get("content_hash") do
        {:ok, result} -> result
        :miss -> compute_and_cache()
      end

      # Get or compute
      PatternCache.get_or_compute("content_hash", fn -> expensive_analysis() end)

  """

  use GenServer

  require Logger

  @table_name :prismatic_evil_pattern_cache
  @default_ttl_ms :timer.minutes(15)
  @cleanup_interval_ms :timer.minutes(5)

  # Client API

  @doc """
  Starts the pattern cache.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Retrieves a cached value by key.

  Returns `{:ok, value}` if found and not expired, `:miss` otherwise.
  """
  @spec get(String.t()) :: {:ok, term()} | :miss
  def get(key) do
    case :ets.lookup(@table_name, key) do
      [{^key, value, expires_at}] ->
        if System.monotonic_time(:millisecond) < expires_at do
          {:ok, value}
        else
          # Expired, clean up
          :ets.delete(@table_name, key)
          :miss
        end

      [] ->
        :miss
    end
  end

  @doc """
  Stores a value in the cache with optional TTL.

  ## Options

    * `:ttl` - Time to live in milliseconds (default: 15 minutes)

  """
  @spec put(String.t(), term(), keyword()) :: :ok
  def put(key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl_ms)
    expires_at = System.monotonic_time(:millisecond) + ttl
    :ets.insert(@table_name, {key, value, expires_at})
    :ok
  end

  @doc """
  Gets a cached value or computes and caches it.

  The compute function is only called on cache miss.
  """
  @spec get_or_compute(String.t(), (-> term()), keyword()) :: term()
  def get_or_compute(key, compute_fn, opts \\ []) do
    case get(key) do
      {:ok, value} ->
        value

      :miss ->
        value = compute_fn.()
        put(key, value, opts)
        value
    end
  end

  @doc """
  Deletes a specific key from the cache.
  """
  @spec delete(String.t()) :: :ok
  def delete(key) do
    :ets.delete(@table_name, key)
    :ok
  end

  @doc """
  Clears all cached entries.
  """
  @spec clear() :: :ok
  def clear do
    :ets.delete_all_objects(@table_name)
    :ok
  end

  @doc """
  Returns cache statistics.
  """
  @spec stats() :: %{size: non_neg_integer(), memory_bytes: non_neg_integer()}
  def stats do
    info = :ets.info(@table_name)

    %{
      size: Keyword.get(info, :size, 0),
      memory_bytes: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize)
    }
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table
    :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.debug("[PatternCache] Initialized with TTL=#{@default_ttl_ms}ms")

    {:ok, %{cleanup_count: 0}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    expired_count = cleanup_expired()
    schedule_cleanup()

    {:noreply, %{state | cleanup_count: state.cleanup_count + expired_count}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval_ms)
  end

  defp cleanup_expired do
    now = System.monotonic_time(:millisecond)

    # Find and delete expired entries
    expired =
      :ets.foldl(
        fn {key, _value, expires_at}, acc ->
          if expires_at < now do
            [key | acc]
          else
            acc
          end
        end,
        [],
        @table_name
      )

    Enum.each(expired, &:ets.delete(@table_name, &1))

    length(expired)
  end
end
