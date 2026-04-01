defmodule PrismaticIntelligence.Types.DecisionTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligence.Types.{Decision, Hypothesis}

  describe "new/3" do
    test "creates pending decision" do
      d = Decision.new("Is entity risky?", :bayesian)
      assert d.status == :pending
      assert d.strategy == :bayesian
      assert d.question == "Is entity risky?"
      assert is_binary(d.id)
      assert d.hypotheses == []
      assert d.selected == nil
      assert d.confidence == nil
    end

    test "accepts context option" do
      d = Decision.new("Test", :bayesian, context: %{agent_id: "a1"})
      assert d.context == %{agent_id: "a1"}
    end
  end

  describe "add_hypotheses/2" do
    test "adds hypotheses and transitions to evaluating" do
      d = Decision.new("Test", :bayesian)
      h1 = Hypothesis.new("A", confidence: 0.6)
      h2 = Hypothesis.new("B", confidence: 0.4)

      updated = Decision.add_hypotheses(d, [h1, h2])
      assert updated.status == :evaluating
      assert length(updated.hypotheses) == 2
    end

    test "only works on pending decisions" do
      d = Decision.new("Test", :bayesian)
      h = Hypothesis.new("A")
      d = Decision.add_hypotheses(d, [h])

      # Now status is :evaluating, should fail
      assert_raise FunctionClauseError, fn ->
        Decision.add_hypotheses(d, [h])
      end
    end
  end

  describe "resolve/4" do
    test "resolves decision with selected hypothesis" do
      d = Decision.new("Test", :bayesian)
      h = Hypothesis.new("Winner", confidence: 0.9)
      d = Decision.add_hypotheses(d, [h])

      resolved = Decision.resolve(d, h, 0.85, 1500)
      assert resolved.status == :decided
      assert resolved.selected.label == "Winner"
      assert resolved.confidence == 0.85
      assert resolved.duration_us == 1500
      assert resolved.decided_at != nil
    end

    test "rejects invalid confidence" do
      d = Decision.new("Test", :bayesian)
      h = Hypothesis.new("A")
      d = Decision.add_hypotheses(d, [h])

      assert_raise FunctionClauseError, fn ->
        Decision.resolve(d, h, 1.5, 100)
      end
    end
  end

  describe "mark_evaluated/2" do
    test "transitions decided to evaluated" do
      d = Decision.new("Test", :bayesian)
      h = Hypothesis.new("A")
      d = Decision.add_hypotheses(d, [h])
      d = Decision.resolve(d, h, 0.8, 100)

      evaluated = Decision.mark_evaluated(d, %{pass: true})
      assert evaluated.status == :evaluated
      assert evaluated.metadata.evaluation.pass == true
    end

    test "only works on decided status" do
      d = Decision.new("Test", :bayesian)

      assert_raise FunctionClauseError, fn ->
        Decision.mark_evaluated(d, %{})
      end
    end
  end

  describe "fail/2" do
    test "transitions to failed with reason" do
      d = Decision.new("Test", :bayesian)
      failed = Decision.fail(d, :timeout)

      assert failed.status == :failed
      assert failed.metadata.failure_reason == :timeout
    end
  end

  describe "append_trace/3" do
    test "appends trace step" do
      d = Decision.new("Test", :bayesian)
      d = Decision.append_trace(d, :evidence_gathered, %{count: 5})

      assert length(d.reasoning_trace) == 1
      step = hd(d.reasoning_trace)
      assert step.operation == :evidence_gathered
      assert step.data == %{count: 5}
    end
  end
end
