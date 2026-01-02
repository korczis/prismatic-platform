defmodule PrismaticClaude.Blackboard.QueryBuilder do
  @moduledoc """
  Fluent Query Builder for Blackboard Advanced Query Language.

  Provides a chainable, type-safe API for constructing complex queries
  against the Blackboard system.

  ## Features
  - Fluent, chainable API design
  - Type-safe query construction
  - Support for complex logical operators
  - Memory-tier specific queries
  - Temporal query expressions
  - Full-text search with scoring
  - Aggregation and grouping
  - Query validation and optimization hints

  ## Examples

      # Simple field query
      query = QueryBuilder.new()
      |> QueryBuilder.where(:type, "task_completion")
      |> QueryBuilder.where(:status, "success")

      # Complex logical query with OR conditions
      query = QueryBuilder.new()
      |> QueryBuilder.where(:type, "investigation")
      |> QueryBuilder.or_where([
        {:priority, :gte, "high"},
        {:urgent, :eq, true}
      ])

      # Memory-tier and temporal filtering
      query = QueryBuilder.new()
      |> QueryBuilder.memory_tier(:hot)
      |> QueryBuilder.within_hours(24)
      |> QueryBuilder.order_by(:created_at, :desc)

      # Full-text search with aggregation
      query = QueryBuilder.new()
      |> QueryBuilder.search("entity analysis", boost: 2.0)
      |> QueryBuilder.min_score(0.5)
      |> QueryBuilder.group_by(:type)
      |> QueryBuilder.limit(50)
  """

  defstruct [
    :conditions,
    :logical_operators,
    :memory_tiers,
    :temporal_filters,
    :search_terms,
    :ordering,
    :aggregations,
    :limits,
    :offsets,
    :scoring,
    :grouping,
    :having_conditions,
    :joins,
    :projections
  ]

  @type t :: %__MODULE__{
          conditions: [condition()],
          logical_operators: [logical_op()],
          memory_tiers: [atom()],
          temporal_filters: [temporal_filter()],
          search_terms: [search_term()],
          ordering: [order_spec()],
          aggregations: map(),
          limits: pos_integer() | nil,
          offsets: non_neg_integer() | nil,
          scoring: map() | nil,
          grouping: [atom()],
          having_conditions: [condition()],
          joins: [join_spec()],
          projections: [atom()] | nil
        }

  @type condition :: {atom(), operator(), term()}
  @type operator :: :eq | :ne | :gt | :gte | :lt | :lte | :in | :nin | :regex | :exists | :size | :contains
  @type logical_op :: {:and, [condition()]} | {:or, [condition()]} | {:not, condition()}
  @type temporal_filter ::
          {:within_hours, pos_integer()}
          | {:within_days, pos_integer()}
          | {:since, DateTime.t()}
          | {:until, DateTime.t()}
  @type search_term :: {String.t(), keyword()}
  @type order_spec :: {atom(), :asc | :desc}
  @type join_spec :: {atom(), atom(), atom()}

  @doc """
  Create a new QueryBuilder instance.

  ## Examples

      query = QueryBuilder.new()
  """
  @spec new() :: t()
  def new do
    %__MODULE__{
      conditions: [],
      logical_operators: [],
      memory_tiers: [:hot, :warm, :cold],  # Default to all tiers
      temporal_filters: [],
      search_terms: [],
      ordering: [],
      aggregations: %{},
      limits: nil,
      offsets: nil,
      scoring: nil,
      grouping: [],
      having_conditions: [],
      joins: [],
      projections: nil
    }
  end

  @doc """
  Add a WHERE condition.

  ## Parameters
  - `query` - QueryBuilder instance
  - `field` - Field to filter on
  - `operator_or_value` - Operator or direct value (assumes :eq)
  - `value` - Value for comparison (when operator provided)

  ## Examples

      query |> QueryBuilder.where(:type, "task")
      query |> QueryBuilder.where(:priority, :gte, "high")
      query |> QueryBuilder.where(:tags, :in, ["urgent", "important"])
  """
  @spec where(t(), atom(), operator() | term(), term() | nil) :: t()
  @doc """
  Executes where.

    iex> PrismaticClaude.Blackboard.QueryBuilder.where(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.where(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.where(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def where(query, field, operator_or_value, value \\ nil)

  def where(query, field, value, nil) do
    add_condition(query, {field, :eq, value})
  end

  def where(query, field, operator, value) do
    add_condition(query, {field, operator, value})
  end

  @doc """
  Add an AND WHERE condition (explicit logical operator).

  ## Examples

      query |> QueryBuilder.and_where(:status, "active")
      query |> QueryBuilder.and_where([
        {:priority, :gte, "high"},
        {:urgent, :eq, true}
      ])
  """
  @spec and_where(t(), atom() | [condition()], operator() | term(), term() | nil) :: t()
  @doc """
  Executes and where.

    iex> PrismaticClaude.Blackboard.QueryBuilder.and_where(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.and_where(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.and_where(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def and_where(query, conditions, operator \\ nil, value \\ nil)

  def and_where(query, conditions, nil, nil) when is_list(conditions) do
    add_logical_operator(query, {:and, conditions})
  end

  def and_where(query, field, operator_or_value, value) when is_atom(field) do
    condition = if value == nil do
      {field, :eq, operator_or_value}
    else
      {field, operator_or_value, value}
    end
    add_logical_operator(query, {:and, [condition]})
  end

  @doc """
  Add an OR WHERE condition.

  ## Examples

      query |> QueryBuilder.or_where([
        {:priority, :eq, "critical"},
        {:urgent, :eq, true}
      ])
  """
  @spec or_where(t(), [condition()]) :: t()
  @doc """
  Executes or where.

    iex> PrismaticClaude.Blackboard.QueryBuilder.or_where(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.or_where(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.or_where(arg_3, arg_3)
    result
  """
  def or_where(query, conditions) when is_list(conditions) do
    add_logical_operator(query, {:or, conditions})
  end

  @doc """
  Add a NOT WHERE condition.

  ## Examples

      query |> QueryBuilder.not_where(:status, "archived")
  """
  @spec not_where(t(), atom(), operator() | term(), term() | nil) :: t()
  @doc """
  Executes not where.

    iex> PrismaticClaude.Blackboard.QueryBuilder.not_where(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.not_where(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.not_where(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def not_where(query, field, operator_or_value, value \\ nil) do
    condition = if value == nil do
      {field, :eq, operator_or_value}
    else
      {field, operator_or_value, value}
    end
    add_logical_operator(query, {:not, condition})
  end

  @doc """
  Restrict query to specific memory tiers.

  ## Parameters
  - `query` - QueryBuilder instance
  - `tiers` - Memory tier or list of tiers (:hot, :warm, :cold)

  ## Examples

      query |> QueryBuilder.memory_tier(:hot)
      query |> QueryBuilder.memory_tiers([:hot, :warm])
  """
  @spec memory_tier(t(), atom()) :: t()
  @doc """
  Executes memory tier.

    iex> PrismaticClaude.Blackboard.QueryBuilder.memory_tier(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.memory_tier(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.memory_tier(arg_3, arg_3)
    result
  """
  def memory_tier(query, tier) when tier in [:hot, :warm, :cold] do
    %{query | memory_tiers: [tier]}
  end

  @spec memory_tiers(t(), [atom()]) :: t()
  @doc """
  Executes memory tiers.

    iex> PrismaticClaude.Blackboard.QueryBuilder.memory_tiers(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.memory_tiers(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.memory_tiers(arg_3, arg_3)
    result
  """
  def memory_tiers(query, tiers) when is_list(tiers) do
    valid_tiers = Enum.filter(tiers, &(&1 in [:hot, :warm, :cold]))
    %{query | memory_tiers: valid_tiers}
  end

  @doc """
  Filter by time range - within last N hours.

  ## Examples

      query |> QueryBuilder.within_hours(24)
  """
  @spec within_hours(t(), pos_integer()) :: t()
  @doc """
  Executes within hours.

    iex> PrismaticClaude.Blackboard.QueryBuilder.within_hours(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.within_hours(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.within_hours(arg_3, arg_3)
    result
  """
  def within_hours(query, hours) when hours > 0 do
    add_temporal_filter(query, {:within_hours, hours})
  end

  @doc """
  Filter by time range - within last N days.

  ## Examples

      query |> QueryBuilder.within_days(7)
  """
  @spec within_days(t(), pos_integer()) :: t()
  @doc """
  Executes within days.

    iex> PrismaticClaude.Blackboard.QueryBuilder.within_days(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.within_days(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.within_days(arg_3, arg_3)
    result
  """
  def within_days(query, days) when days > 0 do
    add_temporal_filter(query, {:within_days, days})
  end

  @doc """
  Filter by time range - since specific datetime.

  ## Examples

      query |> QueryBuilder.since(~U[2024-01-01 00:00:00Z])
  """
  @spec since(t(), DateTime.t()) :: t()
  @doc """
  Executes since.

    iex> PrismaticClaude.Blackboard.QueryBuilder.since(arg_1, ~D[2024-01-01])
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.since(arg_2, ~D[2024-01-02])
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.since(arg_3, ~D[2024-01-03])
    result
  """
  def since(query, datetime) do
    add_temporal_filter(query, {:since, datetime})
  end

  @doc """
  Filter by time range - until specific datetime.

  ## Examples

      query |> QueryBuilder.until(~U[2024-12-31 23:59:59Z])
  """
  @spec until(t(), DateTime.t()) :: t()
  @doc """
  Executes until.

    iex> PrismaticClaude.Blackboard.QueryBuilder.until(arg_1, ~D[2024-01-01])
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.until(arg_2, ~D[2024-01-02])
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.until(arg_3, ~D[2024-01-03])
    result
  """
  def until(query, datetime) do
    add_temporal_filter(query, {:until, datetime})
  end

  @doc """
  Add full-text search terms.

  ## Parameters
  - `query` - QueryBuilder instance
  - `text` - Search text
  - `opts` - Search options (boost, analyzer, etc.)

  ## Examples

      query |> QueryBuilder.search("entity analysis")
      query |> QueryBuilder.search("critical task", boost: 2.0, fuzzy: true)
  """
  @spec search(t(), String.t(), keyword()) :: t()
  @doc """
  Executes search.

    iex> PrismaticClaude.Blackboard.QueryBuilder.search(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.search(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.search(arg_3, arg_3, arg_3)
    result
  """
  def search(query, text, opts \\ []) when is_binary(text) do
    search_term = {text, opts}
    %{query | search_terms: [search_term | query.search_terms]}
  end

  @doc """
  Set minimum score for search results.

  ## Examples

      query |> QueryBuilder.min_score(0.5)
  """
  @spec min_score(t(), float()) :: t()
  @doc """
  Executes min score.

    iex> PrismaticClaude.Blackboard.QueryBuilder.min_score(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.min_score(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.min_score(arg_3, arg_3)
    result
  """
  def min_score(query, score) when is_number(score) and score >= 0 do
    scoring = query.scoring || %{}
    %{query | scoring: Map.put(scoring, :min_score, score)}
  end

  @doc """
  Add ordering to results.

  ## Examples

      query |> QueryBuilder.order_by(:created_at, :desc)
      query |> QueryBuilder.order_by(:priority)  # defaults to :asc
  """
  @spec order_by(t(), atom(), :asc | :desc) :: t()
  @doc """
  Executes order by.

    iex> PrismaticClaude.Blackboard.QueryBuilder.order_by(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.order_by(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.order_by(arg_3, arg_3, arg_3)
    result
  """
  def order_by(query, field, direction \\ :asc) when direction in [:asc, :desc] do
    order_spec = {field, direction}
    %{query | ordering: [order_spec | query.ordering]}
  end

  @doc """
  Limit number of results.

  ## Examples

      query |> QueryBuilder.limit(50)
  """
  @spec limit(t(), pos_integer()) :: t()
  @doc """
  Executes limit.

    iex> PrismaticClaude.Blackboard.QueryBuilder.limit(arg_1, 1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.limit(arg_2, 2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.limit(arg_3, 3)
    result
  """
  def limit(query, count) when is_integer(count) and count > 0 do
    %{query | limits: count}
  end

  @doc """
  Set offset for pagination.

  ## Examples

      query |> QueryBuilder.offset(100)
  """
  @spec offset(t(), non_neg_integer()) :: t()
  @doc """
  Executes offset.

    iex> PrismaticClaude.Blackboard.QueryBuilder.offset(arg_1, 1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.offset(arg_2, 2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.offset(arg_3, 3)
    result
  """
  def offset(query, count) when is_integer(count) and count >= 0 do
    %{query | offsets: count}
  end

  @doc """
  Group results by field(s).

  ## Examples

      query |> QueryBuilder.group_by(:type)
      query |> QueryBuilder.group_by([:type, :status])
  """
  @spec group_by(t(), atom() | [atom()]) :: t()
  @doc """
  Executes group by.

    iex> PrismaticClaude.Blackboard.QueryBuilder.group_by(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.group_by(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.group_by(arg_3, arg_3)
    result
  """
  def group_by(query, field) when is_atom(field) do
    %{query | grouping: [field]}
  end

  def group_by(query, fields) when is_list(fields) do
    %{query | grouping: fields}
  end

  @doc """
  Add aggregation function.

  ## Examples

      query |> QueryBuilder.count()
      query |> QueryBuilder.avg(:execution_time)
      query |> QueryBuilder.sum(:score)
  """
  @spec count(t()) :: t()
  @doc """
  Executes count.

    iex> PrismaticClaude.Blackboard.QueryBuilder.count(arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.count(arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.count(arg_3)
    result
  """
  def count(query) do
    add_aggregation(query, :count, true)
  end

  @spec avg(t(), atom()) :: t()
  @doc """
  Executes avg.

    iex> PrismaticClaude.Blackboard.QueryBuilder.avg(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.avg(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.avg(arg_3, arg_3)
    result
  """
  def avg(query, field) do
    add_aggregation(query, :avg, field)
  end

  @spec sum(t(), atom()) :: t()
  @doc """
  Executes sum.

    iex> PrismaticClaude.Blackboard.QueryBuilder.sum(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.sum(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.sum(arg_3, arg_3)
    result
  """
  def sum(query, field) do
    add_aggregation(query, :sum, field)
  end

  @spec max(t(), atom()) :: t()
  @doc """
  Executes max.

    iex> PrismaticClaude.Blackboard.QueryBuilder.max(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.max(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.max(arg_3, arg_3)
    result
  """
  def max(query, field) do
    add_aggregation(query, :max, field)
  end

  @spec min(t(), atom()) :: t()
  def min(query, field) do
    add_aggregation(query, :min, field)
  end

  @doc """
  Add HAVING condition (for aggregated results).

  ## Examples

      query
      |> QueryBuilder.group_by(:type)
      |> QueryBuilder.count()
      |> QueryBuilder.having(:count, :gt, 10)
  """
  @spec having(t(), atom(), operator(), term()) :: t()
  @doc """
  Executes having.

    iex> PrismaticClaude.Blackboard.QueryBuilder.having(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.having(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.having(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def having(query, field, operator, value) do
    condition = {field, operator, value}
    %{query | having_conditions: [condition | query.having_conditions]}
  end

  @doc """
  Select specific fields (projection).

  ## Examples

      query |> QueryBuilder.select([:id, :type, :created_at])
  """
  @spec select(t(), [atom()]) :: t()
  @doc """
  Executes select.

    iex> PrismaticClaude.Blackboard.QueryBuilder.select(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.select(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.select(arg_3, arg_3)
    result
  """
  def select(query, fields) when is_list(fields) do
    %{query | projections: fields}
  end

  @doc """
  Add join with another data source.

  ## Examples

      query |> QueryBuilder.join(:patterns, :id, :frame_id)
  """
  @spec join(t(), atom(), atom(), atom()) :: t()
  @doc """
  Executes join.

    iex> PrismaticClaude.Blackboard.QueryBuilder.join(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.join(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.join(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def join(query, table, local_field, foreign_field) do
    join_spec = {table, local_field, foreign_field}
    %{query | joins: [join_spec | query.joins]}
  end

  @doc """
  Compile QueryBuilder to executable query map.

  ## Examples

      {:ok, compiled} = QueryBuilder.compile(query)
  """
  @spec compile(t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes compile.

    iex> PrismaticClaude.Blackboard.QueryBuilder.compile(arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.compile(arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.compile(arg_3)
    result
  """
  def compile(query) do
    try do
      compiled = %{
        conditions: query.conditions,
        logical_operators: query.logical_operators,
        memory_tiers: query.memory_tiers,
        temporal_filters: query.temporal_filters,
        search_terms: query.search_terms,
        ordering: Enum.reverse(query.ordering),
        aggregations: query.aggregations,
        limits: query.limits,
        offsets: query.offsets,
        scoring: query.scoring,
        grouping: query.grouping,
        having_conditions: query.having_conditions,
        joins: Enum.reverse(query.joins),
        projections: query.projections
      }

      # Validate the compiled query
      case validate_query(compiled) do
        :ok -> {:ok, compiled}
        {:error, reason} -> {:error, reason}
      end
    rescue
      e -> {:error, {:compilation_error, Exception.message(e)}}
    end
  end

  @doc """
  Validate query for correctness and potential issues.

  ## Examples

      case QueryBuilder.validate(query) do
        :ok -> execute_query(query)
        {:error, reason} -> handle_error(reason)
      end
  """
  @spec validate(t()) :: :ok | {:error, term()}
  @doc """
  Executes validate.

    iex> PrismaticClaude.Blackboard.QueryBuilder.validate(arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.validate(arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryBuilder.validate(arg_3)
    result
  """
  def validate(query) do
    with {:ok, compiled} <- compile(query) do
      validate_query(compiled)
    end
  end

  # Private helper functions

  defp add_condition(query, condition) do
    %{query | conditions: [condition | query.conditions]}
  end

  defp add_logical_operator(query, logical_op) do
    %{query | logical_operators: [logical_op | query.logical_operators]}
  end

  defp add_temporal_filter(query, filter) do
    %{query | temporal_filters: [filter | query.temporal_filters]}
  end

  defp add_aggregation(query, type, field) do
    aggregations = Map.put(query.aggregations, type, field)
    %{query | aggregations: aggregations}
  end

  defp validate_query(compiled_query) do
    with :ok <- validate_memory_tiers(compiled_query.memory_tiers),
         :ok <- validate_conditions(compiled_query.conditions),
         :ok <- validate_temporal_filters(compiled_query.temporal_filters),
         :ok <- validate_ordering(compiled_query.ordering),
         :ok <- validate_aggregations(compiled_query.aggregations),
         :ok <- validate_pagination(compiled_query.limits, compiled_query.offsets) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp validate_memory_tiers(tiers) when is_list(tiers) do
    if Enum.all?(tiers, &(&1 in [:hot, :warm, :cold])) do
      :ok
    else
      {:error, {:invalid_memory_tiers, tiers}}
    end
  end

  defp validate_conditions(conditions) when is_list(conditions) do
    invalid_conditions = Enum.reject(conditions, &valid_condition?/1)

    if invalid_conditions == [] do
      :ok
    else
      {:error, {:invalid_conditions, invalid_conditions}}
    end
  end

  defp validate_temporal_filters(filters) when is_list(filters) do
    invalid_filters = Enum.reject(filters, &valid_temporal_filter?/1)

    if invalid_filters == [] do
      :ok
    else
      {:error, {:invalid_temporal_filters, invalid_filters}}
    end
  end

  defp validate_ordering(ordering) when is_list(ordering) do
    invalid_orders = Enum.reject(ordering, fn
      {field, direction} when is_atom(field) and direction in [:asc, :desc] -> false
      _ -> true
    end)

    if invalid_orders == [] do
      :ok
    else
      {:error, {:invalid_ordering, invalid_orders}}
    end
  end

  defp validate_aggregations(aggregations) when is_map(aggregations) do
    valid_agg_types = [:count, :sum, :avg, :min, :max, :distinct]
    invalid_aggs = Enum.reject(aggregations, fn {type, _field} -> type in valid_agg_types end)

    if invalid_aggs == [] do
      :ok
    else
      {:error, {:invalid_aggregations, invalid_aggs}}
    end
  end

  defp validate_pagination(limit, offset) do
    cond do
      limit != nil and (not is_integer(limit) or limit <= 0) ->
        {:error, {:invalid_limit, limit}}

      offset != nil and (not is_integer(offset) or offset < 0) ->
        {:error, {:invalid_offset, offset}}

      true ->
        :ok
    end
  end

  defp valid_condition?({field, operator, _value}) when is_atom(field) do
    operator in [:eq, :ne, :gt, :gte, :lt, :lte, :in, :nin, :regex, :exists, :size, :contains]
  end
  defp valid_condition?(_), do: false

  defp valid_temporal_filter?({:within_hours, hours}) when is_integer(hours) and hours > 0, do: true
  defp valid_temporal_filter?({:within_days, days}) when is_integer(days) and days > 0, do: true
  defp valid_temporal_filter?({:since, %DateTime{}}), do: true
  defp valid_temporal_filter?({:until, %DateTime{}}), do: true
  defp valid_temporal_filter?(_), do: false
end
