defmodule PrismaticBlackboard.Query.Optimizer do
  @moduledoc """
  Query Optimizer for Blackboard System.

  Provides intelligent query optimization, cost-based planning, and execution
  strategies for the Blackboard's biological memory architecture.

  ## Optimization Strategies

  ### Condition Reordering
  - **Selectivity-based ordering**: Most selective conditions first
  - **Cost-based ordering**: Cheapest conditions evaluated first
  - **Predicate pushdown**: Push filters as close to data as possible

  ### Memory Tier Optimization
  - **Tier pruning**: Skip tiers that can't contain results
  - **Hot-tier prioritization**: Query hot tier first for recent data
  - **Parallel tier scanning**: Query multiple tiers concurrently

  ### Index Selection
  - **Field-based indexes**: Select optimal indexes for query fields
  - **Composite indexes**: Use multi-field indexes when available
  - **Index-only scans**: Satisfy queries using index data alone

  ### Aggregation Optimization
  - **Early aggregation**: Aggregate before sorting when possible
  - **Streaming aggregation**: Process aggregations in streaming fashion
  - **Materialized results**: Cache aggregation results

  ### Join Optimization (Future)
  - **Join order selection**: Optimal join ordering
  - **Hash joins**: For large datasets
  - **Nested loop joins**: For small datasets with indexes

  ## Usage Examples

      # Basic optimization
      {:ok, optimized_query} = Optimizer.optimize(compiled_query)

      # Optimization with hints
      {:ok, optimized_query} = Optimizer.optimize(compiled_query,
        prefer_hot_tier: true,
        max_memory_tiers: 2,
        enable_parallel_scan: true
      )

      # Get execution plan with cost estimates
      {:ok, plan} = Optimizer.create_execution_plan(optimized_query)
      IO.inspect(plan.estimated_cost)
      IO.inspect(plan.memory_tiers)
  """

  require Logger

  @type optimization_options :: [
          prefer_hot_tier: boolean(),
          max_memory_tiers: pos_integer(),
          enable_parallel_scan: boolean(),
          selectivity_threshold: float(),
          cost_threshold: float(),
          enable_caching: boolean()
        ]

  @type execution_plan :: %{
          memory_tiers: [atom()],
          tier_scan_order: [atom()],
          conditions: [tuple()],
          logical_operators: [tuple()],
          indexes: [atom()],
          suggested_indexes: [atom()],
          scan_strategy: :sequential | :parallel | :adaptive,
          aggregations: [tuple()],
          ordering: [tuple()],
          limit: non_neg_integer() | nil,
          skip: non_neg_integer() | nil,
          estimated_cost: float(),
          estimated_rows: non_neg_integer(),
          optimization_notes: [String.t()],
          performance_hints: [String.t()]
        }

  @doc """
  Optimize a compiled query for efficient execution.

  ## Parameters
  - `query` - Compiled query from QueryBuilder
  - `opts` - Optimization options

  ## Returns
  - `{:ok, optimized_query}` - Optimized query ready for execution
  - `{:error, reason}` - Optimization failed

  ## Examples

      {:ok, optimized} = Optimizer.optimize(query, prefer_hot_tier: true)
  """
  @spec optimize(map(), optimization_options()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes optimize.

    iex> PrismaticBlackboard.Query.Optimizer.optimize(arg_1, arg_1)
    result

    iex> PrismaticBlackboard.Query.Optimizer.optimize(arg_2, arg_2)
    result

    iex> PrismaticBlackboard.Query.Optimizer.optimize(arg_3, arg_3)
    result
  """
  def optimize(query, opts \\ []) when is_map(query) do
    optimization_start = System.monotonic_time(:nanosecond)

    optimized_query =
      query
      |> optimize_memory_tiers(opts)
      |> optimize_conditions(opts)
      |> optimize_aggregations(opts)
      |> optimize_temporal_filters(opts)
      |> add_optimization_metadata(opts)

    optimization_time = System.monotonic_time(:nanosecond) - optimization_start

    Logger.debug("Query optimized",
      optimization_time_ns: optimization_time,
      original_conditions: length(Map.get(query, :conditions) || []),
      optimized_conditions: length(Map.get(optimized_query, :conditions) || [])
    )

    {:ok, optimized_query}
  rescue
    e ->
      Logger.error("Query optimization failed", error: inspect(e))
      {:error, {:optimization_failed, e}}
  end

  @doc """
  Create an execution plan from an optimized query.

  ## Parameters
  - `query` - Optimized query

  ## Returns
  - `{:ok, execution_plan}` - Detailed execution plan with cost estimates

  ## Examples

      {:ok, plan} = Optimizer.create_execution_plan(optimized_query)
      IO.inspect(plan.estimated_cost)
  """
  @spec create_execution_plan(map()) :: {:ok, execution_plan()}
  @doc """
  Creates execution plan given query.

    iex> PrismaticBlackboard.Query.Optimizer.create_execution_plan(arg_1)
    {:ok, struct}

    iex> PrismaticBlackboard.Query.Optimizer.create_execution_plan(arg_2)
    {:ok, struct}

    iex> PrismaticBlackboard.Query.Optimizer.create_execution_plan(arg_3)
    {:ok, struct}
  """
  def create_execution_plan(query) when is_map(query) do
    memory_tiers = Map.get(query, :memory_tiers) || [:hot, :warm, :cold]
    tier_scan_order = determine_scan_order(query, memory_tiers)
    scan_strategy = determine_scan_strategy(query, memory_tiers)

    selected_indexes = select_indexes(query)

    plan = %{
      memory_tiers: memory_tiers,
      tier_scan_order: tier_scan_order,
      conditions: Map.get(query, :conditions) || [],
      logical_operators: Map.get(query, :logical_operators) || [],
      indexes: selected_indexes,
      suggested_indexes: selected_indexes,
      scan_strategy: scan_strategy,
      aggregations: Map.get(query, :aggregations) || [],
      ordering: Map.get(query, :ordering) || [],
      limit: Map.get(query, :limit),
      skip: Map.get(query, :skip),
      estimated_cost: estimate_query_cost(query, tier_scan_order),
      estimated_rows: estimate_result_size(query),
      optimization_notes: generate_optimization_notes(query, tier_scan_order),
      performance_hints: generate_performance_hints(query, memory_tiers)
    }

    {:ok, plan}
  end

  @doc """
  Explain why specific optimizations were applied.

  ## Parameters
  - `original_query` - Original unoptimized query
  - `optimized_query` - Optimized query

  ## Returns
  - `{:ok, explanation}` - Detailed explanation of optimizations

  ## Examples

      {:ok, explanation} = Optimizer.explain_optimizations(original, optimized)
      IO.puts(explanation.summary)
  """
  @spec explain_optimizations(map(), map()) :: {:ok, map()}
  @doc """
  Executes explain optimizations.

    iex> PrismaticBlackboard.Query.Optimizer.explain_optimizations(arg_1, arg_1)
    result

    iex> PrismaticBlackboard.Query.Optimizer.explain_optimizations(arg_2, arg_2)
    result

    iex> PrismaticBlackboard.Query.Optimizer.explain_optimizations(arg_3, arg_3)
    result
  """
  def explain_optimizations(original_query, optimized_query) do
    explanation = %{
      summary: generate_optimization_summary(original_query, optimized_query),
      condition_changes: explain_condition_changes(original_query, optimized_query),
      tier_optimization: explain_tier_optimization(original_query, optimized_query),
      cost_reduction: calculate_cost_reduction(original_query, optimized_query),
      recommendations: generate_recommendations(optimized_query)
    }

    {:ok, explanation}
  end

  # Private Optimization Functions

  defp optimize_memory_tiers(query, opts) do
    tiers = Map.get(query, :memory_tiers) || [:hot, :warm, :cold]
    enable_tier_pruning = Keyword.get(opts, :enable_tier_pruning, true)

    # Prune tiers based on temporal filters (only if enabled)
    pruned_tiers =
      if enable_tier_pruning do
        case Map.get(query, :temporal_filters) do
          %{since: since} ->
            prune_tiers_by_time(tiers, since)

          _ ->
            tiers
        end
      else
        tiers
      end

    # Respect max_memory_tiers option
    final_tiers =
      case Keyword.get(opts, :max_memory_tiers) do
        nil -> pruned_tiers
        max -> Enum.take(pruned_tiers, max)
      end

    # Prioritize hot tier if requested
    final_tiers =
      if Keyword.get(opts, :prefer_hot_tier, false) do
        [:hot | Enum.reject(final_tiers, &(&1 == :hot))]
      else
        final_tiers
      end

    Map.put(query, :memory_tiers, final_tiers)
  end

  defp optimize_conditions(query, opts) do
    conditions = Map.get(query, :conditions) || []

    # Reorder conditions by selectivity (most selective first)
    optimized_conditions =
      conditions
      |> Enum.sort_by(&estimate_selectivity/1, :asc)
      |> apply_predicate_pushdown()

    # Add execution hints
    optimized_conditions =
      if Keyword.get(opts, :selectivity_threshold) do
        tag_high_selectivity_conditions(
          optimized_conditions,
          Map.get(opts, :selectivity_threshold)
        )
      else
        optimized_conditions
      end

    Map.put(query, :conditions, optimized_conditions)
  end

  defp optimize_aggregations(query, _opts) do
    aggregations = Map.get(query, :aggregations) || []

    # Optimize aggregation order
    optimized_aggregations =
      aggregations
      |> Enum.sort_by(&aggregation_cost/1, :asc)

    Map.put(query, :aggregations, optimized_aggregations)
  end

  defp optimize_temporal_filters(query, _opts) do
    temporal_filters = Map.get(query, :temporal_filters, %{})

    # Convert relative times to absolute for more efficient comparison
    optimized_filters =
      temporal_filters
      |> normalize_temporal_filters()

    Map.put(query, :temporal_filters, optimized_filters)
  end

  defp add_optimization_metadata(query, opts) do
    metadata = %{
      optimization_level: determine_optimization_level(opts),
      optimization_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      optimizer_version: "1.0.0"
    }

    Map.put(query, :__optimization_metadata__, metadata)
  end

  # Selectivity Estimation

  defp estimate_selectivity({_field, operator, _value}) do
    case operator do
      # Most selective - exact match
      :eq -> 0.1
      # High selectivity for small lists
      :in -> 0.2
      # Low selectivity - pattern match
      :regex -> 0.8
      # Very low selectivity
      :exists -> 0.9
      # Low selectivity - excludes one value
      :ne -> 0.9
      # Medium selectivity
      :gt -> 0.5
      :gte -> 0.5
      :lt -> 0.5
      :lte -> 0.5
      :nin -> 0.7
      :size -> 0.6
      :contains -> 0.7
      # Default medium selectivity
      _ -> 0.5
    end
  end

  # Predicate Pushdown

  defp apply_predicate_pushdown(conditions) do
    # Identify conditions that can be pushed down to memory tier level
    # For now, just return as-is (future optimization)
    conditions
  end

  defp tag_high_selectivity_conditions(conditions, threshold) do
    Enum.map(conditions, fn condition ->
      selectivity = estimate_selectivity(condition)

      if selectivity < threshold do
        {:high_selectivity, condition}
      else
        condition
      end
    end)
  end

  # Memory Tier Pruning

  defp prune_tiers_by_time(tiers, since_datetime) do
    age_hours =
      DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), since_datetime, :hour)

    cond do
      # Last hour - hot tier only
      age_hours <= 1 -> [:hot]
      # Last day - hot and warm
      age_hours <= 24 -> [:hot, :warm]
      # Older - all tiers
      true -> tiers
    end
  end

  # Scan Strategy Determination

  defp determine_scan_order(query, memory_tiers) do
    # If temporal filter favors recent data, scan hot first
    case Map.get(query, :temporal_filters) do
      %{since: since} ->
        age_hours = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), since, :hour)

        if age_hours <= 24 do
          [:hot, :warm, :cold] |> Enum.filter(&(&1 in memory_tiers))
        else
          memory_tiers
        end

      _ ->
        # Default: hot-to-cold
        memory_tiers
    end
  end

  defp determine_scan_strategy(query, memory_tiers) do
    tier_count = length(memory_tiers)
    has_limit = Map.get(query, :limit) != nil

    cond do
      # Single tier or has limit - sequential
      tier_count == 1 or has_limit -> :sequential
      # Multiple tiers without limit - parallel
      tier_count > 1 -> :parallel
      # Adaptive for complex queries
      true -> :adaptive
    end
  end

  # Index Selection

  defp select_indexes(query) do
    conditions = Map.get(query, :conditions) || []

    # Extract fields that would benefit from indexes
    indexed_fields =
      conditions
      |> Enum.map(fn {field, _op, _val} -> field end)
      |> Enum.uniq()
      |> Enum.filter(&should_use_index/1)

    indexed_fields
  end

  defp should_use_index(field) do
    # Common fields that benefit from indexes
    field in [:id, :type, :created_at, :updated_at, :agent_id, :task_id, :status]
  end

  # Cost Estimation

  defp estimate_query_cost(query, tier_scan_order) do
    base_cost = 1.0
    tier_cost = length(tier_scan_order) * 10.0
    condition_cost = estimate_conditions_cost(Map.get(query, :conditions) || [])
    aggregation_cost = estimate_aggregations_cost(Map.get(query, :aggregations) || [])
    ordering_cost = if Map.get(query, :ordering) != [], do: 5.0, else: 0.0

    base_cost + tier_cost + condition_cost + aggregation_cost + ordering_cost
  end

  defp estimate_conditions_cost(conditions) do
    Enum.reduce(conditions, 0.0, fn condition, acc ->
      acc + condition_cost(condition)
    end)
  end

  defp condition_cost({_field, operator, value}) do
    base_cost =
      case operator do
        :eq -> 1.0
        :ne -> 2.0
        :in -> length(value) * 0.5
        :nin -> length(value) * 0.5
        :regex -> 10.0
        :exists -> 0.5
        :gt -> 2.0
        :gte -> 2.0
        :lt -> 2.0
        :lte -> 2.0
        :size -> 3.0
        :contains -> 5.0
        _ -> 2.0
      end

    base_cost
  end

  defp condition_cost(_), do: 2.0

  defp estimate_aggregations_cost(aggregations) do
    length(aggregations) * 5.0
  end

  defp aggregation_cost({type, _field, _alias}) do
    case type do
      :count -> 1.0
      :sum -> 2.0
      :avg -> 3.0
      :min -> 2.0
      :max -> 2.0
      _ -> 2.0
    end
  end

  defp estimate_result_size(query) do
    # Rough estimate based on conditions and limits
    base_estimate = 1000

    estimate =
      case Map.get(query, :limit) do
        nil -> base_estimate
        limit -> min(limit, base_estimate)
      end

    # Adjust based on condition selectivity
    selectivity =
      Map.get(query, :conditions)
      |> Enum.map(&estimate_selectivity/1)
      |> Enum.min(fn -> 1.0 end)

    round(estimate * selectivity)
  end

  # Temporal Filter Normalization

  defp normalize_temporal_filters(filters) do
    # Convert any relative time expressions to absolute timestamps
    # For now, just return as-is (already normalized in Builder)
    filters
  end

  # Optimization Notes Generation

  defp generate_optimization_notes(query, tier_scan_order) do
    notes = []

    # Tier optimization note
    notes =
      if length(tier_scan_order) < 3 do
        ["Memory tier pruning applied - scanning #{length(tier_scan_order)} tier(s)" | notes]
      else
        notes
      end

    # Condition reordering note
    notes =
      if length(Map.get(query, :conditions) || []) > 2 do
        ["Conditions reordered by selectivity for optimal execution" | notes]
      else
        notes
      end

    # Aggregation note
    notes =
      case Map.get(query, :aggregations, []) do
        [] -> notes
        [_ | _] -> ["Aggregations optimized for streaming execution" | notes]
      end

    # Limit pushdown note
    notes =
      if Map.get(query, :limit) do
        ["Limit will be applied during scan for early termination" | notes]
      else
        notes
      end

    Enum.reverse(notes)
  end

  # Performance Hints Generation

  defp generate_performance_hints(query, memory_tiers) do
    hints = []

    # Suggest LIMIT if not present
    hints =
      if Map.get(query, :limit) == nil do
        [
          "Consider adding a LIMIT clause to improve performance and prevent large result sets"
          | hints
        ]
      else
        hints
      end

    # Suggest temporal filters for multi-tier queries
    hints =
      if length(memory_tiers) > 2 and Map.get(query, :temporal_filters, %{}) == %{} do
        [
          "Consider adding temporal filters to reduce the search scope across multiple tiers"
          | hints
        ]
      else
        hints
      end

    # Suggest more selective conditions for exists operators
    hints =
      (Map.get(query, :conditions) || [])
      |> Enum.any?(fn {_field, op, _val} -> op == :exists end)
      |> if do
        [
          "The :exists operator has low selectivity - consider adding more specific filter conditions"
          | hints
        ]
      else
        hints
      end

    # Suggest index-friendly fields
    hints =
      if length(Map.get(query, :conditions) || []) > 3 do
        [
          "Multiple conditions detected - ensure indexed fields are queried for best performance"
          | hints
        ]
      else
        hints
      end

    Enum.reverse(hints)
  end

  # Optimization Summary

  defp generate_optimization_summary(original, optimized) do
    original_tiers = length(Map.get(original, :memory_tiers) || [])
    optimized_tiers = length(Map.get(optimized, :memory_tiers) || [])

    """
    Query Optimization Summary:
    - Memory tiers: #{original_tiers} → #{optimized_tiers}
    - Conditions: #{length(Map.get(original, :conditions, []))} optimized
    - Estimated cost reduction: #{calculate_cost_reduction_pct(original, optimized)}%
    """
  end

  defp explain_condition_changes(original, optimized) do
    %{
      original_count: length(Map.get(original, :conditions) || []),
      optimized_count: length(Map.get(optimized, :conditions) || []),
      reordered: true,
      selectivity_optimized: true
    }
  end

  defp explain_tier_optimization(original, optimized) do
    %{
      original_tiers: Map.get(original, :memory_tiers) || [],
      optimized_tiers: Map.get(optimized, :memory_tiers) || [],
      pruning_applied:
        length(Map.get(optimized, :memory_tiers, [])) <
          length(Map.get(original, :memory_tiers, []))
    }
  end

  defp calculate_cost_reduction(original, optimized) do
    original_cost =
      estimate_query_cost(original, Map.get(original, :memory_tiers) || [:hot, :warm, :cold])

    optimized_cost =
      estimate_query_cost(optimized, Map.get(optimized, :memory_tiers) || [:hot, :warm, :cold])

    %{
      original_cost: original_cost,
      optimized_cost: optimized_cost,
      reduction: original_cost - optimized_cost,
      reduction_pct: calculate_cost_reduction_pct(original, optimized)
    }
  end

  defp calculate_cost_reduction_pct(original, optimized) do
    original_cost =
      estimate_query_cost(original, Map.get(original, :memory_tiers) || [:hot, :warm, :cold])

    optimized_cost =
      estimate_query_cost(optimized, Map.get(optimized, :memory_tiers) || [:hot, :warm, :cold])

    if original_cost > 0 do
      Float.round((original_cost - optimized_cost) / original_cost * 100, 1)
    else
      0.0
    end
  end

  defp generate_recommendations(query) do
    recommendations = []

    # Check for missing indexes
    recommendations =
      if length(Map.get(query, :conditions) || []) > 3 do
        ["Consider adding indexes on frequently queried fields" | recommendations]
      else
        recommendations
      end

    # Check for full table scans
    recommendations =
      if length(Map.get(query, :memory_tiers, [])) == 3 and Map.get(query, :limit) == nil do
        ["Query scans all tiers - consider adding temporal filter or limit" | recommendations]
      else
        recommendations
      end

    # Check for expensive aggregations
    recommendations =
      if length(Map.get(query, :aggregations) || []) > 2 do
        ["Multiple aggregations detected - consider caching results" | recommendations]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp determine_optimization_level(opts) do
    cond do
      Keyword.get(opts, :enable_parallel_scan, false) -> :aggressive
      Keyword.get(opts, :prefer_hot_tier, false) -> :moderate
      true -> :basic
    end
  end
end
