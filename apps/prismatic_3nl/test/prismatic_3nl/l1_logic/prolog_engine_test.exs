defmodule Prismatic3NL.L1Logic.PrologEngineTest do
  @moduledoc """
  Tests for the Prolog engine integration.
  """

  use ExUnit.Case, async: true

  alias Prismatic3NL.L1Logic.PrologEngine

  setup do
    {:ok, engine} = PrologEngine.start_link(backend: :pure_elixir)
    %{engine: engine}
  end

  describe "assert/3" do
    test "asserts simple facts", %{engine: engine} do
      assert :ok = PrologEngine.assert(engine, :parent, [:tom, :bob])
      assert :ok = PrologEngine.assert(engine, :parent, [:tom, :ann])
      assert :ok = PrologEngine.assert(engine, :age, [:tom, 45])
    end

    test "asserts facts with various argument types", %{engine: engine} do
      assert :ok = PrologEngine.assert(engine, :name, [:person1, "John"])
      assert :ok = PrologEngine.assert(engine, :count, [:item1, 42])
      assert :ok = PrologEngine.assert(engine, :data, [:complex, [:a, :b, :c]])
    end
  end

  describe "assert_rule/4" do
    test "asserts simple rules", %{engine: engine} do
      # grandparent(X, Z) :- parent(X, Y), parent(Y, Z)
      assert :ok =
               PrologEngine.assert_rule(engine, :grandparent, [:X, :Z], [
                 {:parent, [:X, :Y]},
                 {:parent, [:Y, :Z]}
               ])
    end

    test "asserts multiple rules", %{engine: engine} do
      # sibling(X, Y) :- parent(Z, X), parent(Z, Y)
      assert :ok =
               PrologEngine.assert_rule(engine, :sibling, [:X, :Y], [
                 {:parent, [:Z, :X]},
                 {:parent, [:Z, :Y]}
               ])

      # ancestor(X, Y) :- parent(X, Y)
      assert :ok =
               PrologEngine.assert_rule(engine, :ancestor, [:X, :Y], [
                 {:parent, [:X, :Y]}
               ])

      # ancestor(X, Y) :- parent(X, Z), ancestor(Z, Y)
      assert :ok =
               PrologEngine.assert_rule(engine, :ancestor, [:X, :Y], [
                 {:parent, [:X, :Z]},
                 {:ancestor, [:Z, :Y]}
               ])
    end
  end

  describe "query/4" do
    test "queries simple facts", %{engine: engine} do
      :ok = PrologEngine.assert(engine, :parent, [:tom, :bob])
      :ok = PrologEngine.assert(engine, :parent, [:tom, :ann])

      {:ok, solutions} = PrologEngine.query(engine, :parent, [:tom, :X])

      assert length(solutions) == 2
    end

    test "queries with specific bindings", %{engine: engine} do
      :ok = PrologEngine.assert(engine, :parent, [:tom, :bob])
      :ok = PrologEngine.assert(engine, :parent, [:tom, :ann])

      {:ok, solutions} = PrologEngine.query(engine, :parent, [:tom, :bob])

      assert length(solutions) == 1
    end

    test "returns empty list for non-matching queries", %{engine: engine} do
      :ok = PrologEngine.assert(engine, :parent, [:tom, :bob])

      {:ok, solutions} = PrologEngine.query(engine, :parent, [:alice, :X])

      assert solutions == []
    end

    test "queries with rules (backtracking)", %{engine: engine} do
      # Facts
      :ok = PrologEngine.assert(engine, :parent, [:tom, :bob])
      :ok = PrologEngine.assert(engine, :parent, [:bob, :pat])

      # Rule: grandparent(X, Z) :- parent(X, Y), parent(Y, Z)
      :ok =
        PrologEngine.assert_rule(engine, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      {:ok, solutions} = PrologEngine.query(engine, :grandparent, [:tom, :X])

      assert length(solutions) == 1
    end

    test "supports query limit", %{engine: engine} do
      for i <- 1..100 do
        :ok = PrologEngine.assert(engine, :item, [i])
      end

      {:ok, solutions} = PrologEngine.query(engine, :item, [:X], limit: 5)

      assert length(solutions) == 5
    end
  end

  describe "retract/3" do
    test "retracts existing facts", %{engine: engine} do
      :ok = PrologEngine.assert(engine, :parent, [:tom, :bob])

      {:ok, solutions_before} = PrologEngine.query(engine, :parent, [:tom, :bob])
      assert length(solutions_before) == 1

      :ok = PrologEngine.retract(engine, :parent, [:tom, :bob])

      {:ok, solutions_after} = PrologEngine.query(engine, :parent, [:tom, :bob])
      assert solutions_after == []
    end
  end

  describe "clear/1" do
    test "clears all facts and rules", %{engine: engine} do
      :ok = PrologEngine.assert(engine, :parent, [:tom, :bob])
      :ok = PrologEngine.assert(engine, :parent, [:tom, :ann])

      {:ok, solutions_before} = PrologEngine.query(engine, :parent, [:tom, :X])
      assert length(solutions_before) == 2

      :ok = PrologEngine.clear(engine)

      {:ok, solutions_after} = PrologEngine.query(engine, :parent, [:tom, :X])
      assert solutions_after == []
    end
  end

  describe "stats/1" do
    test "returns engine statistics", %{engine: engine} do
      :ok = PrologEngine.assert(engine, :parent, [:tom, :bob])

      {:ok, _solutions} = PrologEngine.query(engine, :parent, [:tom, :X])

      stats = PrologEngine.stats(engine)

      assert stats.backend == :pure_elixir
      assert stats.queries_executed >= 1
      assert stats.uptime_seconds >= 0
      assert Map.has_key?(stats, :average_query_time_ms)
    end
  end

  describe "performance" do
    @tag :performance
    test "achieves sub-100ms query response time", %{engine: engine} do
      # Setup: Add facts
      for i <- 1..1_000 do
        :ok = PrologEngine.assert(engine, :item, [i, "value_#{i}"])
      end

      # Add rule
      :ok =
        PrologEngine.assert_rule(engine, :related, [:X, :Y], [
          {:item, [:X, :_V1]},
          {:item, [:Y, :_V2]}
        ])

      # Measure query time
      query_times =
        for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)
          {:ok, _solutions} = PrologEngine.query(engine, :item, [:X], limit: 10)
          System.monotonic_time(:microsecond) - start
        end

      avg_time = Enum.sum(query_times) / length(query_times) / 1_000
      assert avg_time < 100, "Average query time was #{avg_time}ms (target: <100ms)"
    end
  end
end
