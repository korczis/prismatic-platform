defmodule PrismaticIntelligence.Evaluation.PipelineTest do
  use ExUnit.Case

  alias PrismaticIntelligence.Decision.Coordinator
  alias PrismaticIntelligence.Evaluation.Pipeline
  alias PrismaticIntelligence.Types.Hypothesis

  setup do
    # Ensure processes are running
    for mod <- [Coordinator, Pipeline] do
      case Process.whereis(mod) do
        nil -> {:ok, _} = mod.start_link([])
        _pid -> :ok
      end
    end

    :ok
  end

  describe "evaluate/3" do
    test "evaluates a decided decision" do
      h1 = Hypothesis.new("High risk", confidence: 0.8)
      h2 = Hypothesis.new("Low risk", confidence: 0.2)
      {:ok, decision} = Coordinator.decide("Risk?", [h1, h2], [], :bayesian)

      {:ok, evaluation} = Pipeline.evaluate(
        decision.id,
        %{risk: :high, confidence: 0.75}
      )

      assert is_binary(evaluation.id)
      assert evaluation.decision_id == decision.id
      assert is_float(evaluation.deviation)
      assert is_boolean(evaluation.pass)
    end

    test "marks decision as evaluated" do
      h1 = Hypothesis.new("A", confidence: 0.7)
      h2 = Hypothesis.new("B", confidence: 0.3)
      {:ok, decision} = Coordinator.decide("Q?", [h1, h2], [], :bayesian)

      {:ok, _eval} = Pipeline.evaluate(decision.id, %{confidence: 0.7})

      {:ok, updated_decision} = Coordinator.get_decision(decision.id)
      assert updated_decision.status == :evaluated
    end

    test "returns error for nonexistent decision" do
      assert {:error, :decision_not_found} = Pipeline.evaluate("fake-id", %{})
    end

    test "returns error for already evaluated decision" do
      h1 = Hypothesis.new("A", confidence: 0.7)
      h2 = Hypothesis.new("B", confidence: 0.3)
      {:ok, decision} = Coordinator.decide("Q?", [h1, h2], [], :bayesian)

      {:ok, _} = Pipeline.evaluate(decision.id, %{confidence: 0.7})

      # Second evaluation should fail (status is now :evaluated)
      assert {:error, {:invalid_status, :evaluated}} =
               Pipeline.evaluate(decision.id, %{confidence: 0.7})
    end

    test "computes low deviation for matching outcomes" do
      h1 = Hypothesis.new("A", confidence: 0.8)
      h2 = Hypothesis.new("B", confidence: 0.2)
      {:ok, decision} = Coordinator.decide("Q?", [h1, h2], [], :bayesian)

      # Actual outcome matches confidence closely
      {:ok, eval} = Pipeline.evaluate(
        decision.id,
        %{confidence: decision.confidence},
        tolerance: 0.3
      )

      assert eval.deviation < 0.3
      assert eval.pass == true
    end
  end

  describe "statistics/0" do
    test "returns aggregated statistics" do
      stats = Pipeline.statistics()

      assert is_integer(stats.total)
      assert is_integer(stats.passed)
      assert is_integer(stats.failed)
      assert is_float(stats.pass_rate)
      assert is_float(stats.avg_deviation)
      assert is_map(stats.failure_breakdown)
    end
  end
end
