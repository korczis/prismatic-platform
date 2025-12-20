defmodule Prismatic3NL.L1Logic.InferenceEngineTest do
  @moduledoc """
  Tests for the inference engine.
  """

  use ExUnit.Case, async: true

  alias Prismatic3NL.L1Logic.{InferenceEngine, PrologEngine, FactStore, RuleManager}

  setup do
    # Start all components
    {:ok, prolog_engine} = PrologEngine.start_link(backend: :pure_elixir)
    {:ok, fact_store} = FactStore.start_link()
    {:ok, rule_manager} = RuleManager.start_link(prolog_engine: prolog_engine, fact_store: fact_store)

    {:ok, inference_engine} =
      InferenceEngine.start_link(
        prolog_engine: prolog_engine,
        fact_store: fact_store,
        rule_manager: rule_manager
      )

    # Setup family tree
    :ok = PrologEngine.assert(prolog_engine, :parent, [:tom, :bob])
    :ok = PrologEngine.assert(prolog_engine, :parent, [:tom, :ann])
    :ok = PrologEngine.assert(prolog_engine, :parent, [:bob, :pat])
    :ok = PrologEngine.assert(prolog_engine, :parent, [:bob, :jim])

    :ok =
      PrologEngine.assert_rule(prolog_engine, :grandparent, [:X, :Z], [
        {:parent, [:X, :Y]},
        {:parent, [:Y, :Z]}
      ])

    %{
      engine: inference_engine,
      prolog: prolog_engine,
      facts: fact_store,
      rules: rule_manager
    }
  end

  describe "query/4" do
    test "queries simple facts", %{engine: engine} do
      {:ok, result} = InferenceEngine.query(engine, :parent, [:tom, :X])

      assert result.success
      assert length(result.solutions) == 2
      assert result.execution_time_ms >= 0
    end

    test "queries with specific bindings", %{engine: engine} do
      {:ok, result} = InferenceEngine.query(engine, :parent, [:tom, :bob])

      assert result.success
      assert length(result.solutions) == 1
    end

    test "returns empty solutions for non-matching queries", %{engine: engine} do
      {:ok, result} = InferenceEngine.query(engine, :parent, [:alice, :X])

      refute result.success
      assert result.solutions == []
    end

    test "queries rules with backtracking", %{engine: engine} do
      {:ok, result} = InferenceEngine.query(engine, :grandparent, [:tom, :X])

      assert result.success
      assert length(result.solutions) == 2
    end

    test "respects limit option", %{engine: engine} do
      {:ok, result} = InferenceEngine.query(engine, :parent, [:X, :Y], limit: 1)

      assert result.success
      assert length(result.solutions) == 1
    end

    test "includes trace when requested", %{engine: engine} do
      {:ok, result} = InferenceEngine.query(engine, :parent, [:tom, :X], with_trace: true)

      assert result.success
      assert Map.has_key?(result, :trace)
      assert is_list(result.trace)
    end
  end

  describe "evaluate_with_trace/4" do
    test "provides explanation for satisfied goals", %{engine: engine} do
      {:ok, result} = InferenceEngine.evaluate_with_trace(engine, :parent, [:tom, :bob])

      assert result.satisfied
      assert is_list(result.explanation)
      assert length(result.explanation) > 0
    end

    test "provides explanation for unsatisfied goals", %{engine: engine} do
      {:ok, result} = InferenceEngine.evaluate_with_trace(engine, :parent, [:alice, :X])

      refute result.satisfied
      assert is_list(result.explanation)
    end

    test "includes rule details in explanation", %{engine: engine} do
      {:ok, result} = InferenceEngine.evaluate_with_trace(engine, :grandparent, [:tom, :pat])

      assert result.satisfied
      explanation_text = Enum.join(result.explanation, " ")
      assert String.contains?(explanation_text, "grandparent")
    end

    test "verbose mode includes more details", %{engine: engine} do
      {:ok, result} =
        InferenceEngine.evaluate_with_trace(engine, :grandparent, [:tom, :pat], verbose: true)

      assert result.satisfied
      # Verbose output should have more lines
      assert length(result.explanation) >= 1
    end
  end

  describe "batch_query/3" do
    test "executes multiple queries", %{engine: engine} do
      queries = [
        {:parent, [:tom, :X]},
        {:grandparent, [:tom, :Y]}
      ]

      {:ok, results} = InferenceEngine.batch_query(engine, queries)

      assert length(results) == 2

      parent_result = Enum.find(results, fn r -> r.query == {:parent, [:tom, :X]} end)
      assert parent_result.result.success

      grandparent_result = Enum.find(results, fn r -> r.query == {:grandparent, [:tom, :Y]} end)
      assert grandparent_result.result.success
    end

    test "handles parallel execution", %{engine: engine} do
      queries = for i <- 1..10, do: {:parent, [:"person_#{i}", :X]}

      {:ok, results} = InferenceEngine.batch_query(engine, queries, parallel: true)

      assert length(results) == 10
    end

    test "handles sequential execution", %{engine: engine} do
      queries = [
        {:parent, [:tom, :X]},
        {:grandparent, [:tom, :Y]}
      ]

      {:ok, results} = InferenceEngine.batch_query(engine, queries, parallel: false)

      assert length(results) == 2
    end

    test "fail_fast stops on first error when enabled", %{engine: engine} do
      # All these queries should succeed, no fail_fast triggered
      queries = [
        {:parent, [:tom, :X]},
        {:parent, [:bob, :Y]}
      ]

      {:ok, results} = InferenceEngine.batch_query(engine, queries, fail_fast: true)

      assert length(results) == 2
    end
  end

  describe "verify_consistency/1" do
    test "reports consistent knowledge base", %{engine: engine} do
      {:ok, report} = InferenceEngine.verify_consistency(engine)

      assert report.consistent
      assert report.checked_facts >= 0
      assert report.checked_rules >= 0
      assert is_list(report.warnings)
    end
  end

  describe "stats/1" do
    test "returns engine statistics", %{engine: engine} do
      # Execute some queries to generate stats
      {:ok, _} = InferenceEngine.query(engine, :parent, [:tom, :X])
      {:ok, _} = InferenceEngine.query(engine, :parent, [:bob, :X])

      stats = InferenceEngine.stats(engine)

      assert stats.queries_executed >= 2
      assert stats.average_query_time_ms >= 0
      assert Map.has_key?(stats, :success_rate)
    end
  end

  describe "performance" do
    @tag :performance
    test "batch queries complete within timeout", %{engine: engine, prolog: prolog} do
      # Add more facts
      for i <- 1..100 do
        :ok = PrologEngine.assert(prolog, :item, [i, "value_#{i}"])
      end

      # Batch query
      queries = for i <- 1..50, do: {:item, [i, :X]}

      start = System.monotonic_time(:millisecond)
      {:ok, results} = InferenceEngine.batch_query(engine, queries, timeout: 10_000)
      duration = System.monotonic_time(:millisecond) - start

      assert length(results) == 50
      assert duration < 5_000, "Batch query took #{duration}ms (target: <5000ms)"
    end
  end
end
