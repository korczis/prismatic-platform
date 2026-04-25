defmodule PrismaticIntelligence.Decision.CoordinatorTest do
  use ExUnit.Case

  alias PrismaticIntelligence.Decision.Coordinator
  alias PrismaticIntelligence.Types.Hypothesis

  setup do
    # The Coordinator is started by the application supervisor
    # Ensure it's running
    case Process.whereis(Coordinator) do
      nil ->
        {:ok, _pid} = Coordinator.start_link([])
        :ok

      _pid ->
        :ok
    end

    :ok
  end

  describe "decide/5" do
    test "makes a decision with bayesian strategy" do
      h1 = Hypothesis.new("Entity is legitimate", confidence: 0.7)
      h2 = Hypothesis.new("Entity is fraudulent", confidence: 0.3)

      {:ok, decision} =
        Coordinator.decide(
          "Is entity legitimate?",
          [h1, h2],
          [],
          :bayesian
        )

      assert decision.status == :decided
      assert decision.selected != nil
      assert decision.confidence > 0.0
      assert decision.confidence <= 1.0
      assert decision.duration_us > 0
      assert decision.strategy == :bayesian
      assert is_list(decision.reasoning_trace)
      assert decision.reasoning_trace != []
    end

    test "makes a decision with competing_hypotheses strategy" do
      h1 = Hypothesis.new("Option A", confidence: 0.5)
      h2 = Hypothesis.new("Option B", confidence: 0.5)

      {:ok, decision} =
        Coordinator.decide(
          "Which option?",
          [h1, h2],
          [],
          :competing_hypotheses
        )

      assert decision.status == :decided
      assert decision.strategy == :competing_hypotheses
    end

    test "makes a decision with monte_carlo strategy" do
      h1 = Hypothesis.new("High risk", confidence: 0.6)
      h2 = Hypothesis.new("Low risk", confidence: 0.4)

      {:ok, decision} =
        Coordinator.decide(
          "Risk level?",
          [h1, h2],
          [],
          :monte_carlo,
          seed: 42,
          iterations: 100
        )

      assert decision.status == :decided
      assert decision.strategy == :monte_carlo
    end

    test "returns error for unknown strategy" do
      h = Hypothesis.new("Test")

      assert {:error, {:unknown_strategy, :nonexistent}} =
               Coordinator.decide("Q?", [h], [], :nonexistent)
    end

    test "returns error for empty hypotheses" do
      assert {:error, :no_hypotheses} =
               Coordinator.decide("Q?", [], [], :bayesian)
    end

    test "stores decision in ETS" do
      h = Hypothesis.new("Test", confidence: 0.8)
      {:ok, decision} = Coordinator.decide("Q?", [h, Hypothesis.new("B")], [], :bayesian)

      {:ok, stored} = Coordinator.get_decision(decision.id)
      assert stored.id == decision.id
    end

    test "records evidence summary" do
      h1 = Hypothesis.new("A", confidence: 0.6)
      h2 = Hypothesis.new("B", confidence: 0.4)

      evidence = [
        %{id: "e1", type: :osint, content: "data", weight: 0.8, source: "agent", timestamp: DateTime.utc_now()},
        %{id: "e2", type: :financial, content: "data", weight: 0.6, source: "agent", timestamp: DateTime.utc_now()}
      ]

      {:ok, decision} = Coordinator.decide("Q?", [h1, h2], evidence, :bayesian)

      assert decision.evidence_summary.total_items == 2
      assert decision.evidence_summary.by_type[:osint] == 1
      assert decision.evidence_summary.by_type[:financial] == 1
    end
  end

  describe "get_decision/1" do
    test "returns not_found for nonexistent ID" do
      assert {:error, :not_found} = Coordinator.get_decision("nonexistent")
    end
  end

  describe "list_decisions/1" do
    test "lists recent decisions" do
      h1 = Hypothesis.new("A", confidence: 0.6)
      h2 = Hypothesis.new("B", confidence: 0.4)

      {:ok, _d1} = Coordinator.decide("Q1?", [h1, h2], [], :bayesian)
      {:ok, _d2} = Coordinator.decide("Q2?", [h1, h2], [], :bayesian)

      decisions = Coordinator.list_decisions(limit: 10)
      assert length(decisions) >= 2
    end

    test "filters by status" do
      h = Hypothesis.new("A", confidence: 0.7)
      {:ok, _} = Coordinator.decide("Q?", [h, Hypothesis.new("B")], [], :bayesian)

      decided = Coordinator.list_decisions(status: :decided)
      assert Enum.all?(decided, &(&1.status == :decided))
    end
  end

  describe "available_strategies/0" do
    test "returns all strategy names" do
      strategies = Coordinator.available_strategies()
      assert :bayesian in strategies
      assert :competing_hypotheses in strategies
      assert :monte_carlo in strategies
    end
  end
end
