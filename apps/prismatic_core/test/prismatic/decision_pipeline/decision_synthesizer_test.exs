defmodule Prismatic.DecisionPipeline.DecisionSynthesizerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.DecisionSynthesizer

  test "name/0 returns canonical atom" do
    assert DecisionSynthesizer.name() == :decision_synthesizer
  end

  defp build(confidence, reasoning \\ %{top_hypothesis: %{id: :h, label: "x"}}) do
    %Decision{
      id: "id",
      input: %{},
      reasoning: reasoning,
      confidence: confidence
    }
  end

  describe "default_verdict/1" do
    test "maps confidence bands to verdicts" do
      assert DecisionSynthesizer.default_verdict(build(0.9)) == :proceed
      assert DecisionSynthesizer.default_verdict(build(0.6)) == :proceed_with_conditions
      assert DecisionSynthesizer.default_verdict(build(0.3)) == :caution
      assert DecisionSynthesizer.default_verdict(build(0.1)) == :halt
    end
  end

  describe "synthesize/2" do
    test "errors short-circuit to :halt_due_to_error" do
      decision = %Decision{
        id: "id",
        input: %{},
        errors: [{:s, :r}],
        reasoning: %{top_hypothesis: %{score: 0.9}}
      }

      assert DecisionSynthesizer.synthesize(decision, &DecisionSynthesizer.default_verdict/1) ==
               :halt_due_to_error
    end

    test "missing top hypothesis short-circuits to :insufficient_input" do
      decision = build(0.9, %{top_hypothesis: nil})

      assert DecisionSynthesizer.synthesize(decision, &DecisionSynthesizer.default_verdict/1) ==
               :insufficient_input
    end

    test "applies a custom verdict_fn" do
      decision = build(0.9)
      assert DecisionSynthesizer.synthesize(decision, fn _ -> :ship end) == :ship
    end
  end

  describe "run/2" do
    test "sets the decision and stores the threshold" do
      decision = build(0.6)

      assert {:ok, %Decision{decision: :proceed_with_conditions, metadata: metadata}} =
               DecisionSynthesizer.run(decision, [])

      assert metadata.confidence_threshold == 0.4
      assert metadata.escalation? == false
    end

    test "flags escalation when confidence below threshold" do
      decision = build(0.2)
      assert {:ok, %Decision{metadata: metadata}} = DecisionSynthesizer.run(decision, [])
      assert metadata.escalation? == true
      assert metadata.escalation_reason == :low_confidence
    end

    test "honors custom verdict_fn opt" do
      decision = build(0.9)

      assert {:ok, %Decision{decision: :ship}} =
               DecisionSynthesizer.run(decision, verdict_fn: fn _ -> :ship end)
    end
  end
end
