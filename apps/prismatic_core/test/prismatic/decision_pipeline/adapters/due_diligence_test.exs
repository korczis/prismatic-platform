defmodule Prismatic.DecisionPipeline.Adapters.DueDiligenceTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.Adapters.DueDiligence

  defp dd_input(opts \\ []) do
    %{
      decision_case_id: Keyword.get(opts, :id, "case-123"),
      evidence:
        Keyword.get(opts, :evidence, [
          %{category: :legal, direction: :supports, reliability: 0.9, summary: "court clean"},
          %{category: :financial, direction: :supports, reliability: 0.8, summary: "audited"},
          %{category: :integrity, direction: :supports, reliability: 0.7, summary: "no flags"},
          %{category: :legal, direction: :refutes, reliability: 0.4, summary: "old dispute"}
        ]),
      hypotheses:
        Keyword.get(opts, :hypotheses, [
          %{id: :h1, label: "proceed", prior_confidence: 0.6},
          %{id: :h2, label: "halt", prior_confidence: 0.4}
        ])
    }
  end

  describe "to_pipeline_input/1" do
    test "maps DD evidence to canonical signals" do
      pipeline_input = DueDiligence.to_pipeline_input(dd_input())

      assert pipeline_input.domain == :due_diligence
      assert length(pipeline_input.signals) == 4

      legal_supports =
        Enum.find(pipeline_input.signals, &(&1.category == :legal and &1.direction == :supports))

      assert legal_supports.strength == 0.9
    end

    test "carries decision_case_id into context" do
      input = DueDiligence.to_pipeline_input(dd_input(id: "case-xyz"))
      assert input.context.decision_case_id == "case-xyz"
    end

    test "extracts priors from hypotheses" do
      input = DueDiligence.to_pipeline_input(dd_input())
      assert input.priors == %{h1: 0.6, h2: 0.4}
    end
  end

  describe "score_via_pipeline/2" do
    test "returns ok with decision, scorecard, and recommendation" do
      assert {:ok, result} = DueDiligence.score_via_pipeline(dd_input())

      assert %Decision{} = result.decision
      assert is_map(result.scorecard)
      assert is_map(result.recommendation)
    end

    test "scorecard is shape-compatible with legacy ScoreCard" do
      assert {:ok, %{scorecard: scorecard}} = DueDiligence.score_via_pipeline(dd_input())

      keys = Map.keys(scorecard) |> Enum.sort()

      expected =
        ~w(confidence contradiction_index coverage decision_case_id evidence_score
           financial_score integrity_score legal_score missing_evidence overall_score
           top_drivers)a
        |> Enum.sort()

      assert keys == expected
    end

    test "recommendation is shape-compatible with legacy Recommendation" do
      assert {:ok, %{recommendation: rec}} = DueDiligence.score_via_pipeline(dd_input())

      assert is_binary(rec.verdict)
      assert is_float(rec.confidence)
      assert rec.risk_level in ~w(low medium high critical)
      assert is_binary(rec.summary)
      assert is_list(rec.top_drivers)
      assert is_list(rec.counter_evidence)
      assert is_list(rec.what_would_change)
    end

    test "high-quality supportive evidence yields proceed verdict" do
      input =
        dd_input(
          evidence: [
            %{category: :legal, direction: :supports, reliability: 0.95},
            %{category: :financial, direction: :supports, reliability: 0.9},
            %{category: :integrity, direction: :supports, reliability: 0.95},
            %{category: :legal, direction: :supports, reliability: 0.85}
          ],
          hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.7}]
        )

      assert {:ok, %{recommendation: rec}} = DueDiligence.score_via_pipeline(input)
      assert rec.verdict in ~w(proceed proceed_with_conditions)
      assert rec.confidence >= 0.5
    end

    test "halt verdict for refuting evidence" do
      input =
        dd_input(
          evidence: [
            %{category: :legal, direction: :refutes, reliability: 0.9},
            %{category: :financial, direction: :refutes, reliability: 0.9}
          ],
          hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.2}]
        )

      assert {:ok, %{recommendation: rec}} = DueDiligence.score_via_pipeline(input)
      assert rec.verdict in ~w(caution halt)
    end

    test "scorecard.missing_evidence flags insufficient input" do
      input =
        dd_input(
          evidence: [%{category: :legal, direction: :supports, reliability: 0.9}],
          hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}]
        )

      assert {:ok, %{scorecard: scorecard}} = DueDiligence.score_via_pipeline(input)
      assert not Enum.empty?(scorecard.missing_evidence)
    end

    test "telemetry source is :dd_adapter" do
      handler_id = "dd-adapter-source-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :decision, :complete],
        fn _, _, metadata, _ -> send(test_pid, {:source, metadata.source}) end,
        nil
      )

      try do
        {:ok, _} = DueDiligence.score_via_pipeline(dd_input())
        assert_received {:source, :dd_adapter}
      after
        :telemetry.detach(handler_id)
      end
    end
  end
end
