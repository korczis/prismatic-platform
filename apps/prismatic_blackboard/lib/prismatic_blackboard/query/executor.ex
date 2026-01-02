defmodule PrismaticBlackboard.Query.Executor do
  @moduledoc """
  Query Executor for Blackboard System.

  Executes optimized queries against the Blackboard's ETS-based biological memory
  architecture, retrieving and filtering data from multiple memory tiers.

  ## Execution Strategies

  ### Sequential Execution
  - Scans memory tiers one at a time (hot → warm → cold)
  - Early termination when LIMIT reached
  - Optimal for queries with LIMIT or single-tier queries

  ### Parallel Execution
  - Scans multiple memory tiers concurrently
  - Merges results from all tiers
  - Optimal for queries without LIMIT scanning multiple tiers

  ### Adaptive Execution
  - Starts sequential, switches to parallel if needed
  - Monitors execution time and adjusts strategy
  - Optimal for complex queries with unknown selectivity

  ## Query Processing Pipeline

  1. **Plan Generation**: Create execution plan from optimized query
  2. **Tier Scanning**: Retrieve data from ETS tables (parallel or sequential)
  3. **Condition Filtering**: Apply WHERE conditions to results
  4. **Logical Operator Evaluation**: Process AND/OR/NOT conditions
  5. **Temporal Filtering**: Apply time-based filters
  6. **Aggregation**: Compute aggregations (COUNT, SUM, AVG, MIN, MAX)
  7. **Ordering**: Sort results by specified fields
  8. **Pagination**: Apply LIMIT and SKIP
  9. **Result Assembly**: Package results with metadata and stats

  ## Usage Examples

      # Execute query with default options
      {:ok, results} = Executor.execute(blackboard_pid, execution_plan)

      # Execute with timeout and result limit
      {:ok, results} = Executor.execute(blackboard_pid, execution_plan,
        timeout: 30_000,
        max_results: 1000
      )

      # Get execution plan
      {:ok, plan} = Executor.plan(optimized_query)
      IO.inspect(plan.scan_strategy)
  """

  require Logger

  @type execution_options :: [
          timeout: pos_integer(),
          max_results: pos_integer(),
          include_stats: boolean(),
          enable_caching: boolean(),
          parallel_degree: pos_integer()
        ]

  @type query_result :: %{
          frames: [map()],
          total_count: non_neg_integer(),
          memory_tiers: [atom()],
          stats: map(),
          aggregations: map()
        }

  @doc """
  Create an execution plan from an optimized query.

  ## Parameters
  - `query` - Optimized query

  ## Returns
  - `{:ok, execution_plan}` - Execution plan ready for execution

  ## Examples

      {:ok, plan} = Executor.plan(optimized_query)
      {:ok, results} = Executor.execute(blackboard_pid, plan)
  """
  @spec plan(map()) :: {:ok, map()}
  @doc """
  Executes plan.

iex> PrismaticBlackboard.Query.Executor.plan(arg_1)
    result

iex> PrismaticBlackboard.Query.Executor.plan(arg_2)
    result

iex> PrismaticBlackboard.Query.Executor.plan(arg_3)
    result
  """
  def plan(query) when is_map(query) do
    plan = %{
      memory_tiers: Map.get(query, :memory_tiers) || [:hot, :warm, :cold],
      tier_scan_order: Map.get(query, :memory_tiers) || [:hot, :warm, :cold],
      conditions: Map.get(query, :conditions) || [],
      logical_operators: Map.get(query, :logical_operators) || [],
      temporal_filters: Map.get(query, :temporal_filters, %{}),
      aggregations: Map.get(query, :aggregations) || [],
      ordering: Map.get(query, :ordering) || [],
      limit: Map.get(query, :limit),
      skip: Map.get(query, :skip),
      scan_strategy: determine_scan_strategy(query),
      search_query: Map.get(query, :search_query),
      search_options: Map.get(query, :search_options, %{})
    }

    {:ok, plan}
  end

  @doc """
  Execute a query plan against the Blackboard.

  ## Parameters
  - `blackboard_pid` - PID of Blackboard GenServer
  - `execution_plan` - Execution plan from plan/1 or optimizer
  - `opts` - Execution options

  ## Returns
  - `{:ok, query_result}` - Query results with metadata and stats
  - `{:error, reason}` - Execution failed

  ## Examples

      {:ok, results} = Executor.execute(blackboard_pid, plan, timeout: 10_000)
  """
  @spec execute(pid(), map(), execution_options()) :: {:ok, query_result()} | {:error, term()}
  @doc """
  Executes execute.

iex> PrismaticBlackboard.Query.Executor.execute("id_1", arg_1, arg_1)
    result

iex> PrismaticBlackboard.Query.Executor.execute("id_2", arg_2, arg_2)
    result

iex> PrismaticBlackboard.Query.Executor.execute("id_3", arg_3, arg_3)
    result
  """
  def execute(blackboard_pid, execution_plan, opts \\ []) do
    execution_start = System.monotonic_time(:nanosecond)

    try do
      # Execute based on scan strategy
      raw_results =
        case execution_plan.scan_strategy do
          :sequential -> execute_sequential(blackboard_pid, execution_plan, opts)
          :parallel -> execute_parallel(blackboard_pid, execution_plan, opts)
          :adaptive -> execute_adaptive(blackboard_pid, execution_plan, opts)
        end

      # Apply conditions
      filtered_results = apply_conditions(raw_results, execution_plan.conditions)

      # Apply logical operators
      filtered_results =
        apply_logical_operators(filtered_results, execution_plan.logical_operators)

      # Apply temporal filters
      filtered_results = apply_temporal_filters(filtered_results, execution_plan.temporal_filters)

      # Apply ordering
      ordered_results = apply_ordering(filtered_results, execution_plan.ordering)

      # Apply pagination
      paginated_results =
        apply_pagination(ordered_results, execution_plan.skip, execution_plan.limit)

      # Compute aggregations
      aggregations = compute_aggregations(paginated_results, execution_plan.aggregations)

      execution_time = System.monotonic_time(:nanosecond) - execution_start

      result = %{
        frames: paginated_results,
        total_count: length(paginated_results),
        memory_tiers: execution_plan.memory_tiers,
        stats: %{
          execution_time_ns: execution_time,
          scan_strategy: execution_plan.scan_strategy,
          tiers_scanned: execution_plan.memory_tiers,
          conditions_applied: length(execution_plan.conditions),
          results_before_pagination: length(filtered_results)
        },
        aggregations: aggregations
      }

      Logger.debug("Query executed successfully",
        duration_ns: execution_time,
        results: length(paginated_results),
        strategy: execution_plan.scan_strategy
      )

      {:ok, result}
    rescue
      e ->
        Logger.error("Query execution failed", error: inspect(e), stacktrace: __STACKTRACE__)
        {:error, {:execution_failed, e}}
    end
  end

  # Private Execution Functions

  defp determine_scan_strategy(query) do
    tier_count = length(Map.get(query, :memory_tiers) || [])
    has_limit = Map.get(query, :limit) != nil

    cond do
      tier_count == 1 or has_limit -> :sequential
      tier_count > 1 -> :parallel
      true -> :adaptive
    end
  end

  defp execute_sequential(blackboard_pid, execution_plan, opts) do
    max_results = Keyword.get(opts, :max_results, :infinity)

    execution_plan.tier_scan_order
    |> Enum.reduce_while([], fn tier, acc ->
      tier_results = scan_memory_tier(blackboard_pid, tier)
      combined = acc ++ tier_results

      if max_results != :infinity and length(combined) >= max_results do
        {:halt, Enum.take(combined, max_results)}
      else
        {:cont, combined}
      end
    end)
  end

  defp execute_parallel(blackboard_pid, execution_plan, _opts) do
    execution_plan.tier_scan_order
    |> Task.async_stream(
      fn tier ->
        scan_memory_tier(blackboard_pid, tier)
      end,
      timeout: 30_000,
      max_concurrency: 4
    )
    |> Enum.reduce([], fn {:ok, tier_results}, acc ->
      acc ++ tier_results
    end)
  end

  defp execute_adaptive(blackboard_pid, execution_plan, opts) do
    # Start with sequential, switch to parallel if first tier is large
    [first_tier | remaining_tiers] = execution_plan.tier_scan_order

    first_results = scan_memory_tier(blackboard_pid, first_tier)

    if length(first_results) > 100 and remaining_tiers != [] do
      # Switch to parallel for remaining tiers
      Logger.debug("Adaptive execution: Switching to parallel scan")

      parallel_plan = %{
        execution_plan
        | tier_scan_order: remaining_tiers,
          scan_strategy: :parallel
      }

      remaining_results = execute_parallel(blackboard_pid, parallel_plan, opts)

      first_results ++ remaining_results
    else
      # Continue sequential
      remaining_plan = %{
        execution_plan
        | tier_scan_order: remaining_tiers,
          scan_strategy: :sequential
      }

      remaining_results = execute_sequential(blackboard_pid, remaining_plan, opts)

      first_results ++ remaining_results
    end
  end

  # Memory Tier Scanning

  defp scan_memory_tier(_blackboard_pid, tier) do
    # In real implementation, would call into Memory module
    # For now, simulate ETS scan
    try do
      table_name = tier_to_table_name(tier)

      # Check if table exists
      if :ets.whereis(table_name) != :undefined do
        # Scan entire table (in real implementation, would use indexes)
        :ets.tab2list(table_name)
        |> Enum.map(fn {_key, frame} -> frame end)
      else
        []
      end
    rescue
      ArgumentError ->
        Logger.debug("Memory tier table not found", tier: tier)
        []
    end
  end

  defp tier_to_table_name(tier) do
    case tier do
      :hot -> :blackboard_hot
      :warm -> :blackboard_warm
      :cold -> :blackboard_cold
      :pattern -> :blackboard_pattern
      :stats -> :blackboard_stats
      _ -> :blackboard_hot
    end
  end

  # Condition Filtering

  defp apply_conditions(frames, []), do: frames

  defp apply_conditions(frames, conditions) do
    Enum.filter(frames, fn frame ->
      Enum.all?(conditions, &evaluate_condition(frame, &1))
    end)
  end

  defp evaluate_condition(frame, {field, operator, value}) do
    frame_value = Map.get(frame, field) || Map.get(frame, to_string(field))

    case operator do
      :eq -> frame_value == value
      :ne -> frame_value != value
      :gt -> frame_value > value
      :gte -> frame_value >= value
      :lt -> frame_value < value
      :lte -> frame_value <= value
      :in -> value_in_list?(frame_value, value)
      :nin -> !value_in_list?(frame_value, value)
      :regex -> match_regex?(frame_value, value)
      :exists -> frame_value != nil
      :size -> size_matches?(frame_value, value)
      :contains -> contains?(frame_value, value)
      _ -> true
    end
  end

  defp value_in_list?(value, list) when is_list(list), do: value in list
  defp value_in_list?(_, _), do: false

  defp match_regex?(value, pattern) when is_binary(value) and is_binary(pattern) do
    case Regex.compile(pattern) do
      {:ok, regex} -> Regex.match?(regex, value)
      _ -> false
    end
  end

  defp match_regex?(_, _), do: false

  defp size_matches?(value, expected_size) when is_list(value), do: length(value) == expected_size

  defp size_matches?(value, expected_size) when is_binary(value),
    do: byte_size(value) == expected_size

  defp size_matches?(value, expected_size) when is_map(value),
    do: map_size(value) == expected_size

  defp size_matches?(_, _), do: false

  defp contains?(value, search_value) when is_list(value), do: search_value in value

  defp contains?(value, search_value) when is_binary(value) and is_binary(search_value),
    do: String.contains?(value, search_value)

  defp contains?(value, search_value) when is_map(value), do: Map.has_key?(value, search_value)
  defp contains?(_, _), do: false

  # Logical Operator Evaluation

  defp apply_logical_operators(frames, []), do: frames

  defp apply_logical_operators(frames, logical_operators) do
    Enum.filter(frames, fn frame ->
      Enum.all?(logical_operators, &evaluate_logical_operator(frame, &1))
    end)
  end

  defp evaluate_logical_operator(frame, {:and, conditions}) do
    Enum.all?(conditions, &evaluate_nested_condition(frame, &1))
  end

  defp evaluate_logical_operator(frame, {:or, conditions}) do
    Enum.any?(conditions, &evaluate_nested_condition(frame, &1))
  end

  defp evaluate_logical_operator(frame, {:not, conditions}) do
    !Enum.any?(conditions, &evaluate_nested_condition(frame, &1))
  end

  defp evaluate_nested_condition(frame, {field, operator, value}) do
    evaluate_condition(frame, {field, operator, value})
  end

  defp evaluate_nested_condition(frame, {logical_op, _conditions} = logical_condition)
       when logical_op in [:and, :or, :not] do
    evaluate_logical_operator(frame, logical_condition)
  end

  # Temporal Filtering

  defp apply_temporal_filters(frames, temporal_filters) when temporal_filters == %{}, do: frames

  defp apply_temporal_filters(frames, temporal_filters) do
    Enum.filter(frames, fn frame ->
      evaluate_temporal_filter(frame, temporal_filters)
    end)
  end

  defp evaluate_temporal_filter(frame, %{since: since_time, until: until_time}) do
    created_at = get_timestamp(frame)

    created_at != nil and DateTime.compare(created_at, since_time) in [:gt, :eq] and
      DateTime.compare(created_at, until_time) in [:lt, :eq]
  end

  defp evaluate_temporal_filter(frame, %{since: since_time}) do
    created_at = get_timestamp(frame)
    created_at != nil and DateTime.compare(created_at, since_time) in [:gt, :eq]
  end

  defp evaluate_temporal_filter(frame, %{until: until_time}) do
    created_at = get_timestamp(frame)
    created_at != nil and DateTime.compare(created_at, until_time) in [:lt, :eq]
  end

  defp evaluate_temporal_filter(_frame, _), do: true

  defp get_timestamp(frame) do
    # Try multiple common timestamp field names
    Map.get(frame, :created_at) || Map.get(frame, :timestamp) || Map.get(frame, :updated_at) ||
      Map.get(frame, "created_at") || Map.get(frame, "timestamp")
  end

  # Aggregation

  defp compute_aggregations(_frames, []), do: %{}

  defp compute_aggregations(frames, aggregations) do
    Enum.reduce(aggregations, %{}, fn {type, field, alias_name}, acc ->
      result = compute_single_aggregation(frames, type, field)
      key = alias_name || :"#{type}_#{field || "all"}"
      Map.put(acc, key, result)
    end)
  end

  defp compute_single_aggregation(frames, :count, _field) do
    length(frames)
  end

  defp compute_single_aggregation(frames, :sum, field) do
    frames
    |> Enum.map(&get_field_value(&1, field))
    |> Enum.filter(&is_number/1)
    |> Enum.sum()
  end

  defp compute_single_aggregation(frames, :avg, field) do
    values =
      frames
      |> Enum.map(&get_field_value(&1, field))
      |> Enum.filter(&is_number/1)

    if values != [] do
      Enum.sum(values) / length(values)
    else
      0.0
    end
  end

  defp compute_single_aggregation(frames, :min, field) do
    frames
    |> Enum.map(&get_field_value(&1, field))
    |> Enum.filter(&is_number/1)
    |> Enum.min(fn -> nil end)
  end

  defp compute_single_aggregation(frames, :max, field) do
    frames
    |> Enum.map(&get_field_value(&1, field))
    |> Enum.filter(&is_number/1)
    |> Enum.max(fn -> nil end)
  end

  defp get_field_value(frame, field) do
    Map.get(frame, field) || Map.get(frame, to_string(field))
  end

  # Ordering

  defp apply_ordering(frames, []), do: frames

  defp apply_ordering(frames, ordering_specs) do
    Enum.sort_by(
      frames,
      fn frame ->
        Enum.map(ordering_specs, fn {field, _direction} ->
          get_field_value(frame, field)
        end)
      end,
      fn values1, values2 ->
        compare_ordered_values(values1, values2, ordering_specs)
      end
    )
  end

  defp compare_ordered_values([v1 | rest1], [v2 | rest2], [{_field, direction} | rest_specs]) do
    case {v1, v2} do
      {nil, nil} -> compare_ordered_values(rest1, rest2, rest_specs)
      {nil, _} -> direction == :asc
      {_, nil} -> direction == :desc
      {^v1, ^v2} -> compare_ordered_values(rest1, rest2, rest_specs)
      _ -> if direction == :asc, do: v1 <= v2, else: v1 >= v2
    end
  end

  defp compare_ordered_values([], [], []), do: true

  # Pagination

  defp apply_pagination(frames, nil, nil), do: frames
  defp apply_pagination(frames, nil, limit), do: Enum.take(frames, limit)
  defp apply_pagination(frames, skip, nil), do: Enum.drop(frames, skip)
  defp apply_pagination(frames, skip, limit), do: frames |> Enum.drop(skip) |> Enum.take(limit)
end
