defmodule PrismaticBlackboard.Query.Language do
  @moduledoc """
  Advanced Query Language for Blackboard System.

  Provides sophisticated querying capabilities inspired by MongoDB and Elasticsearch,
  optimized for the Blackboard's biological memory architecture.

  Features:
  - Fluent builder API for complex queries
  - Support for logical operators (and, or, not)
  - Range queries, pattern matching, and full-text search
  - Memory-tier specific queries (hot, warm, cold)
  - Temporal queries with relative time expressions
  - Aggregation and grouping operations
  - Query optimization and caching
  - Performance analytics and query planning

  ## Usage Examples

      # Simple field queries
      query = Builder.new()
      |> Builder.where(:type, "task_completion")
      |> Builder.where(:status, "success")

      # Complex logical queries
      query = Builder.new()
      |> Builder.where(:type, "investigation")
      |> Builder.and_where(
        Builder.or([
          Builder.condition(:priority, :gte, "high"),
          Builder.condition(:urgent, true)
        ])
      )

      # Memory-tier queries
      query = Builder.new()
      |> Builder.memory_tier(:hot)
      |> Builder.within_hours(24)

      # Full-text search with scoring
      query = Builder.new()
      |> Builder.search("entity analysis", boost: 2.0)
      |> Builder.min_score(0.5)

      # Execute query
      {:ok, results} = Language.execute(blackboard_pid, query)
  """

  alias PrismaticBlackboard.Query.{Builder, Optimizer, Executor}
  alias PrismaticBlackboard.Telemetry

  require Logger

  @type query_result :: %{
          frames: [map()],
          total_count: non_neg_integer(),
          execution_time_ms: non_neg_integer(),
          memory_tiers_queried: [atom()],
          query_stats: map(),
          aggregations: map()
        }

  @type query_options :: [
          timeout: pos_integer(),
          max_results: pos_integer(),
          include_stats: boolean(),
          cache_ttl: pos_integer()
        ]

  @doc """
  Execute a query against the Blackboard system.

  ## Parameters
  - `blackboard_pid` - PID of the Blackboard GenServer
  - `query` - Builder instance or compiled query
  - `opts` - Query execution options

  ## Returns
  - `{:ok, query_result}` - Successful execution with results
  - `{:error, reason}` - Query execution failed

  ## Examples

      query = Builder.new()
      |> Builder.where(:type, "task")
      |> Builder.within_days(7)

      {:ok, result} = Language.execute(blackboard_pid, query, max_results: 100)
  """
  @spec execute(pid(), Builder.t() | map(), query_options()) ::
          {:ok, query_result()} | {:error, term()}
  def execute(blackboard_pid, query, opts \\ []) do
    start_time = System.monotonic_time(:nanosecond)

    Telemetry.measure(
      [:blackboard, :query, :execute],
      fn ->
        with {:ok, compiled_query} <- compile_query(query),
             {:ok, optimized_query} <- optimize_query(compiled_query, opts),
             {:ok, execution_plan} <- create_execution_plan(optimized_query),
             {:ok, raw_results} <- execute_plan(blackboard_pid, execution_plan, opts) do
          end_time = System.monotonic_time(:nanosecond)
          # Convert to milliseconds
          execution_time = div(end_time - start_time, 1_000_000)

          result = %{
            frames: raw_results.frames,
            total_count: raw_results.total_count,
            execution_time_ms: execution_time,
            memory_tiers_queried: raw_results.memory_tiers,
            query_stats: raw_results.stats,
            aggregations: raw_results.aggregations || %{}
          }

          Logger.debug("Query executed successfully",
            execution_time_ms: execution_time,
            result_count: length(raw_results.frames),
            memory_tiers: raw_results.memory_tiers
          )

          {:ok, result}
        else
          {:error, reason} ->
            Logger.error("Query execution failed", reason: inspect(reason))
            {:error, reason}
        end
      end,
      %{query_type: get_query_type(query)}
    )
  end

  @doc """
  Parse a query from string format (MongoDB-like syntax).

  ## Parameters
  - `query_string` - Query in string format
  - `opts` - Parsing options

  ## Returns
  - `{:ok, compiled_query}` - Successfully parsed query
  - `{:error, reason}` - Parse error

  ## Examples

      {:ok, query} = Language.parse(~s|{
        "type": "investigation",
        "created_at": {"$gte": "2024-01-01"},
        "$or": [
          {"priority": {"$in": ["high", "critical"]}},
          {"urgent": true}
        ]
      }|)
  """
  @spec parse(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes parse.

iex> PrismaticBlackboard.Query.Language.parse(arg_1, arg_1)
    result

iex> PrismaticBlackboard.Query.Language.parse(arg_2, arg_2)
    result

iex> PrismaticBlackboard.Query.Language.parse(arg_3, arg_3)
    result
  """
  def parse(query_string, opts \\ []) do
    try do
      with {:ok, parsed} <- Jason.decode(query_string),
           {:ok, compiled} <- compile_parsed_query(parsed, opts) do
        {:ok, compiled}
      else
        {:error, reason} -> {:error, {:parse_error, reason}}
      end
    rescue
      e in Jason.DecodeError ->
        {:error, {:json_parse_error, e.data}}
    end
  end

  @doc """
  Explain query execution plan without running it.

  ## Parameters
  - `query` - Query to explain
  - `opts` - Explanation options

  ## Returns
  - `{:ok, explanation}` - Query execution plan and cost estimates
  """
  @spec explain(Builder.t() | map(), keyword()) :: {:ok, map()}
  @doc """
  Executes explain.

iex> PrismaticBlackboard.Query.Language.explain(arg_1, arg_1)
    result

iex> PrismaticBlackboard.Query.Language.explain(arg_2, arg_2)
    result

iex> PrismaticBlackboard.Query.Language.explain(arg_3, arg_3)
    result
  """
  def explain(query, opts \\ []) do
    with {:ok, compiled_query} <- compile_query(query),
         {:ok, optimized_query} <- optimize_query(compiled_query, opts),
         {:ok, execution_plan} <- create_execution_plan(optimized_query) do
      explanation = %{
        original_query: compiled_query,
        optimized_query: optimized_query,
        execution_plan: execution_plan,
        estimated_cost: estimate_query_cost(execution_plan),
        memory_tiers_accessed: extract_memory_tiers(execution_plan),
        optimization_steps: get_optimization_history(optimized_query),
        performance_hints: generate_performance_hints(execution_plan)
      }

      {:ok, explanation}
    end
  end

  @doc """
  Get query statistics and performance metrics.

  ## Parameters
  - `blackboard_pid` - Blackboard process
  - `timeframe` - Time range for statistics (default: last 24 hours)

  ## Returns
  - `{:ok, stats}` - Query performance statistics
  """
  @spec get_query_stats(pid(), keyword()) :: {:ok, map()}
  @doc """
  Gets query stats given  blackboard pid.

iex> PrismaticBlackboard.Query.Language.get_query_stats("id_1", arg_1)
    {:ok, result}

iex> PrismaticBlackboard.Query.Language.get_query_stats("id_2", arg_2)
    {:ok, result}

iex> PrismaticBlackboard.Query.Language.get_query_stats("id_3", arg_3)
    {:ok, result}
  """
  def get_query_stats(_blackboard_pid, opts \\ []) do
    timeframe = Keyword.get(opts, :timeframe, hours: 24)

    stats = %{
      total_queries: get_query_count(timeframe),
      avg_execution_time_ms: get_avg_execution_time(timeframe),
      popular_query_patterns: get_popular_patterns(timeframe),
      memory_tier_usage: get_memory_tier_stats(timeframe),
      error_rate: get_error_rate(timeframe),
      cache_hit_rate: get_cache_hit_rate(timeframe),
      slow_queries: get_slow_queries(timeframe, threshold: 1000)
    }

    {:ok, stats}
  end

  # Private Implementation

  defp compile_query(%Builder{} = query_builder) do
    Builder.compile(query_builder)
  end

  defp compile_query(query) when is_map(query) do
    {:ok, query}
  end

  defp optimize_query(query, opts) do
    Optimizer.optimize(query, opts)
  end

  defp create_execution_plan(query) do
    Executor.plan(query)
  end

  defp execute_plan(blackboard_pid, execution_plan, opts) do
    Executor.execute(blackboard_pid, execution_plan, opts)
  end

  defp compile_parsed_query(parsed_query, _opts) do
    # Convert MongoDB-style query to internal format
    compiled = compile_mongodb_syntax(parsed_query)
    {:ok, compiled}
  end

  defp compile_mongodb_syntax(query) when is_map(query) do
    Enum.reduce(query, %{conditions: [], logical_ops: []}, fn {key, value}, acc ->
      case key do
        "$and" ->
          Map.update!(acc, :logical_ops, &[{:and, compile_conditions(value)} | &1])

        "$or" ->
          Map.update!(acc, :logical_ops, &[{:or, compile_conditions(value)} | &1])

        "$not" ->
          Map.update!(acc, :logical_ops, &[{:not, compile_conditions(value)} | &1])

        field when is_binary(field) ->
          Map.update!(acc, :conditions, &[compile_field_condition(field, value) | &1])
      end
    end)
  end

  defp compile_conditions(conditions) when is_list(conditions) do
    Enum.map(conditions, &compile_mongodb_syntax/1)
  end

  defp compile_field_condition(field, value) when is_map(value) do
    Enum.map(value, fn {operator, operand} ->
      compiled_op =
        case operator do
          "$eq" -> :eq
          "$ne" -> :ne
          "$gt" -> :gt
          "$gte" -> :gte
          "$lt" -> :lt
          "$lte" -> :lte
          "$in" -> :in
          "$nin" -> :nin
          "$regex" -> :regex
          "$exists" -> :exists
          "$size" -> :size
          _ -> operator
        end

      {field, compiled_op, operand}
    end)
  end

  defp compile_field_condition(field, value) do
    [{field, :eq, value}]
  end

  defp estimate_query_cost(execution_plan) do
    # Cost estimation based on:
    # - Number of memory tiers to scan
    # - Complexity of conditions
    # - Expected result size
    # - Aggregation complexity

    base_cost = 1.0
    tier_cost = length(execution_plan.memory_tiers || []) * 0.3
    condition_cost = estimate_condition_complexity(execution_plan.conditions || []) * 0.5
    aggregation_cost = estimate_aggregation_complexity(execution_plan.aggregations || %{}) * 0.8

    base_cost + tier_cost + condition_cost + aggregation_cost
  end

  defp estimate_condition_complexity(conditions) do
    Enum.reduce(conditions, 0, fn condition, acc ->
      complexity =
        case condition do
          {_field, :eq, _value} -> 0.1
          {_field, op, _value} when op in [:gt, :lt, :gte, :lte] -> 0.2
          {_field, :in, values} when is_list(values) -> length(values) * 0.05
          {_field, :regex, _pattern} -> 0.8
          {_field, :exists, _} -> 0.1
          _ -> 0.3
        end

      acc + complexity
    end)
  end

  defp estimate_aggregation_complexity(aggregations) when is_map(aggregations) do
    map_size(aggregations) * 0.5
  end

  defp estimate_aggregation_complexity(_), do: 0

  defp extract_memory_tiers(execution_plan) do
    execution_plan.memory_tiers || [:hot, :warm, :cold]
  end

  defp get_optimization_history(_optimized_query) do
    # Placeholder - would track optimization steps taken
    []
  end

  defp generate_performance_hints(execution_plan) do
    hints = []

    hints =
      if length(execution_plan.memory_tiers || []) > 2 do
        ["Consider adding memory tier filters to reduce scan scope" | hints]
      else
        hints
      end

    hints =
      if has_regex_conditions?(execution_plan.conditions || []) do
        ["Regex conditions can be slow, consider using exact matches or indexes" | hints]
      else
        hints
      end

    hints =
      if has_large_in_conditions?(execution_plan.conditions || []) do
        ["Large IN conditions can be slow, consider breaking into smaller queries" | hints]
      else
        hints
      end

    hints
  end

  defp has_regex_conditions?(conditions) do
    Enum.any?(conditions, fn
      {_field, :regex, _pattern} -> true
      _ -> false
    end)
  end

  defp has_large_in_conditions?(conditions) do
    Enum.any?(conditions, fn
      {_field, :in, values} when is_list(values) and length(values) > 50 -> true
      _ -> false
    end)
  end

  defp get_query_type(%Builder{} = builder) do
    cond do
      (builder.search_terms || []) != [] -> :full_text_search
      (builder.aggregations || []) != [] -> :aggregation
      (builder.logical_operators || []) != [] -> :complex_logical
      true -> :simple_filter
    end
  end

  defp get_query_type(_), do: :unknown

  # Placeholder stats functions - would integrate with telemetry
  defp get_query_count(_timeframe), do: 0
  defp get_avg_execution_time(_timeframe), do: 0.0
  defp get_popular_patterns(_timeframe), do: []
  defp get_memory_tier_stats(_timeframe), do: %{}
  defp get_error_rate(_timeframe), do: 0.0
  defp get_cache_hit_rate(_timeframe), do: 0.0
  defp get_slow_queries(_timeframe, _opts), do: []
end
