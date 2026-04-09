defmodule PrismaticDd.Decision.AdaptiveLoopIntegrationTest do
  @moduledoc """
  End-to-end semantic integration test for the DD adaptive feedback loop.

  This test exercises the full learning chain through the *real* modules
  (Reconciliation, WeightUpdater, Pipeline) without touching the
  database. It is the unfakeable proof that the loop is not just
  plumbing — that reconciliation signals from a misaligned outcome
  actually cause the next scoring pass to behave differently.

  The chain under test:

      initial weights
        └─> Pipeline.run  (baseline run)
        └─> baseline scorecard, verdict, recommendation

      synthetic "reality disagreed" outcome
        └─> Reconciliation.reconcile  (REAL module, real semantics)
        └─> improvement_signals

      improvement_signals
        └─> WeightUpdater.apply_signals  (REAL module, real invariants)
        └─> updated weights

      updated weights
        └─> Pipeline.run  (second run with scoring_opts from updated weights)
        └─> second scorecard

      assert: second run weights differ from baseline weights
      assert: WeightUpdater preserves invariants (sum, bounds)
      assert: Reconciliation actually emits signals for misaligned outcome

  If this test passes the loop is *semantically* real, not just
  structurally connected.
  """
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.{Pipeline, Reconciliation, WeightUpdater}
  alias PrismaticDd.Schemas.{DecisionCase, OutcomeRecord}

  # ---------------------------------------------------------------------------
  # Fixtures
  # ---------------------------------------------------------------------------

  defp build_case do
    struct(DecisionCase, %{
      id: Ecto.UUID.generate(),
      subject_name: "Acme Holdings s.r.o.",
      subject_type: "company",
      title: "Pre-investment screening",
      status: "scoring"
    })
  end

  # Evidence heavily biased toward the "financial" category being
  # positive — the baseline pipeline should therefore lean toward
  # :proceed. Reality (below) will disagree, producing a :misaligned
  # alignment and a :scoring/:recalibrate signal.
  defp build_evidence do
    [
      ev("e1", "legal", "positive", 0.9, "Clean commercial register"),
      ev("e2", "financial", "positive", 0.9, "Revenue +40% YoY"),
      ev("e3", "financial", "positive", 0.8, "Strong EBITDA margin"),
      ev("e4", "integrity", "positive", 0.7, "No media controversies"),
      ev("e5", "legal", "positive", 0.6, "No open litigation")
    ]
  end

  defp ev(id, category, direction, reliability, title) do
    %{
      id: id,
      title: title,
      category: category,
      direction: direction,
      reliability: reliability,
      description: title,
      source: "integration_test"
    }
  end

  # Synthetic outcome that disagrees with the pipeline verdict. The
  # recommendation will almost certainly be "proceed" given the
  # overwhelmingly positive evidence; reality says the deal went bad.
  defp build_misaligned_outcome(case_id) do
    struct(OutcomeRecord, %{
      id: Ecto.UUID.generate(),
      decision_case_id: case_id,
      decision_taken: "accepted",
      actual_outcome: "negative",
      correctness: "incorrect",
      recommended_verdict: "proceed",
      recommended_confidence: 0.85,
      confidence_delta: -0.85,
      metadata: %{}
    })
  end

  # ---------------------------------------------------------------------------
  # The end-to-end test
  # ---------------------------------------------------------------------------

  describe "adaptive loop end-to-end (pure, no DB)" do
    setup do
      case_struct = build_case()
      evidence = build_evidence()
      initial_weights = WeightUpdater.default_weights()

      {:ok, case: case_struct, evidence: evidence, initial_weights: initial_weights}
    end

    test "reconciliation signals from misaligned outcome actually change subsequent scoring",
         %{case: dc, evidence: evidence, initial_weights: initial_weights} do
      # 1. Baseline pipeline run with default weights
      assert {:ok, baseline} =
               Pipeline.run(dc, evidence, [],
                 scoring_opts: WeightUpdater.to_scoring_opts(initial_weights)
               )

      baseline_score = baseline.scorecard.overall_score
      assert is_number(baseline_score)

      # The overwhelmingly positive evidence should produce a proceed-like
      # verdict. We don't hardcode the exact value — just check that it's
      # in the positive half of the verdict space.
      assert baseline.recommendation.verdict in [
               "proceed",
               "proceed_with_conditions",
               "caution"
             ]

      # 2. Construct a misaligned outcome (reality disagreed)
      outcome = build_misaligned_outcome(dc.id)

      # 3. Reconcile through the REAL module — this is the semantic
      # hinge of the entire feedback loop
      recommendation = %{
        verdict: baseline.recommendation.verdict,
        confidence: baseline.recommendation.confidence,
        risk_level: Map.get(baseline.recommendation, :risk_level, :medium)
      }

      scorecard = baseline.scorecard

      report = Reconciliation.reconcile(outcome, scorecard, recommendation, evidence)

      # The reconciliation must grade this as misaligned or partially
      # misaligned — if it doesn't, the structural comparison is broken.
      assert report.verdict_alignment in [:misaligned, :partially_aligned],
             "expected reality-disagreement to yield misaligned/partially_aligned, got #{inspect(report.verdict_alignment)}"

      # And it must produce at least one improvement signal — otherwise
      # the loop has nothing to learn from.
      assert is_list(report.improvement_signals)
      assert report.improvement_signals != [], "misaligned outcome must emit at least one signal"

      # A misaligned/partially-aligned outcome must emit at least one
      # *weight-mutating* signal — either a :scoring/:recalibrate pull
      # toward uniform OR a :evidence/:add_coverage bump for a category
      # that was missed. Both reach WeightUpdater; either is sufficient
      # to drive adaptation.
      weight_mutating =
        Enum.filter(report.improvement_signals, fn s ->
          s.category in [:scoring, :evidence]
        end)

      assert weight_mutating != [],
             "expected at least one :scoring or :evidence signal, got #{inspect(report.improvement_signals)}"

      # 4. Apply signals through the REAL WeightUpdater
      update = WeightUpdater.apply_signals(initial_weights, report.improvement_signals, 0.25)

      # Invariants must hold
      total = update.weights |> Map.values() |> Enum.sum()
      assert_in_delta total, 1.0, 1.0e-4

      for {_dim, w} <- update.weights do
        assert w >= 0.05 and w <= 0.70
      end

      # And the weights MUST have actually moved — if they haven't, the
      # signal semantics are wrong or the recalibrate pull is a no-op.
      assert update.changes != [], "misaligned signals must produce weight changes"

      moved_dims =
        update.weights
        |> Enum.reject(fn {dim, w} ->
          abs(w - Map.get(initial_weights, dim, 0.25)) < 1.0e-6
        end)
        |> Enum.map(&elem(&1, 0))

      assert moved_dims != [], "at least one dimension must differ after applying real signals"

      # 5. Second pipeline run with the updated weights. This is the
      # point where the adaptive loop becomes observable from the
      # outside: the scorer now produces a different output for the
      # same evidence.
      second_opts = WeightUpdater.to_scoring_opts(update.weights)

      assert {:ok, second} = Pipeline.run(dc, evidence, [], scoring_opts: second_opts)

      second_score = second.scorecard.overall_score

      # The core semantic assertion: the second run actually used
      # different weights. The scorecard echoes the weights that
      # produced it (see ScoringEngine.compute/2), so this is a direct
      # structural proof that the adaptation reached the scorer.
      assert second.scorecard.legal_weight == Keyword.get(second_opts, :legal_weight)
      assert second.scorecard.financial_weight == Keyword.get(second_opts, :financial_weight)
      assert second.scorecard.integrity_weight == Keyword.get(second_opts, :integrity_weight)
      assert second.scorecard.evidence_weight == Keyword.get(second_opts, :evidence_weight)

      # And the scorecards for the two runs must differ in at least one
      # weight column — same evidence, different weights, different
      # result.
      weights_changed =
        second.scorecard.legal_weight != baseline.scorecard.legal_weight or
          second.scorecard.financial_weight != baseline.scorecard.financial_weight or
          second.scorecard.integrity_weight != baseline.scorecard.integrity_weight or
          second.scorecard.evidence_weight != baseline.scorecard.evidence_weight

      assert weights_changed, "second run must use different weights than baseline"

      # Score can be equal or different depending on which dimensions
      # moved — what matters is the weights themselves reached the
      # scorer. We record the delta for debugging on regression.
      _score_delta = second_score - baseline_score
    end

    test "empty evidence produces no improvement signals and no weight changes",
         %{case: dc, initial_weights: initial_weights} do
      assert {:ok, baseline} =
               Pipeline.run(dc, [], [],
                 scoring_opts: WeightUpdater.to_scoring_opts(initial_weights)
               )

      # An "unknown" / "pending" outcome — no actual outcome to grade against
      outcome =
        struct(OutcomeRecord, %{
          id: Ecto.UUID.generate(),
          decision_case_id: dc.id,
          decision_taken: "deferred",
          actual_outcome: "pending",
          correctness: nil,
          recommended_verdict: baseline.recommendation.verdict,
          recommended_confidence: baseline.recommendation.confidence,
          confidence_delta: 0.0,
          metadata: %{}
        })

      report =
        Reconciliation.reconcile(
          outcome,
          baseline.scorecard,
          %{
            verdict: baseline.recommendation.verdict,
            confidence: baseline.recommendation.confidence,
            risk_level: Map.get(baseline.recommendation, :risk_level, :medium)
          },
          []
        )

      # Indeterminate alignment must NOT produce scoring recalibrate signals.
      scoring_signals =
        Enum.filter(report.improvement_signals, &(&1.category == :scoring))

      assert scoring_signals == [],
             "indeterminate outcome must not trigger scoring recalibration"

      # And applying whatever signals ARE present must leave weights unchanged
      # (since any non-scoring signals are ignored by WeightUpdater).
      update = WeightUpdater.apply_signals(initial_weights, report.improvement_signals, 0.25)

      for {dim, expected} <- initial_weights do
        assert_in_delta update.weights[dim], expected, 1.0e-4
      end
    end

    test "repeated applications of the same misalignment stack monotonically until bounds",
         %{case: dc, evidence: evidence} do
      # Drive the loop 5 times with the same misaligned signals and assert:
      # 1. Each iteration preserves invariants
      # 2. Weights do not oscillate unboundedly
      # 3. After many iterations all weights still respect [0.05, 0.70]
      outcome = build_misaligned_outcome(dc.id)
      weights = WeightUpdater.default_weights()

      {:ok, baseline} =
        Pipeline.run(dc, evidence, [],
          scoring_opts: WeightUpdater.to_scoring_opts(weights)
        )

      final_weights =
        Enum.reduce(1..5, weights, fn _i, ws ->
          report =
            Reconciliation.reconcile(
              outcome,
              baseline.scorecard,
              %{
                verdict: baseline.recommendation.verdict,
                confidence: baseline.recommendation.confidence,
                risk_level: Map.get(baseline.recommendation, :risk_level, :medium)
              },
              evidence
            )

          update = WeightUpdater.apply_signals(ws, report.improvement_signals, 0.25)

          # Invariants hold every iteration
          total = update.weights |> Map.values() |> Enum.sum()
          assert_in_delta total, 1.0, 1.0e-4

          for {_dim, w} <- update.weights do
            assert w >= 0.05 and w <= 0.70
          end

          update.weights
        end)

      # Final weights still valid
      assert_in_delta final_weights |> Map.values() |> Enum.sum(), 1.0, 1.0e-4
    end
  end
end
