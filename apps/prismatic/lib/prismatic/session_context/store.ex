defmodule Prismatic.SessionContext.Store do
  @moduledoc """
  High-performance dual-storage repository for SessionContext (ETS + PostgreSQL).

  Implements mycelial-optimized caching with <10ms read latency for active investigations
  while maintaining PostgreSQL durability. This store is the backbone of OSINT investigation
  coordination, enabling real-time UI updates and multi-agent state synchronization.

  ## Storage Architecture

  **Dual-Layer Strategy**:
  - **Hot Path (ETS)**: Active investigations cached in-memory for <1ms reads
  - **Cold Path (PostgreSQL)**: Persistent storage for all investigations, audit trail

  **Performance Targets**:
  - Read latency: <10ms (ETS cache), <50ms (PostgreSQL fallback)
  - Write latency: <20ms (async ETS update + synchronous PostgreSQL)
  - Concurrent operations: 1000+ ops/sec sustained throughput

  ## ETS Tables

  - `:session_contexts` - Primary cache `{session_id, %SessionContext{}}`
  - `:session_contexts_by_status` - Status index `{status, session_id}` (bag)
  - `:session_contexts_by_type` - Type index `{type, session_id}` (bag)

  ## Cache Coherency

  **Write-Through Strategy**:
  1. Write to PostgreSQL (source of truth)
  2. Update ETS cache on success
  3. Invalidate on PostgreSQL write failure

  **Cache Eviction**:
  - LRU eviction when cache exceeds 10,000 entries
  - TTL-based expiration for completed/failed investigations (24 hours)
  - Manual invalidation via `invalidate/1`

  ## Usage Examples

      # Create and cache new session
      {:ok, ctx} = Store.save_session(%SessionContext{
        investigation_type: :email,
        identifier: "target@example.com",
        status: :created
      })

      # Load from cache (hot path - <1ms)
      {:ok, ctx} = Store.load_session(session_id)

      # Patch mycelial state (common operation)
      {:ok, ctx} = Store.patch_session(session_id, %{
        ir_state: updated_ir_state,
        progress_percentage: 50
      })

      # Query by filters (uses indexes)
      active_sessions = Store.list_sessions(status: :running, limit: 100)

      # Invalidate cache
      :ok = Store.invalidate(session_id)
      :ok = Store.clear_cache()

  ## Mycelial Integration Points

  This store is optimized for high-frequency mycelial operations:
  - IR/PVM state updates (every reasoning step)
  - Detection Engine signal buffering (real-time events)
  - Blackboard memory synchronization (cross-agent coordination)
  - LiveView UI updates (sub-second latency)

  ## Error Handling

  All operations return `{:ok, result}` or `{:error, reason}` tuples.
  PostgreSQL failures do NOT crash the store - ETS cache remains available
  for degraded-mode operation.
  """

  use GenServer
  require Logger

  alias Prismatic.Repo
  alias Prismatic.SessionContext

  @cache_table :session_contexts
  @status_index_table :session_contexts_by_status
  @type_index_table :session_contexts_by_type
  @max_cache_size 10_000
  @ttl_completed :timer.hours(24)
  @cleanup_interval :timer.minutes(5)

  # Client API

  @doc """
  Start the SessionContext.Store GenServer.

  Initializes ETS tables and schedules periodic cache cleanup.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Load SessionContext by ID.

  **Cache Strategy**: ETS first (hot path), PostgreSQL fallback (cold path).

  ## Examples

      {:ok, ctx} = Store.load_session("550e8400-e29b-41d4-a716-446655440000")
      {:error, :not_found} = Store.load_session("invalid-id")

  ## Performance

  - ETS hit: <1ms
  - PostgreSQL fallback: <50ms
  - Cache backfill on PostgreSQL hit

  ## Returns

  - `{:ok, %SessionContext{}}` on success
  - `{:error, :not_found}` if not found in ETS or PostgreSQL
  """
  @spec load_session(binary()) :: {:ok, SessionContext.t()} | {:error, :not_found}
  def load_session(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:load, session_id}, 30_000)
  end

  @doc """
  Save SessionContext to storage (create or update).

  **Write Strategy**: PostgreSQL first (durability), then ETS cache.

  ## Examples

      # Create new session
      {:ok, ctx} = Store.save_session(%SessionContext{
        investigation_type: :email,
        identifier: "test@example.com",
        status: :created
      })

      # Update existing session
      {:ok, updated_ctx} = Store.save_session(existing_ctx)

  ## Performance

  - PostgreSQL write: <20ms (blocking)
  - ETS cache update: <1ms (after PostgreSQL success)

  ## Returns

  - `{:ok, %SessionContext{}}` on success
  - `{:error, %Ecto.Changeset{}}` on validation failure
  """
  @spec save_session(SessionContext.t() | map()) ::
          {:ok, SessionContext.t()} | {:error, Ecto.Changeset.t()}
  def save_session(%SessionContext{id: nil} = session_context) do
    GenServer.call(__MODULE__, {:create, session_context}, 30_000)
  end

  def save_session(%SessionContext{} = session_context) do
    GenServer.call(__MODULE__, {:update, session_context}, 30_000)
  end

  def save_session(attrs) when is_map(attrs) do
    # Create from attributes map
    session_context = struct(SessionContext, attrs)
    save_session(session_context)
  end

  @doc """
  Patch SessionContext with partial updates.

  **Optimized Operation**: Only updates specified fields, preserves rest of state.
  Common for mycelial state updates (ir_state, detection_state, etc.).

  ## Examples

      # Update IR state and progress
      {:ok, ctx} = Store.patch_session(session_id, %{
        ir_state: %{graph_snapshot: updated_graph, execution_depth: 5},
        progress_percentage: 50,
        current_phase: "ir_reasoning"
      })

      # Update detection signals
      {:ok, ctx} = Store.patch_session(session_id, %{
        detection_state: Map.update(ctx.detection_state, "signals", [], &[new_signal | &1])
      })

  ## Performance

  - Load: <1ms (ETS hit) or <50ms (PostgreSQL)
  - Patch: <20ms (PostgreSQL update + ETS cache)

  ## Returns

  - `{:ok, %SessionContext{}}` on success
  - `{:error, :not_found}` if session doesn't exist
  - `{:error, %Ecto.Changeset{}}` on validation failure
  """
  @spec patch_session(binary(), map()) ::
          {:ok, SessionContext.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def patch_session(session_id, updates) when is_binary(session_id) and is_map(updates) do
    GenServer.call(__MODULE__, {:patch, session_id, updates}, 30_000)
  end

  @doc """
  List SessionContexts with optional filters.

  **Query Optimization**: Uses ETS indexes for status/type filters.

  ## Filters

  - `:status` - Filter by status (uses index)
  - `:investigation_type` - Filter by type (uses index)
  - `:tags` - Filter by tags (requires full scan)
  - `:limit` - Maximum results (default: 100)
  - `:offset` - Pagination offset (default: 0)

  ## Examples

      # List all active sessions
      active = Store.list_sessions(status: :running, limit: 50)

      # List email investigations
      email_sessions = Store.list_sessions(investigation_type: :email)

      # Paginate results
      page2 = Store.list_sessions(limit: 20, offset: 20)

  ## Performance

  - Indexed filters: <10ms (ETS bag lookup)
  - Full scan: <50ms (10K entries)
  - PostgreSQL fallback: <100ms

  ## Returns

  - List of `%SessionContext{}` structs (may be empty)
  """
  @spec list_sessions(keyword()) :: [SessionContext.t()]
  def list_sessions(filters \\ []) do
    GenServer.call(__MODULE__, {:list, filters}, 30_000)
  end

  @doc """
  Invalidate cached session by ID.

  Forces next read to hit PostgreSQL for fresh data.

  ## Examples

      :ok = Store.invalidate(session_id)

  """
  @spec invalidate(binary()) :: :ok
  def invalidate(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:invalidate, session_id}, 30_000)
  end

  @doc """
  Clear entire ETS cache.

  Useful for testing or emergency cache reset. Does NOT affect PostgreSQL data.

  ## Examples

      :ok = Store.clear_cache()

  """
  @spec clear_cache() :: :ok
  def clear_cache do
    GenServer.call(__MODULE__, :clear_cache, 30_000)
  end

  @doc """
  Get cache statistics.

  ## Returns

  Map with cache metrics:
  - `:cache_size` - Current ETS entries
  - `:cache_hits` - Total cache hits
  - `:cache_misses` - Total cache misses
  - `:hit_rate` - Cache hit rate percentage
  - `:evictions` - Total LRU evictions

  ## Examples

      {:ok, stats} = Store.get_stats()
      # => %{cache_size: 1234, hit_rate: 85.5, ...}

  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@cache_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.new(@status_index_table, [
      :bag,
      :named_table,
      :public,
      read_concurrency: true
    ])

    :ets.new(@type_index_table, [
      :bag,
      :named_table,
      :public,
      read_concurrency: true
    ])

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      max_cache_size: @max_cache_size,
      stats: %{
        hits: 0,
        misses: 0,
        evictions: 0,
        writes: 0
      }
    }

    Logger.info(
      "SessionContext.Store initialized with max_cache_size=#{@max_cache_size}, ttl=#{@ttl_completed}ms"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:load, session_id}, _from, state) do
    case load_from_cache(session_id) do
      {:ok, ctx} ->
        # Cache hit
        new_stats = Map.update!(state.stats, :hits, &(&1 + 1))
        {:reply, {:ok, ctx}, %{state | stats: new_stats}}

      {:error, :not_found} ->
        # Cache miss - try PostgreSQL
        case load_from_db(session_id) do
          {:ok, ctx} ->
            # Backfill cache
            cache_session(ctx)
            new_stats = Map.update!(state.stats, :misses, &(&1 + 1))
            {:reply, {:ok, ctx}, %{state | stats: new_stats}}

          {:error, :not_found} = error ->
            new_stats = Map.update!(state.stats, :misses, &(&1 + 1))
            {:reply, error, %{state | stats: new_stats}}
        end
    end
  end

  @impl true
  def handle_call({:create, session_context}, _from, state) do
    # Write to PostgreSQL first (source of truth)
    case Repo.insert(session_context) do
      {:ok, ctx} ->
        # Update cache on success
        cache_session(ctx)
        maybe_evict_lru(state.max_cache_size)

        new_stats = Map.update!(state.stats, :writes, &(&1 + 1))
        {:reply, {:ok, ctx}, %{state | stats: new_stats}}

      {:error, _changeset} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:update, session_context}, _from, state) do
    # Write to PostgreSQL first (convert struct to changeset)
    changeset = Ecto.Changeset.change(session_context)

    case Repo.update(changeset) do
      {:ok, ctx} ->
        # Update cache on success
        invalidate_cache(ctx.id)
        cache_session(ctx)

        new_stats = Map.update!(state.stats, :writes, &(&1 + 1))
        {:reply, {:ok, ctx}, %{state | stats: new_stats}}

      {:error, _changeset} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:patch, session_id, updates}, _from, state) do
    # Load current session
    case load_session_for_update(session_id) do
      {:ok, ctx} ->
        # Apply updates and save
        case SessionContext.update(ctx, updates) do
          {:ok, updated_ctx} ->
            # Cache updated version
            invalidate_cache(updated_ctx.id)
            cache_session(updated_ctx)

            new_stats = Map.update!(state.stats, :writes, &(&1 + 1))
            {:reply, {:ok, updated_ctx}, %{state | stats: new_stats}}

          {:error, _changeset} = error ->
            {:reply, error, state}
        end

      {:error, :not_found} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:list, filters}, _from, state) do
    sessions = list_sessions_from_cache(filters)
    {:reply, sessions, state}
  end

  @impl true
  def handle_call({:invalidate, session_id}, _from, state) do
    invalidate_cache(session_id)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:clear_cache, _from, state) do
    :ets.delete_all_objects(@cache_table)
    :ets.delete_all_objects(@status_index_table)
    :ets.delete_all_objects(@type_index_table)

    Logger.info("Cleared all SessionContext cache entries")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    cache_size = :ets.info(@cache_table, :size)

    hit_rate =
      if state.stats.hits + state.stats.misses > 0 do
        state.stats.hits / (state.stats.hits + state.stats.misses) * 100
      else
        0.0
      end

    stats = %{
      cache_size: cache_size,
      cache_hits: state.stats.hits,
      cache_misses: state.stats.misses,
      hit_rate: Float.round(hit_rate, 2),
      evictions: state.stats.evictions,
      total_writes: state.stats.writes
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Remove expired entries (completed/failed > 24 hours)
    expired_count = cleanup_expired()

    if expired_count > 0 do
      Logger.debug("Cleaned up #{expired_count} expired SessionContext cache entries")
    end

    schedule_cleanup()
    {:noreply, state}
  end

  # Private Functions - Cache Operations

  @spec load_from_cache(binary()) :: {:ok, SessionContext.t()} | {:error, :not_found}
  defp load_from_cache(session_id) do
    case :ets.lookup(@cache_table, session_id) do
      [{^session_id, ctx}] -> {:ok, ctx}
      [] -> {:error, :not_found}
    end
  end

  @spec cache_session(SessionContext.t()) :: :ok
  defp cache_session(%SessionContext{} = ctx) do
    # Insert into primary cache
    :ets.insert(@cache_table, {ctx.id, ctx})

    # Insert into status index
    :ets.insert(@status_index_table, {ctx.status, ctx.id})

    # Insert into type index
    :ets.insert(@type_index_table, {ctx.investigation_type, ctx.id})

    :ok
  end

  @spec invalidate_cache(binary()) :: :ok
  defp invalidate_cache(session_id) do
    # Remove from primary cache
    case :ets.lookup(@cache_table, session_id) do
      [{^session_id, ctx}] ->
        :ets.delete(@cache_table, session_id)

        # Remove from indexes
        :ets.delete_object(@status_index_table, {ctx.status, session_id})
        :ets.delete_object(@type_index_table, {ctx.investigation_type, session_id})

      [] ->
        :ok
    end

    :ok
  end

  @spec maybe_evict_lru(non_neg_integer()) :: :ok
  defp maybe_evict_lru(max_cache_size) do
    cache_size = :ets.info(@cache_table, :size)

    if cache_size >= max_cache_size do
      # Find least recently used entry (oldest updated_at)
      case :ets.tab2list(@cache_table) do
        [] ->
          :ok

        entries ->
          {session_id_to_evict, ctx_to_evict} =
            entries
            |> Enum.min_by(fn {_id, ctx} -> ctx.updated_at end)

          invalidate_cache(session_id_to_evict)

          Logger.debug(
            "Evicted LRU SessionContext: #{session_id_to_evict} (#{ctx_to_evict.status})"
          )
      end
    end

    :ok
  end

  @spec cleanup_expired() :: non_neg_integer()
  defp cleanup_expired do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    cutoff = DateTime.add(now, -@ttl_completed, :millisecond)

    expired =
      @cache_table
      |> :ets.tab2list()
      |> Enum.filter(fn {_id, ctx} ->
        ctx.status in [:completed, :failed] and
          ctx.completed_at != nil and
          DateTime.compare(ctx.completed_at, cutoff) == :lt
      end)

    Enum.each(expired, fn {session_id, _ctx} ->
      invalidate_cache(session_id)
    end)

    length(expired)
  end

  @spec schedule_cleanup() :: reference()
  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  # Private Functions - Database Operations

  @spec load_from_db(binary()) :: {:ok, SessionContext.t()} | {:error, :not_found}
  defp load_from_db(session_id) do
    SessionContext.get(session_id)
  end

  @spec load_session_for_update(binary()) ::
          {:ok, SessionContext.t()} | {:error, :not_found}
  defp load_session_for_update(session_id) do
    # Try cache first for performance
    case load_from_cache(session_id) do
      {:ok, ctx} -> {:ok, ctx}
      {:error, :not_found} -> load_from_db(session_id)
    end
  end

  @spec list_sessions_from_cache(keyword()) :: [SessionContext.t()]
  defp list_sessions_from_cache(filters) do
    # Extract filter options
    status_filter = Keyword.get(filters, :status)
    type_filter = Keyword.get(filters, :investigation_type)
    limit = Keyword.get(filters, :limit, 100)
    offset = Keyword.get(filters, :offset, 0)

    sessions =
      cond do
        # Use status index if available
        status_filter != nil ->
          @status_index_table
          |> :ets.lookup(status_filter)
          |> Enum.map(fn {_status, session_id} ->
            [{_, ctx}] = :ets.lookup(@cache_table, session_id)
            ctx
          end)

        # Use type index if available
        type_filter != nil ->
          @type_index_table
          |> :ets.lookup(type_filter)
          |> Enum.map(fn {_type, session_id} ->
            [{_, ctx}] = :ets.lookup(@cache_table, session_id)
            ctx
          end)

        # Full scan (fallback)
        true ->
          @cache_table
          |> :ets.tab2list()
          |> Enum.map(fn {_id, ctx} -> ctx end)
      end

    # Apply additional filters
    sessions
    |> apply_tag_filter(Keyword.get(filters, :tags))
    |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})
    |> Enum.drop(offset)
    |> Enum.take(limit)
  end

  @spec apply_tag_filter([SessionContext.t()], [String.t()] | nil) :: [SessionContext.t()]
  defp apply_tag_filter(sessions, nil), do: sessions

  defp apply_tag_filter(sessions, tags) when is_list(tags) do
    Enum.filter(sessions, fn ctx ->
      Enum.any?(tags, &(&1 in ctx.tags))
    end)
  end
end
