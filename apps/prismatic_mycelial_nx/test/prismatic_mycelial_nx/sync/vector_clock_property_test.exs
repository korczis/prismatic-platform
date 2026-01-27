defmodule PrismaticMycelialNx.Sync.VectorClockPropertyTest do
  @moduledoc """
  Property-based tests for VectorClock implementation.

  Tests mathematical properties of vector clocks:
  - Partial order properties
  - Merge semantics
  - Serialization consistency
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMycelialNx.Sync.VectorClock

  @moduletag :property

  # ============================================================================
  # Generators
  # ============================================================================

  defp node_id_gen do
    gen all id <- string(:alphanumeric, min_length: 1, max_length: 20) do
      "node-#{id}"
    end
  end

  defp counter_gen do
    integer(0..1000)
  end

  defp counters_gen do
    gen all pairs <- list_of({node_id_gen(), counter_gen()}, min_length: 1, max_length: 10) do
      Map.new(pairs)
    end
  end

  defp vector_clock_gen do
    gen all node_id <- node_id_gen(),
            counters <- counters_gen() do
      # Ensure node_id is in counters
      counters = Map.put_new(counters, node_id, 0)
      VectorClock.from_counters(node_id, counters)
    end
  end

  # ============================================================================
  # Partial Order Properties
  # ============================================================================

  describe "partial order" do
    property "reflexivity: compare(a, a) == :equal" do
      check all clock <- vector_clock_gen() do
        assert VectorClock.compare(clock, clock) == :equal
      end
    end

    property "antisymmetry: if compare(a, b) == :before then compare(b, a) == :after" do
      check all clock_a <- vector_clock_gen(),
                clock_b <- vector_clock_gen() do
        result_ab = VectorClock.compare(clock_a, clock_b)
        result_ba = VectorClock.compare(clock_b, clock_a)

        case result_ab do
          :before -> assert result_ba == :after
          :after -> assert result_ba == :before
          :equal -> assert result_ba == :equal
          :concurrent -> assert result_ba == :concurrent
        end
      end
    end

    property "transitivity: if a < b and b < c then a < c" do
      check all base <- vector_clock_gen(),
                increment_b <- integer(1..5),
                increment_c <- integer(1..5) do
        # Create a chain: a < b < c
        a = base
        b = Enum.reduce(1..increment_b, a, fn _, acc -> VectorClock.increment(acc) end)
        c = Enum.reduce(1..increment_c, b, fn _, acc -> VectorClock.increment(acc) end)

        assert VectorClock.compare(a, b) == :before
        assert VectorClock.compare(b, c) == :before
        assert VectorClock.compare(a, c) == :before
      end
    end
  end

  # ============================================================================
  # Increment Properties
  # ============================================================================

  describe "increment" do
    property "increment always increases local counter by 1" do
      check all clock <- vector_clock_gen() do
        before_count = VectorClock.local_count(clock)
        after_count = VectorClock.local_count(VectorClock.increment(clock))

        assert after_count == before_count + 1
      end
    end

    property "increment preserves other node counters" do
      check all clock <- vector_clock_gen() do
        incremented = VectorClock.increment(clock)
        node_id = clock.node_id

        other_nodes = Map.keys(clock.counters) |> Enum.reject(&(&1 == node_id))

        for other <- other_nodes do
          assert VectorClock.count_for(clock, other) == VectorClock.count_for(incremented, other)
        end
      end
    end

    property "incremented clock happens after original" do
      check all clock <- vector_clock_gen() do
        incremented = VectorClock.increment(clock)

        assert VectorClock.compare(clock, incremented) == :before
        assert VectorClock.happens_before?(clock, incremented)
      end
    end
  end

  # ============================================================================
  # Merge Properties
  # ============================================================================

  describe "merge" do
    property "merge is commutative for max components (ignoring local increment)" do
      check all clock_a <- vector_clock_gen(),
                clock_b <- vector_clock_gen() do
        merged_ab = VectorClock.merge(clock_a, clock_b)
        merged_ba = VectorClock.merge(clock_b, clock_a)

        # After merge, all counters except local should match the max
        all_nodes =
          MapSet.union(
            MapSet.new(Map.keys(clock_a.counters)),
            MapSet.new(Map.keys(clock_b.counters))
          )

        for node <- all_nodes do
          max_val = max(
            VectorClock.count_for(clock_a, node),
            VectorClock.count_for(clock_b, node)
          )

          # Local node gets incremented, others take max
          if node == clock_a.node_id do
            assert VectorClock.count_for(merged_ab, node) == max_val + 1
          else
            assert VectorClock.count_for(merged_ab, node) == max_val
          end

          if node == clock_b.node_id do
            assert VectorClock.count_for(merged_ba, node) == max_val + 1
          else
            assert VectorClock.count_for(merged_ba, node) == max_val
          end
        end
      end
    end

    property "merged clock dominates both inputs" do
      check all clock_a <- vector_clock_gen(),
                clock_b <- vector_clock_gen() do
        merged = VectorClock.merge(clock_a, clock_b)

        # Merged should dominate both (after accounting for local increment)
        all_nodes =
          MapSet.union(
            MapSet.new(Map.keys(clock_a.counters)),
            MapSet.new(Map.keys(clock_b.counters))
          )

        for node <- all_nodes, node != merged.node_id do
          merged_val = VectorClock.count_for(merged, node)
          a_val = VectorClock.count_for(clock_a, node)
          b_val = VectorClock.count_for(clock_b, node)

          assert merged_val >= a_val
          assert merged_val >= b_val
        end
      end
    end

    property "merge preserves node_id from local clock" do
      check all clock_a <- vector_clock_gen(),
                clock_b <- vector_clock_gen() do
        merged = VectorClock.merge(clock_a, clock_b)

        assert merged.node_id == clock_a.node_id
      end
    end
  end

  # ============================================================================
  # Dominance Properties
  # ============================================================================

  describe "dominance" do
    property "dominates is reflexive" do
      check all clock <- vector_clock_gen() do
        assert VectorClock.dominates?(clock, clock)
      end
    end

    property "if dominates and not equal, then after" do
      check all clock <- vector_clock_gen() do
        incremented = VectorClock.increment(clock)

        assert VectorClock.dominates?(incremented, clock)
        assert VectorClock.compare(clock, incremented) == :before
      end
    end
  end

  # ============================================================================
  # Serialization Properties
  # ============================================================================

  describe "serialization" do
    property "encode/decode roundtrip preserves all counters" do
      check all clock <- vector_clock_gen() do
        binary = VectorClock.encode(clock)
        {:ok, decoded} = VectorClock.decode(binary, clock.node_id)

        assert decoded.counters == clock.counters
      end
    end

    property "to_map/from_map roundtrip preserves data" do
      check all clock <- vector_clock_gen() do
        map = VectorClock.to_map(clock)
        {:ok, from_map} = VectorClock.from_map(map)

        assert from_map.node_id == clock.node_id
        assert from_map.counters == clock.counters
      end
    end

    property "encoded size grows with number of nodes" do
      check all small_counters <- counters_gen(),
                additional <- counters_gen() do
        node_id = "test-node"
        small_counters = Map.put_new(small_counters, node_id, 0)
        large_counters = Map.merge(small_counters, additional)
        large_counters = Map.put_new(large_counters, node_id, 0)

        small_clock = VectorClock.from_counters(node_id, small_counters)
        large_clock = VectorClock.from_counters(node_id, large_counters)

        small_binary = VectorClock.encode(small_clock)
        large_binary = VectorClock.encode(large_clock)

        # Larger clock should have larger or equal encoding
        if map_size(large_counters) > map_size(small_counters) do
          assert byte_size(large_binary) > byte_size(small_binary)
        else
          assert byte_size(large_binary) >= byte_size(small_binary)
        end
      end
    end
  end

  # ============================================================================
  # Causality Properties
  # ============================================================================

  describe "causality" do
    property "happens_before is irreflexive" do
      check all clock <- vector_clock_gen() do
        refute VectorClock.happens_before?(clock, clock)
      end
    end

    property "concurrent is symmetric" do
      check all clock_a <- vector_clock_gen(),
                clock_b <- vector_clock_gen() do
        assert VectorClock.concurrent?(clock_a, clock_b) == VectorClock.concurrent?(clock_b, clock_a)
      end
    end

    property "two independent increments are concurrent" do
      check all base <- vector_clock_gen() do
        # Create two independent branches
        branch_a = VectorClock.increment(VectorClock.from_counters("branch-a", base.counters))
        branch_b = VectorClock.increment(VectorClock.from_counters("branch-b", base.counters))

        # They should be concurrent (neither happened before the other)
        assert VectorClock.concurrent?(branch_a, branch_b)
      end
    end
  end

  # ============================================================================
  # Query Properties
  # ============================================================================

  describe "queries" do
    property "total_events equals sum of all counters" do
      check all clock <- vector_clock_gen() do
        expected = clock.counters |> Map.values() |> Enum.sum()

        assert VectorClock.total_events(clock) == expected
      end
    end

    property "size equals number of nodes" do
      check all clock <- vector_clock_gen() do
        assert VectorClock.size(clock) == map_size(clock.counters)
      end
    end

    property "nodes returns all counter keys" do
      check all clock <- vector_clock_gen() do
        assert Enum.sort(VectorClock.nodes(clock)) == Enum.sort(Map.keys(clock.counters))
      end
    end

    property "count_for returns 0 for unknown nodes" do
      check all clock <- vector_clock_gen(),
                unknown <- node_id_gen() do
        if not Map.has_key?(clock.counters, unknown) do
          assert VectorClock.count_for(clock, unknown) == 0
        end
      end
    end
  end
end
