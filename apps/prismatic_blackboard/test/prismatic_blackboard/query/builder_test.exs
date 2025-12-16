defmodule PrismaticBlackboard.Query.BuilderTest do
  use ExUnit.Case, async: true

  alias PrismaticBlackboard.Query.Builder

  doctest PrismaticBlackboard.Query.Builder

  describe "new/0" do
    test "creates empty query builder" do
      builder = Builder.new()

      assert builder.conditions == []
      assert builder.logical_operators == []
      # Default memory_tiers is [:hot, :warm, :cold] - query all tiers by default
      assert builder.memory_tiers == [:hot, :warm, :cold]
      assert builder.temporal_filters == %{}
      assert builder.aggregations == []
      assert builder.ordering == []
      assert builder.limit == nil
      assert builder.skip == nil
      assert builder.search_query == nil
    end
  end

  describe "where/2 and where/3" do
    test "adds equality condition with where/2" do
      builder = Builder.new() |> Builder.where(:status, "active")

      assert builder.conditions == [{:status, :eq, "active"}]
    end

    test "adds custom operator condition with where/3" do
      builder = Builder.new() |> Builder.where(:age, :gt, 18)

      assert builder.conditions == [{:age, :gt, 18}]
    end

    test "chains multiple where conditions" do
      builder =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.where(:priority, :gte, "high")

      assert length(builder.conditions) == 2
      assert {:status, :eq, "active"} in builder.conditions
      assert {:priority, :gte, "high"} in builder.conditions
    end
  end

  describe "comparison operators" do
    test "eq operator" do
      builder = Builder.new() |> Builder.eq(:name, "Alice")
      assert builder.conditions == [{:name, :eq, "Alice"}]
    end

    test "ne operator" do
      builder = Builder.new() |> Builder.ne(:status, "deleted")
      assert builder.conditions == [{:status, :ne, "deleted"}]
    end

    test "gt operator" do
      builder = Builder.new() |> Builder.gt(:age, 21)
      assert builder.conditions == [{:age, :gt, 21}]
    end

    test "gte operator" do
      builder = Builder.new() |> Builder.gte(:score, 90)
      assert builder.conditions == [{:score, :gte, 90}]
    end

    test "lt operator" do
      builder = Builder.new() |> Builder.lt(:temperature, 100)
      assert builder.conditions == [{:temperature, :lt, 100}]
    end

    test "lte operator" do
      builder = Builder.new() |> Builder.lte(:price, 50)
      assert builder.conditions == [{:price, :lte, 50}]
    end

    test "in operator" do
      builder = Builder.new() |> Builder.in(:category, ["tech", "science"])
      assert builder.conditions == [{:category, :in, ["tech", "science"]}]
    end

    test "nin (not in) operator" do
      builder = Builder.new() |> Builder.nin(:status, ["deleted", "archived"])
      assert builder.conditions == [{:status, :nin, ["deleted", "archived"]}]
    end

    test "regex operator" do
      builder = Builder.new() |> Builder.regex(:email, "@example\\.com$")
      assert builder.conditions == [{:email, :regex, "@example\\.com$"}]
    end

    test "exists operator" do
      builder = Builder.new() |> Builder.exists(:metadata)
      assert builder.conditions == [{:metadata, :exists, true}]
    end

    test "size operator" do
      builder = Builder.new() |> Builder.size(:tags, 3)
      assert builder.conditions == [{:tags, :size, 3}]
    end

    test "contains operator" do
      builder = Builder.new() |> Builder.contains(:tags, "urgent")
      assert builder.conditions == [{:tags, :contains, "urgent"}]
    end
  end

  describe "logical operators" do
    test "and_ operator" do
      conditions = [
        Builder.condition(:status, :eq, "active"),
        Builder.condition(:priority, :gte, "high")
      ]

      builder = Builder.new() |> Builder.and_where(conditions)

      assert builder.logical_operators == [{:and, conditions}]
    end

    test "or_ operator" do
      conditions = [
        Builder.condition(:urgent, true),
        Builder.condition(:priority, :eq, "critical")
      ]

      builder = Builder.new() |> Builder.or_where(conditions)

      assert builder.logical_operators == [{:or, conditions}]
    end

    test "not_ operator" do
      conditions = [Builder.condition(:status, :eq, "deleted")]

      builder = Builder.new() |> Builder.not_where(conditions)

      assert builder.logical_operators == [{:not, conditions}]
    end

    test "nested logical operators" do
      inner_or =
        Builder.or_([
          Builder.condition(:urgent, true),
          Builder.condition(:priority, :eq, "high")
        ])

      builder =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.and_where([inner_or])

      assert length(builder.logical_operators) == 1
      [{:and, [nested_or]}] = builder.logical_operators
      assert {:or, _} = nested_or
    end
  end

  describe "memory tier selection" do
    test "memory_tier/2 sets single tier" do
      builder = Builder.new() |> Builder.memory_tier(:hot)
      assert builder.memory_tiers == [:hot]
    end

    test "memory_tiers/2 sets multiple tiers" do
      builder = Builder.new() |> Builder.memory_tiers([:hot, :warm])
      assert builder.memory_tiers == [:hot, :warm]
    end

    test "memory tier validation" do
      # Invalid tiers are filtered out (not raised)
      builder = Builder.new() |> Builder.memory_tier(:invalid_tier)
      # Invalid tier is ignored, no tiers set
      assert builder.memory_tiers == []

      # Valid tiers are accepted
      builder2 = Builder.new() |> Builder.memory_tier(:hot)
      assert builder2.memory_tiers == [:hot]
    end
  end

  describe "temporal filters" do
    test "within_hours/2" do
      builder = Builder.new() |> Builder.within_hours(24)

      assert Map.has_key?(builder.temporal_filters, :since)
      since = builder.temporal_filters.since
      now = DateTime.utc_now()

      diff_hours = DateTime.diff(now, since, :hour)
      # Allow 1 hour tolerance
      assert diff_hours >= 23 and diff_hours <= 25
    end

    test "within_days/2" do
      builder = Builder.new() |> Builder.within_days(7)

      assert Map.has_key?(builder.temporal_filters, :since)
      since = builder.temporal_filters.since
      now = DateTime.utc_now()

      diff_days = DateTime.diff(now, since, :day)
      # Allow 1 day tolerance
      assert diff_days >= 6 and diff_days <= 8
    end

    test "since/2" do
      past = DateTime.utc_now() |> DateTime.add(-3600, :second)
      builder = Builder.new() |> Builder.since(past)

      assert builder.temporal_filters.since == past
    end

    test "until/2" do
      future = DateTime.utc_now() |> DateTime.add(3600, :second)
      builder = Builder.new() |> Builder.until(future)

      assert builder.temporal_filters.until == future
    end

    test "combined since and until" do
      past = DateTime.utc_now() |> DateTime.add(-7200, :second)
      future = DateTime.utc_now() |> DateTime.add(3600, :second)

      builder =
        Builder.new()
        |> Builder.since(past)
        |> Builder.until(future)

      assert builder.temporal_filters.since == past
      assert builder.temporal_filters.until == future
    end
  end

  describe "aggregations" do
    test "count/1" do
      builder = Builder.new() |> Builder.count()
      assert builder.aggregations == [{:count, nil, :count}]
    end

    test "count/2 with alias" do
      builder = Builder.new() |> Builder.count(:total)
      assert builder.aggregations == [{:count, nil, :total}]
    end

    test "sum/2" do
      builder = Builder.new() |> Builder.sum(:amount)
      assert builder.aggregations == [{:sum, :amount, :sum_amount}]
    end

    test "avg/2" do
      builder = Builder.new() |> Builder.avg(:score)
      assert builder.aggregations == [{:avg, :score, :avg_score}]
    end

    test "min/2" do
      builder = Builder.new() |> Builder.min(:price)
      assert builder.aggregations == [{:min, :price, :min_price}]
    end

    test "max/2" do
      builder = Builder.new() |> Builder.max(:temperature)
      assert builder.aggregations == [{:max, :temperature, :max_temperature}]
    end

    test "group_by/2" do
      builder = Builder.new() |> Builder.group_by(:category)
      assert builder.grouping == [:category]
    end

    test "multiple aggregations" do
      builder =
        Builder.new()
        |> Builder.count(:total)
        |> Builder.avg(:score)
        |> Builder.max(:temperature)

      assert length(builder.aggregations) == 3
    end
  end

  describe "ordering" do
    test "order_by/3 with default ascending" do
      builder = Builder.new() |> Builder.order_by(:created_at)
      assert builder.ordering == [{:created_at, :asc}]
    end

    test "order_by/3 with descending" do
      builder = Builder.new() |> Builder.order_by(:priority, :desc)
      assert builder.ordering == [{:priority, :desc}]
    end

    test "multiple order_by clauses" do
      builder =
        Builder.new()
        |> Builder.order_by(:priority, :desc)
        |> Builder.order_by(:created_at, :asc)

      assert builder.ordering == [{:priority, :desc}, {:created_at, :asc}]
    end

    test "order_by validation" do
      assert_raise FunctionClauseError, fn ->
        Builder.new() |> Builder.order_by(:field, :invalid_direction)
      end
    end
  end

  describe "pagination" do
    test "limit/2" do
      builder = Builder.new() |> Builder.limit(50)
      assert builder.limit == 50
    end

    test "skip/2" do
      builder = Builder.new() |> Builder.skip(100)
      assert builder.skip == 100
    end

    test "combined limit and skip" do
      builder =
        Builder.new()
        |> Builder.skip(100)
        |> Builder.limit(50)

      assert builder.skip == 100
      assert builder.limit == 50
    end

    test "limit validation for non-negative integers" do
      # 0 is allowed (matches no results)
      builder = Builder.new() |> Builder.limit(0)
      assert builder.limit == 0

      # Negative numbers raise FunctionClauseError
      assert_raise FunctionClauseError, fn ->
        Builder.new() |> Builder.limit(-1)
      end
    end

    test "skip validation for non-negative integers" do
      assert_raise FunctionClauseError, fn ->
        Builder.new() |> Builder.skip(-1)
      end
    end
  end

  describe "search" do
    test "search/2 with query string" do
      builder = Builder.new() |> Builder.search("important document")
      assert builder.search_query == "important document"
    end

    test "search/3 with options" do
      builder = Builder.new() |> Builder.search("test", fields: [:title, :content])

      assert builder.search_query == "test"
      assert builder.search_options == %{fields: [:title, :content]}
    end

    test "search with fuzzy matching option" do
      builder = Builder.new() |> Builder.search("query", fuzzy: true, max_distance: 2)

      assert builder.search_options == %{fuzzy: true, max_distance: 2}
    end
  end

  describe "compile/1" do
    test "compiles simple query" do
      builder =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.limit(10)

      {:ok, compiled} = Builder.compile(builder)

      assert compiled.conditions == [{:status, :eq, "active"}]
      assert compiled.limit == 10
    end

    test "compiles complex query with all features" do
      builder =
        Builder.new()
        |> Builder.where(:type, "investigation")
        |> Builder.gte(:priority, "high")
        |> Builder.or_where([
          Builder.condition(:urgent, true),
          Builder.condition(:status, :eq, "critical")
        ])
        |> Builder.memory_tiers([:hot, :warm])
        |> Builder.within_hours(24)
        |> Builder.count(:total)
        |> Builder.avg(:duration)
        |> Builder.group_by(:type)
        |> Builder.order_by(:created_at, :desc)
        |> Builder.limit(50)

      {:ok, compiled} = Builder.compile(builder)

      assert length(compiled.conditions) == 2
      assert length(compiled.logical_operators) == 1
      assert compiled.memory_tiers == [:hot, :warm]
      assert Map.has_key?(compiled.temporal_filters, :since)
      assert length(compiled.aggregations) == 2
      assert compiled.grouping == [:type]
      assert compiled.ordering == [{:created_at, :desc}]
      assert compiled.limit == 50
    end

    test "compile returns error for invalid query" do
      # Empty query without conditions, search, or temporal filters
      builder = Builder.new()
      {:error, _reason} = Builder.compile(builder)
    end
  end

  describe "validate/1" do
    test "validates correct query" do
      builder =
        Builder.new()
        |> Builder.where(:status, "active")

      assert {:ok, validated_builder} = Builder.validate(builder)
      # Validated builder has `validated: true` set
      assert validated_builder.validated == true
      assert validated_builder.conditions == builder.conditions
    end

    test "returns error for invalid condition operator" do
      # Operator validation implemented (PLAT-12050)
      builder = %Builder{
        conditions: [{:field, :invalid_op, "value"}],
        logical_operators: [],
        memory_tiers: [],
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
      }

      {:error, reasons} = Builder.validate(builder)
      assert Enum.any?(reasons, &String.contains?(&1, "Invalid operator"))
    end

    test "returns error for invalid memory tier" do
      # Memory tier validation implemented (PLAT-12051)
      builder = %Builder{
        conditions: [{:status, :eq, "active"}],
        logical_operators: [],
        memory_tiers: [:invalid_tier],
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
      }

      {:error, reasons} = Builder.validate(builder)
      assert Enum.any?(reasons, &String.contains?(&1, "Invalid memory tier"))
    end

    test "returns error for negative limit" do
      # Negative limit validation implemented (PLAT-12052)
      builder = %Builder{
        conditions: [{:status, :eq, "active"}],
        logical_operators: [],
        memory_tiers: [],
        temporal_filters: %{},
        aggregations: [],
        ordering: [],
        limit: -1,
        skip: nil,
        grouping: [],
        search_query: nil,
        search_options: %{},
        search_terms: [],
        validated: false
      }

      {:error, reasons} = Builder.validate(builder)
      assert Enum.any?(reasons, &String.contains?(&1, "LIMIT must be a non-negative integer"))
    end
  end

  describe "to_string/1" do
    test "converts simple query to string" do
      builder =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.limit(10)

      string = Builder.to_string(builder)

      # String values are quoted in output
      assert string =~ "status = \"active\""
      assert string =~ "LIMIT 10"
    end

    test "converts complex query to readable string" do
      builder =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.gte(:priority, 5)
        |> Builder.memory_tier(:hot)
        |> Builder.order_by(:created_at, :desc)
        |> Builder.limit(20)

      string = Builder.to_string(builder)

      # String values are quoted, integers are not
      assert string =~ "type = \"task\""
      assert string =~ "priority >= 5"
      assert string =~ "MEMORY TIERS [hot]"
      assert string =~ "ORDER BY created_at DESC"
      assert string =~ "LIMIT 20"
    end

    test "includes logical operators in string representation" do
      builder =
        Builder.new()
        |> Builder.or_where([
          Builder.condition(:urgent, true),
          Builder.condition(:priority, :eq, "high")
        ])

      string = Builder.to_string(builder)

      assert string =~ "OR"
      # Boolean true is formatted as :true, string "high" is quoted
      assert string =~ "urgent = :true"
      assert string =~ "priority = \"high\""
    end
  end

  describe "condition/3 helper" do
    test "creates condition tuple" do
      condition = Builder.condition(:field, :eq, "value")
      assert condition == {:field, :eq, "value"}
    end

    test "accepts all valid operators" do
      operators = [:eq, :ne, :gt, :gte, :lt, :lte, :in, :nin, :regex, :exists, :size, :contains]

      for op <- operators do
        condition = Builder.condition(:field, op, "value")
        assert {:field, ^op, "value"} = condition
      end
    end
  end

  describe "chaining and fluent API" do
    test "demonstrates fluent API usage" do
      query =
        Builder.new()
        |> Builder.where(:type, "investigation")
        |> Builder.gte(:priority, "medium")
        |> Builder.or_where([
          Builder.condition(:urgent, true),
          Builder.condition(:deadline, :lt, DateTime.utc_now())
        ])
        |> Builder.memory_tiers([:hot, :warm])
        |> Builder.within_days(7)
        |> Builder.count()
        |> Builder.avg(:duration)
        |> Builder.order_by(:priority, :desc)
        |> Builder.order_by(:created_at, :desc)
        |> Builder.limit(100)
        |> Builder.skip(0)

      assert is_struct(query, Builder)
      assert length(query.conditions) == 2
      assert length(query.logical_operators) == 1
      assert query.memory_tiers == [:hot, :warm]
      assert Map.has_key?(query.temporal_filters, :since)
      assert length(query.aggregations) == 2
      assert length(query.ordering) == 2
      assert query.limit == 100
      assert query.skip == 0
    end
  end

  describe "edge cases" do
    test "empty query returns error" do
      # Validation requires at least one condition or search query
      builder = Builder.new()
      assert {:error, reasons} = Builder.validate(builder)
      assert is_list(reasons)
      assert "Query must have at least one condition or search query" in reasons
    end

    test "query with only aggregations returns error without group_by" do
      # Aggregations require either GROUP BY or conditions
      builder =
        Builder.new()
        |> Builder.count()
        |> Builder.sum(:amount)

      assert {:error, reasons} = Builder.validate(builder)
      assert is_list(reasons)
    end

    test "query with aggregations and group_by is valid" do
      # Aggregations with GROUP BY are valid
      builder =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.count()
        |> Builder.sum(:amount)
        |> Builder.group_by(:status)

      assert {:ok, _} = Builder.validate(builder)
    end

    test "query with only temporal filters returns error" do
      # Temporal filters alone are not sufficient
      builder = Builder.new() |> Builder.within_hours(1)
      assert {:error, reasons} = Builder.validate(builder)
      assert is_list(reasons)
    end

    test "query with temporal filters and conditions is valid" do
      builder =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.within_hours(1)

      assert {:ok, _} = Builder.validate(builder)
    end

    test "handles nil values in conditions" do
      builder = Builder.new() |> Builder.where(:optional_field, nil)
      assert builder.conditions == [{:optional_field, :eq, nil}]
    end

    test "handles empty lists in :in operator" do
      builder = Builder.new() |> Builder.in(:status, [])
      assert builder.conditions == [{:status, :in, []}]
    end
  end
end
