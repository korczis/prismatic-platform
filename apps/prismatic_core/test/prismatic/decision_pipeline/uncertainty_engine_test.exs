defmodule Prismatic.DecisionPipeline.UncertaintyEngineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.UncertaintyEngine

  test "name/0 returns canonical atom" do
    assert UncertaintyEngine.name() == :uncertainty_engine
  end

  defp build(reasoning, features \\ %{}) do
    %Decision{
      id: "id",
      input: %{},
      reasoning: reasoning,
      features: features
    }
  end

  describe "synthesize/2" do
    test "base confidence equals top hypothesis score" do
      decision =
        build(%{top_hypothesis: %{score: 0.7}, contradiction_index: 0.0})

      {final, uncertainty} = UncertaintyEngine.synthesize(decision, [])
      assert uncertainty.base == 0.7
      assert uncertainty.contradiction_penalty == 0.0
      assert uncertainty.coverage_penalty == 0.0
      assert final == 0.7
      assert uncertainty.band == :medium
    end

    test "contradiction index reduces final confidence" do
      decision =
        build(%{top_hypothesis: %{score: 0.8}, contradiction_index: 0.5})

      {final, _} = UncertaintyEngine.synthesize(decision, contradiction_weight: 0.4)
      assert_in_delta final, 0.6, 0.0001
    end

    test "missing evidence applies coverage penalty" do
      decision =
        build(
          %{top_hypothesis: %{score: 1.0}, contradiction_index: 0.0},
          %{evidence_count: 1}
        )

      {final, uncertainty} =
        UncertaintyEngine.synthesize(decision, expected_evidence: 4, coverage_weight: 0.4)

      assert uncertainty.coverage_penalty > 0.0
      assert final < 1.0
    end

    test "no top hypothesis → 0.0 base" do
      decision = build(%{top_hypothesis: nil, contradiction_index: 0.0})
      {final, uncertainty} = UncertaintyEngine.synthesize(decision, [])
      assert final == 0.0
      assert uncertainty.band == :very_low
    end

    test "confidence band labels at boundaries" do
      assert {0.75, %{band: :high}} =
               UncertaintyEngine.synthesize(
                 build(%{top_hypothesis: %{score: 0.75}, contradiction_index: 0.0}),
                 []
               )

      assert {0.5, %{band: :medium}} =
               UncertaintyEngine.synthesize(
                 build(%{top_hypothesis: %{score: 0.5}, contradiction_index: 0.0}),
                 []
               )

      assert {0.25, %{band: :low}} =
               UncertaintyEngine.synthesize(
                 build(%{top_hypothesis: %{score: 0.25}, contradiction_index: 0.0}),
                 []
               )

      assert {0.1, %{band: :very_low}} =
               UncertaintyEngine.synthesize(
                 build(%{top_hypothesis: %{score: 0.1}, contradiction_index: 0.0}),
                 []
               )
    end
  end

  describe "run/2" do
    test "writes to :uncertainty slot and sets confidence" do
      decision = build(%{top_hypothesis: %{score: 0.6}, contradiction_index: 0.0})
      assert {:ok, %Decision{uncertainty: uncertainty, confidence: 0.6}} =
               UncertaintyEngine.run(decision, [])

      assert uncertainty.final == 0.6
    end
  end
end
