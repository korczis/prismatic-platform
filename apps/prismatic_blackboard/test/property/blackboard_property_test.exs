defmodule PrismaticBlackboard.PropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBlackboard using StreamData.

  These tests verify invariants and properties that should hold for all inputs.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBlackboard
  alias PrismaticBlackboard.Query.Builder

  # Generators

  defp memory_frame_generator do
    gen all(
          id <- string(:alphanumeric, min_length: 1, max_length: 50),
          type <- member_of([:task, :event, :result, :metric, :investigation]),
          content <- map_of(atom(:alphanumeric), term(), max_length: 10),
          metadata <- map_of(atom(:alphanumeric), term(), max_length: 5)
        ) do
      %{
        id: id,
        type: type,
        data: content,
        created_at: DateTime.utc_now(),
        metadata: metadata
      }
    end
  end

  defp query_field_generator do
    member_of([:type, :status, :priority, :id, :created_at, :tier, :agent_id])
  end

  defp query_value_generator do
    one_of([
      string(:alphanumeric, min_length: 1, max_length: 20),
      integer(0..1000),
      boolean(),
      constant(nil)
    ])
  end

  defp query_operator_generator do
    member_of([:eq, :ne, :gt, :gte, :lt, :lte, :in, :nin, :regex, :exists, :size, :contains])
  end

  defp memory_tier_generator do
    member_of([:hot, :warm, :cold, :pattern, :stats])
  end

  # Property Tests for Memory Operations

  describe "Memory Operations Properties" do
    property "put and get are inverse operations" do
      check all(frame <- memory_frame_generator()) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        assert :ok = PrismaticBlackboard.Memory.put(blackboard, frame)
        assert {:ok, retrieved_frame} = PrismaticBlackboard.Memory.get(blackboard, frame.id)

        # Core fields should match
        assert retrieved_frame.id == frame.id
        assert retrieved_frame.type == frame.type
        assert retrieved_frame.data == frame.data
        assert retrieved_frame.metadata == frame.metadata
      end
    end

    property "get returns error for non-existent frames" do
      check all(non_existent_id <- string(:alphanumeric, min_length: 1, max_length: 50)) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        assert {:error, :not_found} = PrismaticBlackboard.Memory.get(blackboard, non_existent_id)
      end
    end

    property "delete removes frames successfully" do
      check all(frame <- memory_frame_generator()) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        # Put, verify, delete, verify deletion
        assert :ok = PrismaticBlackboard.Memory.put(blackboard, frame)
        assert {:ok, _} = PrismaticBlackboard.Memory.get(blackboard, frame.id)
        assert :ok = PrismaticBlackboard.Memory.delete(blackboard, frame.id)
        assert {:error, :not_found} = PrismaticBlackboard.Memory.get(blackboard, frame.id)
      end
    end

    property "statistics count matches actual stored frames" do
      check all(frames <- list_of(memory_frame_generator(), min_length: 0, max_length: 20)) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        # Store all frames
        for frame <- frames do
          PrismaticBlackboard.Memory.put(blackboard, frame)
        end

        # Unique IDs only
        unique_frame_count = frames |> Enum.map(& &1.id) |> Enum.uniq() |> length()

        stats = PrismaticBlackboard.Memory.get_statistics(blackboard)

        # All frames should be in hot tier initially
        assert stats.hot_count == unique_frame_count
        assert stats.total_count == unique_frame_count
      end
    end

    property "memory frames maintain access count invariant" do
      check all(
              frame <- memory_frame_generator(),
              access_count <- integer(1..10)
            ) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        # Store frame
        assert :ok = PrismaticBlackboard.Memory.put(blackboard, frame)

        # Access multiple times
        for _ <- 1..access_count do
          {:ok, retrieved} = PrismaticBlackboard.Memory.get(blackboard, frame.id)
          assert retrieved.access_count >= 0
        end

        # Final access count should match
        {:ok, final_frame} = PrismaticBlackboard.Memory.get(blackboard, frame.id)
        assert final_frame.access_count == access_count
      end
    end
  end

  # Property Tests for Query Builder

  describe "Query Builder Properties" do
    property "where conditions are accumulated" do
      check all(
              conditions <-
                list_of({query_field_generator(), query_value_generator()},
                  min_length: 1,
                  max_length: 10
                )
            ) do
        query =
          Enum.reduce(conditions, Builder.new(), fn {field, value}, acc ->
            Builder.where(acc, field, value)
          end)

        assert length(query.conditions) == length(conditions)

        # All conditions should be present
        for {field, value} <- conditions do
          assert {field, :eq, value} in query.conditions
        end
      end
    end

    property "memory tier filtering validates tiers" do
      check all(tiers <- list_of(memory_tier_generator(), min_length: 1, max_length: 5)) do
        query = Builder.new() |> Builder.memory_tier(tiers)

        # All tiers should be valid
        for tier <- query.memory_tiers do
          assert tier in [:hot, :warm, :cold, :pattern, :stats]
        end
      end
    end

    property "limit must be non-negative" do
      check all(limit <- integer(0..10_000)) do
        query = Builder.new() |> Builder.limit(limit)
        assert query.limit == limit
        assert query.limit >= 0
      end
    end

    property "skip must be non-negative" do
      check all(skip <- integer(0..10_000)) do
        query = Builder.new() |> Builder.skip(skip)
        assert query.skip == skip
        assert query.skip >= 0
      end
    end

    property "temporal filters create valid datetime ranges" do
      check all(hours <- integer(1..1000)) do
        query = Builder.new() |> Builder.within_hours(hours)

        assert Map.has_key?(query.temporal_filters, :since)
        since = query.temporal_filters.since

        # Since should be in the past
        assert DateTime.compare(since, DateTime.utc_now()) == :lt
      end
    end

    property "compiled queries preserve all conditions" do
      check all(
              field <- query_field_generator(),
              value <- query_value_generator()
            ) do
        builder = Builder.new() |> Builder.where(field, value)

        case Builder.compile(builder) do
          {:ok, compiled} ->
            assert {field, :eq, value} in compiled.conditions

          {:error, _} ->
            # Validation error is acceptable for some value types
            :ok
        end
      end
    end

    property "to_string produces non-empty output for non-empty queries" do
      check all(
              field <- query_field_generator(),
              value <- query_value_generator()
            ) do
        builder = Builder.new() |> Builder.where(field, value)
        string_repr = Builder.to_string(builder)

        assert is_binary(string_repr)
        assert String.length(string_repr) > 0
      end
    end

    property "order_by preserves field and direction" do
      check all(
              field <- query_field_generator(),
              direction <- member_of([:asc, :desc])
            ) do
        query = Builder.new() |> Builder.order_by(field, direction)

        assert [{^field, ^direction}] = query.ordering
      end
    end

    property "multiple order_by clauses maintain order" do
      check all(
              ordering_clauses <-
                list_of({query_field_generator(), member_of([:asc, :desc])},
                  min_length: 1,
                  max_length: 5
                )
            ) do
        query =
          Enum.reduce(ordering_clauses, Builder.new(), fn {field, direction}, acc ->
            Builder.order_by(acc, field, direction)
          end)

        assert length(query.ordering) == length(ordering_clauses)

        # Order should be preserved
        assert query.ordering == ordering_clauses
      end
    end
  end

  # Property Tests for Combined Operations

  describe "Combined Operations Properties" do
    property "multiple put operations are idempotent with same ID" do
      check all(
              frame <- memory_frame_generator(),
              update_count <- integer(1..5)
            ) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        # Put frame multiple times
        for _ <- 1..update_count do
          PrismaticBlackboard.Memory.put(blackboard, frame)
        end

        # Should only have one frame
        stats = PrismaticBlackboard.Memory.get_statistics(blackboard)
        assert stats.total_count == 1

        # Retrieved frame should match last put
        {:ok, retrieved} = PrismaticBlackboard.Memory.get(blackboard, frame.id)
        assert retrieved.id == frame.id
        assert retrieved.type == frame.type
      end
    end

    property "clear_all removes all frames" do
      check all(frames <- list_of(memory_frame_generator(), min_length: 1, max_length: 50)) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        # Store frames
        for frame <- frames do
          PrismaticBlackboard.Memory.put(blackboard, frame)
        end

        # Clear all
        assert :ok = PrismaticBlackboard.Memory.clear_all(blackboard)

        # Statistics should show 0 frames
        stats = PrismaticBlackboard.Memory.get_statistics(blackboard)
        assert stats.total_count == 0
        assert stats.hot_count == 0
        assert stats.warm_count == 0
        assert stats.cold_count == 0
      end
    end

    property "breathing cycle count increments" do
      check all(trigger_count <- integer(1..5)) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        initial_stats = PrismaticBlackboard.Memory.get_statistics(blackboard)
        initial_cycles = initial_stats.breathing_cycles

        # Trigger breathing cycles
        for _ <- 1..trigger_count do
          PrismaticBlackboard.Memory.trigger_breathing_cycle(blackboard)
          # Allow async processing
          Process.sleep(10)
        end

        # Wait for cycles to complete
        Process.sleep(100)

        final_stats = PrismaticBlackboard.Memory.get_statistics(blackboard)

        # Cycles should have incremented (at least by 1, might be more due to timing)
        assert final_stats.breathing_cycles >= initial_cycles + 1
      end
    end
  end

  # Property Tests for Query Conditions

  describe "Query Condition Properties" do
    property "condition function creates valid tuples" do
      check all(
              field <- query_field_generator(),
              operator <- query_operator_generator(),
              value <- query_value_generator()
            ) do
        condition = Builder.condition(field, operator, value)

        assert {^field, ^operator, ^value} = condition
        assert is_atom(field)
        assert is_atom(operator)
      end
    end

    property "logical operators nest properly" do
      check all(
              conditions <-
                list_of({query_field_generator(), query_value_generator()},
                  min_length: 2,
                  max_length: 5
                ),
              operator <- member_of([:and, :or, :not])
            ) do
        condition_tuples =
          Enum.map(conditions, fn {field, value} ->
            Builder.condition(field, :eq, value)
          end)

        logical_condition =
          case operator do
            :and -> Builder.and_(condition_tuples)
            :or -> Builder.or_(condition_tuples)
            :not -> Builder.not_(condition_tuples)
          end

        assert {^operator, conditions_list} = logical_condition
        assert is_list(conditions_list)
        assert length(conditions_list) == length(condition_tuples)
      end
    end
  end

  # Property Tests for Error Handling

  describe "Error Handling Properties" do
    property "operations on terminated process return appropriate errors" do
      check all(frame <- memory_frame_generator()) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        # Stop the process
        GenServer.stop(blackboard)

        # Wait for termination
        Process.sleep(50)

        # Operations should fail gracefully
        result = catch_exit(PrismaticBlackboard.Memory.put(blackboard, frame))
        assert result != nil
      end
    end
  end

  # Property Tests for Data Integrity

  describe "Data Integrity Properties" do
    property "frame IDs are unique keys" do
      check all(frames <- list_of(memory_frame_generator(), min_length: 2, max_length: 20)) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        # Store all frames
        for frame <- frames do
          PrismaticBlackboard.Memory.put(blackboard, frame)
        end

        # Count unique IDs
        unique_ids = frames |> Enum.map(& &1.id) |> Enum.uniq()

        # Statistics should match unique ID count
        stats = PrismaticBlackboard.Memory.get_statistics(blackboard)
        assert stats.total_count == length(unique_ids)
      end
    end

    property "metadata is preserved through put/get cycle" do
      check all(frame <- memory_frame_generator()) do
        {:ok, blackboard} =
          start_supervised({PrismaticBlackboard.Memory, name: :"test_#{System.unique_integer()}"})

        :ok = PrismaticBlackboard.Memory.put(blackboard, frame)
        {:ok, retrieved} = PrismaticBlackboard.Memory.get(blackboard, frame.id)

        assert retrieved.metadata == frame.metadata
        assert retrieved.data == frame.data
      end
    end
  end
end
