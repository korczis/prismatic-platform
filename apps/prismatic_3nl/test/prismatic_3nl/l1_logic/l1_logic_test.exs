defmodule Prismatic3NL.L1LogicTest do
  @moduledoc """
  Integration tests for the L1 Logic Layer.
  """

  use ExUnit.Case, async: false

  alias Prismatic3NL.L1Logic

  setup do
    {:ok, l1} = L1Logic.start_link(name: :"l1_test_#{:erlang.unique_integer([:positive])}")

    on_exit(fn ->
      try do
        if Process.alive?(l1) do
          # Use Process.exit with :shutdown to gracefully terminate
          # This avoids the GenServer.stop timeout issues
          Process.exit(l1, :shutdown)
          # Give a brief moment for cleanup
          Process.sleep(10)
        end
      catch
        :exit, _ -> :ok
      end
    end)

    %{l1: l1}
  end

  describe "fact operations" do
    test "asserts and queries facts", %{l1: l1} do
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :ann])

      facts = L1Logic.get_facts(l1, :parent)
      assert length(facts) == 2
      assert [:tom, :bob] in facts
      assert [:tom, :ann] in facts
    end

    test "retracts facts", %{l1: l1} do
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      assert L1Logic.fact_count(l1) == 1

      :ok = L1Logic.retract_fact(l1, :parent, [:tom, :bob])
      assert L1Logic.fact_count(l1) == 0
    end

    test "clears all facts", %{l1: l1} do
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :ann])
      assert L1Logic.fact_count(l1) == 2

      :ok = L1Logic.clear_facts(l1)
      assert L1Logic.fact_count(l1) == 0
    end
  end

  describe "rule operations" do
    test "asserts and lists rules", %{l1: l1} do
      :ok =
        L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      rules = L1Logic.list_rules(l1)
      assert length(rules) == 1
      assert hd(rules).head_predicate == :grandparent
    end

    test "retracts rules", %{l1: l1} do
      :ok =
        L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      assert length(L1Logic.list_rules(l1)) == 1

      :ok = L1Logic.retract_rule(l1, :grandparent, 2)
      assert L1Logic.list_rules(l1) == []
    end
  end

  describe "query operations" do
    setup %{l1: l1} do
      # Setup family tree
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :ann])
      :ok = L1Logic.assert_fact(l1, :parent, [:bob, :pat])
      :ok = L1Logic.assert_fact(l1, :parent, [:bob, :jim])

      :ok =
        L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      :ok
    end

    test "queries facts", %{l1: l1} do
      {:ok, result} = L1Logic.query(l1, :parent, [:tom, :X])

      assert result.success
      assert length(result.solutions) == 2
    end

    test "queries with backtracking", %{l1: l1} do
      {:ok, result} = L1Logic.query(l1, :grandparent, [:tom, :X])

      assert result.success
      assert length(result.solutions) == 2
    end

    test "provides execution metrics", %{l1: l1} do
      {:ok, result} = L1Logic.query(l1, :parent, [:tom, :X])

      assert Map.has_key?(result, :execution_time_ms)
      assert Map.has_key?(result, :backtrack_count)
      assert result.execution_time_ms >= 0
    end
  end

  describe "rule evaluation with traces" do
    setup %{l1: l1} do
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      :ok = L1Logic.assert_fact(l1, :parent, [:bob, :pat])

      :ok =
        L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      :ok
    end

    test "provides explanation traces", %{l1: l1} do
      {:ok, result} = L1Logic.rule_evaluation(l1, :grandparent, [:tom, :pat])

      assert result.satisfied
      assert is_list(result.explanation)
      assert length(result.explanation) > 0
    end

    test "explains unsatisfied goals", %{l1: l1} do
      {:ok, result} = L1Logic.rule_evaluation(l1, :grandparent, [:alice, :bob])

      refute result.satisfied
      assert is_list(result.explanation)
    end
  end

  describe "batch inference" do
    setup %{l1: l1} do
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :ann])
      :ok = L1Logic.assert_fact(l1, :parent, [:bob, :pat])

      :ok =
        L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      :ok
    end

    test "executes multiple queries in batch", %{l1: l1} do
      queries = [
        {:parent, [:tom, :X]},
        {:grandparent, [:tom, :Y]}
      ]

      {:ok, results} = L1Logic.batch_inference(l1, queries)

      assert length(results) == 2

      parent_result = Enum.find(results, fn r -> r.query == {:parent, [:tom, :X]} end)
      assert parent_result.result.success

      grandparent_result = Enum.find(results, fn r -> r.query == {:grandparent, [:tom, :Y]} end)
      assert grandparent_result.result.success
    end

    test "supports parallel execution", %{l1: l1} do
      queries = for i <- 1..5, do: {:parent, [:"person_#{i}", :X]}

      {:ok, results} = L1Logic.batch_inference(l1, queries, parallel: true)

      assert length(results) == 5
    end
  end

  describe "engine statistics" do
    test "returns engine statistics", %{l1: l1} do
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      {:ok, _} = L1Logic.query(l1, :parent, [:tom, :X])

      stats = L1Logic.engine_stats(l1)

      assert Map.has_key?(stats, :backend)
      assert Map.has_key?(stats, :queries_executed)
      assert Map.has_key?(stats, :uptime_seconds)
    end
  end

  describe "consistency verification" do
    test "verifies consistent knowledge base", %{l1: l1} do
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])

      :ok =
        L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      {:ok, report} = L1Logic.verify_consistency(l1)

      assert report.consistent
      assert report.checked_facts >= 0
      assert report.checked_rules >= 0
    end
  end

  describe "export functionality" do
    test "exports knowledge base to Prolog format", %{l1: l1} do
      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      :ok = L1Logic.assert_fact(l1, :age, [:tom, 45])

      :ok =
        L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      {:ok, prolog} = L1Logic.export_prolog(l1)

      assert String.contains?(prolog, "parent(tom, bob).")
      assert String.contains?(prolog, "age(tom, 45).")
      assert String.contains?(prolog, "grandparent")
      assert String.contains?(prolog, ":-")
    end
  end

  describe "performance requirements" do
    @tag :performance
    test "supports 10K+ facts in memory", %{l1: l1} do
      # Insert 10K facts
      for i <- 1..10_000 do
        :ok = L1Logic.assert_fact(l1, :item, [i, "value_#{i}"])
      end

      assert L1Logic.fact_count(l1) == 10_000
    end

    @tag :performance
    test "achieves sub-100ms query response time", %{l1: l1} do
      # Setup
      for i <- 1..1_000 do
        :ok = L1Logic.assert_fact(l1, :item, [i])
      end

      # Measure query time
      times =
        for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)
          {:ok, _result} = L1Logic.query(l1, :item, [:X], limit: 10)
          System.monotonic_time(:microsecond) - start
        end

      avg_time_ms = Enum.sum(times) / length(times) / 1_000

      assert avg_time_ms < 100,
             "Average query time was #{avg_time_ms}ms, expected < 100ms"
    end
  end
end
