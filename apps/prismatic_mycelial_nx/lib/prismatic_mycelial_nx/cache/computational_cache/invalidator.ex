defmodule PrismaticMycelialNx.Cache.ComputationalCache.Invalidator do
  @moduledoc """
  Cache invalidation engine with dependency graph integration.

  Provides smart cache invalidation based on dependency relationships,
  ensuring consistency when underlying data changes.

  ## Features

  - **Dependency-Based Invalidation**: Invalidate downstream cache entries
  - **Pattern-Based Invalidation**: Invalidate by key patterns
  - **TTL Expiration**: Automatic time-based invalidation
  - **Cascading Invalidation**: Propagate invalidation through dependency graph
  - **Batch Invalidation**: Efficient bulk invalidation

  ## Architecture

  ```
  +================================================================================+
  |                         CACHE INVALIDATOR                                       |
  |================================================================================|
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  DEPENDENCY GRAPH |    |  INVALIDATION       |    |  EXPIRATION          |   |
  |  |  - Track deps     |    |  - By key           |    |  - TTL monitor       |   |
  |  |  - BFS traversal  |    |  - By pattern       |    |  - Sliding window    |   |
  |  |  - Affected set   |    |  - By dependency    |    |  - LRU eviction      |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Usage

      # Register cache key with dependencies
      Invalidator.register(invalidator, "result:123", deps: ["source:a", "source:b"])

      # Invalidate by dependency (cascading)
      {:ok, count} = Invalidator.invalidate(invalidator, "source:a")

      # Invalidate by pattern
      {:ok, count} = Invalidator.invalidate_pattern(invalidator, "result:*")

      # Manual key invalidation
      :ok = Invalidator.invalidate_key(invalidator, "result:123")

  ## Dependency Graph Integration

  The invalidator uses the dependency graph from `PrismaticMycelialNx.DependencyGraph`
  to track relationships between cache keys and their source dependencies.

  When a source changes, all affected cache entries are automatically invalidated.
  """

  use GenServer

  require Logger

  alias PrismaticMycelialNx.Graph.DAG

  @type dependency_id :: term()
  @type cache_key :: binary()

  defstruct [
    :cache,
    :dependency_graph,
    :key_to_deps,
    :dep_to_keys,
    stats: %{
      invalidations: 0,
      cascading_invalidations: 0,
      pattern_invalidations: 0
    }
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the invalidator.

  ## Options

  - `:cache` - Reference to parent cache (required)
  - `:dependency_graph` - Optional pre-built dependency graph

  ## Examples

      {:ok, pid} = Invalidator.start_link(cache: my_cache)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  @doc """
  Registers a cache key with its dependencies.

  When any dependency is invalidated, this key will also be invalidated.

  ## Parameters

  - `invalidator` - Invalidator process
  - `cache_key` - Cache key to register
  - `opts` - Options:
    - `:deps` - List of dependency IDs

  ## Examples

      :ok = Invalidator.register(inv, "computed:123", deps: ["source:a", "source:b"])
  """
  @spec register(GenServer.server(), cache_key(), keyword()) :: :ok
  def register(invalidator, cache_key, opts \\ []) do
    deps = Keyword.get(opts, :deps, [])
    GenServer.call(invalidator, {:register, cache_key, deps}, 5_000)
  end

  @doc """
  Unregisters a cache key.

  ## Parameters

  - `invalidator` - Invalidator process
  - `cache_key` - Cache key to unregister

  ## Examples

      :ok = Invalidator.unregister(inv, "computed:123")
  """
  @spec unregister(GenServer.server(), cache_key()) :: :ok
  def unregister(invalidator, cache_key) do
    GenServer.call(invalidator, {:unregister, cache_key}, 5_000)
  end

  @doc """
  Invalidates all cache entries dependent on the given dependency.

  Uses BFS traversal to find all affected cache keys and invalidates them.

  ## Parameters

  - `invalidator` - Invalidator process
  - `dependency_id` - ID of changed dependency
  - `opts` - Options:
    - `:cascade` - Enable cascading invalidation (default: true)
    - `:notify` - Notify cache of invalidations (default: true)

  ## Returns

  Number of invalidated cache entries.

  ## Examples

      {:ok, 15} = Invalidator.invalidate(inv, "source:module_a")
  """
  @spec invalidate(GenServer.server(), dependency_id(), keyword()) :: non_neg_integer()
  def invalidate(invalidator, dependency_id, opts \\ []) do
    GenServer.call(invalidator, {:invalidate, dependency_id, opts}, 5_000)
  end

  @doc """
  Invalidates cache entries matching a pattern.

  ## Parameters

  - `invalidator` - Invalidator process
  - `pattern` - Key pattern (supports * wildcard)
  - `opts` - Options

  ## Returns

  Number of invalidated entries.

  ## Examples

      {:ok, 10} = Invalidator.invalidate_pattern(inv, "computed:user:*")
  """
  @spec invalidate_pattern(GenServer.server(), String.t(), keyword()) :: {:ok, non_neg_integer()}
  def invalidate_pattern(invalidator, pattern, opts \\ []) do
    GenServer.call(invalidator, {:invalidate_pattern, pattern, opts}, 5_000)
  end

  @doc """
  Invalidates a specific cache key.

  ## Parameters

  - `invalidator` - Invalidator process
  - `cache_key` - Key to invalidate
  - `opts` - Options

  ## Examples

      :ok = Invalidator.invalidate_key(inv, "computed:123")
  """
  @spec invalidate_key(GenServer.server(), cache_key(), keyword()) :: :ok
  def invalidate_key(invalidator, cache_key, opts \\ []) do
    GenServer.call(invalidator, {:invalidate_key, cache_key, opts}, 5_000)
  end

  @doc """
  Returns dependencies for a cache key.

  ## Examples

      {:ok, ["source:a", "source:b"]} = Invalidator.get_deps(inv, "computed:123")
  """
  @spec get_deps(GenServer.server(), cache_key()) :: {:ok, [dependency_id()]}
  def get_deps(invalidator, cache_key) do
    GenServer.call(invalidator, {:get_deps, cache_key}, 5_000)
  end

  @doc """
  Returns cache keys dependent on a dependency.

  ## Examples

      {:ok, ["computed:1", "computed:2"]} = Invalidator.get_dependents(inv, "source:a")
  """
  @spec get_dependents(GenServer.server(), dependency_id()) :: {:ok, [cache_key()]}
  def get_dependents(invalidator, dependency_id) do
    GenServer.call(invalidator, {:get_dependents, dependency_id}, 5_000)
  end

  @doc """
  Returns invalidator statistics.

  ## Examples

      {:ok, stats} = Invalidator.stats(inv)
      stats.invalidations
  """
  @spec stats(GenServer.server()) :: {:ok, map()}
  def stats(invalidator) do
    GenServer.call(invalidator, :stats, 5_000)
  end

  @doc """
  Clears all registered dependencies.

  ## Examples

      :ok = Invalidator.clear(inv)
  """
  @spec clear(GenServer.server()) :: :ok
  def clear(invalidator) do
    GenServer.call(invalidator, :clear, 5_000)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    cache = Keyword.fetch!(opts, :cache)
    dependency_graph = Keyword.get(opts, :dependency_graph)

    state = %__MODULE__{
      cache: cache,
      dependency_graph: dependency_graph || DAG.new(),
      key_to_deps: %{},
      dep_to_keys: %{}
    }

    Logger.debug("[Invalidator] Started for cache #{inspect(cache)}")

    {:ok, state}
  end

  @impl true
  def handle_call({:register, cache_key, deps}, _from, state) do
    # Update key -> deps mapping
    key_to_deps = Map.put(state.key_to_deps, cache_key, deps)

    # Update dep -> keys reverse mapping
    dep_to_keys =
      Enum.reduce(deps, state.dep_to_keys, fn dep, acc ->
        Map.update(acc, dep, [cache_key], fn keys -> [cache_key | keys] end)
      end)

    # Add to dependency graph
    dependency_graph =
      Enum.reduce(deps, state.dependency_graph, fn dep, graph ->
        case DAG.add_edge(graph, dep, cache_key) do
          {:ok, g} -> g
          {:error, _} -> graph
        end
      end)

    new_state = %{
      state
      | key_to_deps: key_to_deps,
        dep_to_keys: dep_to_keys,
        dependency_graph: dependency_graph
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:unregister, cache_key}, _from, state) do
    # Get deps for this key
    deps = Map.get(state.key_to_deps, cache_key, [])

    # Remove from key -> deps
    key_to_deps = Map.delete(state.key_to_deps, cache_key)

    # Remove from dep -> keys
    dep_to_keys =
      Enum.reduce(deps, state.dep_to_keys, fn dep, acc ->
        Map.update(acc, dep, [], fn keys -> List.delete(keys, cache_key) end)
      end)

    new_state = %{state | key_to_deps: key_to_deps, dep_to_keys: dep_to_keys}

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:invalidate, dependency_id, opts}, _from, state) do
    cascade = Keyword.get(opts, :cascade, true)

    # Find all cache keys dependent on this dependency
    affected_keys =
      if cascade do
        find_affected_cascading(state, dependency_id)
      else
        Map.get(state.dep_to_keys, dependency_id, [])
      end

    # Notify cache to delete these keys
    Enum.each(affected_keys, fn key ->
      notify_cache_delete(state.cache, key)
    end)

    count = length(affected_keys)

    # Update stats
    new_stats =
      if cascade do
        %{
          state.stats
          | invalidations: state.stats.invalidations + count,
            cascading_invalidations: state.stats.cascading_invalidations + 1
        }
      else
        %{state.stats | invalidations: state.stats.invalidations + count}
      end

    {:reply, count, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:invalidate_pattern, pattern, _opts}, _from, state) do
    # Convert pattern to regex
    regex = pattern_to_regex(pattern)

    # Find matching keys
    matching_keys =
      state.key_to_deps
      |> Map.keys()
      |> Enum.filter(fn key ->
        key_str = if is_binary(key), do: key, else: inspect(key)
        Regex.match?(regex, key_str)
      end)

    # Invalidate matching keys
    Enum.each(matching_keys, fn key ->
      notify_cache_delete(state.cache, key)
    end)

    count = length(matching_keys)

    new_stats = %{
      state.stats
      | invalidations: state.stats.invalidations + count,
        pattern_invalidations: state.stats.pattern_invalidations + 1
    }

    {:reply, {:ok, count}, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:invalidate_key, cache_key, _opts}, _from, state) do
    notify_cache_delete(state.cache, cache_key)

    new_stats = %{state.stats | invalidations: state.stats.invalidations + 1}
    {:reply, :ok, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:get_deps, cache_key}, _from, state) do
    deps = Map.get(state.key_to_deps, cache_key, [])
    {:reply, {:ok, deps}, state}
  end

  @impl true
  def handle_call({:get_dependents, dependency_id}, _from, state) do
    keys = Map.get(state.dep_to_keys, dependency_id, [])
    {:reply, {:ok, keys}, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        registered_keys: map_size(state.key_to_deps),
        tracked_dependencies: map_size(state.dep_to_keys)
      })

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    new_state = %{
      state
      | key_to_deps: %{},
        dep_to_keys: %{},
        dependency_graph: DAG.new()
    }

    {:reply, :ok, new_state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp find_affected_cascading(state, dependency_id) do
    # BFS traversal to find all affected keys
    visited = MapSet.new()
    queue = [dependency_id]

    do_bfs_affected(state, queue, visited, [])
  end

  defp do_bfs_affected(_state, [], _visited, affected), do: Enum.uniq(affected)

  defp do_bfs_affected(state, [current | rest], visited, affected) do
    if MapSet.member?(visited, current) do
      do_bfs_affected(state, rest, visited, affected)
    else
      visited = MapSet.put(visited, current)

      # Get cache keys dependent on current
      dependent_keys = Map.get(state.dep_to_keys, current, [])

      # Get transitive dependencies (keys that depend on these keys)
      transitive =
        Enum.flat_map(dependent_keys, fn key ->
          # If this key is also a dependency for other keys
          Map.get(state.dep_to_keys, key, [])
        end)

      new_queue = rest ++ transitive
      new_affected = affected ++ dependent_keys

      do_bfs_affected(state, new_queue, visited, new_affected)
    end
  end

  defp pattern_to_regex(pattern) do
    escaped =
      pattern
      |> String.replace("*", "<<<WILDCARD>>>")
      |> Regex.escape()
      |> String.replace("<<<WILDCARD>>>", ".*")

    Regex.compile!("^#{escaped}$")
  end

  defp notify_cache_delete(cache, key) do
    # Send delete message to cache
    # The cache module should handle :delete_from_invalidator
    if is_pid(cache) do
      send(cache, {:delete_from_invalidator, key})
    else
      # Cache is a registered name
      case Process.whereis(cache) do
        nil -> :ok
        pid -> send(pid, {:delete_from_invalidator, key})
      end
    end
  end
end
