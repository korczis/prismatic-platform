defmodule Prismatic3NL.L1Logic.FactStoreTest do
  @moduledoc """
  Tests for the ETS-backed fact store.
  """

  use ExUnit.Case, async: true

  alias Prismatic3NL.L1Logic.FactStore

  setup do
    {:ok, store} = FactStore.start_link(max_facts: 1_000)
    %{store: store}
  end

  describe "assert/3" do
    test "asserts simple facts", %{store: store} do
      assert :ok = FactStore.assert(store, :parent, [:tom, :bob])
      assert :ok = FactStore.assert(store, :parent, [:tom, :ann])
      assert :ok = FactStore.assert(store, :age, [:tom, 45])
    end

    test "prevents duplicate facts", %{store: store} do
      assert :ok = FactStore.assert(store, :parent, [:tom, :bob])
      assert :ok = FactStore.assert(store, :parent, [:tom, :bob])

      # Should only have one fact
      facts = FactStore.get_all(store, :parent)
      assert length(facts) == 1
    end

    test "enforces max_facts limit", %{store: store} do
      # Assert max_facts (1000) facts
      for i <- 1..1_000 do
        assert :ok = FactStore.assert(store, :item, [i])
      end

      # Next assertion should fail
      assert {:error, :max_facts_exceeded} = FactStore.assert(store, :item, [1_001])
    end
  end

  describe "retract/3" do
    test "retracts existing facts", %{store: store} do
      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      assert FactStore.exists?(store, :parent, [:tom, :bob])

      :ok = FactStore.retract(store, :parent, [:tom, :bob])
      refute FactStore.exists?(store, :parent, [:tom, :bob])
    end

    test "handles non-existent facts gracefully", %{store: store} do
      assert :ok = FactStore.retract(store, :parent, [:nonexistent, :fact])
    end
  end

  describe "get_all/2" do
    test "retrieves all facts for a predicate", %{store: store} do
      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      :ok = FactStore.assert(store, :parent, [:tom, :ann])
      :ok = FactStore.assert(store, :parent, [:bob, :pat])

      facts = FactStore.get_all(store, :parent)
      assert length(facts) == 3
      assert [:tom, :bob] in facts
      assert [:tom, :ann] in facts
      assert [:bob, :pat] in facts
    end

    test "returns empty list for unknown predicates", %{store: store} do
      assert [] = FactStore.get_all(store, :unknown)
    end
  end

  describe "get_by_first_arg/3" do
    test "retrieves facts by first argument index", %{store: store} do
      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      :ok = FactStore.assert(store, :parent, [:tom, :ann])
      :ok = FactStore.assert(store, :parent, [:bob, :pat])

      tom_facts = FactStore.get_by_first_arg(store, :parent, :tom)
      assert length(tom_facts) == 2
      assert [:tom, :bob] in tom_facts
      assert [:tom, :ann] in tom_facts

      bob_facts = FactStore.get_by_first_arg(store, :parent, :bob)
      assert length(bob_facts) == 1
      assert [:bob, :pat] in bob_facts
    end
  end

  describe "exists?/3" do
    test "returns true for existing facts", %{store: store} do
      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      assert FactStore.exists?(store, :parent, [:tom, :bob])
    end

    test "returns false for non-existent facts", %{store: store} do
      refute FactStore.exists?(store, :parent, [:tom, :bob])
    end
  end

  describe "count/1" do
    test "returns correct fact count", %{store: store} do
      assert FactStore.count(store) == 0

      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      assert FactStore.count(store) == 1

      :ok = FactStore.assert(store, :parent, [:tom, :ann])
      assert FactStore.count(store) == 2
    end
  end

  describe "clear/1" do
    test "removes all facts", %{store: store} do
      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      :ok = FactStore.assert(store, :parent, [:tom, :ann])
      assert FactStore.count(store) == 2

      :ok = FactStore.clear(store)
      assert FactStore.count(store) == 0
    end
  end

  describe "stats/1" do
    test "returns correct statistics", %{store: store} do
      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      :ok = FactStore.assert(store, :parent, [:tom, :ann])
      :ok = FactStore.assert(store, :age, [:tom, 45])

      stats = FactStore.stats(store)

      assert stats.fact_count == 3
      assert stats.predicate_count == 2
      assert Map.has_key?(stats.predicates, :parent)
      assert Map.has_key?(stats.predicates, :age)
      assert stats.predicates[:parent] == 2
      assert stats.predicates[:age] == 1
    end
  end

  describe "export/1" do
    test "exports facts to Prolog format", %{store: store} do
      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      :ok = FactStore.assert(store, :age, [:tom, 45])

      prolog = FactStore.export(store)

      assert String.contains?(prolog, "parent(tom, bob).")
      assert String.contains?(prolog, "age(tom, 45).")
    end
  end

  describe "performance" do
    @tag :performance
    test "handles 10K facts efficiently", %{store: _store} do
      {:ok, perf_store} = FactStore.start_link(max_facts: 20_000)

      # Insert 10K facts
      insert_start = System.monotonic_time(:millisecond)

      for i <- 1..10_000 do
        :ok = FactStore.assert(perf_store, :item, [i, "value_#{i}"])
      end

      insert_time = System.monotonic_time(:millisecond) - insert_start
      # Allow up to 5 seconds for CI environments with limited resources
      assert insert_time < 5_000, "Insertion of 10K facts took #{insert_time}ms (target: <5000ms)"

      assert FactStore.count(perf_store) == 10_000

      # Query performance
      query_start = System.monotonic_time(:millisecond)

      for _ <- 1..1_000 do
        _facts = FactStore.get_all(perf_store, :item)
      end

      query_time = System.monotonic_time(:millisecond) - query_start
      # Allow up to 3 seconds for CI environments with limited resources
      assert query_time < 3_000, "1000 queries took #{query_time}ms (target: <3000ms)"

      GenServer.stop(perf_store)
    end
  end
end
