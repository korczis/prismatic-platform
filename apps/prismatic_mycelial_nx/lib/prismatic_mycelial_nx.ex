defmodule PrismaticMycelialNx do
  @moduledoc """
  Prismatic Mycelial NX - Next-Generation Mycelial Network with NX-Inspired Patterns.

  This module provides the main API facade for the Mycelial NX system, integrating:
  - **Dependency Graph System**: DAG-based computation ordering with affected analysis
  - **Computational Caching**: Content-based hashing with TTL management
  - **Distributed Intelligence**: Self-organizing process topologies
  - **Flow/Broadway Integration**: Seamless data pipeline integration

  ## Architecture

  ```
  +================================================================================+
  |                           PRISMATIC MYCELIAL NX                                 |
  |================================================================================|
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  GRAPH ENGINE     |    |   CACHE SYSTEM      |    |  AFFECTED ANALYSIS   |   |
  |  |  - DAG Operations |    |   - Content Hash    |    |  - Change Detection  |   |
  |  |  - Topo Sort      |    |   - TTL/LRU         |    |  - Propagation       |   |
  |  |  - Cycle Detect   |    |   - Backends        |    |  - Invalidation      |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  FLOW INTEGRATION |    |  BROADWAY PIPELINE  |    |  ORCHESTRATION       |   |
  |  |  - Cached Map     |    |  - Graph Producer   |    |  - Scheduler         |   |
  |  |  - Affected Filter|    |  - Domain Batchers  |    |  - Executor          |   |
  |  |  - Incremental    |    |  - Processors       |    |  - Coordinator       |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Quick Start

  ### Graph Operations

      # Create a dependency graph
      {:ok, dag} = PrismaticMycelialNx.create_dag()

      # Add nodes with dependencies
      {:ok, dag} = PrismaticMycelialNx.add_node(dag, "task-1", deps: [])
      {:ok, dag} = PrismaticMycelialNx.add_node(dag, "task-2", deps: ["task-1"])
      {:ok, dag} = PrismaticMycelialNx.add_node(dag, "task-3", deps: ["task-1", "task-2"])

      # Get execution order
      {:ok, order} = PrismaticMycelialNx.topological_sort(dag)
      # => ["task-1", "task-2", "task-3"]

      # Affected analysis
      {:ok, affected} = PrismaticMycelialNx.affected_by(dag, ["task-1"])
      # => ["task-2", "task-3"]

  ### Cached Computation

      # Define cacheable computation
      {:ok, result} = PrismaticMycelialNx.cached_compute(
        fn -> expensive_computation() end,
        key: "computation-1",
        ttl: :timer.minutes(30)
      )

      # Invalidate cache
      :ok = PrismaticMycelialNx.invalidate("computation-1")

  ### Flow Integration

      events
      |> Flow.from_enumerable(stages: 4)
      |> PrismaticMycelialNx.map_cached(&transform/1, cache: :my_cache)
      |> PrismaticMycelialNx.filter_affected(change_set: changes)
      |> Enum.to_list()

  ### Broadway Pipeline

      defmodule MyPipeline do
        use PrismaticMycelialNx.Broadway.Pipeline,
          graph: MyGraph,
          cache: :pipeline_cache,
          domains: [:osint, :nabla]

        @impl true
        def handle_message(_processor, message, context) do
          # Process with caching and graph awareness
          message
        end
      end

  ## Configuration

      config :prismatic_mycelial_nx,
        cache: [
          backend: PrismaticMycelialNx.Cache.Backend.ETS,
          default_ttl: :timer.minutes(30),
          max_size: 100_000
        ],
        graph: [
          cycle_detection: :on_insert
        ],
        flow: [
          default_stages: System.schedulers_online()
        ]

  ## Performance Characteristics

  | Operation | Complexity | Typical Time (n=1000) |
  |-----------|------------|----------------------|
  | Graph insert | O(1) | ~10us |
  | Topological sort | O(V + E) | ~1ms |
  | Affected analysis | O(V + E) | ~1ms |
  | Cache get | O(1) | ~1us |
  | Cache put | O(1) | ~5us |
  | Flow map_cached | O(n) | ~50ms |

  ## See Also

  - `PrismaticMycelialNx.Graph.DAG` - Directed Acyclic Graph operations
  - `PrismaticMycelialNx.Cache.Store` - Cache storage operations
  - `PrismaticMycelialNx.Flow.Stage` - Flow integration
  - `PrismaticMycelialNx.Broadway.Pipeline` - Broadway integration
  - `PrismaticMycelialNx.Affected.Detector` - Change detection
  """

  alias PrismaticMycelialNx.Affected.Detector
  alias PrismaticMycelialNx.Cache.Store, as: CacheStore
  alias PrismaticMycelialNx.Graph.DAG

  # ============================================================================
  # Types
  # ============================================================================

  @typedoc "Node identifier in the graph"
  @type node_id :: String.t() | atom()

  @typedoc "Edge in the graph"
  @type edge :: {node_id(), node_id()}

  @typedoc "Cache key"
  @type cache_key :: binary() | term()

  @typedoc "Time-to-live in milliseconds"
  @type ttl :: non_neg_integer() | :infinity

  @typedoc "Standard result tuple"
  @type result(t) :: {:ok, t} | {:error, term()}

  @typedoc "Graph structure"
  @type dag :: DAG.t()

  # ============================================================================
  # Graph Operations
  # ============================================================================

  @doc """
  Creates a new empty directed acyclic graph.

  ## Options

  - `:name` - Optional name for the graph
  - `:metadata` - Optional metadata map

  ## Returns

  - `{:ok, dag}` - Empty DAG structure

  ## Examples

      iex> {:ok, dag} = PrismaticMycelialNx.create_dag()
      iex> PrismaticMycelialNx.node_count(dag)
      0

      iex> {:ok, dag} = PrismaticMycelialNx.create_dag(name: "my_graph")
      iex> dag.name
      "my_graph"
  """
  @spec create_dag(keyword()) :: result(dag())
  def create_dag(opts \\ []) do
    {:ok, DAG.new(opts)}
  end

  @doc """
  Adds a node to the graph with optional dependencies.

  ## Parameters

  - `dag` - The DAG to modify
  - `node_id` - Unique identifier for the node
  - `opts` - Options:
    - `:deps` - List of dependency node IDs (default: [])
    - `:metadata` - Node metadata map (default: %{})
    - `:compute_fn` - Optional computation function

  ## Returns

  - `{:ok, updated_dag}` - DAG with node added
  - `{:error, :cycle_detected}` - If adding node would create cycle
  - `{:error, :missing_dependency}` - If dependency doesn't exist

  ## Examples

      iex> {:ok, dag} = PrismaticMycelialNx.create_dag()
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "root")
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "child", deps: ["root"])
      iex> PrismaticMycelialNx.node_count(dag)
      2
  """
  @spec add_node(dag(), node_id(), keyword()) :: result(dag())
  def add_node(dag, node_id, opts \\ []) do
    DAG.add_node(dag, node_id, opts)
  end

  @doc """
  Adds multiple nodes to the graph in a single operation.

  ## Parameters

  - `dag` - The DAG to modify
  - `nodes` - List of `{node_id, opts}` tuples

  ## Returns

  - `{:ok, updated_dag}` - DAG with all nodes added
  - `{:error, reason}` - If any node fails to add

  ## Examples

      iex> {:ok, dag} = PrismaticMycelialNx.create_dag()
      iex> nodes = [
      ...>   {"a", []},
      ...>   {"b", [deps: ["a"]]},
      ...>   {"c", [deps: ["a", "b"]]}
      ...> ]
      iex> {:ok, dag} = PrismaticMycelialNx.add_nodes(dag, nodes)
      iex> PrismaticMycelialNx.node_count(dag)
      3
  """
  @spec add_nodes(dag(), [{node_id(), keyword()}]) :: result(dag())
  def add_nodes(dag, nodes) do
    Enum.reduce_while(nodes, {:ok, dag}, fn {node_id, opts}, {:ok, acc_dag} ->
      case add_node(acc_dag, node_id, opts) do
        {:ok, new_dag} -> {:cont, {:ok, new_dag}}
        error -> {:halt, error}
      end
    end)
  end

  @doc """
  Returns the topological ordering of nodes in the graph.

  Uses Kahn's algorithm for O(V + E) complexity.

  ## Parameters

  - `dag` - The DAG to sort

  ## Returns

  - `{:ok, [node_id]}` - Nodes in topological order
  - `{:error, :has_cycle}` - If graph contains cycles

  ## Examples

      iex> {:ok, dag} = PrismaticMycelialNx.create_dag()
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "a")
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "b", deps: ["a"])
      iex> {:ok, order} = PrismaticMycelialNx.topological_sort(dag)
      iex> order
      ["a", "b"]
  """
  @spec topological_sort(dag()) :: result([node_id()])
  def topological_sort(dag) do
    DAG.topological_sort(dag)
  end

  @doc """
  Returns all nodes affected by changes to the specified nodes.

  Performs reverse traversal from changed nodes to find all
  downstream dependents.

  ## Parameters

  - `dag` - The DAG to analyze
  - `changed_nodes` - List of node IDs that have changed

  ## Returns

  - `{:ok, [node_id]}` - All affected node IDs (excluding input nodes)

  ## Examples

      iex> {:ok, dag} = PrismaticMycelialNx.create_dag()
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "a")
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "b", deps: ["a"])
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "c", deps: ["b"])
      iex> {:ok, affected} = PrismaticMycelialNx.affected_by(dag, ["a"])
      iex> affected
      ["b", "c"]
  """
  @spec affected_by(dag(), [node_id()]) :: result(MapSet.t())
  def affected_by(dag, changed_nodes) do
    affected = Detector.detect(dag, changed_nodes)
    {:ok, affected}
  end

  @doc """
  Returns the number of nodes in the graph.

  ## Examples

      iex> {:ok, dag} = PrismaticMycelialNx.create_dag()
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "a")
      iex> PrismaticMycelialNx.node_count(dag)
      1
  """
  @spec node_count(dag()) :: non_neg_integer()
  def node_count(dag), do: DAG.node_count(dag)

  @doc """
  Returns the number of edges in the graph.

  ## Examples

      iex> {:ok, dag} = PrismaticMycelialNx.create_dag()
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "a")
      iex> {:ok, dag} = PrismaticMycelialNx.add_node(dag, "b", deps: ["a"])
      iex> PrismaticMycelialNx.edge_count(dag)
      1
  """
  @spec edge_count(dag()) :: non_neg_integer()
  def edge_count(dag), do: DAG.edge_count(dag)

  # ============================================================================
  # Cache Operations
  # ============================================================================

  @doc """
  Executes computation with caching.

  If the result is cached, returns immediately. Otherwise,
  executes the function and caches the result.

  ## Parameters

  - `fun` - Zero-arity function to execute
  - `opts` - Options:
    - `:key` - Cache key (required)
    - `:ttl` - Time-to-live in milliseconds (default: 30 minutes)
    - `:cache` - Cache name (default: :default)
    - `:force` - Force recomputation (default: false)

  ## Returns

  - `{:ok, result}` - Computation result (cached or fresh)
  - `{:error, reason}` - On computation failure

  ## Examples

      iex> fun = fn -> expensive_computation() end
      iex> {:ok, result} = PrismaticMycelialNx.cached_compute(fun, key: "my-key")
      iex> {:ok, ^result} = PrismaticMycelialNx.cached_compute(fun, key: "my-key")  # From cache
  """
  @spec cached_compute((() -> term()), keyword()) :: result(term())
  def cached_compute(fun, opts) do
    key = Keyword.fetch!(opts, :key)
    ttl = Keyword.get(opts, :ttl, :timer.minutes(30))
    cache = Keyword.get(opts, :cache, :default)
    force = Keyword.get(opts, :force, false)

    if force do
      execute_and_cache(fun, cache, key, ttl)
    else
      case CacheStore.get(cache, key) do
        {:ok, cached} ->
          {:ok, cached}

        {:error, :not_found} ->
          execute_and_cache(fun, cache, key, ttl)
      end
    end
  end

  defp execute_and_cache(fun, cache, key, ttl) do
    try do
      result = fun.()
      CacheStore.put(cache, key, result, ttl: ttl)
      {:ok, result}
    rescue
      e -> {:error, {:computation_failed, Exception.message(e)}}
    end
  end

  @doc """
  Retrieves a value from the cache.

  ## Parameters

  - `key` - Cache key
  - `opts` - Options:
    - `:cache` - Cache name (default: :default)

  ## Returns

  - `{:ok, value}` - Cached value
  - `{:error, :not_found}` - Key not in cache

  ## Examples

      iex> PrismaticMycelialNx.cache_put("key", "value")
      :ok
      iex> PrismaticMycelialNx.cache_get("key")
      {:ok, "value"}
  """
  @spec cache_get(cache_key(), keyword()) :: result(term())
  def cache_get(key, opts \\ []) do
    cache = Keyword.get(opts, :cache, :default)
    CacheStore.get(cache, key)
  end

  @doc """
  Stores a value in the cache.

  ## Parameters

  - `key` - Cache key
  - `value` - Value to store
  - `opts` - Options:
    - `:cache` - Cache name (default: :default)
    - `:ttl` - Time-to-live in milliseconds (default: :infinity)

  ## Returns

  - `:ok` - Successfully stored

  ## Examples

      iex> PrismaticMycelialNx.cache_put("key", "value", ttl: 60_000)
      :ok
  """
  @spec cache_put(cache_key(), term(), keyword()) :: :ok
  def cache_put(key, value, opts \\ []) do
    cache = Keyword.get(opts, :cache, :default)
    ttl = Keyword.get(opts, :ttl, :infinity)
    CacheStore.put(cache, key, value, ttl: ttl)
  end

  @doc """
  Invalidates a cache entry.

  ## Parameters

  - `key` - Cache key to invalidate
  - `opts` - Options:
    - `:cache` - Cache name (default: :default)

  ## Returns

  - `:ok` - Successfully invalidated (or key didn't exist)

  ## Examples

      iex> PrismaticMycelialNx.cache_put("key", "value")
      :ok
      iex> PrismaticMycelialNx.invalidate("key")
      :ok
      iex> PrismaticMycelialNx.cache_get("key")
      {:error, :not_found}
  """
  @spec invalidate(cache_key(), keyword()) :: :ok
  def invalidate(key, opts \\ []) do
    cache = Keyword.get(opts, :cache, :default)
    CacheStore.delete(cache, key)
  end

  # ============================================================================
  # Flow Integration
  # ============================================================================

  @doc """
  Maps over a Flow with caching.

  Results are cached based on input hashing. Subsequent calls
  with identical inputs return cached results.

  ## Parameters

  - `flow` - Flow to process
  - `mapper` - Mapping function
  - `opts` - Options:
    - `:cache` - Cache name (default: :default)
    - `:ttl` - Cache TTL (default: 30 minutes)

  ## Returns

  Modified Flow with cached mapping.

  ## Examples

      events
      |> Flow.from_enumerable()
      |> PrismaticMycelialNx.map_cached(&expensive_transform/1)
      |> Enum.to_list()
  """
  @spec map_cached(Flow.t(), (term() -> term()), keyword()) :: Flow.t()
  def map_cached(flow, mapper, opts \\ []) do
    PrismaticMycelialNx.Flow.Stage.map_with_cache(flow, mapper, opts)
  end

  @doc """
  Filters a Flow based on affected analysis.

  Only passes items that are affected by the specified change set.

  ## Parameters

  - `flow` - Flow to filter
  - `opts` - Options:
    - `:change_set` - Set of changed node IDs (required)
    - `:dag` - Graph for affected analysis (required)

  ## Returns

  Modified Flow with affected filtering.

  ## Examples

      events
      |> Flow.from_enumerable()
      |> PrismaticMycelialNx.filter_affected(change_set: changes, dag: graph)
      |> Enum.to_list()
  """
  @spec filter_affected(Flow.t(), keyword()) :: Flow.t()
  def filter_affected(flow, opts) do
    PrismaticMycelialNx.Flow.Stage.filter_affected(flow, opts)
  end

  # ============================================================================
  # Evolution & Fusion Operations
  # ============================================================================

  @doc """
  Executes a full evolution-mycelial fusion cycle.

  Integrates dependency graph analysis, evolution strategy execution,
  pattern extraction, and emergence detection into a single operation.

  ## Options

  - `:strategies` - Evolution strategies to apply (default: all)
  - `:max_changes` - Maximum changes per cycle (default: 50)
  - `:dry_run` - Analyze without applying (default: false)
  - `:intelligence_level` - 1-10 depth of analysis (default: 5)

  ## Returns

  - `{:ok, fusion_result}` - Fusion cycle completed
  - `{:error, reason}` - Fusion cycle failed

  ## Examples

      {:ok, result} = PrismaticMycelialNx.execute_fusion_cycle(dry_run: true)
      result.intelligence_gain
  """
  @spec execute_fusion_cycle(keyword()) :: {:ok, map()} | {:error, term()}
  def execute_fusion_cycle(opts \\ []) do
    PrismaticMycelialNx.Evolution.Bridge.execute_fusion_cycle(opts)
  end

  @doc """
  Returns the current status of the evolution-mycelial bridge.

  ## Returns

  Map containing bridge version, orchestrator status, and capabilities.

  ## Examples

      status = PrismaticMycelialNx.evolution_status()
      status.bridge_version
  """
  @spec evolution_status() :: map()
  def evolution_status do
    PrismaticMycelialNx.Evolution.Bridge.status()
  end

  @doc """
  Extracts propagatable patterns from evolution results.

  Converts evolution changes into patterns that can be applied across domains.

  ## Parameters

  - `evolution_result` - Result map from an evolution cycle

  ## Returns

  - `{:ok, [pattern]}` - List of extracted patterns

  ## Examples

      {:ok, patterns} = PrismaticMycelialNx.extract_evolution_patterns(result)
  """
  @spec extract_evolution_patterns(map()) :: {:ok, list()}
  def extract_evolution_patterns(evolution_result) do
    PrismaticMycelialNx.Evolution.Bridge.extract_patterns(evolution_result)
  end

  # ============================================================================
  # Info and Status
  # ============================================================================

  @doc """
  Returns system information and status.

  ## Returns

  Map containing:
  - `:version` - Library version
  - `:cache_stats` - Cache statistics
  - `:schedulers` - Number of schedulers

  ## Examples

      iex> info = PrismaticMycelialNx.info()
      iex> info.version
      "0.1.0"
  """
  @spec info() :: map()
  def info do
    %{
      version: "0.1.0",
      schedulers: System.schedulers_online(),
      cache_backend: Application.get_env(:prismatic_mycelial_nx, :cache)[:backend],
      started_at: Application.get_env(:prismatic_mycelial_nx, :started_at),
      evolution: evolution_status()
    }
  end
end
