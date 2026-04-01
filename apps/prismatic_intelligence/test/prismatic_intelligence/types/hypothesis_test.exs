defmodule PrismaticIntelligence.Types.HypothesisTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligence.Types.Hypothesis

  describe "new/2" do
    test "creates hypothesis with default confidence" do
      h = Hypothesis.new("Test hypothesis")
      assert h.label == "Test hypothesis"
      assert h.confidence == 0.5
      assert h.source == :system
      assert is_binary(h.id)
      assert h.supporting_evidence == []
      assert h.contradicting_evidence == []
      assert h.reasoning_trace == []
    end

    test "creates hypothesis with custom confidence" do
      h = Hypothesis.new("High risk", confidence: 0.8)
      assert h.confidence == 0.8
    end

    test "creates hypothesis with custom source" do
      h = Hypothesis.new("Test", source: :osint_agent)
      assert h.source == :osint_agent
    end

    test "rejects confidence out of bounds" do
      assert_raise MatchError, fn ->
        Hypothesis.new("Test", confidence: 1.5)
      end

      assert_raise MatchError, fn ->
        Hypothesis.new("Test", confidence: -0.1)
      end
    end
  end

  describe "add_support/2" do
    test "adds supporting evidence" do
      h = Hypothesis.new("Test")
      ev = %{id: "e1", type: :osint, content: "found", weight: 0.8, source: "agent-1", timestamp: DateTime.utc_now()}
      updated = Hypothesis.add_support(h, ev)

      assert length(updated.supporting_evidence) == 1
      assert hd(updated.supporting_evidence).id == "e1"
    end

    test "accumulates multiple evidence items" do
      h = Hypothesis.new("Test")

      h =
        Enum.reduce(1..3, h, fn i, acc ->
          ev = %{id: "e#{i}", type: :osint, content: "data", weight: 0.5, source: "agent", timestamp: DateTime.utc_now()}
          Hypothesis.add_support(acc, ev)
        end)

      assert length(h.supporting_evidence) == 3
    end
  end

  describe "add_contradiction/2" do
    test "adds contradicting evidence" do
      h = Hypothesis.new("Test")
      ev = %{id: "c1", type: :financial, content: "negative", weight: 0.6, source: "agent-2", timestamp: DateTime.utc_now()}
      updated = Hypothesis.add_contradiction(h, ev)

      assert length(updated.contradicting_evidence) == 1
    end
  end

  describe "update_confidence/3" do
    test "updates confidence and records trace" do
      h = Hypothesis.new("Test", confidence: 0.5)
      updated = Hypothesis.update_confidence(h, 0.8, :bayesian_update)

      assert updated.confidence == 0.8
      assert length(updated.reasoning_trace) == 1

      trace_step = hd(updated.reasoning_trace)
      assert trace_step.operation == :bayesian_update
      assert trace_step.input == 0.5
      assert trace_step.output == 0.8
    end

    test "accumulates trace steps" do
      h = Hypothesis.new("Test", confidence: 0.5)
      h = Hypothesis.update_confidence(h, 0.6, :step_1)
      h = Hypothesis.update_confidence(h, 0.7, :step_2)

      assert length(h.reasoning_trace) == 2
      assert Enum.at(h.reasoning_trace, 0).operation == :step_1
      assert Enum.at(h.reasoning_trace, 1).operation == :step_2
    end

    test "rejects out of bounds confidence" do
      h = Hypothesis.new("Test")

      assert_raise FunctionClauseError, fn ->
        Hypothesis.update_confidence(h, 1.5, :bad)
      end
    end
  end

  describe "evidence_strength/1" do
    test "returns 0.5 for no evidence" do
      h = Hypothesis.new("Test")
      assert Hypothesis.evidence_strength(h) == 0.5
    end

    test "returns 1.0 for only supporting evidence" do
      h = Hypothesis.new("Test")
      ev = %{id: "e1", type: :osint, content: "found", weight: 1.0, source: "agent", timestamp: DateTime.utc_now()}
      h = Hypothesis.add_support(h, ev)

      assert Hypothesis.evidence_strength(h) == 1.0
    end

    test "returns 0.0 for only contradicting evidence" do
      h = Hypothesis.new("Test")
      ev = %{id: "c1", type: :osint, content: "negative", weight: 1.0, source: "agent", timestamp: DateTime.utc_now()}
      h = Hypothesis.add_contradiction(h, ev)

      assert Hypothesis.evidence_strength(h) == 0.0
    end

    test "returns weighted ratio for mixed evidence" do
      h = Hypothesis.new("Test")
      support = %{id: "e1", type: :osint, content: "ok", weight: 0.8, source: "a", timestamp: DateTime.utc_now()}
      contra = %{id: "c1", type: :osint, content: "bad", weight: 0.2, source: "b", timestamp: DateTime.utc_now()}

      h = Hypothesis.add_support(h, support)
      h = Hypothesis.add_contradiction(h, contra)

      strength = Hypothesis.evidence_strength(h)
      assert_in_delta strength, 0.8, 0.01
    end
  end
end
