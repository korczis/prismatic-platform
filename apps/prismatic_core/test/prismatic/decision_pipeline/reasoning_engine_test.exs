defmodule Prismatic.DecisionPipeline.ReasoningEngineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.ReasoningEngine

  test "name/0 returns canonical atom" do
    assert ReasoningEngine.name() == :reasoning_engine
  end

  defp decision_with(normalized, features \\ %{}) do
    %Decision{
      id: "test-id",
      input: %{},
      normalized: normalized,
      features: features
    }
  end

  describe "reason/2 — :weighted_signals" do
    test "scores hypotheses higher when supported by signals" do
      decision =
        decision_with(%{
          hypotheses: [
            %{id: :h1, label: "proceed", prior: 0.5},
            %{id: :h2, label: "halt", prior: 0.5}
          ],
          signals: [
            %{direction: :supports, hypothesis_id: :h1, strength: 0.9, category: :legal}
          ],
          weights: %{legal: 1.0}
        })

      reasoning = ReasoningEngine.reason(decision, :weighted_signals)
      [h1, h2] = reasoning.hypotheses

      assert h1.id == :h1 and h2.id == :h2
      assert h1.score > h2.score
      assert reasoning.top_hypothesis.id == :h1
    end

    test "produces a default hypothesis when none are supplied" do
      decision =
        decision_with(%{
          hypotheses: [],
          signals: [%{direction: :supports, strength: 0.8, category: :legal}],
          weights: %{}
        })

      reasoning = ReasoningEngine.reason(decision, :weighted_signals)
      assert [%{id: :default, score: score}] = reasoning.hypotheses
      assert score > 0.5
      assert reasoning.top_hypothesis.id == :default
    end

    test "no hypotheses and no signals → empty hypotheses, nil top" do
      decision = decision_with(%{hypotheses: [], signals: []})
      reasoning = ReasoningEngine.reason(decision, :weighted_signals)
      assert reasoning.hypotheses == []
      assert reasoning.top_hypothesis == nil
      assert reasoning.contradiction_index == 0.0
    end

    test "contradiction index reflects spread between hypothesis scores" do
      decision =
        decision_with(%{
          hypotheses: [
            %{id: :h1, label: "a", prior: 0.9},
            %{id: :h2, label: "b", prior: 0.1}
          ],
          signals: [],
          weights: %{}
        })

      reasoning = ReasoningEngine.reason(decision, :weighted_signals)
      assert reasoning.contradiction_index >= 0.5
    end

    test "scores are clamped to [0, 1]" do
      decision =
        decision_with(%{
          hypotheses: [%{id: :h, prior: 0.8}],
          signals:
            for(
              _ <- 1..20,
              do: %{
                direction: :supports,
                hypothesis_id: :h,
                strength: 1.0,
                category: :legal
              }
            ),
          weights: %{legal: 5.0}
        })

      reasoning = ReasoningEngine.reason(decision, :weighted_signals)
      [h] = reasoning.hypotheses
      assert h.score >= 0.0 and h.score <= 1.0
    end
  end

  describe "run/2" do
    test "writes to :reasoning slot" do
      decision =
        decision_with(%{
          hypotheses: [%{id: :h1, label: "x", prior: 0.5}],
          signals: [],
          weights: %{}
        })

      assert {:ok, %Decision{reasoning: reasoning}} = ReasoningEngine.run(decision, [])
      assert reasoning.method == :weighted_signals
      assert is_list(reasoning.hypotheses)
    end
  end
end
