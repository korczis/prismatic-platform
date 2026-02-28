defmodule Prismatic.Orchestrator.TemplateCache do
  @moduledoc """
  Template caching system for performance optimization.

  Provides ETS-based caching of compiled templates, metadata, and
  frequently used template compositions to reduce repeated computation.

  ## Features

  - **ETS-Based Caching** - High-performance in-memory cache
  - **Template Compilation Caching** - Cache compiled job DAGs
  - **Metadata Caching** - Cache template metadata lookups
  - **Composition Caching** - Cache composed template results
  - **TTL Support** - Time-based expiration of cache entries
  - **Cache Statistics** - Hit rate tracking and performance monitoring

  ## Usage

      # Start cache (done automatically on application start)
      TemplateCache.start_link([])

      # Cache template result
      TemplateCache.put_template(:osint_email, params, jobs, ttl: 300_000)

      # Retrieve cached template
      case TemplateCache.get_template(:osint_email, params) do
        {:ok, jobs} -> jobs
        :miss -> # Compile and cache
      end

      # Clear cache
      TemplateCache.clear()

      # Get cache statistics
      stats = TemplateCache.stats()
  """

  use GenServer
  require Logger

  @table_name :template_cache
  @default_ttl :timer.minutes(5)

  @type cache_key :: {atom(), map()} | atom()
  @type cache_entry :: %{
          value: any(),
          inserted_at: integer(),
          ttl: non_neg_integer() | :infinity,
          access_count: non_neg_integer()
        }

  # === Client API ===

  @doc """
  Start the template cache GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Cache a compiled template.

  ## Parameters

  - `template` - Template name
  - `params` - Template parameters (used as part of cache key)
  - `value` - Value to cache (typically job list)
  - `opts` - Options
    - `:ttl` - Time-to-live in milliseconds (default: 5 minutes)

  ## Examples

      iex> TemplateCache.put_template(:osint_email, %{target_email: "test@example.com"}, jobs)
      :ok
  """
  @spec put_template(atom(), map(), any(), keyword()) :: :ok
  def put_template(template, params, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    key = {template, normalize_params(params)}

    entry = %{
      value: value,
      inserted_at: System.monotonic_time(:millisecond),
      ttl: ttl,
      access_count: 0
    }

    :ets.insert(@table_name, {key, entry})
    :ok
  end

  @doc """
  Retrieve cached template.

  ## Parameters

  - `template` - Template name
  - `params` - Template parameters

  ## Returns

  `{:ok, value}` - Cache hit
  `:miss` - Cache miss

  ## Examples

      iex> case TemplateCache.get_template(:osint_email, %{target_email: "test@example.com"}) do
      ...>   {:ok, jobs} -> jobs
      ...>   :miss -> nil
      ...> end
  """
  @spec get_template(atom(), map()) :: {:ok, any()} | :miss
  def get_template(template, params) do
    key = {template, normalize_params(params)}
    now = System.monotonic_time(:millisecond)

    case :ets.lookup(@table_name, key) do
      [] ->
        record_miss()
        :miss

      [{^key, entry}] ->
        if is_expired?(entry, now) do
          :ets.delete(@table_name, key)
          record_miss()
          :miss
        else
          # Update access count
          updated_entry = %{entry | access_count: entry.access_count + 1}
          :ets.insert(@table_name, {key, updated_entry})
          record_hit()
          {:ok, entry.value}
        end
    end
  end

  @doc """
  Cache template metadata.

  ## Parameters

  - `template` - Template name
  - `metadata` - Metadata map

  ## Examples

      iex> TemplateCache.put_metadata(:osint_email, %{job_count: 5, stage_count: 3})
      :ok
  """
  @spec put_metadata(atom(), map()) :: :ok
  def put_metadata(template, metadata) do
    key = {:metadata, template}

    entry = %{
      value: metadata,
      inserted_at: System.monotonic_time(:millisecond),
      ttl: :infinity,
      access_count: 0
    }

    :ets.insert(@table_name, {key, entry})
    :ok
  end

  @doc """
  Retrieve cached metadata.

  ## Parameters

  - `template` - Template name

  ## Returns

  `{:ok, metadata}` - Cache hit
  `:miss` - Cache miss
  """
  @spec get_metadata(atom()) :: {:ok, map()} | :miss
  def get_metadata(template) do
    key = {:metadata, template}

    case :ets.lookup(@table_name, key) do
      [] ->
        :miss

      [{^key, entry}] ->
        # Update access count
        updated_entry = %{entry | access_count: entry.access_count + 1}
        :ets.insert(@table_name, {key, updated_entry})
        {:ok, entry.value}
    end
  end

  @doc """
  Clear all cache entries.
  """
  @spec clear() :: :ok
  def clear do
    :ets.delete_all_objects(@table_name)
    reset_stats()
    :ok
  end

  @doc """
  Invalidate specific template cache.

  ## Parameters

  - `template` - Template name to invalidate

  ## Examples

      iex> TemplateCache.invalidate(:osint_email)
      :ok
  """
  @spec invalidate(atom()) :: :ok
  def invalidate(template) do
    # Delete all entries matching template
    :ets.match_delete(@table_name, {{template, :_}, :_})
    :ets.delete(@table_name, {:metadata, template})
    :ok
  end

  @doc """
  Get cache statistics.

  ## Returns

  Map with cache statistics including hit rate, entry count, etc.

  ## Examples

      iex> stats = TemplateCache.stats()
      iex> Map.has_key?(stats, :hit_rate)
      true
  """
  @spec stats() :: map()
  def stats do
    entry_count = :ets.info(@table_name, :size)

    # Get hit/miss counts from process state
    GenServer.call(__MODULE__, :get_stats, 30_000)
    |> Map.put(:entry_count, entry_count)
    |> Map.put(:memory_bytes, :ets.info(@table_name, :memory) * :erlang.system_info(:wordsize))
  end

  @doc """
  Cleanup expired cache entries.

  Called periodically to remove stale entries.
  """
  @spec cleanup_expired() :: {:ok, non_neg_integer()}
  def cleanup_expired do
    now = System.monotonic_time(:millisecond)

    deleted_count =
      :ets.foldl(
        fn {key, entry}, acc ->
          if is_expired?(entry, now) do
            :ets.delete(@table_name, key)
            acc + 1
          else
            acc
          end
        end,
        0,
        @table_name
      )

    {:ok, deleted_count}
  end

  # === GenServer Callbacks ===

  @impl true
  def init(_opts) do
    # Create ETS table
    :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      hits: 0,
      misses: 0
    }

    Logger.info("TemplateCache started with periodic cleanup")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    total = state.hits + state.misses
    hit_rate = if total > 0, do: state.hits / total, else: 0.0

    stats = %{
      hits: state.hits,
      misses: state.misses,
      total_requests: total,
      hit_rate: hit_rate
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:record_hit, _from, state) do
    {:reply, :ok, %{state | hits: state.hits + 1}}
  end

  @impl true
  def handle_call(:record_miss, _from, state) do
    {:reply, :ok, %{state | misses: state.misses + 1}}
  end

  @impl true
  def handle_call(:reset_stats, _from, state) do
    {:reply, :ok, %{state | hits: 0, misses: 0}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    {:ok, deleted_count} = cleanup_expired()

    if deleted_count > 0 do
      Logger.debug("TemplateCache: cleaned up #{deleted_count} expired entries")
    end

    schedule_cleanup()
    {:noreply, state}
  end

  # === Private Helpers ===

  @spec normalize_params(map()) :: map()
  defp normalize_params(params) do
    # Sort keys for consistent cache keys
    params
    |> Enum.sort()
    |> Map.new()
  end

  @spec is_expired?(cache_entry(), integer()) :: boolean()
  defp is_expired?(%{ttl: :infinity}, _now), do: false

  defp is_expired?(entry, now) do
    now - entry.inserted_at > entry.ttl
  end

  @spec record_hit() :: :ok
  defp record_hit do
    GenServer.call(__MODULE__, :record_hit, 30_000)
  end

  @spec record_miss() :: :ok
  defp record_miss do
    GenServer.call(__MODULE__, :record_miss, 30_000)
  end

  @spec reset_stats() :: :ok
  defp reset_stats do
    GenServer.call(__MODULE__, :reset_stats, 30_000)
  end

  @spec schedule_cleanup() :: reference()
  defp schedule_cleanup do
    # Cleanup every 5 minutes
    Process.send_after(self(), :cleanup, :timer.minutes(5))
  end
end
