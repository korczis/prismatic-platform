defmodule PrismaticBlackboard.Query.BuilderPropertyTest do
  @moduledoc """
  Property-based tests for Blackboard Query Builder.

  Tests query construction invariants to ensure:
  - Fluent API produces consistent results
  - Query validation catches invalid configurations
  - Operator combinations work correctly
  - Pagination and ordering are consistent
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBlackboard.Query.Builder

  # Generator for field names
  defp field_name do
    member_of([
      :type,
      :status,
      :priority,
      :agent_id,
      :created_at,
      :score,
      :tags,
      :metadata,
      :name,
      :value
    ])
  end

  # Generator for comparison operators
  defp comparison_operator do
    member_of([:eq, :ne, :gt, :gte, :lt, :lte, :in, :nin, :regex, :exists, :size, :contains])
  end

  # Generator for field values based on type
  defp field_value do
    one_of([
      string(:alphanumeric, min_length: 1, max_length: 50),
      integer(-1000..1000),
      float(),
      boolean(),
      list_of(string(:alphanumeric, max_length: 20), max_length: 5)
    ])
  end

  # Generator for memory tiers
  defp memory_tier do
    member_of([:hot, :warm, :cold, :pattern, :stats])
  end

  # Generator for order direction
  defp order_direction do
    member_of([:asc, :desc])
  end

  # Generator for aggregation type
  defp aggregation_type do
    member_of([:count, :sum, :avg, :min, :max])
  end

  describe "builder creation properties" do
    property "new() always returns valid empty builder" do
      check all(_ <- constant(:ok), max_runs: 10) do
        builder = Builder.new()

        assert %Builder{} = builder
        assert builder.conditions == []
        assert builder.logical_operators == []
        assert builder.memory_tiers == [:hot, :warm, :cold]
        assert builder.temporal_filters == %{}
        assert builder.aggregations == []
        assert builder.ordering == []
        assert builder.limit == nil
        assert builder.skip == nil
      end
    end
  end

  describe "where clause properties" do
    property "where/3 adds equality condition" do
      check all(
              field <- field_name(),
              value <- field_value(),
              max_runs: 100
            ) do
        builder =
          Builder.new()
          |> Builder.where(field, value)

        assert length(builder.conditions) == 1
        [{actual_field, :eq, actual_value}] = builder.conditions
        assert actual_field == field
        assert actual_value == value
      end
    end

    property "where/4 adds condition with operator" do
      check all(
              field <- field_name(),
              op <- comparison_operator(),
              value <- field_value(),
              max_runs: 100
            ) do
        builder =
          Builder.new()
          |> Builder.where(field, op, value)

        assert length(builder.conditions) == 1
        [{actual_field, actual_op, actual_value}] = builder.conditions
        assert actual_field == field
        assert actual_op == op
        assert actual_value == value
      end
    end

    property "multiple where clauses accumulate" do
      check all(
              conditions <-
                list_of(tuple({field_name(), comparison_operator(), field_value()}),
                  min_length: 1,
                  max_length: 10
                ),
              max_runs: 50
            ) do
        builder =
          Enum.reduce(conditions, Builder.new(), fn {field, op, value}, acc ->
            Builder.where(acc, field, op, value)
          end)

        assert length(builder.conditions) == length(conditions)
      end
    end

    property "chained where clauses are associative" do
      check all(
              field1 <- field_name(),
              value1 <- field_value(),
              field2 <- field_name(),
              value2 <- field_value(),
              max_runs: 50
            ) do
        # Build in different orders
        builder1 =
          Builder.new()
          |> Builder.where(field1, value1)
          |> Builder.where(field2, value2)

        builder2 =
          Builder.new()
          |> Builder.where(field2, value2)
          |> Builder.where(field1, value1)

        # Both should have same number of conditions
        assert length(builder1.conditions) == length(builder2.conditions)
        assert length(builder1.conditions) == 2
      end
    end
  end

  describe "operator convenience function properties" do
    property "eq/3 is equivalent to where/3" do
      check all(
              field <- field_name(),
              value <- field_value(),
              max_runs: 50
            ) do
        builder1 = Builder.new() |> Builder.where(field, value)
        builder2 = Builder.new() |> Builder.eq(field, value)

        assert builder1.conditions == builder2.conditions
      end
    end

    property "ne/3 creates not-equal condition" do
      check all(
              field <- field_name(),
              value <- field_value(),
              max_runs: 50
            ) do
        builder = Builder.new() |> Builder.ne(field, value)

        [{_, op, _}] = builder.conditions
        assert op == :ne
      end
    end

    property "comparison operators produce correct operator" do
      operators = [
        {:gt, &Builder.gt/3},
        {:gte, &Builder.gte/3},
        {:lt, &Builder.lt/3},
        {:lte, &Builder.lte/3}
      ]

      check all(
              {expected_op, func} <- member_of(operators),
              field <- field_name(),
              value <- integer(-100..100),
              max_runs: 50
            ) do
        builder = func.(Builder.new(), field, value)

        [{_, actual_op, _}] = builder.conditions
        assert actual_op == expected_op
      end
    end

    property "in/3 requires list value" do
      check all(
              field <- field_name(),
              values <- list_of(field_value(), min_length: 1, max_length: 5),
              max_runs: 50
            ) do
        builder = Builder.in(Builder.new(), field, values)

        [{_, op, actual_values}] = builder.conditions
        assert op == :in
        assert is_list(actual_values)
      end
    end
  end

  describe "logical operator properties" do
    property "and_where/2 creates AND condition" do
      check all(
              conditions <-
                list_of(tuple({field_name(), comparison_operator(), field_value()}),
                  min_length: 1,
                  max_length: 3
                ),
              max_runs: 50
            ) do
        condition_list =
          Enum.map(conditions, fn {field, op, value} ->
            Builder.condition(field, op, value)
          end)

        builder =
          Builder.new()
          |> Builder.and_where(condition_list)

        assert length(builder.logical_operators) == 1
        [{:and, nested}] = builder.logical_operators
        assert length(nested) == length(conditions)
      end
    end

    property "or_where/2 creates OR condition" do
      check all(
              conditions <-
                list_of(tuple({field_name(), comparison_operator(), field_value()}),
                  min_length: 1,
                  max_length: 3
                ),
              max_runs: 50
            ) do
        condition_list =
          Enum.map(conditions, fn {field, op, value} ->
            Builder.condition(field, op, value)
          end)

        builder =
          Builder.new()
          |> Builder.or_where(condition_list)

        assert length(builder.logical_operators) == 1
        [{:or, _}] = builder.logical_operators
      end
    end

    property "not_where/2 creates NOT condition" do
      check all(
              conditions <-
                list_of(tuple({field_name(), comparison_operator(), field_value()}),
                  min_length: 1,
                  max_length: 3
                ),
              max_runs: 50
            ) do
        condition_list =
          Enum.map(conditions, fn {field, op, value} ->
            Builder.condition(field, op, value)
          end)

        builder =
          Builder.new()
          |> Builder.not_where(condition_list)

        assert length(builder.logical_operators) == 1
        [{:not, _}] = builder.logical_operators
      end
    end

    property "standalone condition helpers return tuples" do
      check all(
              field <- field_name(),
              op <- comparison_operator(),
              value <- field_value(),
              max_runs: 50
            ) do
        condition = Builder.condition(field, op, value)
        assert {^field, ^op, ^value} = condition
      end
    end
  end

  describe "memory tier properties" do
    property "memory_tier/2 with atom sets single tier" do
      check all(tier <- memory_tier(), max_runs: 30) do
        builder = Builder.new() |> Builder.memory_tier(tier)

        assert builder.memory_tiers == [tier]
      end
    end

    property "memory_tier/2 with list sets multiple tiers" do
      check all(
              tiers <- list_of(memory_tier(), min_length: 1, max_length: 3),
              max_runs: 30
            ) do
        unique_tiers = Enum.uniq(tiers)
        builder = Builder.new() |> Builder.memory_tier(unique_tiers)

        assert builder.memory_tiers == unique_tiers
      end
    end

    property "invalid tiers are filtered out" do
      check all(
              valid_tiers <- list_of(memory_tier(), min_length: 1, max_length: 2),
              max_runs: 30
            ) do
        mixed_tiers = valid_tiers ++ [:invalid_tier, :fake_tier]
        builder = Builder.new() |> Builder.memory_tier(mixed_tiers)

        Enum.each(builder.memory_tiers, fn tier ->
          assert tier in [:hot, :warm, :cold, :pattern, :stats]
        end)
      end
    end
  end

  describe "temporal filter properties" do
    property "within_hours sets since filter" do
      check all(hours <- integer(1..168), max_runs: 30) do
        builder = Builder.new() |> Builder.within_hours(hours)

        assert Map.has_key?(builder.temporal_filters, :since)
        assert %DateTime{} = builder.temporal_filters.since
      end
    end

    property "within_days sets since filter" do
      check all(days <- integer(1..365), max_runs: 30) do
        builder = Builder.new() |> Builder.within_days(days)

        assert Map.has_key?(builder.temporal_filters, :since)
        assert %DateTime{} = builder.temporal_filters.since
      end
    end

    property "since and until can coexist" do
      check all(_ <- constant(:ok), max_runs: 10) do
        now = DateTime.utc_now()
        past = DateTime.add(now, -3600, :second)

        builder =
          Builder.new()
          |> Builder.since(past)
          |> Builder.until(now)

        assert Map.has_key?(builder.temporal_filters, :since)
        assert Map.has_key?(builder.temporal_filters, :until)
      end
    end
  end

  describe "aggregation properties" do
    property "aggregate/4 adds aggregation" do
      check all(
              agg_type <- aggregation_type(),
              field <- field_name(),
              max_runs: 50
            ) do
        builder = Builder.new() |> Builder.aggregate(agg_type, field)

        assert length(builder.aggregations) == 1
        [{actual_type, actual_field, _alias}] = builder.aggregations
        assert actual_type == agg_type
        assert actual_field == field
      end
    end

    property "count/1 adds count aggregation" do
      check all(_ <- constant(:ok), max_runs: 10) do
        builder = Builder.new() |> Builder.count()

        assert length(builder.aggregations) == 1
        [{:count, nil, :count}] = builder.aggregations
      end
    end

    property "convenience aggregation functions work" do
      agg_funcs = [
        {:sum, &Builder.sum/2},
        {:avg, &Builder.avg/2},
        {:min, &Builder.min/2},
        {:max, &Builder.max/2}
      ]

      check all(
              {expected_type, func} <- member_of(agg_funcs),
              field <- field_name(),
              max_runs: 30
            ) do
        builder = func.(Builder.new(), field)

        [{actual_type, actual_field, _}] = builder.aggregations
        assert actual_type == expected_type
        assert actual_field == field
      end
    end

    property "group_by sets grouping fields" do
      check all(
              fields <- list_of(field_name(), min_length: 1, max_length: 3),
              max_runs: 30
            ) do
        builder = Builder.new() |> Builder.group_by(fields)

        assert builder.grouping == fields
      end
    end
  end

  describe "ordering and pagination properties" do
    property "order_by adds ordering" do
      check all(
              field <- field_name(),
              direction <- order_direction(),
              max_runs: 50
            ) do
        builder = Builder.new() |> Builder.order_by(field, direction)

        assert length(builder.ordering) == 1
        [{actual_field, actual_dir}] = builder.ordering
        assert actual_field == field
        assert actual_dir == direction
      end
    end

    property "multiple order_by accumulates in order" do
      check all(
              orderings <-
                list_of(tuple({field_name(), order_direction()}), min_length: 2, max_length: 4),
              max_runs: 30
            ) do
        builder =
          Enum.reduce(orderings, Builder.new(), fn {field, dir}, acc ->
            Builder.order_by(acc, field, dir)
          end)

        assert builder.ordering == orderings
      end
    end

    property "limit sets limit value" do
      check all(limit_val <- integer(1..10000), max_runs: 50) do
        builder = Builder.new() |> Builder.limit(limit_val)

        assert builder.limit == limit_val
      end
    end

    property "skip sets skip value" do
      check all(skip_val <- integer(0..10000), max_runs: 50) do
        builder = Builder.new() |> Builder.skip(skip_val)

        assert builder.skip == skip_val
      end
    end

    property "limit and skip can be combined" do
      check all(
              limit_val <- integer(1..100),
              skip_val <- integer(0..1000),
              max_runs: 30
            ) do
        builder =
          Builder.new()
          |> Builder.limit(limit_val)
          |> Builder.skip(skip_val)

        assert builder.limit == limit_val
        assert builder.skip == skip_val
      end
    end
  end

  describe "validation properties" do
    property "empty query fails validation" do
      check all(_ <- constant(:ok), max_runs: 10) do
        builder = Builder.new()
        result = Builder.validate(builder)

        assert {:error, errors} = result
        assert is_list(errors)
        assert length(errors) > 0
      end
    end

    property "query with condition passes validation" do
      check all(
              field <- field_name(),
              value <- field_value(),
              max_runs: 50
            ) do
        builder =
          Builder.new()
          |> Builder.where(field, value)

        result = Builder.validate(builder)

        assert {:ok, validated} = result
        assert validated.validated == true
      end
    end

    property "skip without limit fails validation" do
      check all(
              field <- field_name(),
              value <- field_value(),
              skip_val <- integer(1..100),
              max_runs: 30
            ) do
        builder =
          Builder.new()
          |> Builder.where(field, value)
          |> Builder.skip(skip_val)

        result = Builder.validate(builder)

        assert {:error, errors} = result
        assert Enum.any?(errors, &String.contains?(&1, "SKIP"))
      end
    end
  end

  describe "compilation properties" do
    property "valid query compiles successfully" do
      check all(
              field <- field_name(),
              value <- field_value(),
              max_runs: 50
            ) do
        builder =
          Builder.new()
          |> Builder.where(field, value)

        result = Builder.compile(builder)

        assert {:ok, compiled} = result
        assert is_map(compiled)
        assert Map.has_key?(compiled, :conditions)
      end
    end

    property "compile! raises on invalid query" do
      check all(_ <- constant(:ok), max_runs: 10) do
        builder = Builder.new()

        assert_raise ArgumentError, fn ->
          Builder.compile!(builder)
        end
      end
    end

    property "compiled query preserves conditions" do
      check all(
              conditions <-
                list_of(tuple({field_name(), comparison_operator(), field_value()}),
                  min_length: 1,
                  max_length: 5
                ),
              max_runs: 30
            ) do
        builder =
          Enum.reduce(conditions, Builder.new(), fn {field, op, value}, acc ->
            Builder.where(acc, field, op, value)
          end)

        {:ok, compiled} = Builder.compile(builder)

        assert length(compiled.conditions) == length(conditions)
      end
    end
  end

  describe "to_string properties" do
    property "to_string returns valid string" do
      check all(
              field <- field_name(),
              value <- field_value(),
              max_runs: 50
            ) do
        builder =
          Builder.new()
          |> Builder.where(field, value)

        result = Builder.to_string(builder)

        assert is_binary(result)
        assert String.contains?(result, "WHERE")
        assert String.contains?(result, Atom.to_string(field))
      end
    end

    property "complex query produces readable string" do
      check all(
              field1 <- field_name(),
              field2 <- field_name(),
              value1 <- integer(0..100),
              value2 <- integer(0..100),
              max_runs: 30
            ) do
        builder =
          Builder.new()
          |> Builder.where(field1, :gt, value1)
          |> Builder.where(field2, :lt, value2)
          |> Builder.order_by(field1, :desc)
          |> Builder.limit(10)

        result = Builder.to_string(builder)

        assert is_binary(result)
        assert String.contains?(result, "LIMIT 10")
      end
    end
  end
end
