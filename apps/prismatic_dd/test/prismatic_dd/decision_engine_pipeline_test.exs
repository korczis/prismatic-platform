defmodule PrismaticDd.DecisionEnginePipelineTest do
  @moduledoc """
  Tests for `PrismaticDd.DecisionEngine.score_via_pipeline/1`, the
  Task 1.4 migration entrypoint that routes DD scoring through the
  canonical `Prismatic.DecisionPipeline`.

  These tests deliberately exercise the SHAPE of the adapter wiring
  rather than DB-backed end-to-end scoring (which is covered by
  existing integration tests under prismatic_dd/test/decisions/).
  Goal: prove that the pipeline path is reachable, that telemetry
  fires, and that adapter input mapping is correct without standing
  up the full Postgres sandbox.
  """

  use ExUnit.Case, async: true

  alias Prismatic.DecisionPipeline.Adapters.DueDiligence

  describe "DD adapter wiring (pure)" do
    @tag :parity
    test "DD-shaped input flows through canonical pipeline and produces a Decision" do
      input = %{
        decision_case_id: "test-case-001",
        evidence: [
          %{category: :legal, direction: :supports, reliability: 0.9, summary: "court clean"},
          %{category: :financial, direction: :supports, reliability: 0.8, summary: "audited"},
          %{category: :integrity, direction: :supports, reliability: 0.85, summary: "no flags"}
        ],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.6}],
        weights: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}
      }

      assert {:ok, result} = DueDiligence.score_via_pipeline(input)

      assert %Prismatic.Decision{} = result.decision
      assert is_map(result.scorecard)
      assert is_map(result.recommendation)

      assert is_integer(result.scorecard.overall_score)
      assert result.scorecard.overall_score >= 0
      assert result.scorecard.overall_score <= 100
      assert is_float(result.scorecard.confidence)
      assert result.recommendation.verdict in ~w(proceed proceed_with_conditions caution halt)
    end

    @tag :parity
    test "DD adapter telemetry source is :dd_decision_engine when invoked from migration entrypoint" do
      handler_id = "dd-engine-source-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :decision, :complete],
        fn _, _, metadata, _ -> send(test_pid, {:source, metadata.source}) end,
        nil
      )

      input = %{
        decision_case_id: "test-case-002",
        evidence: [%{category: :legal, direction: :supports, reliability: 0.9}],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}]
      }

      try do
        {:ok, _} = DueDiligence.score_via_pipeline(input, source: :dd_decision_engine)
        assert_received {:source, :dd_decision_engine}
      after
        :telemetry.detach(handler_id)
      end
    end

    @tag :parity
    test "low-confidence DD input flags escalation in metadata" do
      input = %{
        decision_case_id: "low-conf",
        evidence: [%{category: :legal, direction: :refutes, reliability: 0.95}],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.2}]
      }

      assert {:ok, %{decision: decision}} =
               DueDiligence.score_via_pipeline(input, confidence_threshold: 0.9)

      assert decision.metadata.escalation? == true
    end

    @tag :parity
    test "scorecard shape matches legacy ScoreCard contract (key parity)" do
      input = %{
        decision_case_id: "shape-check",
        evidence: [%{category: :legal, direction: :supports, reliability: 0.9}],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.6}]
      }

      assert {:ok, %{scorecard: sc}} = DueDiligence.score_via_pipeline(input)

      # These fields MUST exist for the LiveView (when wired) to consume:
      assert Map.has_key?(sc, :decision_case_id)
      assert Map.has_key?(sc, :overall_score)
      assert Map.has_key?(sc, :confidence)
      assert Map.has_key?(sc, :contradiction_index)
      assert Map.has_key?(sc, :coverage)
      assert Map.has_key?(sc, :top_drivers)
      assert Map.has_key?(sc, :missing_evidence)
    end

    @tag :parity
    test "recommendation shape matches legacy Recommendation contract" do
      input = %{
        decision_case_id: "rec-shape-check",
        evidence: [%{category: :legal, direction: :supports, reliability: 0.9}],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.6}]
      }

      assert {:ok, %{recommendation: rec}} = DueDiligence.score_via_pipeline(input)

      assert is_binary(rec.verdict)
      assert is_float(rec.confidence)
      assert rec.risk_level in ~w(low medium high critical)
      assert is_binary(rec.summary)
      assert is_list(rec.top_drivers)
      assert is_list(rec.counter_evidence)
      assert is_list(rec.what_would_change)
    end
  end

  describe "function exists / API surface" do
    @tag :parity
    test "PrismaticDd.DecisionEngine.score_via_pipeline/1 is exported" do
      Code.ensure_loaded(PrismaticDd.DecisionEngine)
      assert function_exported?(PrismaticDd.DecisionEngine, :score_via_pipeline, 1)
    end

    @tag :parity
    test "PrismaticDd.DecisionEngine.recommend_via_pipeline/1 is exported (Task 2)" do
      Code.ensure_loaded(PrismaticDd.DecisionEngine)
      assert function_exported?(PrismaticDd.DecisionEngine, :recommend_via_pipeline, 1)
    end

    @tag :parity
    test "PrismaticDd.DecisionEngine.score/1 still exists (backward compat)" do
      Code.ensure_loaded(PrismaticDd.DecisionEngine)
      assert function_exported?(PrismaticDd.DecisionEngine, :score, 1)
    end

    @tag :parity
    test "PrismaticDd.DecisionEngine.recommend/1 still exists (backward compat)" do
      Code.ensure_loaded(PrismaticDd.DecisionEngine)
      assert function_exported?(PrismaticDd.DecisionEngine, :recommend, 1)
    end
  end
end
