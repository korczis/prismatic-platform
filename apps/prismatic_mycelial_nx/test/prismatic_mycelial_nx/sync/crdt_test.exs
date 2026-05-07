defmodule PrismaticMycelialNx.Sync.CRDTTest do
  @moduledoc """
  Unit tests for CRDT implementations.
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Sync.CRDT.{GCounter, GSet, LWWRegister, MVRegister, ORSet, PNCounter}

  @moduletag :unit

  # ============================================================================
  # GCounter Tests
  # ============================================================================

  describe "GCounter" do
    test "new/1 creates counter with zero value" do
      counter = GCounter.new("node-1")

      assert GCounter.value(counter) == 0
    end

    test "increment/1 increases value by 1" do
      counter = GCounter.new("node-1")
      counter = GCounter.increment(counter)

      assert GCounter.value(counter) == 1
    end

    test "increment/2 increases value by specified amount" do
      counter = GCounter.new("node-1")
      counter = GCounter.increment(counter, 5)

      assert GCounter.value(counter) == 5
    end

    test "merge/2 takes maximum of each component" do
      counter_a =
        GCounter.new("a")
        |> GCounter.increment(5)

      counter_b =
        GCounter.new("b")
        |> GCounter.increment(3)

      merged = GCounter.merge(counter_a, counter_b)

      # Value should be sum of maxes: 5 + 3 = 8
      assert GCounter.value(merged) == 8
    end

    test "merge/2 is commutative" do
      counter_a = GCounter.new("a") |> GCounter.increment(5)
      counter_b = GCounter.new("b") |> GCounter.increment(3)

      merged_ab = GCounter.merge(counter_a, counter_b)
      merged_ba = GCounter.merge(counter_b, counter_a)

      assert GCounter.value(merged_ab) == GCounter.value(merged_ba)
    end

    test "merge/2 is idempotent" do
      counter_a = GCounter.new("a") |> GCounter.increment(5)
      counter_b = GCounter.new("b") |> GCounter.increment(3)

      merged = GCounter.merge(counter_a, counter_b)
      merged_again = GCounter.merge(merged, counter_b)

      assert GCounter.value(merged) == GCounter.value(merged_again)
    end

    test "encode/decode roundtrip preserves value" do
      counter = GCounter.new("node-1") |> GCounter.increment(10)

      binary = GCounter.encode(counter)
      {:ok, decoded} = GCounter.decode(binary, "node-1")

      assert GCounter.value(decoded) == 10
    end
  end

  # ============================================================================
  # PNCounter Tests
  # ============================================================================

  describe "PNCounter" do
    test "new/1 creates counter with zero value" do
      counter = PNCounter.new("node-1")

      assert PNCounter.value(counter) == 0
    end

    test "increment/1 increases value" do
      counter = PNCounter.new("node-1")
      counter = PNCounter.increment(counter, 5)

      assert PNCounter.value(counter) == 5
    end

    test "decrement/1 decreases value" do
      counter = PNCounter.new("node-1")
      counter = PNCounter.increment(counter, 10)
      counter = PNCounter.decrement(counter, 3)

      assert PNCounter.value(counter) == 7
    end

    test "value can be negative" do
      counter = PNCounter.new("node-1")
      counter = PNCounter.decrement(counter, 5)

      assert PNCounter.value(counter) == -5
    end

    test "merge/2 correctly combines increments and decrements" do
      counter_a =
        PNCounter.new("a")
        |> PNCounter.increment(10)
        |> PNCounter.decrement(2)

      counter_b =
        PNCounter.new("b")
        |> PNCounter.increment(5)
        |> PNCounter.decrement(1)

      merged = PNCounter.merge(counter_a, counter_b)

      # (10 + 5) - (2 + 1) = 12
      assert PNCounter.value(merged) == 12
    end

    test "encode/decode roundtrip preserves value" do
      counter =
        PNCounter.new("node-1")
        |> PNCounter.increment(10)
        |> PNCounter.decrement(3)

      binary = PNCounter.encode(counter)
      {:ok, decoded} = PNCounter.decode(binary, "node-1")

      assert PNCounter.value(decoded) == 7
    end
  end

  # ============================================================================
  # GSet Tests
  # ============================================================================

  describe "GSet" do
    test "new/1 creates empty set" do
      set = GSet.new("node-1")

      assert GSet.size(set) == 0
      assert GSet.value(set) == MapSet.new()
    end

    test "add/2 adds element" do
      set = GSet.new("node-1")
      set = GSet.add(set, "item-1")

      assert GSet.member?(set, "item-1")
      assert GSet.size(set) == 1
    end

    test "add/2 is idempotent" do
      set = GSet.new("node-1")
      set = GSet.add(set, "item-1")
      set = GSet.add(set, "item-1")

      assert GSet.size(set) == 1
    end

    test "merge/2 unions elements" do
      set_a =
        GSet.new("a")
        |> GSet.add("item-1")
        |> GSet.add("item-2")

      set_b =
        GSet.new("b")
        |> GSet.add("item-2")
        |> GSet.add("item-3")

      merged = GSet.merge(set_a, set_b)

      assert GSet.member?(merged, "item-1")
      assert GSet.member?(merged, "item-2")
      assert GSet.member?(merged, "item-3")
      assert GSet.size(merged) == 3
    end

    test "encode/decode roundtrip preserves elements" do
      set =
        GSet.new("node-1")
        |> GSet.add("a")
        |> GSet.add("b")

      binary = GSet.encode(set)
      {:ok, decoded} = GSet.decode(binary, "node-1")

      assert GSet.value(decoded) == GSet.value(set)
    end
  end

  # ============================================================================
  # ORSet Tests
  # ============================================================================

  describe "ORSet" do
    test "new/1 creates empty set" do
      set = ORSet.new("node-1")

      assert ORSet.size(set) == 0
    end

    test "add/2 adds element" do
      set = ORSet.new("node-1")
      set = ORSet.add(set, "item-1")

      assert ORSet.member?(set, "item-1")
    end

    test "remove/2 removes element" do
      set = ORSet.new("node-1")
      set = ORSet.add(set, "item-1")
      set = ORSet.remove(set, "item-1")

      refute ORSet.member?(set, "item-1")
    end

    test "add-remove-add restores element" do
      set =
        ORSet.new("node-1")
        |> ORSet.add("item-1")
        |> ORSet.remove("item-1")
        |> ORSet.add("item-1")

      assert ORSet.member?(set, "item-1")
    end

    test "concurrent add and remove: add wins" do
      # Node A adds item
      set_a =
        ORSet.new("a")
        |> ORSet.add("item")

      # Node B also has original empty set and removes (no-op)
      set_b =
        ORSet.new("b")
        |> ORSet.remove("item")

      # Merge should have item (add from A survives)
      merged = ORSet.merge(set_a, set_b)

      assert ORSet.member?(merged, "item")
    end

    test "remove only removes observed tags" do
      # Node A adds and removes
      set_a =
        ORSet.new("a")
        |> ORSet.add("item")
        |> ORSet.remove("item")

      # Node B adds concurrently (different tag)
      set_b =
        ORSet.new("b")
        |> ORSet.add("item")

      # Merge: B's add survives because A only removed its own tag
      merged = ORSet.merge(set_a, set_b)

      assert ORSet.member?(merged, "item")
    end

    test "encode/decode roundtrip" do
      set =
        ORSet.new("node-1")
        |> ORSet.add("a")
        |> ORSet.add("b")
        |> ORSet.remove("a")

      binary = ORSet.encode(set)
      {:ok, decoded} = ORSet.decode(binary, "node-1")

      assert ORSet.value(decoded) == ORSet.value(set)
    end
  end

  # ============================================================================
  # LWWRegister Tests
  # ============================================================================

  describe "LWWRegister" do
    test "new/1 creates register with nil value" do
      reg = LWWRegister.new("node-1")

      assert LWWRegister.get(reg) == nil
    end

    test "set/2 stores value" do
      reg = LWWRegister.new("node-1")
      reg = LWWRegister.set(reg, "hello")

      assert LWWRegister.get(reg) == "hello"
    end

    test "merge/2 keeps value with higher timestamp" do
      reg_a = LWWRegister.new("a") |> LWWRegister.set_with_timestamp("old", 100)
      reg_b = LWWRegister.new("b") |> LWWRegister.set_with_timestamp("new", 200)

      merged = LWWRegister.merge(reg_a, reg_b)

      assert LWWRegister.get(merged) == "new"
    end

    test "merge/2 is commutative" do
      reg_a = LWWRegister.new("a") |> LWWRegister.set_with_timestamp("val-a", 100)
      reg_b = LWWRegister.new("b") |> LWWRegister.set_with_timestamp("val-b", 200)

      merged_ab = LWWRegister.merge(reg_a, reg_b)
      merged_ba = LWWRegister.merge(reg_b, reg_a)

      assert LWWRegister.get(merged_ab) == LWWRegister.get(merged_ba)
    end

    test "encode/decode roundtrip" do
      reg = LWWRegister.new("node-1") |> LWWRegister.set("value")

      binary = LWWRegister.encode(reg)
      {:ok, decoded} = LWWRegister.decode(binary, "node-1")

      assert LWWRegister.get(decoded) == "value"
    end
  end

  # ============================================================================
  # MVRegister Tests
  # ============================================================================

  describe "MVRegister" do
    test "new/1 creates empty register" do
      reg = MVRegister.new("node-1")

      assert MVRegister.get(reg) == []
    end

    test "set/2 stores single value" do
      reg = MVRegister.new("node-1")
      reg = MVRegister.set(reg, "hello")

      assert MVRegister.get(reg) == ["hello"]
    end

    test "concurrent writes produce multiple values" do
      # Both start from same base
      base = MVRegister.new("base")

      # Node A writes
      reg_a = MVRegister.new("a")
      reg_a = %{reg_a | clock: base.clock}
      reg_a = MVRegister.set(reg_a, "value-a")

      # Node B writes concurrently
      reg_b = MVRegister.new("b")
      reg_b = %{reg_b | clock: base.clock}
      reg_b = MVRegister.set(reg_b, "value-b")

      # Merge should have both values
      merged = MVRegister.merge(reg_a, reg_b)

      values = MVRegister.get(merged)
      assert length(values) == 2
      assert "value-a" in values
      assert "value-b" in values
    end

    test "conflicted?/1 detects conflicts" do
      base = MVRegister.new("base")

      reg_a = MVRegister.set(%{MVRegister.new("a") | clock: base.clock}, "a")
      reg_b = MVRegister.set(%{MVRegister.new("b") | clock: base.clock}, "b")

      merged = MVRegister.merge(reg_a, reg_b)

      assert MVRegister.conflicted?(merged)
    end

    test "resolve/2 resolves conflicts with custom function" do
      base = MVRegister.new("base")

      reg_a = MVRegister.set(%{MVRegister.new("a") | clock: base.clock}, 10)
      reg_b = MVRegister.set(%{MVRegister.new("b") | clock: base.clock}, 20)

      merged = MVRegister.merge(reg_a, reg_b)

      # Resolve by taking max
      resolved = MVRegister.resolve(merged, fn values -> Enum.max(values) end)

      assert MVRegister.get(resolved) == [20]
      refute MVRegister.conflicted?(resolved)
    end

    test "sequential writes supersede" do
      reg = MVRegister.new("node-1")
      reg = MVRegister.set(reg, "first")
      reg = MVRegister.set(reg, "second")

      assert MVRegister.get(reg) == ["second"]
      refute MVRegister.conflicted?(reg)
    end

    test "encode/decode roundtrip" do
      reg = MVRegister.new("node-1") |> MVRegister.set("value")

      binary = MVRegister.encode(reg)
      {:ok, decoded} = MVRegister.decode(binary, "node-1")

      assert MVRegister.get(decoded) == ["value"]
    end
  end
end
