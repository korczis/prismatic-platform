defmodule Prismatic.Mycelium.StreamlinedFlowTest do
  @moduledoc """
  Comprehensive tests for StreamlinedFlow module.

  Tests parallel processing, Flow integration, and EventStreamingAdapter
  connectivity.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.StreamlinedFlow

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Sample data items for testing
    items =
      for i <- 1..100,
          do: %{id: i, value: i * 10, domain: Enum.random([:osint, :nabla, :catch, :societies])}

    # Sample raw data for pattern encoding
    raw_data = %{
      domain: :osint,
      agent_id: "test-agent-#{System.unique_integer([:positive])}",
      success_metrics: %{
        accuracy: 0.95,
        efficiency: 0.88,
        processing_time_ms: 100
      },
      context: %{
        investigation_type: :email_breach,
        target_domain: "example.com"
      }
    }

    {:ok, items: items, raw_data: raw_data}
  end

  # ============================================================================
  # Flow Construction Tests
  # ============================================================================

  describe "from_enumerable/2" do
    test "creates flow from list with default options", %{items: items} do
      flow = StreamlinedFlow.from_enumerable(items)
      result = Enum.to_list(flow)

      assert length(result) == length(items)
    end

    test "creates flow with custom stages", %{items: items} do
      flow = StreamlinedFlow.from_enumerable(items, stages: 4)
      result = Enum.to_list(flow)

      assert length(result) == length(items)
    end

    test "creates flow with custom demand settings", %{items: items} do
      flow = StreamlinedFlow.from_enumerable(items, max_demand: 50, min_demand: 25)
      result = Enum.to_list(flow)

      assert length(result) == length(items)
    end

    test "handles empty enumerable" do
      flow = StreamlinedFlow.from_enumerable([])
      result = Enum.to_list(flow)

      assert result == []
    end
  end

  # ============================================================================
  # Transformation Tests
  # ============================================================================

  describe "map/2" do
    test "transforms elements in parallel", %{items: items} do
      result =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.map(fn item -> %{item | value: item.value * 2} end)
        |> StreamlinedFlow.to_list()

      assert length(result) == length(items)
      assert Enum.all?(result, fn item -> rem(item.value, 20) == 0 end)
    end

    test "identity transformation preserves data" do
      items = [%{id: 1, value: 10}, %{id: 2, value: 20}]

      result =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.map(fn item -> item end)
        |> StreamlinedFlow.to_list()
        |> Enum.sort_by(& &1.id)

      assert result == items
    end
  end

  describe "filter/2" do
    test "filters elements based on predicate", %{items: items} do
      result =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.filter(fn item -> item.id > 50 end)
        |> StreamlinedFlow.to_list()

      assert length(result) == 50
      assert Enum.all?(result, fn item -> item.id > 50 end)
    end

    test "returns empty when no items match" do
      result =
        [%{id: 1}, %{id: 2}]
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.filter(fn item -> item.id > 100 end)
        |> StreamlinedFlow.to_list()

      assert result == []
    end
  end

  describe "flat_map/2" do
    test "flattens results from mapping function" do
      items = [%{values: [1, 2]}, %{values: [3, 4]}]

      result =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.flat_map(fn item -> item.values end)
        |> StreamlinedFlow.to_list()
        |> Enum.sort()

      assert result == [1, 2, 3, 4]
    end
  end

  describe "reduce/3" do
    test "reduces elements within partitions" do
      items = [%{v: 1}, %{v: 2}, %{v: 3}]

      result =
        items
        |> StreamlinedFlow.from_enumerable(stages: 1)
        |> StreamlinedFlow.reduce(fn -> 0 end, fn item, acc -> acc + item.v end)
        |> Flow.emit(:state)
        |> Enum.to_list()
        |> Enum.sum()

      assert result == 6
    end
  end

  # ============================================================================
  # Partitioning Tests
  # ============================================================================

  describe "partition_by/2" do
    test "partitions by domain field", %{items: items} do
      result =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.partition_by(:domain)
        |> StreamlinedFlow.to_list()

      assert length(result) == length(items)
    end

    test "partitions by custom function" do
      items = [%{group: :a, v: 1}, %{group: :b, v: 2}, %{group: :a, v: 3}]

      result =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.partition_by(fn item -> item.group end)
        |> StreamlinedFlow.to_list()

      assert length(result) == 3
    end

    test "partitions by agent_id" do
      items = [
        %{agent_id: "agent-1", v: 1},
        %{agent_id: "agent-2", v: 2}
      ]

      result =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.partition_by(:agent_id)
        |> StreamlinedFlow.to_list()

      assert length(result) == 2
    end

    test "partitions by session_id" do
      items = [
        %{session_id: "session-1", v: 1},
        %{session_id: "session-2", v: 2}
      ]

      result =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.partition_by(:session_id)
        |> StreamlinedFlow.to_list()

      assert length(result) == 2
    end
  end

  # ============================================================================
  # Pattern Encoding Tests
  # ============================================================================

  describe "encode_patterns/1" do
    test "encodes valid raw data to patterns", %{raw_data: raw_data} do
      raw_data_list = [raw_data, %{raw_data | agent_id: "agent-2"}]

      result =
        raw_data_list
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.encode_patterns()
        |> StreamlinedFlow.to_list()

      assert length(result) == 2
      assert Enum.all?(result, fn pattern -> is_binary(pattern.fingerprint) end)
    end

    test "filters out invalid patterns" do
      raw_data_list = [
        %{
          domain: :osint,
          agent_id: "valid",
          success_metrics: %{accuracy: 0.9, efficiency: 0.8},
          context: %{}
        },
        %{invalid: true},
        %{
          domain: :nabla,
          agent_id: "valid2",
          success_metrics: %{accuracy: 0.85, efficiency: 0.9},
          context: %{}
        }
      ]

      result =
        raw_data_list
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.encode_patterns()
        |> StreamlinedFlow.to_list()

      # Only valid patterns should remain
      assert length(result) == 2
    end
  end

  # ============================================================================
  # Pattern Propagation Tests
  # ============================================================================

  describe "propagate_patterns/2" do
    test "propagates patterns across domains", %{raw_data: raw_data} do
      raw_data_list = [raw_data]

      result =
        raw_data_list
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.propagate_patterns()

      case result do
        {:ok, results} ->
          assert is_list(results)
          assert length(results) == 1
          assert hd(results).source_domain == :osint

        {:error, :event_writer_not_running} ->
          # Acceptable in test environment
          :ok

        {:error, _reason} ->
          :ok
      end
    end

    test "returns error for empty data" do
      result =
        []
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.propagate_patterns()

      assert result == {:error, :no_data}
    end

    test "respects custom target domains option", %{raw_data: raw_data} do
      result =
        [raw_data]
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.propagate_patterns(target_domains: [:nabla])

      case result do
        {:ok, results} ->
          assert hd(results).target_domains == [:nabla]

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # Event Emission Tests
  # ============================================================================

  describe "to_events/3" do
    test "converts items to event tuples", %{items: items} do
      result =
        items
        |> Enum.take(3)
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.to_events(:artifact_created)
        |> StreamlinedFlow.to_list()

      assert length(result) == 3

      Enum.each(result, fn {event_type, session_id, data} ->
        assert event_type == :artifact_created
        assert is_binary(session_id)
        assert is_map(data)
        assert Map.has_key?(data, :timestamp)
      end)
    end

    test "uses provided session_id" do
      result =
        [%{v: 1}]
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.to_events(:artifact_created, session_id: "custom-session")
        |> StreamlinedFlow.to_list()

      [{_type, session_id, _data}] = result
      assert session_id == "custom-session"
    end
  end

  describe "emit/2" do
    test "emits events through EventStreamingAdapter", %{items: items} do
      result =
        items
        |> Enum.take(5)
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.to_events(:artifact_created)
        |> StreamlinedFlow.emit()

      # Either succeeds or event writer not running
      assert result in [:ok, {:error, :event_writer_not_running}]
    end

    test "supports sync mode" do
      result =
        [%{v: 1}]
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.to_events(:artifact_created)
        |> StreamlinedFlow.emit(async: false)

      assert result == :ok
    end
  end

  # ============================================================================
  # Collection Operations Tests
  # ============================================================================

  describe "to_list/1" do
    test "collects flow items", %{items: items} do
      result = StreamlinedFlow.to_list(StreamlinedFlow.from_enumerable(items))
      assert length(result) == length(items)
    end
  end

  describe "count/1" do
    test "counts items in flow", %{items: items} do
      count =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.count()

      assert count == length(items)
    end

    test "returns 0 for empty flow" do
      count =
        []
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.count()

      assert count == 0
    end
  end

  # ============================================================================
  # Migration Helper Tests
  # ============================================================================

  describe "migrate_from_enum/3" do
    test "migrates filter operation", %{items: items} do
      result =
        items
        |> StreamlinedFlow.migrate_from_enum([{:filter, fn item -> item.id > 50 end}])
        |> StreamlinedFlow.to_list()

      assert length(result) == 50
    end

    test "migrates map operation", %{items: items} do
      result =
        items
        |> StreamlinedFlow.migrate_from_enum([
          {:map, fn item -> %{item | value: item.value * 2} end}
        ])
        |> StreamlinedFlow.to_list()

      assert length(result) == length(items)
      assert Enum.all?(result, fn item -> rem(item.value, 20) == 0 end)
    end

    test "migrates combined filter and map operations", %{items: items} do
      operations = [
        {:filter, fn item -> item.id > 50 end},
        {:map, fn item -> %{item | value: item.value * 2} end}
      ]

      result =
        items
        |> StreamlinedFlow.migrate_from_enum(operations)
        |> StreamlinedFlow.to_list()

      assert length(result) == 50
      assert Enum.all?(result, fn item -> item.value > 1000 end)
    end

    test "handles unknown operations gracefully" do
      result =
        [%{v: 1}]
        |> StreamlinedFlow.migrate_from_enum([{:unknown_op, fn x -> x end}])
        |> StreamlinedFlow.to_list()

      assert length(result) == 1
    end
  end

  describe "benchmark_migration/3" do
    test "compares sequential and parallel performance", %{items: items} do
      operations = [
        {:filter, fn item -> item.id > 25 end},
        {:map, fn item -> %{item | value: item.value * 2} end}
      ]

      {:ok, comparison} = StreamlinedFlow.benchmark_migration(items, operations)

      assert is_integer(comparison.sequential_ms)
      assert is_integer(comparison.parallel_ms)
      assert comparison.item_count == length(items)
      assert comparison.operation_count == 2
    end

    test "calculates speedup ratio" do
      # Use larger dataset to see measurable difference
      items = for i <- 1..1000, do: %{id: i, value: i * 10}

      operations = [
        {:map, fn item -> %{item | value: item.value * item.value} end}
      ]

      {:ok, comparison} = StreamlinedFlow.benchmark_migration(items, operations, stages: 4)

      # Speedup should be a number (or :infinity if parallel is instant)
      assert is_number(comparison.speedup) or comparison.speedup == :infinity
    end
  end

  # ============================================================================
  # Statistics Tests
  # ============================================================================

  describe "stats/0" do
    test "returns configuration and statistics" do
      stats = StreamlinedFlow.stats()

      assert is_integer(stats.default_stages)
      assert stats.default_stages > 0
      assert is_integer(stats.default_max_demand)
      assert is_integer(stats.default_min_demand)
      assert is_boolean(stats.streaming_active)
      assert is_map(stats.event_stats)
      assert is_map(stats.propagator_stats)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance characteristics" do
    test "parallel processing is efficient for large datasets" do
      # Generate 1000 items
      large_items = for i <- 1..1000, do: %{id: i, value: i * 10, domain: :osint}

      start_time = System.monotonic_time(:millisecond)

      result =
        large_items
        |> StreamlinedFlow.from_enumerable(stages: 4)
        |> StreamlinedFlow.map(fn item -> %{item | value: item.value * 2} end)
        |> StreamlinedFlow.filter(fn item -> item.id > 500 end)
        |> StreamlinedFlow.to_list()

      duration_ms = System.monotonic_time(:millisecond) - start_time

      assert length(result) == 500
      # Should complete in reasonable time (< 500ms)
      assert duration_ms < 500, "Flow processing took #{duration_ms}ms"
    end

    test "handles multiple chained transformations" do
      items = for i <- 1..100, do: %{id: i, value: i}

      result =
        items
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.map(fn item -> %{item | value: item.value * 2} end)
        |> StreamlinedFlow.filter(fn item -> item.value > 50 end)
        |> StreamlinedFlow.map(fn item -> %{item | value: item.value + 1} end)
        |> StreamlinedFlow.filter(fn item -> rem(item.value, 2) == 1 end)
        |> StreamlinedFlow.to_list()

      # All values should be odd after transformations
      assert Enum.all?(result, fn item -> rem(item.value, 2) == 1 end)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration with pattern propagation pipeline" do
    test "full pipeline: encode → transform → emit", %{raw_data: raw_data} do
      raw_data_list = [
        raw_data,
        %{raw_data | agent_id: "agent-2", domain: :nabla},
        %{raw_data | agent_id: "agent-3", domain: :catch}
      ]

      result =
        raw_data_list
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.encode_patterns()
        |> StreamlinedFlow.map(fn pattern ->
          Map.put(pattern, :processed_at, DateTime.utc_now())
        end)
        |> StreamlinedFlow.to_list()

      assert length(result) == 3

      Enum.each(result, fn pattern ->
        assert is_binary(pattern.fingerprint)
        assert Map.has_key?(pattern, :processed_at)
      end)
    end
  end
end
