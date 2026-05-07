defmodule PrismaticBlackboard.Query.Builder do
  @moduledoc """
  Fluent Query Builder for Blackboard System.

  Provides a chainable, type-safe API for constructing complex queries against
  the Blackboard's biological memory architecture. Inspired by MongoDB and
  Elasticsearch query builders.

  ## Features

  - **Fluent API**: Chainable methods for readable query construction
  - **Type Safety**: Full typespec coverage with compile-time validation
  - **12+ Operators**: eq, ne, gt, gte, lt, lte, in, nin, regex, exists, size, contains
  - **Logical Operators**: AND, OR, NOT with proper nesting
  - **Memory-Tier Filtering**: Target specific tiers (hot, warm, cold, pattern, stats)
  - **Temporal Queries**: within_hours, within_days, since, until
  - **Aggregations**: count, sum, avg, min, max, group_by
  - **Ordering & Pagination**: order_by, limit, skip
  - **Validation**: Comprehensive error checking with helpful messages

  ## Usage Examples

      # Simple field query
      query = Builder.new()
      |> Builder.where(:type, "investigation")
      |> Builder.where(:status, "active")

      # Complex logical query
      query = Builder.new()
      |> Builder.where(:type, "task")
      |> Builder.or_where([
        Builder.condition(:priority, :gte, "high"),
        Builder.condition(:urgent, true)
      ])

      # Memory-tier and temporal filtering
      query = Builder.new()
      |> Builder.memory_tier(:hot)
      |> Builder.within_hours(24)
      |> Builder.where(:agent_id, "agent-123")

      # Aggregation query
      query = Builder.new()
      |> Builder.where(:type, "metric")
      |> Builder.aggregate(:avg, :response_time_ms)
      |> Builder.group_by(:agent_id)

      # Ordering and pagination
      query = Builder.new()
      |> Builder.where(:status, "completed")
      |> Builder.order_by(:created_at, :desc)
      |> Builder.limit(50)
      |> Builder.skip(100)

      # Execute query
      {:ok, results} = PrismaticBlackboard.query(blackboard, query)
  """

  alias PrismaticBlackboard.Query.Builder

  @type operator ::
          :eq
          | :ne
          | :gt
          | :gte
          | :lt
          | :lte
          | :in
          | :nin
          | :regex
          | :exists
          | :size
          | :contains

  @type logical_operator :: :and | :or | :not

  @type memory_tier :: :hot | :warm | :cold | :pattern | :stats

  @type condition :: {atom(), operator(), term()}

  @type logical_condition :: {logical_operator(), [condition() | logical_condition()]}

  @type order_direction :: :asc | :desc

  @type aggregation :: {atom(), atom(), atom() | nil}

  @type t :: %__MODULE__{
          conditions: [condition()],
          logical_operators: [logical_condition()],
          memory_tiers: [memory_tier()],
          temporal_filters: map(),
          aggregations: [aggregation()],
          ordering: [{atom(), order_direction()}],
          limit: non_neg_integer() | nil,
          skip: non_neg_integer() | nil,
          grouping: [atom()],
          search_query: String.t() | nil,
          search_options: map(),
          search_terms: [String.t()],
          validated: boolean()
        }

  defstruct conditions: [],
            logical_operators: [],
            memory_tiers: [:hot, :warm, :cold],
            temporal_filters: %{},
            aggregations: [],
            ordering: [],
            limit: nil,
            skip: nil,
            grouping: [],
            search_query: nil,
            search_options: %{},
            search_terms: [],
            validated: false

  # Builder Creation

  @doc """
  Create a new query builder instance.

  ## Examples

      builder = Builder.new()
      # Returns empty builder ready for chaining
  """
  @spec new() :: t()
  def new, do: %__MODULE__{}

  # Field Conditions

  @doc """
  Add a simple equality condition to the query.

  ## Parameters
  - `builder` - Current builder instance
  - `field` - Field name as atom
  - `value` - Expected value

  ## Examples

      Builder.new()
      |> Builder.where(:type, "investigation")
      |> Builder.where(:status, "active")
  """
  @spec where(t(), atom(), term()) :: t()
  def where(%Builder{} = builder, field, value) when is_atom(field) do
    condition = {field, :eq, value}
    %{builder | conditions: [condition | builder.conditions]}
  end

  @doc """
  Add a condition with a custom operator using where/4.

  ## Parameters
  - `builder` - Current builder instance
  - `field` - Field name as atom
  - `operator` - Comparison operator
  - `value` - Comparison value

  ## Examples

      Builder.new()
      |> Builder.where(:age, :gt, 18)
      |> Builder.where(:score, :gte, 90)
  """
  @spec where(t(), atom(), operator(), term()) :: t()
  def where(%Builder{} = builder, field, operator, value)
      when is_atom(field) and
             operator in [
               :eq,
               :ne,
               :gt,
               :gte,
               :lt,
               :lte,
               :in,
               :nin,
               :regex,
               :exists,
               :size,
               :contains
             ] do
    condition = {field, operator, value}
    %{builder | conditions: [condition | builder.conditions]}
  end

  @doc """
  Add an equality condition (alias for where/3).

  ## Examples

      Builder.new() |> Builder.eq(:name, "Alice")
  """
  @spec eq(t(), atom(), term()) :: t()
  def eq(%Builder{} = builder, field, value) when is_atom(field) do
    where(builder, field, value)
  end

  @doc """
  Add a condition with a specific operator.

  ## Parameters
  - `builder` - Current builder instance
  - `field` - Field name as atom
  - `operator` - Comparison operator
  - `value` - Comparison value

  ## Examples

      Builder.new()
      |> Builder.condition(:priority, :gte, 5)
      |> Builder.condition(:created_at, :gt, ~U[2024-01-01 00:00:00Z])
  """
  @spec condition(t(), atom(), operator(), term()) :: t()
  def condition(%Builder{} = builder, field, operator, value)
      when is_atom(field) and
             operator in [
               :eq,
               :ne,
               :gt,
               :gte,
               :lt,
               :lte,
               :in,
               :nin,
               :regex,
               :exists,
               :size,
               :contains
             ] do
    condition = {field, operator, value}
    %{builder | conditions: [condition | builder.conditions]}
  end

  @doc """
  Shorthand for creating a standalone condition (for use in logical operators).

  ## Examples

      Builder.condition(:priority, :gte, 5)
      # Returns: {:priority, :gte, 5}

      Builder.condition(:urgent, true)
      # Returns: {:urgent, :eq, true}
  """
  @spec condition(atom(), operator(), term()) :: condition()
  def condition(field, operator, value)
      when is_atom(field) and
             operator in [
               :eq,
               :ne,
               :gt,
               :gte,
               :lt,
               :lte,
               :in,
               :nin,
               :regex,
               :exists,
               :size,
               :contains
             ] do
    {field, operator, value}
  end

  @doc """
  Shorthand for creating a standalone equality condition (for use in logical operators).

  ## Examples

      Builder.condition(:urgent, true)
      # Returns: {:urgent, :eq, true}
  """
  @spec condition(atom(), term()) :: condition()
  def condition(field, value) when is_atom(field) do
    {field, :eq, value}
  end

  # Comparison operator convenience functions

  @doc """
  Add a not-equal condition.

  ## Examples

      Builder.new() |> Builder.ne(:status, "deleted")
  """
  @spec ne(t(), atom(), term()) :: t()
  def ne(%Builder{} = builder, field, value) when is_atom(field) do
    condition(builder, field, :ne, value)
  end

  @doc """
  Add a greater-than condition.

  ## Examples

      Builder.new() |> Builder.gt(:score, 80)
  """
  @spec gt(t(), atom(), term()) :: t()
  def gt(%Builder{} = builder, field, value) when is_atom(field) do
    condition(builder, field, :gt, value)
  end

  @doc """
  Add a greater-than-or-equal condition.

  ## Examples

      Builder.new() |> Builder.gte(:score, 90)
  """
  @spec gte(t(), atom(), term()) :: t()
  def gte(%Builder{} = builder, field, value) when is_atom(field) do
    condition(builder, field, :gte, value)
  end

  @doc """
  Add a less-than condition.

  ## Examples

      Builder.new() |> Builder.lt(:price, 100)
  """
  @spec lt(t(), atom(), term()) :: t()
  def lt(%Builder{} = builder, field, value) when is_atom(field) do
    condition(builder, field, :lt, value)
  end

  @doc """
  Add a less-than-or-equal condition.

  ## Examples

      Builder.new() |> Builder.lte(:price, 50)
  """
  @spec lte(t(), atom(), term()) :: t()
  def lte(%Builder{} = builder, field, value) when is_atom(field) do
    condition(builder, field, :lte, value)
  end

  @doc """
  Add an in-list condition.

  ## Examples

      Builder.new() |> Builder.in(:category, ["tech", "science"])
  """
  @spec unquote(:in)(t(), atom(), list()) :: t()
  def unquote(:in)(%Builder{} = builder, field, values) when is_atom(field) and is_list(values) do
    condition(builder, field, :in, values)
  end

  @doc """
  Add a not-in-list condition.

  ## Examples

      Builder.new() |> Builder.nin(:status, ["deleted", "archived"])
  """
  @spec nin(t(), atom(), list()) :: t()
  def nin(%Builder{} = builder, field, values) when is_atom(field) and is_list(values) do
    condition(builder, field, :nin, values)
  end

  @doc """
  Add a regex pattern match condition.

  ## Examples

      Builder.new() |> Builder.regex(:email, "@example\\.com$")
  """
  @spec regex(t(), atom(), String.t()) :: t()
  def regex(%Builder{} = builder, field, pattern) when is_atom(field) and is_binary(pattern) do
    condition(builder, field, :regex, pattern)
  end

  @doc """
  Add an exists condition (checks if field is present).

  ## Examples

      Builder.new() |> Builder.exists(:metadata)
  """
  @spec exists(t(), atom()) :: t()
  def exists(%Builder{} = builder, field) when is_atom(field) do
    condition(builder, field, :exists, true)
  end

  @doc """
  Add a size condition (checks collection size).

  ## Examples

      Builder.new() |> Builder.size(:tags, 3)
  """
  @spec size(t(), atom(), non_neg_integer()) :: t()
  def size(%Builder{} = builder, field, size) when is_atom(field) and is_integer(size) do
    condition(builder, field, :size, size)
  end

  @doc """
  Add a contains condition (checks if collection contains value).

  ## Examples

      Builder.new() |> Builder.contains(:tags, "urgent")
  """
  @spec contains(t(), atom(), term()) :: t()
  def contains(%Builder{} = builder, field, value) when is_atom(field) do
    condition(builder, field, :contains, value)
  end

  # Logical Operators

  @doc """
  Add AND logical operator with nested conditions.

  ## Parameters
  - `builder` - Current builder instance
  - `conditions` - List of conditions to AND together

  ## Examples

      Builder.new()
      |> Builder.and_where([
        Builder.condition(:type, :eq, "task"),
        Builder.condition(:status, :eq, "active")
      ])
  """
  @spec and_where(t(), [condition() | logical_condition()]) :: t()
  def and_where(%Builder{} = builder, conditions) when is_list(conditions) do
    logical_condition = {:and, conditions}
    %{builder | logical_operators: [logical_condition | builder.logical_operators]}
  end

  @doc """
  Add OR logical operator with nested conditions.

  ## Parameters
  - `builder` - Current builder instance
  - `conditions` - List of conditions to OR together

  ## Examples

      Builder.new()
      |> Builder.or_where([
        Builder.condition(:priority, :eq, "high"),
        Builder.condition(:urgent, :eq, true)
      ])
  """
  @spec or_where(t(), [condition() | logical_condition()]) :: t()
  def or_where(%Builder{} = builder, conditions) when is_list(conditions) do
    logical_condition = {:or, conditions}
    %{builder | logical_operators: [logical_condition | builder.logical_operators]}
  end

  @doc """
  Add NOT logical operator to negate conditions.

  ## Parameters
  - `builder` - Current builder instance
  - `conditions` - List of conditions to negate

  ## Examples

      Builder.new()
      |> Builder.not_where([
        Builder.condition(:status, :eq, "deleted")
      ])
  """
  @spec not_where(t(), [condition() | logical_condition()]) :: t()
  def not_where(%Builder{} = builder, conditions) when is_list(conditions) do
    logical_condition = {:not, conditions}
    %{builder | logical_operators: [logical_condition | builder.logical_operators]}
  end

  # Standalone logical operator helpers

  @doc """
  Create standalone OR condition for nesting.

  ## Examples

      Builder.new()
      |> Builder.and_where([
        Builder.or_([
          Builder.condition(:priority, :eq, "high"),
          Builder.condition(:urgent, :eq, true)
        ])
      ])
  """
  @spec or_([condition() | logical_condition()]) :: logical_condition()
  def or_(conditions) when is_list(conditions), do: {:or, conditions}

  @doc """
  Create standalone AND condition for nesting.

  ## Examples

      Builder.new()
      |> Builder.or_where([
        Builder.and_([
          Builder.condition(:type, :eq, "task"),
          Builder.condition(:status, :eq, "active")
        ])
      ])
  """
  @spec and_([condition() | logical_condition()]) :: logical_condition()
  def and_(conditions) when is_list(conditions), do: {:and, conditions}

  @doc """
  Create standalone NOT condition for nesting.

  ## Examples

      Builder.new()
      |> Builder.and_where([
        Builder.not_([
          Builder.condition(:status, :eq, "deleted")
        ])
      ])
  """
  @spec not_([condition() | logical_condition()]) :: logical_condition()
  def not_(conditions) when is_list(conditions), do: {:not, conditions}

  # Memory Tier Filtering

  @doc """
  Filter query to specific memory tier(s).

  ## Parameters
  - `builder` - Current builder instance
  - `tier` - Single tier or list of tiers to query

  ## Examples

      # Single tier
      Builder.new() |> Builder.memory_tier(:hot)

      # Multiple tiers
      Builder.new() |> Builder.memory_tier([:hot, :warm])
  """
  @spec memory_tier(t(), memory_tier() | [memory_tier()]) :: t()
  def memory_tier(%Builder{} = builder, tier) when is_atom(tier) do
    memory_tier(builder, [tier])
  end

  def memory_tier(%Builder{} = builder, tiers) when is_list(tiers) do
    valid_tiers = [:hot, :warm, :cold, :pattern, :stats]
    validated_tiers = Enum.filter(tiers, &(&1 in valid_tiers))
    %{builder | memory_tiers: validated_tiers}
  end

  @doc """
  Alias for memory_tier/2 (plural form).

  ## Examples

      Builder.new() |> Builder.memory_tiers([:hot, :warm])
  """
  @spec memory_tiers(t(), [memory_tier()]) :: t()
  def memory_tiers(%Builder{} = builder, tiers) when is_list(tiers) do
    memory_tier(builder, tiers)
  end

  # Temporal Filtering

  @doc """
  Filter to frames created within the last N hours.

  ## Examples

      Builder.new() |> Builder.within_hours(24)
  """
  @spec within_hours(t(), non_neg_integer()) :: t()
  def within_hours(%Builder{} = builder, hours) when is_integer(hours) and hours > 0 do
    cutoff =
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-hours * 3600, :second)

    %{builder | temporal_filters: Map.put(builder.temporal_filters, :since, cutoff)}
  end

  @doc """
  Filter to frames created within the last N days.

  ## Examples

      Builder.new() |> Builder.within_days(7)
  """
  @spec within_days(t(), non_neg_integer()) :: t()
  def within_days(%Builder{} = builder, days) when is_integer(days) and days > 0 do
    cutoff =
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days * 86_400, :second)

    %{builder | temporal_filters: Map.put(builder.temporal_filters, :since, cutoff)}
  end

  @doc """
  Filter to frames created since a specific datetime.

  ## Examples

      Builder.new() |> Builder.since(~U[2024-01-01 00:00:00Z])
  """
  @spec since(t(), DateTime.t()) :: t()
  def since(%Builder{} = builder, %DateTime{} = datetime) do
    %{builder | temporal_filters: Map.put(builder.temporal_filters, :since, datetime)}
  end

  @doc """
  Filter to frames created until a specific datetime.

  ## Examples

      Builder.new() |> Builder.until(~U[2024-12-31 23:59:59Z])
  """
  @spec until(t(), DateTime.t()) :: t()
  def until(%Builder{} = builder, %DateTime{} = datetime) do
    %{builder | temporal_filters: Map.put(builder.temporal_filters, :until, datetime)}
  end

  # Aggregations

  @doc """
  Add aggregation to query.

  ## Parameters
  - `builder` - Current builder instance
  - `type` - Aggregation type (:count, :sum, :avg, :min, :max)
  - `field` - Field to aggregate (nil for count)
  - `alias_name` - Optional alias for aggregation result

  ## Examples

      Builder.new()
      |> Builder.aggregate(:count, nil)
      |> Builder.aggregate(:avg, :response_time_ms, :avg_response)
  """
  @spec aggregate(t(), atom(), atom() | nil, atom() | nil) :: t()
  def aggregate(%Builder{} = builder, type, field, alias_name \\ nil)
      when type in [:count, :sum, :avg, :min, :max] do
    aggregation = {type, field, alias_name}
    %{builder | aggregations: [aggregation | builder.aggregations]}
  end

  @doc """
  Add count aggregation (convenience wrapper for aggregate/4).

  ## Examples

      Builder.new() |> Builder.count()
      Builder.new() |> Builder.count(:total)
  """
  @spec count(t()) :: t()
  def count(%Builder{} = builder) do
    aggregate(builder, :count, nil, :count)
  end

  @spec count(t(), atom()) :: t()
  def count(%Builder{} = builder, alias_name) when is_atom(alias_name) do
    aggregate(builder, :count, nil, alias_name)
  end

  @doc """
  Add sum aggregation (convenience wrapper for aggregate/4).

  ## Examples

      Builder.new() |> Builder.sum(:amount)
  """
  @spec sum(t(), atom()) :: t()
  def sum(%Builder{} = builder, field) when is_atom(field) do
    default_alias = aggregate_alias(:sum, field)
    aggregate(builder, :sum, field, default_alias)
  end

  @doc """
  Add avg aggregation (convenience wrapper for aggregate/4).

  ## Examples

      Builder.new() |> Builder.avg(:score)
  """
  @spec avg(t(), atom()) :: t()
  def avg(%Builder{} = builder, field) when is_atom(field) do
    default_alias = aggregate_alias(:avg, field)
    aggregate(builder, :avg, field, default_alias)
  end

  @doc """
  Add min aggregation (convenience wrapper for aggregate/4).

  ## Examples

      Builder.new() |> Builder.min(:price)
  """
  @spec min(t(), atom()) :: t()
  def min(%Builder{} = builder, field) when is_atom(field) do
    default_alias = aggregate_alias(:min, field)
    aggregate(builder, :min, field, default_alias)
  end

  @doc """
  Add max aggregation (convenience wrapper for aggregate/4).

  ## Examples

      Builder.new() |> Builder.max(:temperature)
  """
  @spec max(t(), atom()) :: t()
  def max(%Builder{} = builder, field) when is_atom(field) do
    default_alias = aggregate_alias(:max, field)
    aggregate(builder, :max, field, default_alias)
  end

  @doc """
  Group results by field(s).

  ## Examples

      Builder.new()
      |> Builder.aggregate(:count, nil)
      |> Builder.group_by(:agent_id)

      Builder.new()
      |> Builder.aggregate(:avg, :response_time)
      |> Builder.group_by([:agent_id, :task_type])
  """
  @spec group_by(t(), atom() | [atom()]) :: t()
  def group_by(%Builder{} = builder, field) when is_atom(field) do
    group_by(builder, [field])
  end

  def group_by(%Builder{} = builder, fields) when is_list(fields) do
    %{builder | grouping: fields}
  end

  # Ordering & Pagination

  @doc """
  Order results by field in specified direction.

  ## Examples

      Builder.new()
      |> Builder.order_by(:created_at, :desc)
      |> Builder.order_by(:priority, :asc)
  """
  @spec order_by(t(), atom(), order_direction()) :: t()
  def order_by(%Builder{} = builder, field, direction \\ :asc)
      when is_atom(field) and direction in [:asc, :desc] do
    ordering = {field, direction}
    %{builder | ordering: builder.ordering ++ [ordering]}
  end

  @doc """
  Limit number of results returned.

  ## Examples

      Builder.new() |> Builder.limit(100)
  """
  @spec limit(t(), non_neg_integer()) :: t()
  def limit(%Builder{} = builder, count) when is_integer(count) and count >= 0 do
    %{builder | limit: count}
  end

  @doc """
  Skip N results (for pagination).

  ## Examples

      Builder.new()
      |> Builder.limit(50)
      |> Builder.skip(100)  # Page 3
  """
  @spec skip(t(), non_neg_integer()) :: t()
  def skip(%Builder{} = builder, count) when is_integer(count) and count >= 0 do
    %{builder | skip: count}
  end

  # Full-text Search

  @doc """
  Add full-text search query.

  ## Parameters
  - `builder` - Current builder instance
  - `query` - Search query string
  - `opts` - Search options (boost, min_score, fields, etc.)

  ## Examples

      Builder.new()
      |> Builder.search("entity analysis", boost: 2.0)
      |> Builder.min_score(0.5)
  """
  @spec search(t(), String.t(), keyword()) :: t()
  def search(%Builder{} = builder, query_string, opts \\ []) when is_binary(query_string) do
    builder
    |> Map.put(:search_query, query_string)
    |> Map.put(:search_options, Map.merge(builder.search_options, Map.new(opts)))
  end

  @doc """
  Set minimum score for search results.

  ## Examples

      Builder.new()
      |> Builder.search("investigation")
      |> Builder.min_score(0.7)
  """
  @spec min_score(t(), float()) :: t()
  def min_score(%Builder{} = builder, score)
      when is_float(score) and score >= 0.0 and score <= 1.0 do
    Map.put(builder, :search_options, Map.put(builder.search_options, :min_score, score))
  end

  # Validation & Compilation

  @doc """
  Validate the query builder and ensure all constraints are met.

  ## Returns
  - `{:ok, builder}` - Validation passed
  - `{:error, reasons}` - Validation failed with reasons

  ## Examples

      {:ok, validated_builder} = Builder.new()
      |> Builder.where(:type, "task")
      |> Builder.validate()
  """
  # Valid operators for condition validation
  @valid_operators [:eq, :ne, :gt, :gte, :lt, :lte, :in, :nin, :regex, :exists, :size, :contains]

  # Valid memory tiers for tier validation
  @valid_memory_tiers [:hot, :warm, :cold, :pattern, :stats]

  @spec validate(t()) :: {:ok, t()} | {:error, [String.t()]}
  def validate(%Builder{} = builder) do
    errors = []

    # Validate conditions exist (skip if search_query is present)
    errors =
      if builder.conditions == [] and builder.logical_operators == [] and
           builder.search_query == nil do
        ["Query must have at least one condition or search query" | errors]
      else
        errors
      end

    # Validate condition operators (PLAT-12050)
    errors = validate_condition_operators(builder.conditions, errors)

    # Validate memory tiers (PLAT-12051)
    errors = validate_memory_tiers(builder.memory_tiers, errors)

    # Validate aggregations
    errors =
      if builder.aggregations != [] and builder.grouping == [] do
        ["Aggregations require GROUP BY clause" | errors]
      else
        errors
      end

    # Validate pagination - negative limit (PLAT-12052)
    errors =
      case builder.limit do
        nil ->
          errors

        limit when is_integer(limit) and limit < 0 ->
          ["LIMIT must be a non-negative integer, got: #{limit}" | errors]

        _ ->
          errors
      end

    # Validate pagination - skip without limit
    errors =
      if builder.skip != nil and builder.limit == nil do
        ["SKIP requires LIMIT to be set" | errors]
      else
        errors
      end

    # Validate skip is non-negative
    errors =
      case builder.skip do
        nil ->
          errors

        skip when is_integer(skip) and skip < 0 ->
          ["SKIP must be a non-negative integer, got: #{skip}" | errors]

        _ ->
          errors
      end

    # Validate temporal filters
    errors =
      case {Map.get(builder.temporal_filters, :since), Map.get(builder.temporal_filters, :until)} do
        {%DateTime{} = since, %DateTime{} = until} ->
          if DateTime.compare(since, until) == :gt do
            ["SINCE date must be before UNTIL date" | errors]
          else
            errors
          end

        _ ->
          errors
      end

    case errors do
      [] -> {:ok, %{builder | validated: true}}
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  # Validates that all condition operators are valid
  @spec validate_condition_operators([condition()], [String.t()]) :: [String.t()]
  defp validate_condition_operators(conditions, errors) do
    invalid_ops =
      conditions
      |> Enum.filter(fn {_field, op, _value} -> op not in @valid_operators end)
      |> Enum.map(fn {field, op, _value} -> {field, op} end)

    case invalid_ops do
      [] ->
        errors

      invalid ->
        messages =
          Enum.map(invalid, fn {field, op} ->
            "Invalid operator '#{op}' for field '#{field}'. Valid operators: #{inspect(@valid_operators)}"
          end)

        messages ++ errors
    end
  end

  # Validates that all memory tiers are valid
  @spec validate_memory_tiers([memory_tier()], [String.t()]) :: [String.t()]
  defp validate_memory_tiers(tiers, errors) do
    invalid_tiers = Enum.filter(tiers, fn tier -> tier not in @valid_memory_tiers end)

    case invalid_tiers do
      [] ->
        errors

      invalid ->
        messages =
          Enum.map(invalid, fn tier ->
            "Invalid memory tier '#{tier}'. Valid tiers: #{inspect(@valid_memory_tiers)}"
          end)

        messages ++ errors
    end
  end

  @doc """
  Compile the query builder into executable query format.

  Automatically validates the query before compilation.

  ## Returns
  - `{:ok, compiled_query}` - Successfully compiled
  - `{:error, reasons}` - Compilation failed

  ## Examples

      {:ok, query} = Builder.new()
      |> Builder.where(:type, "investigation")
      |> Builder.compile()
  """
  @spec compile(t()) :: {:ok, map()} | {:error, term()}
  def compile(%Builder{} = builder) do
    with {:ok, validated_builder} <- validate(builder) do
      compiled = %{
        conditions: Enum.reverse(validated_builder.conditions),
        logical_operators: Enum.reverse(validated_builder.logical_operators),
        memory_tiers: validated_builder.memory_tiers,
        temporal_filters: validated_builder.temporal_filters,
        aggregations: Enum.reverse(validated_builder.aggregations),
        grouping: validated_builder.grouping,
        ordering: validated_builder.ordering,
        limit: validated_builder.limit,
        skip: validated_builder.skip,
        search_query: validated_builder.search_query,
        search_options: validated_builder.search_options
      }

      {:ok, compiled}
    end
  end

  @doc """
  Compile the query builder, raising on failure.

  Bang version of compile/1 that returns the compiled query directly
  or raises an ArgumentError on validation/compilation failure.

  ## Examples

      query = Builder.new()
      |> Builder.where(:type, "investigation")
      |> Builder.compile!()
  """
  @spec compile!(t()) :: map() | no_return()
  def compile!(%Builder{} = builder) do
    case compile(builder) do
      {:ok, compiled} ->
        compiled

      {:error, reasons} when is_list(reasons) ->
        raise ArgumentError, "Query compilation failed: #{Enum.join(reasons, ", ")}"

      {:error, reason} ->
        raise ArgumentError, "Query compilation failed: #{inspect(reason)}"
    end
  end

  # Helper Functions

  @doc """
  Get a human-readable representation of the query.

  ## Examples

      query = Builder.new()
      |> Builder.where(:type, "task")
      |> Builder.where(:status, "active")

      Builder.to_string(query)
      # Returns: "WHERE type = \"task\" AND status = \"active\""
  """
  @spec to_string(t()) :: String.t()
  def to_string(%Builder{} = builder) do
    parts = []

    # Conditions
    parts =
      if builder.conditions != [] do
        condition_str =
          builder.conditions
          |> Enum.reverse()
          |> Enum.map(&format_condition/1)
          |> Enum.join(" AND ")

        ["WHERE #{condition_str}" | parts]
      else
        parts
      end

    # Logical operators
    parts =
      if builder.logical_operators != [] do
        logical_str =
          builder.logical_operators
          |> Enum.reverse()
          |> Enum.map(&format_logical_condition/1)
          |> Enum.join(" ")

        [logical_str | parts]
      else
        parts
      end

    # Memory tiers
    parts =
      if builder.memory_tiers != [:hot, :warm, :cold] do
        tier_str = builder.memory_tiers |> Enum.map(&Atom.to_string/1) |> Enum.join(", ")
        ["MEMORY TIERS [#{tier_str}]" | parts]
      else
        parts
      end

    # Temporal filters
    parts =
      case builder.temporal_filters do
        %{since: since, until: until_time} ->
          ["BETWEEN #{format_datetime(since)} AND #{format_datetime(until_time)}" | parts]

        %{since: since} ->
          ["SINCE #{format_datetime(since)}" | parts]

        %{until: until_time} ->
          ["UNTIL #{format_datetime(until_time)}" | parts]

        _ ->
          parts
      end

    # Aggregations
    parts =
      if builder.aggregations != [] do
        agg_str =
          builder.aggregations
          |> Enum.reverse()
          |> Enum.map(&format_aggregation/1)
          |> Enum.join(", ")

        ["AGGREGATE #{agg_str}" | parts]
      else
        parts
      end

    # Grouping
    parts =
      if builder.grouping != [] do
        group_str = builder.grouping |> Enum.map(&Atom.to_string/1) |> Enum.join(", ")
        ["GROUP BY #{group_str}" | parts]
      else
        parts
      end

    # Ordering
    parts =
      if builder.ordering != [] do
        order_str =
          builder.ordering
          |> Enum.map(fn {field, dir} -> "#{field} #{String.upcase(Atom.to_string(dir))}" end)
          |> Enum.join(", ")

        ["ORDER BY #{order_str}" | parts]
      else
        parts
      end

    # Pagination
    parts =
      case {builder.limit, builder.skip} do
        {nil, nil} -> parts
        {limit, nil} -> ["LIMIT #{limit}" | parts]
        {limit, skip} -> ["LIMIT #{limit} SKIP #{skip}" | parts]
      end

    Enum.reverse(parts) |> Enum.join(" ")
  end

  # Private Helpers

  defp format_condition({field, operator, value}) do
    op_str =
      case operator do
        :eq -> "="
        :ne -> "!="
        :gt -> ">"
        :gte -> ">="
        :lt -> "<"
        :lte -> "<="
        :in -> "IN"
        :nin -> "NOT IN"
        :regex -> "MATCHES"
        :exists -> "EXISTS"
        :size -> "SIZE"
        :contains -> "CONTAINS"
      end

    value_str = format_value(value)
    "#{field} #{op_str} #{value_str}"
  end

  defp format_logical_condition({:and, conditions}) do
    formatted = Enum.map(conditions, &format_nested_condition/1)
    "(#{Enum.join(formatted, " AND ")})"
  end

  defp format_logical_condition({:or, conditions}) do
    formatted = Enum.map(conditions, &format_nested_condition/1)
    "(#{Enum.join(formatted, " OR ")})"
  end

  defp format_logical_condition({:not, conditions}) do
    formatted = Enum.map(conditions, &format_nested_condition/1)
    "NOT (#{Enum.join(formatted, " AND ")})"
  end

  defp format_nested_condition({field, operator, value}) do
    format_condition({field, operator, value})
  end

  defp format_nested_condition({logical_op, _conditions} = logical_condition)
       when logical_op in [:and, :or, :not] do
    format_logical_condition(logical_condition)
  end

  defp format_value(value) when is_binary(value), do: "\"#{value}\""
  defp format_value(value) when is_atom(value), do: ":#{value}"

  defp format_value(value) when is_list(value),
    do: "[#{Enum.map(value, &format_value/1) |> Enum.join(", ")}]"

  defp format_value(value), do: inspect(value)

  defp format_datetime(%DateTime{} = dt), do: DateTime.to_iso8601(dt)

  defp format_aggregation({type, nil, nil}), do: "#{String.upcase(Atom.to_string(type))}(*)"

  defp format_aggregation({type, field, nil}),
    do: "#{String.upcase(Atom.to_string(type))}(#{field})"

  defp format_aggregation({type, field, alias_name}),
    do: "#{String.upcase(Atom.to_string(type))}(#{field}) AS #{alias_name}"

  # Memory-safe atom generation for aggregate aliases.
  # This is safe because agg_type is one of [:sum, :avg, :min, :max, :count]
  # and field is already an atom from the guard clause.
  @allowed_aggregates [:sum, :avg, :min, :max, :count]
  defp aggregate_alias(agg_type, field) when agg_type in @allowed_aggregates and is_atom(field) do
    :"#{agg_type}_#{field}"
  end
end
