defmodule PrismaticMycelialNx.Sync.VectorClockTest do
  @moduledoc """
  Unit tests for VectorClock implementation.
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Sync.VectorClock

  @moduletag :unit

  describe "new/1" do
    test "creates clock with initial zero counter" do
      clock = VectorClock.new("node-1")

      assert clock.node_id == "node-1"
      assert clock.counters["node-1"] == 0
      assert is_integer(clock.created_at)
    end

    test "accepts atom node_id" do
      clock = VectorClock.new(:node_a)

      assert clock.node_id == "node_a"
      assert clock.counters["node_a"] == 0
    end
  end

  describe "from_counters/2" do
    test "creates clock from existing counters" do
      counters = %{"node-1" => 5, "node-2" => 3}
      clock = VectorClock.from_counters("node-1", counters)

      assert clock.node_id == "node-1"
      assert clock.counters["node-1"] == 5
      assert clock.counters["node-2"] == 3
    end

    test "normalizes atom keys to strings" do
      counters = %{node_1: 2, node_2: 1}
      clock = VectorClock.from_counters("node_1", counters)

      assert clock.counters["node_1"] == 2
      assert clock.counters["node_2"] == 1
    end
  end

  describe "increment/1" do
    test "increments local counter by 1" do
      clock = VectorClock.new("node-1")
      clock = VectorClock.increment(clock)

      assert clock.counters["node-1"] == 1
    end

    test "multiple increments accumulate" do
      clock = VectorClock.new("node-1")

      clock =
        clock
        |> VectorClock.increment()
        |> VectorClock.increment()
        |> VectorClock.increment()

      assert clock.counters["node-1"] == 3
    end

    test "updates last_updated timestamp" do
      clock = VectorClock.new("node-1")
      original_updated = clock.last_updated

      # Small delay to ensure timestamp changes
      Process.sleep(1)

      clock = VectorClock.increment(clock)

      assert clock.last_updated > original_updated
    end
  end

  describe "increment_for/2" do
    test "increments counter for specific node" do
      clock = VectorClock.new("node-1")
      clock = VectorClock.increment_for(clock, "node-2")

      assert clock.counters["node-1"] == 0
      assert clock.counters["node-2"] == 1
    end
  end

  describe "merge/2" do
    test "merges clocks taking max of each component" do
      local = VectorClock.from_counters("a", %{"a" => 2, "b" => 1})
      remote = VectorClock.from_counters("b", %{"a" => 1, "b" => 3})

      merged = VectorClock.merge(local, remote)

      # Max of each component, plus increment for local (receive event)
      assert merged.counters["a"] == 3
      assert merged.counters["b"] == 3
      assert merged.node_id == "a"
    end

    test "adds new nodes from remote" do
      local = VectorClock.from_counters("a", %{"a" => 1})
      remote = VectorClock.from_counters("b", %{"b" => 2, "c" => 1})

      merged = VectorClock.merge(local, remote)

      assert merged.counters["a"] == 2
      assert merged.counters["b"] == 2
      assert merged.counters["c"] == 1
    end

    test "preserves local node_id" do
      local = VectorClock.from_counters("local", %{"local" => 1})
      remote = VectorClock.from_counters("remote", %{"remote" => 1})

      merged = VectorClock.merge(local, remote)

      assert merged.node_id == "local"
    end
  end

  describe "compare/2" do
    test "returns :equal for identical clocks" do
      clock_a = VectorClock.from_counters("a", %{"a" => 1, "b" => 2})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 2})

      assert VectorClock.compare(clock_a, clock_b) == :equal
    end

    test "returns :before when clock_a happened before clock_b" do
      clock_a = VectorClock.from_counters("a", %{"a" => 1, "b" => 1})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 2})

      assert VectorClock.compare(clock_a, clock_b) == :before
    end

    test "returns :after when clock_a happened after clock_b" do
      clock_a = VectorClock.from_counters("a", %{"a" => 2, "b" => 2})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 2})

      assert VectorClock.compare(clock_a, clock_b) == :after
    end

    test "returns :concurrent for concurrent events" do
      clock_a = VectorClock.from_counters("a", %{"a" => 2, "b" => 1})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 2})

      assert VectorClock.compare(clock_a, clock_b) == :concurrent
    end

    test "handles missing nodes in comparison" do
      clock_a = VectorClock.from_counters("a", %{"a" => 1})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 1})

      assert VectorClock.compare(clock_a, clock_b) == :before
    end
  end

  describe "happens_before?/2" do
    test "returns true when clock_a happened before clock_b" do
      clock_a = VectorClock.from_counters("a", %{"a" => 1})
      clock_b = VectorClock.from_counters("b", %{"a" => 2})

      assert VectorClock.happens_before?(clock_a, clock_b)
    end

    test "returns false for concurrent clocks" do
      clock_a = VectorClock.from_counters("a", %{"a" => 2, "b" => 1})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 2})

      refute VectorClock.happens_before?(clock_a, clock_b)
    end
  end

  describe "concurrent?/2" do
    test "returns true for concurrent events" do
      clock_a = VectorClock.from_counters("a", %{"a" => 2, "b" => 1})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 2})

      assert VectorClock.concurrent?(clock_a, clock_b)
    end

    test "returns false for causally related events" do
      clock_a = VectorClock.from_counters("a", %{"a" => 1})
      clock_b = VectorClock.from_counters("b", %{"a" => 2})

      refute VectorClock.concurrent?(clock_a, clock_b)
    end
  end

  describe "dominates?/2" do
    test "returns true when clock_a dominates clock_b" do
      clock_a = VectorClock.from_counters("a", %{"a" => 2, "b" => 2})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 2})

      assert VectorClock.dominates?(clock_a, clock_b)
    end

    test "returns true for equal clocks" do
      clock_a = VectorClock.from_counters("a", %{"a" => 1, "b" => 1})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 1})

      assert VectorClock.dominates?(clock_a, clock_b)
    end

    test "returns false when clock_a does not dominate" do
      clock_a = VectorClock.from_counters("a", %{"a" => 2, "b" => 1})
      clock_b = VectorClock.from_counters("b", %{"a" => 1, "b" => 2})

      refute VectorClock.dominates?(clock_a, clock_b)
    end
  end

  describe "queries" do
    test "local_count/1 returns local counter value" do
      clock = VectorClock.from_counters("a", %{"a" => 5, "b" => 3})

      assert VectorClock.local_count(clock) == 5
    end

    test "count_for/2 returns counter for specific node" do
      clock = VectorClock.from_counters("a", %{"a" => 5, "b" => 3})

      assert VectorClock.count_for(clock, "b") == 3
      assert VectorClock.count_for(clock, "c") == 0
    end

    test "nodes/1 returns all tracked nodes" do
      clock = VectorClock.from_counters("a", %{"a" => 1, "b" => 2, "c" => 3})

      assert Enum.sort(VectorClock.nodes(clock)) == ["a", "b", "c"]
    end

    test "total_events/1 returns sum of all counters" do
      clock = VectorClock.from_counters("a", %{"a" => 5, "b" => 3, "c" => 2})

      assert VectorClock.total_events(clock) == 10
    end

    test "size/1 returns number of tracked nodes" do
      clock = VectorClock.from_counters("a", %{"a" => 1, "b" => 2, "c" => 3})

      assert VectorClock.size(clock) == 3
    end
  end

  describe "serialization" do
    test "encode/decode roundtrip preserves clock data" do
      original = VectorClock.from_counters("node-1", %{"node-1" => 5, "node-2" => 3, "node-3" => 7})

      binary = VectorClock.encode(original)
      {:ok, decoded} = VectorClock.decode(binary, "node-1")

      assert decoded.counters == original.counters
    end

    test "decode returns error for invalid format" do
      result = VectorClock.decode(<<1, 2, 3>>, "node-1")
      assert {:error, _reason} = result
    end

    test "decode returns error for unsupported version" do
      binary = <<99::8, 0::16>>
      assert {:error, {:unsupported_version, 99}} = VectorClock.decode(binary, "node-1")
    end

    test "to_map/1 creates JSON-serializable map" do
      clock = VectorClock.from_counters("a", %{"a" => 1, "b" => 2})

      map = VectorClock.to_map(clock)

      assert map["node_id"] == "a"
      assert map["counters"]["a"] == 1
      assert map["counters"]["b"] == 2
    end

    test "from_map/1 creates clock from map" do
      map = %{"node_id" => "a", "counters" => %{"a" => 1, "b" => 2}}

      {:ok, clock} = VectorClock.from_map(map)

      assert clock.node_id == "a"
      assert clock.counters["a"] == 1
    end

    test "from_map/1 returns error for invalid map" do
      assert {:error, :invalid_map_format} = VectorClock.from_map(%{})
      assert {:error, :invalid_map_format} = VectorClock.from_map(%{"node_id" => 123})
    end
  end

  describe "Inspect protocol" do
    test "formats clock for inspection" do
      clock = VectorClock.from_counters("node-1", %{"node-1" => 5, "node-2" => 3})

      inspected = inspect(clock)

      assert inspected =~ "#VectorClock<node-1"
      assert inspected =~ "node-1:5"
      assert inspected =~ "node-2:3"
    end
  end

  describe "String.Chars protocol" do
    test "converts clock to string" do
      clock = VectorClock.from_counters("a", %{"a" => 1, "b" => 2})

      string = to_string(clock)

      assert string =~ "VC(a|"
      assert string =~ "a:1"
      assert string =~ "b:2"
    end
  end
end
