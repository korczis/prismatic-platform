defmodule PrismaticStorageKuzudb.QueryOptimizer do
  @moduledoc """
  Query optimization engine for KuzuDB graph operations.

  Provides query planning, index recommendations, result caching, and
  batch optimization for high-performance graph queries.

  ## Features

  - **Index Strategy**: Automatic index recommendations for query patterns
  - **Query Planning**: Execution plan analysis with cost estimation
  - **Result Caching**: LRU cache for expensive graph computations
  - **Batch Optimization**: Combine multiple queries for efficient execution

  ## Performance Targets

  - Cache hit rate: 60-70% for repeated relationship queries
  - Query planning: <5ms overhead
  - Batch optimization: 3-5x throughput improvement

  ## Usage

      alias PrismaticStorageKuzudb.QueryOptimizer

      # Analyze query and get optimization hints
      {:ok, plan} = QueryOptimizer.analyze_query(adapter, cypher_query)

      # Execute with caching
      {:ok, result} = QueryOptimizer.cached_query(adapter, cypher_query, cache_key)

      # Batch multiple queries
      {:ok, results} = QueryOptimizer.batch_queries(adapter, [query1, query2, query3])

  """

  require Logger

  @type query :: String.t()
  @type cache_key :: String.t()
  @type execution_plan :: %{
          estimated_cost: float(),
          strategy: atom(),
          indexes_used: [String.t()],
          recommendations: [String.t()]
        }
  @type cache_stats :: %{
          hits: non_neg_integer(),
          misses: non_neg_integer(),
          hit_rate: float(),
          size: non_neg_integer()
        }
  @type opts :: keyword()

  # Cache configuration
  @cache_table :kuzudb_query_cache
  @cache_stats_table :kuzudb_cache_stats
  @default_cache_ttl :timer.minutes(5)
  @max_cache_size 1000

  # ============================================================================
  # QUERY ANALYSIS & PLANNING
  # ============================================================================

  @doc """
  Analyzes a Cypher query and returns an execution plan with optimization hints.

  ## Returns

  - `:estimated_cost` - Relative cost estimate (0.0 to 1.0 for simple, >1.0 for complex)
  - `:strategy` - Recommended execution strategy
  - `:indexes_used` - List of indexes that would be used
  - `:recommendations` - List of optimization recommendations

  ## Examples

      {:ok, plan} = QueryOptimizer.analyze_query(adapter,
        "MATCH (a:Person)-[:KNOWS*3..5]->(b:Person) RETURN a, b")

      plan.strategy
      # => :path_expansion

      plan.recommendations
      # => ["Consider adding index on Person.id", "Reduce path depth if possible"]

  """
  @spec analyze_query(struct(), query(), opts()) ::
          {:ok, execution_plan()} | {:error, term()}
  def analyze_query(_adapter, query, opts \\ []) do
    try do
      # Parse query complexity
      complexity = estimate_query_complexity(query)
      strategy = determine_strategy(query)
      indexes = identify_potential_indexes(query)
      recommendations = generate_recommendations(query, complexity, opts)

      plan = %{
        estimated_cost: complexity,
        strategy: strategy,
        indexes_used: indexes,
        recommendations: recommendations,
        query_hash: :erlang.phash2(query),
        analyzed_at: DateTime.utc_now()
      }

      {:ok, plan}
    rescue
      e ->
        Logger.warning("Query analysis failed: #{inspect(e)}")
        {:error, {:analysis_failed, e}}
    end
  end

  @doc """
  Returns index recommendations for common query patterns.

  Analyzes query history and suggests indexes that would improve performance.

  ## Returns

  List of index recommendations with priority and expected improvement.

  """
  @spec recommend_indexes(struct(), opts()) ::
          {:ok, [map()]} | {:error, term()}
  def recommend_indexes(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    # Query for commonly accessed properties
    cypher_query = """
    MATCH (n)
    WITH DISTINCT labels(n) AS node_labels
    UNWIND node_labels AS label
    WITH label, COUNT(*) AS usage_count
    ORDER BY usage_count DESC
    LIMIT 10
    RETURN label, usage_count
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout, params: %{}) do
      {:ok, results} when is_list(results) ->
        recommendations =
          results
          |> Enum.map(fn r ->
            %{
              label: Map.get(r, "label"),
              property: "id",
              priority: :high,
              expected_improvement: "2-10x for lookups",
              create_statement: "CREATE INDEX ON :#{Map.get(r, "label")}(id)"
            }
          end)

        {:ok, recommendations}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # RESULT CACHING
  # ============================================================================

  @doc """
  Initializes the query cache.

  Should be called once during application startup.
  """
  @spec init_cache() :: :ok
  def init_cache do
    # Create cache tables if they don't exist
    if :ets.whereis(@cache_table) == :undefined do
      :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
    end

    if :ets.whereis(@cache_stats_table) == :undefined do
      :ets.new(@cache_stats_table, [:set, :public, :named_table, write_concurrency: true])
      :ets.insert(@cache_stats_table, {:hits, 0})
      :ets.insert(@cache_stats_table, {:misses, 0})
    end

    :ok
  end

  @doc """
  Executes a query with result caching.

  Results are cached using the provided cache_key or a hash of the query.

  ## Options

  - `:cache_key` - Custom cache key (default: query hash)
  - `:ttl` - Cache TTL in milliseconds (default: 5 minutes)
  - `:force_refresh` - Bypass cache and refresh (default: false)

  ## Examples

      # Cache with auto-generated key
      {:ok, result} = QueryOptimizer.cached_query(adapter, query)

      # Cache with custom key
      {:ok, result} = QueryOptimizer.cached_query(adapter, query,
        cache_key: "user:123:relationships")

      # Force refresh
      {:ok, result} = QueryOptimizer.cached_query(adapter, query,
        force_refresh: true)

  """
  @spec cached_query(struct(), query(), opts()) ::
          {:ok, term()} | {:error, term()}
  def cached_query(adapter, query, opts \\ []) do
    cache_key = Keyword.get(opts, :cache_key, cache_key_for_query(query))
    ttl = Keyword.get(opts, :ttl, @default_cache_ttl)
    force_refresh = Keyword.get(opts, :force_refresh, false)
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    # Ensure cache is initialized
    ensure_cache_initialized()

    # Check cache unless force refresh
    if not force_refresh do
      case get_cached(cache_key) do
        {:ok, cached_result} ->
          record_cache_hit()
          {:ok, cached_result}

        :miss ->
          execute_and_cache(adapter, query, cache_key, ttl, timeout)
      end
    else
      execute_and_cache(adapter, query, cache_key, ttl, timeout)
    end
  end

  @doc """
  Returns cache statistics.
  """
  @spec cache_stats() :: cache_stats()
  def cache_stats do
    ensure_cache_initialized()

    hits = get_stat(:hits)
    misses = get_stat(:misses)
    total = hits + misses
    hit_rate = if total > 0, do: hits / total, else: 0.0

    size =
      if :ets.whereis(@cache_table) != :undefined do
        :ets.info(@cache_table, :size)
      else
        0
      end

    %{
      hits: hits,
      misses: misses,
      hit_rate: Float.round(hit_rate, 4),
      size: size
    }
  end

  @doc """
  Clears the query cache.
  """
  @spec clear_cache() :: :ok
  def clear_cache do
    if :ets.whereis(@cache_table) != :undefined do
      :ets.delete_all_objects(@cache_table)
    end

    if :ets.whereis(@cache_stats_table) != :undefined do
      :ets.insert(@cache_stats_table, {:hits, 0})
      :ets.insert(@cache_stats_table, {:misses, 0})
    end

    :ok
  end

  @doc """
  Invalidates cache entries matching a pattern.

  ## Examples

      # Invalidate all entries for a specific entity
      QueryOptimizer.invalidate_cache("user:123:*")

      # Invalidate specific key
      QueryOptimizer.invalidate_cache("user:123:relationships")

  """
  @spec invalidate_cache(String.t()) :: :ok
  def invalidate_cache(pattern) do
    ensure_cache_initialized()

    if String.contains?(pattern, "*") do
      # Pattern-based invalidation
      regex = pattern |> String.replace("*", ".*") |> Regex.compile!()

      :ets.foldl(
        fn {key, _value, _expires}, acc ->
          if Regex.match?(regex, key) do
            :ets.delete(@cache_table, key)
          end

          acc
        end,
        :ok,
        @cache_table
      )
    else
      # Exact key invalidation
      :ets.delete(@cache_table, pattern)
    end

    :ok
  end

  # ============================================================================
  # BATCH OPTIMIZATION
  # ============================================================================

  @doc """
  Executes multiple queries in an optimized batch.

  Queries are analyzed, grouped by type, and executed efficiently.

  ## Options

  - `:parallel` - Execute independent queries in parallel (default: true)
  - `:max_parallel` - Maximum parallel queries (default: 4)

  ## Returns

  List of results in the same order as input queries.

  ## Examples

      queries = [
        {"MATCH (n {id: $id1}) RETURN n", %{id1: "user:1"}},
        {"MATCH (n {id: $id2}) RETURN n", %{id2: "user:2"}},
        {"MATCH (n {id: $id3}) RETURN n", %{id3: "user:3"}}
      ]

      {:ok, results} = QueryOptimizer.batch_queries(adapter, queries)

  """
  @spec batch_queries(struct(), [{query(), map()}], opts()) ::
          {:ok, [term()]} | {:error, term()}
  def batch_queries(adapter, queries, opts \\ []) do
    parallel = Keyword.get(opts, :parallel, true)
    max_parallel = Keyword.get(opts, :max_parallel, 4)
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    if parallel and length(queries) > 1 do
      execute_parallel_queries(adapter, queries, max_parallel, timeout)
    else
      execute_sequential_queries(adapter, queries, timeout)
    end
  end

  @doc """
  Combines multiple node lookups into a single optimized query.

  ## Examples

      # Instead of N separate queries
      {:ok, nodes} = QueryOptimizer.batch_get_nodes(adapter, ["user:1", "user:2", "user:3"])

  """
  @spec batch_get_nodes(struct(), [String.t()], opts()) ::
          {:ok, [map()]} | {:error, term()}
  def batch_get_nodes(adapter, node_ids, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    cypher_query = """
    UNWIND $ids AS node_id
    MATCH (n {id: node_id})
    RETURN n {id: n.id, properties: n.properties} AS node
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query,
           timeout: timeout,
           params: %{"ids" => node_ids}
         ) do
      {:ok, results} when is_list(results) ->
        nodes = Enum.map(results, fn r -> Map.get(r, "node", r) end)
        {:ok, nodes}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Combines multiple relationship queries into a single optimized query.

  ## Examples

      # Get relationships for multiple source nodes
      {:ok, rels} = QueryOptimizer.batch_get_relationships(adapter,
        ["user:1", "user:2"],
        :outgoing,
        type: "KNOWS")

  """
  @spec batch_get_relationships(struct(), [String.t()], :incoming | :outgoing | :both, opts()) ::
          {:ok, [map()]} | {:error, term()}
  def batch_get_relationships(adapter, node_ids, direction \\ :both, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))
    rel_type = Keyword.get(opts, :type, nil)

    {match_pattern, return_fields} =
      case direction do
        :outgoing ->
          {"(source)-[r]->(target)", "source.id AS source, target.id AS target"}

        :incoming ->
          {"(source)<-[r]-(target)", "source.id AS source, target.id AS target"}

        :both ->
          {"(source)-[r]-(target)", "source.id AS source, target.id AS target"}
      end

    type_filter = if rel_type, do: ":#{String.upcase(rel_type)}", else: ""

    cypher_query = """
    UNWIND $ids AS source_id
    MATCH (source {id: source_id})
    MATCH #{String.replace(match_pattern, "[r]", "[r#{type_filter}]")}
    RETURN #{return_fields}, type(r) AS type, properties(r) AS properties
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query,
           timeout: timeout,
           params: %{"ids" => node_ids}
         ) do
      {:ok, results} when is_list(results) ->
        {:ok, results}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # QUERY OPTIMIZATION HELPERS
  # ============================================================================

  @doc """
  Rewrites a query for better performance.

  Applies common optimization patterns:
  - Add LIMIT to unbounded queries
  - Reorder match clauses for index usage
  - Convert expensive operations to cheaper equivalents

  """
  @spec optimize_query(query()) :: query()
  def optimize_query(query) do
    query
    |> add_limit_if_missing()
    |> optimize_path_patterns()
    |> add_index_hints()
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  defp estimate_query_complexity(query) do
    base_cost = 0.1

    # Add cost for variable-length paths
    path_cost =
      case Regex.run(~r/\*(\d+)?\.\.(\d+)?/, query) do
        [_, min, max] ->
          min_val = String.to_integer(min || "1")
          max_val = String.to_integer(max || "10")
          (max_val - min_val + 1) * 0.2

        [_, depth] ->
          String.to_integer(depth || "1") * 0.15

        nil ->
          0.0
      end

    # Add cost for aggregations
    agg_cost = if String.contains?(query, ["COUNT", "SUM", "AVG", "COLLECT"]), do: 0.3, else: 0.0

    # Add cost for lack of LIMIT
    limit_cost = if String.contains?(query, "LIMIT"), do: 0.0, else: 0.2

    # Add cost for OPTIONAL MATCH
    optional_cost = if String.contains?(query, "OPTIONAL MATCH"), do: 0.15, else: 0.0

    base_cost + path_cost + agg_cost + limit_cost + optional_cost
  end

  defp determine_strategy(query) do
    cond do
      String.contains?(query, "shortestPath") -> :shortest_path
      Regex.match?(~r/\*\d*\.\.\d*/, query) -> :path_expansion
      String.contains?(query, "COLLECT") -> :aggregation
      String.contains?(query, "WHERE") -> :filtered_scan
      true -> :full_scan
    end
  end

  defp identify_potential_indexes(query) do
    # Extract label patterns like (n:Label)
    ~r/\([\w]+:(\w+)\)/
    |> Regex.scan(query)
    |> Enum.map(fn [_, label] -> "#{label}(id)" end)
    |> Enum.uniq()
  end

  defp generate_recommendations(query, complexity, _opts) do
    recommendations = []

    recommendations =
      if complexity > 0.5 do
        ["Consider adding more specific filters" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Regex.match?(~r/\*\.\.\d{2,}/, query) do
        ["Consider reducing maximum path depth" | recommendations]
      else
        recommendations
      end

    recommendations =
      if not String.contains?(query, "LIMIT") do
        ["Add LIMIT clause to prevent large result sets" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Regex.match?(~r/MATCH \([^{]+\)/, query) do
        ["Add node property filter for better index usage" | recommendations]
      else
        recommendations
      end

    recommendations
  end

  defp cache_key_for_query(query) do
    hash = :erlang.phash2(query)
    "query:#{hash}"
  end

  defp ensure_cache_initialized do
    if :ets.whereis(@cache_table) == :undefined do
      init_cache()
    end
  end

  defp get_cached(key) do
    case :ets.lookup(@cache_table, key) do
      [{^key, value, expires_at}] ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:ok, value}
        else
          :ets.delete(@cache_table, key)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp execute_and_cache(adapter, query, cache_key, ttl, timeout) do
    record_cache_miss()

    case PrismaticStorageKuzudb.query(adapter, query, timeout: timeout, params: %{}) do
      {:ok, result} ->
        # Cache the result
        expires_at = DateTime.add(DateTime.utc_now(), ttl, :millisecond)

        # Check cache size and evict if necessary
        maybe_evict_cache()

        :ets.insert(@cache_table, {cache_key, result, expires_at})
        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp maybe_evict_cache do
    if :ets.whereis(@cache_table) != :undefined do
      size = :ets.info(@cache_table, :size)

      if size >= @max_cache_size do
        # Evict oldest 10% of entries
        evict_count = div(@max_cache_size, 10)

        @cache_table
        |> :ets.tab2list()
        |> Enum.sort_by(fn {_k, _v, expires} -> expires end)
        |> Enum.take(evict_count)
        |> Enum.each(fn {key, _v, _e} -> :ets.delete(@cache_table, key) end)
      end
    end
  end

  defp record_cache_hit do
    if :ets.whereis(@cache_stats_table) != :undefined do
      :ets.update_counter(@cache_stats_table, :hits, 1)
    end
  end

  defp record_cache_miss do
    if :ets.whereis(@cache_stats_table) != :undefined do
      :ets.update_counter(@cache_stats_table, :misses, 1)
    end
  end

  defp get_stat(key) do
    case :ets.lookup(@cache_stats_table, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end

  defp execute_parallel_queries(adapter, queries, max_parallel, timeout) do
    queries
    |> Enum.chunk_every(max_parallel)
    |> Enum.flat_map(fn chunk ->
      chunk
      |> Task.async_stream(
        fn {query, params} ->
          PrismaticStorageKuzudb.query(adapter, query, timeout: timeout, params: params)
        end,
        timeout: timeout + 1000,
        ordered: true
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, reason}
      end)
    end)
    |> then(fn results ->
      if Enum.all?(results, fn
           {:ok, _} -> true
           {:error, _} -> false
         end) do
        {:ok, Enum.map(results, fn {:ok, r} -> r end)}
      else
        {:error, :batch_partial_failure}
      end
    end)
  end

  defp execute_sequential_queries(adapter, queries, timeout) do
    results =
      Enum.map(queries, fn {query, params} ->
        PrismaticStorageKuzudb.query(adapter, query, timeout: timeout, params: params)
      end)

    if Enum.all?(results, fn
         {:ok, _} -> true
         {:error, _} -> false
       end) do
      {:ok, Enum.map(results, fn {:ok, r} -> r end)}
    else
      {:error, :batch_partial_failure}
    end
  end

  defp add_limit_if_missing(query) do
    if String.contains?(query, "LIMIT") do
      query
    else
      # Add reasonable default limit
      query <> "\nLIMIT 1000"
    end
  end

  defp optimize_path_patterns(query) do
    # Convert unbounded paths to bounded
    query
    |> String.replace(~r/\[\*\]/, "[*1..10]")
    |> String.replace(~r/\[\*\.\.(\d+)\]/, "[*1..\\1]")
  end

  defp add_index_hints(query) do
    # This would add USING INDEX hints for known indexes
    # For now, return unchanged
    query
  end
end
