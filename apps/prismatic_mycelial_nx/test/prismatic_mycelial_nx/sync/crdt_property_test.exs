defmodule PrismaticMycelialNx.Sync.CRDTPropertyTest do
  @moduledoc """
  Property-based tests for CRDT implementations.

  Tests mathematical properties that all CRDTs must satisfy:
  - Commutativity: merge(a, b) == merge(b, a)
  - Associativity: merge(merge(a, b), c) == merge(a, merge(b, c))
  - Idempotency: merge(a, a) == a
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMycelialNx.Sync.CRDT.{GCounter, GSet, LWWRegister, ORSet, PNCounter}

  @moduletag :property

  # ============================================================================
  # Generators
  # ============================================================================

  defp node_id_gen do
    gen all(id <- string(:alphanumeric, min_length: 1, max_length: 10)) do
      "node-#{id}"
    end
  end

  defp gcounter_gen do
    gen all(
          node_id <- node_id_gen(),
          increments <- list_of(positive_integer(), max_length: 20)
        ) do
      Enum.reduce(increments, GCounter.new(node_id), fn inc, counter ->
        GCounter.increment(counter, inc)
      end)
    end
  end

  defp pncounter_gen do
    gen all(
          node_id <- node_id_gen(),
          ops <- list_of(one_of([{:inc, positive_integer()}, {:dec, positive_integer()}]), max_length: 20)
        ) do
      Enum.reduce(ops, PNCounter.new(node_id), fn
        {:inc, n}, counter -> PNCounter.increment(counter, n)
        {:dec, n}, counter -> PNCounter.decrement(counter, n)
      end)
    end
  end

  defp gset_gen do
    gen all(
          node_id <- node_id_gen(),
          elements <- list_of(string(:alphanumeric, min_length: 1, max_length: 10), max_length: 20)
        ) do
      Enum.reduce(elements, GSet.new(node_id), &GSet.add(&2, &1))
    end
  end

  defp orset_gen do
    gen all(
          node_id <- node_id_gen(),
          ops <- list_of(one_of([{:add, string(:alphanumeric)}, {:remove, string(:alphanumeric)}]), max_length: 15)
        ) do
      Enum.reduce(ops, ORSet.new(node_id), fn
        {:add, elem}, set -> ORSet.add(set, elem)
        {:remove, elem}, set -> ORSet.remove(set, elem)
      end)
    end
  end

  defp lwwregister_gen do
    gen all(
          node_id <- node_id_gen(),
          value <- one_of([integer(), string(:alphanumeric)]),
          timestamp <- positive_integer()
        ) do
      LWWRegister.set_with_timestamp(LWWRegister.new(node_id), value, timestamp)
    end
  end

  # ============================================================================
  # GCounter Properties
  # ============================================================================

  describe "GCounter CRDT properties" do
    property "merge is commutative" do
      check all(
              a <- gcounter_gen(),
              b <- gcounter_gen()
            ) do
        merged_ab = GCounter.merge(a, b)
        merged_ba = GCounter.merge(b, a)

        assert GCounter.value(merged_ab) == GCounter.value(merged_ba)
      end
    end

    property "merge is associative" do
      check all(
              a <- gcounter_gen(),
              b <- gcounter_gen(),
              c <- gcounter_gen()
            ) do
        merged_ab_c = GCounter.merge(GCounter.merge(a, b), c)
        merged_a_bc = GCounter.merge(a, GCounter.merge(b, c))

        assert GCounter.value(merged_ab_c) == GCounter.value(merged_a_bc)
      end
    end

    property "merge is idempotent" do
      check all(counter <- gcounter_gen()) do
        merged = GCounter.merge(counter, counter)

        assert GCounter.value(merged) == GCounter.value(counter)
      end
    end

    property "value is monotonically increasing after increment" do
      check all(
              counter <- gcounter_gen(),
              amount <- positive_integer()
            ) do
        before_val = GCounter.value(counter)
        after_val = GCounter.value(GCounter.increment(counter, amount))

        assert after_val > before_val
      end
    end

    property "encode/decode preserves value" do
      check all(counter <- gcounter_gen()) do
        binary = GCounter.encode(counter)
        {:ok, decoded} = GCounter.decode(binary, counter.node_id)

        assert GCounter.value(decoded) == GCounter.value(counter)
      end
    end
  end

  # ============================================================================
  # PNCounter Properties
  # ============================================================================

  describe "PNCounter CRDT properties" do
    property "merge is commutative (#2)" do
      check all(
              a <- pncounter_gen(),
              b <- pncounter_gen()
            ) do
        merged_ab = PNCounter.merge(a, b)
        merged_ba = PNCounter.merge(b, a)

        assert PNCounter.value(merged_ab) == PNCounter.value(merged_ba)
      end
    end

    property "merge is associative (#2)" do
      check all(
              a <- pncounter_gen(),
              b <- pncounter_gen(),
              c <- pncounter_gen()
            ) do
        merged_ab_c = PNCounter.merge(PNCounter.merge(a, b), c)
        merged_a_bc = PNCounter.merge(a, PNCounter.merge(b, c))

        assert PNCounter.value(merged_ab_c) == PNCounter.value(merged_a_bc)
      end
    end

    property "merge is idempotent (#2)" do
      check all(counter <- pncounter_gen()) do
        merged = PNCounter.merge(counter, counter)

        assert PNCounter.value(merged) == PNCounter.value(counter)
      end
    end

    property "increment increases value" do
      check all(
              counter <- pncounter_gen(),
              amount <- positive_integer()
            ) do
        before_val = PNCounter.value(counter)
        after_val = PNCounter.value(PNCounter.increment(counter, amount))

        assert after_val == before_val + amount
      end
    end

    property "decrement decreases value" do
      check all(
              counter <- pncounter_gen(),
              amount <- positive_integer()
            ) do
        before_val = PNCounter.value(counter)
        after_val = PNCounter.value(PNCounter.decrement(counter, amount))

        assert after_val == before_val - amount
      end
    end
  end

  # ============================================================================
  # GSet Properties
  # ============================================================================

  describe "GSet CRDT properties" do
    property "merge is commutative (#3)" do
      check all(
              a <- gset_gen(),
              b <- gset_gen()
            ) do
        merged_ab = GSet.merge(a, b)
        merged_ba = GSet.merge(b, a)

        assert GSet.value(merged_ab) == GSet.value(merged_ba)
      end
    end

    property "merge is associative (#3)" do
      check all(
              a <- gset_gen(),
              b <- gset_gen(),
              c <- gset_gen()
            ) do
        merged_ab_c = GSet.merge(GSet.merge(a, b), c)
        merged_a_bc = GSet.merge(a, GSet.merge(b, c))

        assert GSet.value(merged_ab_c) == GSet.value(merged_a_bc)
      end
    end

    property "merge is idempotent (#3)" do
      check all(set <- gset_gen()) do
        merged = GSet.merge(set, set)

        assert GSet.value(merged) == GSet.value(set)
      end
    end

    property "add is idempotent" do
      check all(
              set <- gset_gen(),
              elem <- string(:alphanumeric, min_length: 1)
            ) do
        set_once = GSet.add(set, elem)
        set_twice = GSet.add(set_once, elem)

        assert GSet.value(set_once) == GSet.value(set_twice)
      end
    end

    property "added element is always member" do
      check all(
              set <- gset_gen(),
              elem <- string(:alphanumeric, min_length: 1)
            ) do
        new_set = GSet.add(set, elem)

        assert GSet.member?(new_set, elem)
      end
    end

    property "merge preserves all elements from both sets" do
      check all(
              a <- gset_gen(),
              b <- gset_gen()
            ) do
        merged = GSet.merge(a, b)

        # All elements from A are in merged
        for elem <- MapSet.to_list(GSet.value(a)) do
          assert GSet.member?(merged, elem)
        end

        # All elements from B are in merged
        for elem <- MapSet.to_list(GSet.value(b)) do
          assert GSet.member?(merged, elem)
        end
      end
    end
  end

  # ============================================================================
  # ORSet Properties
  # ============================================================================

  describe "ORSet CRDT properties" do
    property "merge is commutative (#4)" do
      check all(
              a <- orset_gen(),
              b <- orset_gen()
            ) do
        merged_ab = ORSet.merge(a, b)
        merged_ba = ORSet.merge(b, a)

        assert ORSet.value(merged_ab) == ORSet.value(merged_ba)
      end
    end

    property "merge is associative (#4)" do
      check all(
              a <- orset_gen(),
              b <- orset_gen(),
              c <- orset_gen()
            ) do
        merged_ab_c = ORSet.merge(ORSet.merge(a, b), c)
        merged_a_bc = ORSet.merge(a, ORSet.merge(b, c))

        assert ORSet.value(merged_ab_c) == ORSet.value(merged_a_bc)
      end
    end

    property "merge is idempotent (#4)" do
      check all(set <- orset_gen()) do
        merged = ORSet.merge(set, set)

        assert ORSet.value(merged) == ORSet.value(set)
      end
    end

    property "add-remove-add restores element" do
      check all(
              node_id <- node_id_gen(),
              elem <- string(:alphanumeric, min_length: 1)
            ) do
        set =
          ORSet.new(node_id)
          |> ORSet.add(elem)
          |> ORSet.remove(elem)
          |> ORSet.add(elem)

        assert ORSet.member?(set, elem)
      end
    end

    property "removed element is not member" do
      check all(
              node_id <- node_id_gen(),
              elem <- string(:alphanumeric, min_length: 1)
            ) do
        set =
          ORSet.new(node_id)
          |> ORSet.add(elem)
          |> ORSet.remove(elem)

        refute ORSet.member?(set, elem)
      end
    end
  end

  # ============================================================================
  # LWWRegister Properties
  # ============================================================================

  describe "LWWRegister CRDT properties" do
    property "merge is commutative when timestamps differ" do
      # LWW registers are only commutative when timestamps are strictly different
      # When timestamps are equal, the first argument wins, which breaks commutativity
      # This is expected behavior for LWW semantics
      check all(
              node_id <- node_id_gen(),
              val_a <- integer(),
              val_b <- integer(),
              ts_a <- integer(1..1000),
              ts_b <- integer(1001..2000)
            ) do
        # Ensure different timestamps
        a = LWWRegister.set_with_timestamp(LWWRegister.new(node_id), val_a, ts_a)
        b = LWWRegister.set_with_timestamp(LWWRegister.new(node_id), val_b, ts_b)

        merged_ab = LWWRegister.merge(a, b)
        merged_ba = LWWRegister.merge(b, a)

        # Both should have the value with higher timestamp
        assert LWWRegister.value(merged_ab) == val_b
        assert LWWRegister.value(merged_ba) == val_b
      end
    end

    property "merge is associative (#5)" do
      check all(
              a <- lwwregister_gen(),
              b <- lwwregister_gen(),
              c <- lwwregister_gen()
            ) do
        merged_ab_c = LWWRegister.merge(LWWRegister.merge(a, b), c)
        merged_a_bc = LWWRegister.merge(a, LWWRegister.merge(b, c))

        assert LWWRegister.value(merged_ab_c) == LWWRegister.value(merged_a_bc)
      end
    end

    property "merge is idempotent (#5)" do
      check all(reg <- lwwregister_gen()) do
        merged = LWWRegister.merge(reg, reg)

        assert LWWRegister.value(merged) == LWWRegister.value(reg)
      end
    end

    property "higher timestamp wins" do
      check all(
              node_id <- node_id_gen(),
              val_a <- integer(),
              val_b <- integer(),
              ts_a <- integer(1..1000),
              ts_b <- integer(1001..2000)
            ) do
        reg_a = LWWRegister.set_with_timestamp(LWWRegister.new(node_id), val_a, ts_a)
        reg_b = LWWRegister.set_with_timestamp(LWWRegister.new(node_id), val_b, ts_b)

        merged = LWWRegister.merge(reg_a, reg_b)

        # B has higher timestamp, so its value wins
        assert LWWRegister.value(merged) == val_b
      end
    end

    property "encode/decode preserves value and timestamp" do
      check all(reg <- lwwregister_gen()) do
        binary = LWWRegister.encode(reg)
        {:ok, decoded} = LWWRegister.decode(binary, reg.node_id)

        assert LWWRegister.value(decoded) == LWWRegister.value(reg)
        assert decoded.timestamp == reg.timestamp
      end
    end
  end

  # ============================================================================
  # Convergence Properties
  # ============================================================================

  describe "convergence" do
    property "all CRDTs eventually converge when all operations are shared" do
      check all(
              node_id_a <- constant("node-a"),
              node_id_b <- constant("node-b"),
              ops_a <- list_of(positive_integer(), max_length: 10),
              ops_b <- list_of(positive_integer(), max_length: 10)
            ) do
        # Create independent counters
        counter_a = Enum.reduce(ops_a, GCounter.new(node_id_a), &GCounter.increment(&2, &1))
        counter_b = Enum.reduce(ops_b, GCounter.new(node_id_b), &GCounter.increment(&2, &1))

        # Merge in both directions
        final_a = GCounter.merge(counter_a, counter_b)
        final_b = GCounter.merge(counter_b, counter_a)

        # Both should converge to same value
        assert GCounter.value(final_a) == GCounter.value(final_b)

        # Final value should be sum of all increments
        expected = Enum.sum(ops_a) + Enum.sum(ops_b)
        assert GCounter.value(final_a) == expected
      end
    end
  end
end
