defmodule Prismatic.DecisionPipeline.ExplanationEngineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.ExplanationEngine

  test "name/0 returns canonical atom" do
    assert ExplanationEngine.name() == :explanation_engine
  end

  defp full_decision(opts \\ []) do
    %Decision{
      id: "id",
      input: %{},
      normalized: Keyword.get(opts, :normalized, %{}),
      reasoning:
        Keyword.get(opts, :reasoning, %{
          method: :weighted_signals,
          contradiction_index: 0.1,
          top_hypothesis: %{label: "proceed", supporting: 3, refuting: 1}
        }),
      uncertainty:
        Keyword.get(opts, :uncertainty, %{
          band: :medium,
          contradiction_penalty: 0.1,
          coverage_penalty: 0.0
        }),
      confidence: Keyword.get(opts, :confidence, 0.6),
      decision: Keyword.get(opts, :decision, :proceed_with_conditions)
    }
  end

  describe "build/1" do
    test "produces the canonical schema" do
      explanation = ExplanationEngine.build(full_decision())

      assert %{
               verdict: :proceed_with_conditions,
               confidence: 0.6,
               confidence_band: :medium,
               top_drivers: drivers,
               counter_evidence: counters,
               what_would_change: changes,
               method: :weighted_signals,
               contradiction_index: 0.1
             } = explanation

      assert is_list(drivers) and not Enum.empty?(drivers)
      assert is_list(counters) and not Enum.empty?(counters)
      assert is_list(changes)
    end

    test "empty explanation when no top hypothesis" do
      explanation =
        ExplanationEngine.build(
          full_decision(
            reasoning: %{method: :weighted_signals, contradiction_index: 0.0, top_hypothesis: nil}
          )
        )

      assert explanation.top_drivers == []
      assert explanation.counter_evidence == []
    end

    test "what_would_change suggests evidence when coverage gap exists" do
      explanation =
        ExplanationEngine.build(
          full_decision(
            uncertainty: %{band: :low, contradiction_penalty: 0.0, coverage_penalty: 0.3}
          )
        )

      assert "Gather more evidence to close coverage gap" in explanation.what_would_change
    end

    test "surfaces jurisdiction context when present" do
      explanation =
        ExplanationEngine.build(
          full_decision(normalized: %{context: %{jurisdiction: "CZ"}})
        )

      assert Enum.any?(explanation.top_drivers, &String.contains?(&1, "CZ"))
    end
  end

  describe "run/2" do
    test "writes to :explanation slot" do
      assert {:ok, %Decision{explanation: explanation}} =
               ExplanationEngine.run(full_decision(), [])

      assert explanation.verdict == :proceed_with_conditions
    end
  end
end
