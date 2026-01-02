defmodule PrismaticClaude.SessionContext.TransparentLoader do
  @moduledoc """
  Transparent session context loader with zero-configuration compression.

  This module provides the primary interface for loading and saving session
  contexts with automatic compression optimization. It wraps MycelialContext
  with additional intelligence for:

  - **Auto-detection**: Automatically finds the best compression level to load from
  - **Lazy decompression**: Only decompresses when content is accessed
  - **Caching**: In-memory cache for frequently accessed sessions
  - **Streaming**: Support for large session files via streaming decompression
  - **Pattern learning**: Extracts and propagates patterns to improve compression

  ## Usage

      # Load latest session (most common use case)
      {:ok, ctx} = TransparentLoader.load_latest()
      IO.puts(ctx.content)

      # Save new session
      {:ok, path} = TransparentLoader.save("2025-12-05-mission", markdown)

      # Load specific session
      {:ok, ctx} = TransparentLoader.load("2025-12-05-mission")

      # Get session metadata without loading content
      {:ok, meta} = TransparentLoader.metadata("2025-12-05-mission")

  ## Caching

  Recently accessed sessions are cached in ETS for fast retrieval:

      # Clear cache
      TransparentLoader.clear_cache()

      # Get cache stats
      {:ok, stats} = TransparentLoader.cache_stats()

  """

  use GenServer
  require Logger

  alias PrismaticClaude.SessionContext.MycelialContext

  @cache_table :session_context_cache
  @cache_ttl_seconds 300  # 5 minutes
  @max_cache_entries 50

  @type session_context :: %{
          session_id: String.t(),
          content: String.t(),
          metadata: map(),
          loaded_at: DateTime.t(),
          from_cache: boolean()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the TransparentLoader GenServer.

  Called automatically by application supervisor.
  """
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticClaude.SessionContext.TransparentLoader.start_link(arg_1)
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.start_link(arg_2)
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Load the latest session context.

  This is the most common operation - loads the most recent session
  with automatic decompression and caching.

  ## Examples

      {:ok, ctx} = TransparentLoader.load_latest()
      IO.puts("Loaded: \#{ctx.session_id}")

  """
  @spec load_latest() :: {:ok, session_context()} | {:error, term()}
  def load_latest do
    GenServer.call(__MODULE__, :load_latest, 30_000)
  end

  @doc """
  Load a specific session by ID.

  ## Examples

      {:ok, ctx} = TransparentLoader.load("2025-12-05-archer-supreme-mission")

  """
  @spec load(String.t()) :: {:ok, session_context()} | {:error, term()}
  @doc """
  Executes load.

    iex> PrismaticClaude.SessionContext.TransparentLoader.load("id_1")
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.load("id_2")
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.load("id_3")
    result
  """
  def load(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:load, session_id}, 30_000)
  end

  @doc """
  Save a session context.

  Automatically applies optimal compression based on content size
  and age of existing sessions.

  ## Options

  - `:compress` - Force compression level (1-4)
  - `:skip_patterns` - Skip pattern extraction (default: false)

  ## Examples

      {:ok, path} = TransparentLoader.save("2025-12-05-mission", markdown_content)

  """
  @spec save(String.t(), String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes save.

    iex> PrismaticClaude.SessionContext.TransparentLoader.save("id_1", arg_1, arg_1)
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.save("id_2", arg_2, arg_2)
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.save("id_3", arg_3, arg_3)
    result
  """
  def save(session_id, content, opts \\ []) when is_binary(session_id) and is_binary(content) do
    GenServer.call(__MODULE__, {:save, session_id, content, opts}, 30_000)
  end

  @doc """
  Get session metadata without loading content.

  Useful for building session lists or checking compression status.

  ## Examples

      {:ok, meta} = TransparentLoader.metadata("2025-12-05-mission")
      IO.puts("Compression level: \#{meta.level}")

  """
  @spec metadata(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes metadata.

    iex> PrismaticClaude.SessionContext.TransparentLoader.metadata("id_1")
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.metadata("id_2")
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.metadata("id_3")
    result
  """
  def metadata(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:metadata, session_id}, 10_000)
  end

  @doc """
  List all available sessions.

  ## Options

  - `:limit` - Maximum sessions to return (default: 50)
  - `:level` - Filter by compression level

  ## Examples

      {:ok, sessions} = TransparentLoader.list(limit: 20)

  """
  @spec list(keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes list.

    iex> PrismaticClaude.SessionContext.TransparentLoader.list(arg_1)
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.list(arg_2)
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.list(arg_3)
    result
  """
  def list(opts \\ []) do
    GenServer.call(__MODULE__, {:list, opts}, 10_000)
  end

  @doc """
  Clear the session cache.

  ## Examples

      :ok = TransparentLoader.clear_cache()

  """
  @spec clear_cache() :: :ok
  def clear_cache do
    GenServer.call(__MODULE__, :clear_cache)
  end

  @doc """
  Get cache statistics.

  ## Examples

      {:ok, stats} = TransparentLoader.cache_stats()
      IO.puts("Cache entries: \#{stats.entries}")

  """
  @spec cache_stats() :: {:ok, map()}
  def cache_stats do
    GenServer.call(__MODULE__, :cache_stats)
  end

  @doc """
  Preload sessions into cache.

  Useful for warming up the cache with recently used sessions.

  ## Options

  - `:limit` - Number of sessions to preload (default: 10)

  ## Examples

      {:ok, count} = TransparentLoader.preload_cache(limit: 5)

  """
  @spec preload_cache(keyword()) :: {:ok, non_neg_integer()}
  @doc """
  Executes preload cache.

    iex> PrismaticClaude.SessionContext.TransparentLoader.preload_cache(arg_1)
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.preload_cache(arg_2)
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.preload_cache(arg_3)
    result
  """
  def preload_cache(opts \\ []) do
    GenServer.call(__MODULE__, {:preload_cache, opts}, 60_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.SessionContext.TransparentLoader.init([])
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.init([])
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.init([])
    result
  """
  def init(_opts) do
    # Create ETS cache table
    :ets.new(@cache_table, [:named_table, :set, :public, read_concurrency: true])

    # Schedule cache cleanup
    schedule_cache_cleanup()

    Logger.info("[TransparentLoader] Started with ETS cache")

    {:ok, %{cache_hits: 0, cache_misses: 0, total_loads: 0, total_saves: 0}}
  end

  @impl GenServer
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.SessionContext.TransparentLoader.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:load_latest, _from, state) do
    result = do_load_latest()
    new_state = update_load_stats(state, result)
    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call({:load, session_id}, _from, state) do
    result = do_load(session_id)
    new_state = update_load_stats(state, result)
    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call({:save, session_id, content, opts}, _from, state) do
    result = do_save(session_id, content, opts)
    new_state = %{state | total_saves: state.total_saves + 1}

    # Invalidate cache for this session
    :ets.delete(@cache_table, session_id)

    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call({:metadata, session_id}, _from, state) do
    result = do_metadata(session_id)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:list, opts}, _from, state) do
    result = MycelialContext.list_sessions(opts)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:clear_cache, _from, state) do
    :ets.delete_all_objects(@cache_table)
    Logger.info("[TransparentLoader] Cache cleared")
    {:reply, :ok, %{state | cache_hits: 0, cache_misses: 0}}
  end

  @impl GenServer
  def handle_call(:cache_stats, _from, state) do
    entries = :ets.info(@cache_table, :size)
    memory = :ets.info(@cache_table, :memory) * :erlang.system_info(:wordsize)

    stats = %{
      entries: entries,
      memory_bytes: memory,
      hits: state.cache_hits,
      misses: state.cache_misses,
      hit_rate: calculate_hit_rate(state),
      total_loads: state.total_loads,
      total_saves: state.total_saves,
      ttl_seconds: @cache_ttl_seconds,
      max_entries: @max_cache_entries
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call({:preload_cache, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 10)

    case MycelialContext.list_sessions(limit: limit) do
      {:ok, sessions} ->
        count = Enum.reduce(sessions, 0, fn session, acc ->
          case do_load(session.session_id) do
            {:ok, _} -> acc + 1
            _ -> acc
          end
        end)

        {:reply, {:ok, count}, state}

      error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.SessionContext.TransparentLoader.handle_info(:value, %{})
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.handle_info(:value, %{})
    result

    iex> PrismaticClaude.SessionContext.TransparentLoader.handle_info(:value, %{})
    result
  """
  def handle_info(:cleanup_cache, state) do
    cleanup_expired_cache()
    schedule_cache_cleanup()
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Core Operations
  # ============================================================================

  defp do_load_latest do
    case MycelialContext.load_latest() do
      {:ok, content, metadata} ->
        ctx = build_context(metadata.session_id, content, metadata, false)
        cache_context(ctx)
        {:ok, ctx}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_load(session_id) do
    # Check cache first
    case get_from_cache(session_id) do
      {:ok, ctx} ->
        {:ok, %{ctx | from_cache: true}}

      :miss ->
        # Load from storage
        case MycelialContext.load_context(session_id) do
          {:ok, content, metadata} ->
            ctx = build_context(session_id, content, metadata, false)
            cache_context(ctx)
            {:ok, ctx}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp do_save(session_id, content, opts) do
    extract_patterns = not Keyword.get(opts, :skip_patterns, false)
    compress_level = Keyword.get(opts, :compress, nil)

    save_opts = [
      emit_telemetry: true,
      extract_patterns: extract_patterns
    ]

    save_opts = if compress_level, do: Keyword.put(save_opts, :compress, compress_level), else: save_opts

    MycelialContext.save_context(session_id, content, save_opts)
  end

  defp do_metadata(session_id) do
    case MycelialContext.list_sessions(limit: 1000) do
      {:ok, sessions} ->
        case Enum.find(sessions, &(&1.session_id == session_id)) do
          nil -> {:error, :not_found}
          session -> {:ok, session}
        end

      error -> error
    end
  end

  # ============================================================================
  # Private Functions - Caching
  # ============================================================================

  defp get_from_cache(session_id) do
    case :ets.lookup(@cache_table, session_id) do
      [{^session_id, ctx, expires_at}] ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:ok, ctx}
        else
          # Expired
          :ets.delete(@cache_table, session_id)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp cache_context(ctx) do
    # Enforce max cache entries
    enforce_cache_limit()

    expires_at = DateTime.add(DateTime.utc_now(), @cache_ttl_seconds, :second)
    :ets.insert(@cache_table, {ctx.session_id, ctx, expires_at})
    :ok
  end

  defp enforce_cache_limit do
    size = :ets.info(@cache_table, :size)

    if size >= @max_cache_entries do
      # Remove oldest entries (by expiration time)
      all_entries = :ets.tab2list(@cache_table)

      entries_to_remove = all_entries
      |> Enum.sort_by(fn {_, _, expires_at} -> expires_at end)
      |> Enum.take(div(@max_cache_entries, 4))

      Enum.each(entries_to_remove, fn {key, _, _} ->
        :ets.delete(@cache_table, key)
      end)
    end
  end

  defp cleanup_expired_cache do
    now = DateTime.utc_now()

    :ets.tab2list(@cache_table)
    |> Enum.filter(fn {_, _, expires_at} ->
      DateTime.compare(now, expires_at) != :lt
    end)
    |> Enum.each(fn {key, _, _} ->
      :ets.delete(@cache_table, key)
    end)
  end

  defp schedule_cache_cleanup do
    # Run cleanup every minute
    Process.send_after(self(), :cleanup_cache, 60_000)
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp build_context(session_id, content, metadata, from_cache) do
    %{
      session_id: session_id,
      content: content,
      metadata: metadata,
      loaded_at: DateTime.utc_now() |> DateTime.truncate(:second),
      from_cache: from_cache
    }
  end

  defp update_load_stats(state, {:ok, ctx}) do
    if ctx.from_cache do
      %{state | cache_hits: state.cache_hits + 1, total_loads: state.total_loads + 1}
    else
      %{state | cache_misses: state.cache_misses + 1, total_loads: state.total_loads + 1}
    end
  end

  defp update_load_stats(state, {:error, _}) do
    %{state | cache_misses: state.cache_misses + 1, total_loads: state.total_loads + 1}
  end

  defp calculate_hit_rate(%{cache_hits: hits, cache_misses: misses}) when hits + misses > 0 do
    Float.round(hits / (hits + misses) * 100, 1)
  end

  defp calculate_hit_rate(_), do: 0.0
end
