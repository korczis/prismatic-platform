defmodule PrismaticDd.Decision.CzechDdWorkflowTest do
  @moduledoc """
  End-to-end test simulating a realistic Czech counterparty DD workflow.

  Uses representative Czech company evidence (ARES, ISIR, InfoSoud, court records)
  to exercise the full decision pipeline: evidence -> scoring -> envelope -> outcome -> calibration.

  Pure functional - no DB, no external calls.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.{Envelope, OutcomeProcessor, Pipeline}
  alias PrismaticDd.Schemas.DecisionCase

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp build_case(overrides) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        title: "Czech DD workflow evaluation",
        description: "Counterparty due diligence screening",
        subject_name: "Test s.r.o.",
        subject_type: "company",
        status: "scoring",
        case_id: nil,
        metadata: %{}
      },
      overrides
    )
    |> then(&struct!(DecisionCase, &1))
  end

  defp evidence(category, direction, reliability, description, source_type) do
    %{
      id: Ecto.UUID.generate(),
      title: description,
      content: description,
      category: category,
      direction: direction,
      reliability: reliability,
      source_type: source_type,
      source_ref: nil,
      finding_id: nil,
      metadata: %{}
    }
  end

  defp hypothesis(label, category, prior) do
    %{
      id: Ecto.UUID.generate(),
      label: label,
      description: "Hypothesis: #{label}",
      category: category,
      prior_confidence: prior,
      supporting_evidence_ids: [],
      contradicting_evidence_ids: [],
      status: "active",
      metadata: %{}
    }
  end

  # ---------------------------------------------------------------------------
  # Czech company screening workflow
  # ---------------------------------------------------------------------------

  describe "Czech company screening workflow" do
    test "clean company: Navigara s.r.o. - positive evidence from ARES + legal" do
      dc =
        build_case(%{
          subject_name: "Navigara s.r.o.",
          title: "Counterparty screening: Navigara s.r.o. (ICO: 06947671)"
        })

      items = [
        # ARES registry - active company
        evidence(
          "legal",
          "positive",
          0.95,
          "Active in ARES business registry since 2018. ICO: 06947671. Legal form: s.r.o.",
          "czech-ares"
        ),
        # Insolvency register - clean
        evidence(
          "legal",
          "positive",
          0.90,
          "No entries in insolvency register (ISIR). No ongoing insolvency proceedings.",
          "czech-isir"
        ),
        # Court records - clean
        evidence(
          "legal",
          "positive",
          0.85,
          "No active court cases found in InfoSoud database.",
          "czech-infosoud"
        ),
        # Financial - basic (small company, limited public data)
        evidence(
          "financial",
          "neutral",
          0.70,
          "Financial statements not publicly available. Small company (under reporting threshold).",
          "czech-or"
        ),
        # Integrity - no issues
        evidence(
          "integrity",
          "positive",
          0.80,
          "No negative media mentions found. Company directors have clean records.",
          "media-scan"
        ),
        # Sanctions - clear
        evidence(
          "integrity",
          "positive",
          0.95,
          "Not listed on OFAC SDN, EU sanctions, or UN sanctions lists.",
          "sanctions-screening"
        )
      ]

      hypotheses = [
        hypothesis("Legitimate Czech business", "opportunity", 0.6),
        hypothesis("Hidden compliance risk", "risk", 0.3)
      ]

      {:ok, result} = Pipeline.run(dc, items, hypotheses, skip_explanation: true)
      {:ok, envelope} = Envelope.from_pipeline_result(dc, items, result)

      # Clean company should get proceed verdict
      assert envelope.verdict in ["proceed", "proceed_with_conditions"],
             "Clean Czech company should get proceed/proceed_with_conditions, got: #{envelope.verdict}"

      assert envelope.confidence >= 0.4,
             "Good evidence coverage should produce decent confidence, got: #{envelope.confidence}"

      assert envelope.risk_level in [:low, :medium],
             "Clean company should have low/medium risk, got: #{envelope.risk_level}"

      assert length(envelope.evidence_refs) == 6,
             "All 6 evidence items should be referenced, got: #{length(envelope.evidence_refs)}"

      assert String.starts_with?(envelope.trace_id, "dec_"),
             "Trace ID should start with dec_, got: #{envelope.trace_id}"

      # Verify envelope is serializable
      map = Envelope.to_map(envelope)
      assert is_map(map)
      assert map.subject_id == "Navigara s.r.o."
    end

    test "risky company: Active insolvency + court cases (Problematic s.r.o.)" do
      dc =
        build_case(%{
          subject_name: "Problematic s.r.o.",
          title: "Counterparty screening: Problematic s.r.o. (ICO: 12345678)"
        })

      items = [
        # ARES - active but concerning
        evidence(
          "legal",
          "positive",
          0.95,
          "Active in ARES. ICO: 12345678. Registered 2015.",
          "czech-ares"
        ),
        # ISIR - active insolvency!
        evidence(
          "legal",
          "negative",
          0.95,
          "ACTIVE insolvency proceedings in ISIR. Filed 2025-11-15. Moratorium granted.",
          "czech-isir"
        ),
        # InfoSoud - multiple court cases
        evidence(
          "legal",
          "negative",
          0.90,
          "3 active court cases in InfoSoud. Unpaid supplier debts totaling 2.5M CZK.",
          "czech-infosoud"
        ),
        # Financial - deteriorating
        evidence(
          "financial",
          "negative",
          0.85,
          "Revenue declined 45% YoY per Sbírka listin filing. Negative equity reported.",
          "czech-or-financials"
        ),
        # Integrity - serial director
        evidence(
          "integrity",
          "negative",
          0.80,
          "Director listed as statutory organ of 12 other companies, 4 currently in insolvency.",
          "ares-cross-reference"
        ),
        # Sanctions - clear (only positive signal)
        evidence(
          "integrity",
          "positive",
          0.95,
          "Not on any sanctions lists (OFAC/EU/UN).",
          "sanctions-screening"
        )
      ]

      hypotheses = [
        hypothesis("Recoverable business", "opportunity", 0.2),
        hypothesis("Insolvency default risk", "risk", 0.5)
      ]

      {:ok, result} = Pipeline.run(dc, items, hypotheses, skip_explanation: true)
      {:ok, envelope} = Envelope.from_pipeline_result(dc, items, result)

      # Risky company should get halt or caution
      assert envelope.verdict in ["halt", "caution"],
             "Insolvent company should get halt or caution, got: #{envelope.verdict}"

      assert envelope.risk_score > 40,
             "Risk score should be elevated for insolvent company, got: #{envelope.risk_score}"

      # Risk hypothesis should be reinforced
      risk_h = Enum.find(result.hypotheses, &(&1.label == "Insolvency default risk"))

      assert risk_h.posterior_confidence > risk_h.prior_confidence,
             "Insolvency risk hypothesis should strengthen: prior=#{risk_h.prior_confidence} posterior=#{risk_h.posterior_confidence}"
    end

    test "full feedback loop: predict -> decide -> outcome -> calibrate" do
      dc =
        build_case(%{
          subject_name: "Feedback Corp s.r.o.",
          title: "Feedback loop test: Feedback Corp s.r.o. (ICO: 99887766)"
        })

      items = [
        evidence(
          "legal",
          "positive",
          0.9,
          "Clean ARES record. ICO: 99887766. Active since 2020.",
          "czech-ares"
        ),
        evidence(
          "financial",
          "negative",
          0.8,
          "Late payments to suppliers registered in CEDR (Central Register of Subsidies).",
          "cedr"
        ),
        evidence(
          "integrity",
          "positive",
          0.85,
          "No sanctions hits. Clean media profile.",
          "sanctions-screening"
        )
      ]

      hypotheses = [
        hypothesis("Reliable counterparty", "opportunity", 0.5),
        hypothesis("Payment risk", "risk", 0.4)
      ]

      # Step 1: Run full pipeline
      {:ok, result} = Pipeline.run(dc, items, hypotheses, skip_explanation: true)
      {:ok, envelope} = Envelope.from_pipeline_result(dc, items, result)

      assert envelope.verdict != nil
      assert envelope.confidence > 0.0

      # Step 2: Record outcome (simulated - human accepted, turned out positive)
      outcome = %{
        decision_case_id: dc.id,
        id: Ecto.UUID.generate(),
        human_decision: "accepted",
        actual_outcome: "positive",
        correctness: "correct",
        recommended_confidence: envelope.confidence,
        recommended_verdict: envelope.verdict
      }

      # Step 3: Compute calibration statistics
      stats = OutcomeProcessor.calibration_stats([outcome])

      assert stats.total_outcomes == 1,
             "Should have 1 outcome, got: #{stats.total_outcomes}"

      assert stats.overall_accuracy == 1.0,
             "Single correct outcome should give 100% accuracy, got: #{stats.overall_accuracy}"

      assert is_map(stats.buckets),
             "Calibration buckets should be a map"

      # Step 4: Compute verdict precision/recall metrics
      metrics = OutcomeProcessor.verdict_metrics([outcome])

      assert is_map(metrics),
             "Verdict metrics should be a map"

      assert Map.has_key?(metrics, envelope.verdict),
             "Metrics should contain the predicted verdict '#{envelope.verdict}'"

      assert metrics[envelope.verdict].precision == 1.0,
             "Single correct prediction should have precision 1.0"

      # Step 5: Compute Brier score (probabilistic calibration)
      brier = OutcomeProcessor.brier_score([outcome])

      assert is_float(brier),
             "Brier score should be a float, got: #{inspect(brier)}"

      assert brier >= 0.0 and brier <= 1.0,
             "Brier score should be in [0, 1], got: #{brier}"

      # Step 6: Confusion matrix
      matrix = OutcomeProcessor.confusion_matrix([outcome])

      assert matrix[envelope.verdict].correct == 1,
             "Confusion matrix should show 1 correct for the predicted verdict"
    end

    test "envelope diff detects verdict change after new negative evidence" do
      dc =
        build_case(%{
          subject_name: "Evolving Corp s.r.o.",
          title: "Evidence evolution test: Evolving Corp s.r.o."
        })

      # Initially clean - all positive signals
      evidence_v1 = [
        evidence("legal", "positive", 0.9, "Clean ARES record, no ISIR entries", "czech-ares"),
        evidence("financial", "positive", 0.85, "Healthy financials per OR filing", "czech-or"),
        evidence("integrity", "positive", 0.9, "No sanctions, clean media", "sanctions"),
        evidence("reputation", "positive", 0.80, "Positive industry references", "media-scan"),
        evidence("relationships", "positive", 0.75, "Standard business partners", "graph-analysis"),
        evidence("technical", "positive", 0.70, "Verified operational premises", "site-visit")
      ]

      # New damaging evidence discovered during deeper investigation
      new_isir_id = Ecto.UUID.generate()

      evidence_v2 =
        evidence_v1 ++
          [
            %{
              id: new_isir_id,
              title: "URGENT: Active insolvency filing discovered in ISIR",
              content: "Active insolvency filing discovered in ISIR on 2026-03-15",
              category: "legal",
              direction: "negative",
              reliability: 0.95,
              source_type: "czech-isir",
              source_ref: nil,
              finding_id: nil,
              metadata: %{}
            },
            evidence(
              "financial",
              "negative",
              0.90,
              "Hidden debt of 50M CZK uncovered via Sbírka listin cross-reference",
              "czech-or-deep"
            )
          ]

      {:ok, r1} = Pipeline.run(dc, evidence_v1, [], skip_explanation: true)
      {:ok, r2} = Pipeline.run(dc, evidence_v2, [], skip_explanation: true)
      {:ok, env1} = Envelope.from_pipeline_result(dc, evidence_v1, r1)
      {:ok, env2} = Envelope.from_pipeline_result(dc, evidence_v2, r2)

      diff = Envelope.diff(env1, env2)

      # Score should have increased (higher risk) after negative evidence
      assert diff.score_delta > 0,
             "Risk score should increase after negative evidence, delta: #{diff.score_delta}"

      # New evidence IDs should be detected
      assert new_isir_id in diff.evidence_added,
             "ISIR evidence should appear in evidence_added"

      assert length(diff.evidence_added) == 2,
             "Should detect 2 new evidence items, got: #{length(diff.evidence_added)}"

      assert diff.evidence_removed == [],
             "No evidence should be removed"

      # Second envelope should have higher risk
      assert env2.risk_score > env1.risk_score,
             "Risk score should increase: v1=#{env1.risk_score} v2=#{env2.risk_score}"
    end

    test "multiple outcome feedback loop for calibration accuracy" do
      # Simulate 5 decisions with mixed outcomes to test calibration
      outcomes =
        Enum.map(1..5, fn i ->
          dc =
            build_case(%{
              subject_name: "Company #{i} s.r.o.",
              title: "Batch calibration test #{i}"
            })

          items = [
            evidence("legal", "positive", 0.85, "Clean ARES for company #{i}", "czech-ares"),
            evidence(
              "financial",
              if(rem(i, 2) == 0, do: "negative", else: "positive"),
              0.80,
              "Financial assessment #{i}",
              "czech-or"
            ),
            evidence("integrity", "positive", 0.75, "Clean sanctions #{i}", "sanctions")
          ]

          {:ok, result} = Pipeline.run(dc, items, [], skip_explanation: true)
          {:ok, envelope} = Envelope.from_pipeline_result(dc, items, result)

          # Simulate: odd companies turn out correct, even companies incorrect
          %{
            decision_case_id: dc.id,
            id: Ecto.UUID.generate(),
            human_decision: "accepted",
            actual_outcome: if(rem(i, 2) == 1, do: "positive", else: "negative"),
            correctness: if(rem(i, 2) == 1, do: "correct", else: "incorrect"),
            recommended_confidence: envelope.confidence,
            recommended_verdict: envelope.verdict
          }
        end)

      # Calibration stats across all outcomes
      stats = OutcomeProcessor.calibration_stats(outcomes)

      assert stats.total_outcomes == 5,
             "Should track all 5 outcomes, got: #{stats.total_outcomes}"

      assert stats.overall_accuracy > 0.0 and stats.overall_accuracy < 1.0,
             "Mixed outcomes should produce partial accuracy, got: #{stats.overall_accuracy}"

      assert stats.sample_size_sufficient == false,
             "5 outcomes should not be sufficient sample (need 30+)"

      # Brier score should be non-trivial
      brier = OutcomeProcessor.brier_score(outcomes)

      assert brier > 0.0,
             "Mixed outcomes should produce non-zero Brier score, got: #{brier}"

      # Verdict metrics should exist
      metrics = OutcomeProcessor.verdict_metrics(outcomes)
      assert map_size(metrics) > 0, "Should have at least one verdict class"
    end
  end
end
