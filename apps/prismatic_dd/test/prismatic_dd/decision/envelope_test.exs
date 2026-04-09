defmodule PrismaticDd.Decision.EnvelopeTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.Envelope

  describe "from_pipeline_result/3" do
    test "builds envelope from pipeline result" do
      decision_case = %{
        id: Ecto.UUID.generate(),
        subject_name: "Acme Corp s.r.o.",
        subject_type: "company"
      }

      evidence = [
        %{id: Ecto.UUID.generate(), category: "legal", direction: "positive"},
        %{id: Ecto.UUID.generate(), category: "financial", direction: "negative"}
      ]

      pipeline_result = %{
        scorecard: %{
          overall_score: 45.5,
          dimensions: %{
            legal: 80.0,
            financial: 30.0,
            integrity: 50.0,
            evidence_quality: 40.0
          }
        },
        uncertainty: %{
          epistemic: 0.24,
          aleatoric: 0.12,
          total: 0.36,
          confidence_interval: {0.32, 0.68},
          limiting_factors: [%{factor: :low_coverage, severity: 0.5}]
        },
        hypotheses: [
          %{id: "H-001", label: "Clean entity", posterior_confidence: 0.45},
          %{id: "H-002", label: "Financial risk", posterior_confidence: 0.55}
        ],
        recommendation: %{
          verdict: "caution",
          confidence: 0.73,
          risk_level: :medium,
          top_drivers: [
            %{category: "financial", direction: "negative", count: 3}
          ],
          counter_evidence: [
            %{category: "legal", direction: "positive", count: 2}
          ]
        },
        explanation: %{
          summary: "Mixed signals detected",
          scoring_trace: %{},
          hypothesis_trace: %{}
        },
        telemetry: %{
          total_duration_us: 12_500,
          stage_durations: %{score: 3000, recommend: 2000}
        }
      }

      assert {:ok, envelope} = Envelope.from_pipeline_result(decision_case, evidence, pipeline_result)

      assert envelope.case_id == decision_case.id
      assert envelope.subject_id == "Acme Corp s.r.o."
      assert envelope.subject_type == "company"
      assert envelope.verdict == "caution"
      assert envelope.risk_score == 45.5
      assert envelope.confidence == 0.73
      assert envelope.risk_level == :medium
      assert length(envelope.evidence_refs) == 2
      # policy_version is now derived from scorer engine + profile rather
      # than hardcoded — see convergence hardening 2026-04-09.
      assert envelope.policy_version =~ "scorer-"
      assert String.starts_with?(envelope.trace_id, "dec_")
      assert %DateTime{} = envelope.generated_at
    end

    test "handles missing optional fields gracefully" do
      decision_case = %{
        id: Ecto.UUID.generate(),
        subject_name: "Unknown Entity",
        subject_type: "person"
      }

      pipeline_result = %{
        scorecard: %{overall_score: 50.0},
        recommendation: %{verdict: "proceed", confidence: 0.5, risk_level: :low},
        telemetry: %{}
      }

      assert {:ok, envelope} = Envelope.from_pipeline_result(decision_case, [], pipeline_result)

      assert envelope.verdict == "proceed"
      assert envelope.reasons == []
      assert envelope.counter_evidence == []
      assert envelope.evidence_refs == []
      assert envelope.hypotheses == []
      assert envelope.explanation == nil
    end
  end

  describe "to_map/1" do
    test "serializes envelope to plain map" do
      envelope = build_envelope()

      map = Envelope.to_map(envelope)

      assert is_map(map)
      assert map.verdict == "proceed"
      assert map.risk_score == 25.0
      assert is_binary(map.generated_at)
      assert map.risk_level == "low"
    end
  end

  describe "diff/2" do
    test "detects verdict change" do
      old = build_envelope(verdict: "proceed", risk_score: 25.0, confidence: 0.85)
      new = build_envelope(verdict: "caution", risk_score: 55.0, confidence: 0.60)

      changes = Envelope.diff(old, new)

      assert changes.verdict_changed? == true
      assert changes.score_delta == 30.0
      assert changes.confidence_delta == -0.25
    end

    test "detects no change" do
      envelope = build_envelope()

      changes = Envelope.diff(envelope, envelope)

      assert changes.verdict_changed? == false
      assert changes.score_delta == 0.0
      assert changes.confidence_delta == 0.0
    end

    test "detects evidence changes" do
      id1 = Ecto.UUID.generate()
      id2 = Ecto.UUID.generate()
      id3 = Ecto.UUID.generate()

      old = build_envelope(evidence_refs: [id1, id2])
      new = build_envelope(evidence_refs: [id2, id3])

      changes = Envelope.diff(old, new)

      assert changes.evidence_added == [id3]
      assert changes.evidence_removed == [id1]
    end
  end

  # --- Helpers ---

  defp build_envelope(overrides \\ []) do
    defaults = [
      case_id: Ecto.UUID.generate(),
      subject_id: "Test Corp",
      subject_type: "company",
      verdict: "proceed",
      risk_score: 25.0,
      confidence: 0.85,
      risk_level: :low,
      reasons: [],
      counter_evidence: [],
      evidence_refs: [],
      uncertainty: %{epistemic: 0.1, aleatoric: 0.05, total: 0.15},
      hypotheses: [],
      explanation: nil,
      policy_version: "1.0.0",
      pipeline_telemetry: %{},
      trace_id: "dec_test123",
      generated_at: DateTime.utc_now()
    ]

    attrs = Keyword.merge(defaults, overrides)
    struct!(Envelope, attrs)
  end

  describe "convergence hardening (2026-04-09)" do
    test "from_pipeline_result rejects verdicts outside the allowed set" do
      decision_case = %{id: Ecto.UUID.generate(), subject_name: "X", subject_type: "company"}

      pipeline_result = %{
        recommendation: %{verdict: "definitely_proceed", confidence: 0.9, risk_level: :low},
        scorecard: %{overall_score: 10.0}
      }

      assert {:error, {:invalid_verdict, "definitely_proceed"}} =
               Envelope.from_pipeline_result(decision_case, [], pipeline_result)
    end

    test "from_pipeline_result derives policy_version from engine + profile" do
      decision_case = %{id: Ecto.UUID.generate(), subject_name: "X", subject_type: "company"}

      pipeline_result = %{
        recommendation: %{verdict: "proceed", confidence: 0.9, risk_level: :low},
        scorecard: %{overall_score: 10.0, profile: "finance"}
      }

      assert {:ok, env} = Envelope.from_pipeline_result(decision_case, [], pipeline_result)
      assert env.policy_version =~ "scorer-"
      assert env.policy_version =~ "/finance"
    end

    test "from_pipeline_result honors :policy_version override" do
      decision_case = %{id: Ecto.UUID.generate(), subject_name: "X", subject_type: "company"}

      pipeline_result = %{
        recommendation: %{verdict: "proceed", confidence: 0.9, risk_level: :low},
        scorecard: %{overall_score: 10.0}
      }

      assert {:ok, env} =
               Envelope.from_pipeline_result(decision_case, [], pipeline_result, policy_version: "frozen-v42")

      assert env.policy_version == "frozen-v42"
    end

    test "effective_confidence attenuates raw confidence by epistemic uncertainty" do
      env = build_envelope(confidence: 0.8, uncertainty: %{epistemic: 0.25, aleatoric: 0.1})
      assert Envelope.effective_confidence(env) == 0.6
    end

    test "to_map exposes effective_confidence" do
      env = build_envelope(confidence: 1.0, uncertainty: %{epistemic: 0.5})
      map = Envelope.to_map(env)
      assert map.effective_confidence == 0.5
      assert map.confidence == 1.0
    end

    test "subject_id prefers structural identifier over name" do
      decision_case = %{
        id: Ecto.UUID.generate(),
        subject_name: "Acme s.r.o.",
        subject_identifier: "ICO-12345678",
        subject_type: "company"
      }

      pipeline_result = %{
        recommendation: %{verdict: "proceed", confidence: 0.9, risk_level: :low},
        scorecard: %{overall_score: 10.0}
      }

      assert {:ok, env} = Envelope.from_pipeline_result(decision_case, [], pipeline_result)
      assert env.subject_id == "ICO-12345678"
    end
  end
end
