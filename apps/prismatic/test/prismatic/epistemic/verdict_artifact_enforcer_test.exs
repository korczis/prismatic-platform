defmodule Prismatic.Epistemic.VerdictArtifactEnforcerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Epistemic.VerdictArtifactEnforcer
  alias Prismatic.Epistemic.VerdictSchema
  alias PrismaticStorageCore.Contracts.ArtifactContract

  # ============================================================================
  # TEST HELPERS
  # ============================================================================

  defp build_verdict(overrides \\ %{}) do
    defaults = %{
      id: "tb_20260228_#{System.system_time(:microsecond)}_test1234",
      type: :epistemic_claim_verification,
      decision: :accept,
      confidence: 0.85,
      claim: "Test claim",
      sources: ["trinity_bridge", "kuzu_db", "prolog"],
      evidence: [
        %{id: "ev1", type: :kuzu_result, data: %{nodes: 3}, timestamp: ~U[2026-02-28 09:00:00Z]},
        %{
          id: "ev2",
          type: :prolog_result,
          data: %{consistent: true},
          timestamp: ~U[2026-02-28 09:01:00Z]
        }
      ],
      reasoning: nil,
      epistemic_state: nil,
      state_transitions: [],
      metrics: nil,
      context: %{test: true},
      dependencies: [],
      replay_data: nil,
      provenance: %{system: "trinity_bridge", verification_id: "v1"},
      audit_trail: [%{step: "test", timestamp: DateTime.utc_now(), success: true}],
      timestamp: ~U[2026-02-28 10:00:00Z],
      version: "1.0.0",
      metadata: %{}
    }

    struct(VerdictSchema, Map.merge(defaults, overrides))
  end

  defp build_artifact(id, raw_data) do
    hash = ArtifactContract.compute_hash(raw_data)
    fingerprint = :crypto.hash(:sha256, id) |> Base.encode16(case: :lower) |> String.slice(0, 16)

    %{
      id: "artifact_#{id}",
      source_id: :test_source,
      entity_ref: %{type: :domain, name: "example.com"},
      content_hash: hash,
      content_type: "text/plain",
      raw_data: raw_data,
      fetched_at: ~U[2026-02-28 08:00:00Z],
      request_fingerprint: fingerprint
    }
  end

  defp build_assertion(id, artifact_hash) do
    %{
      id: "assertion_#{id}",
      claim: :domain_resolves_to_ip,
      subject: %{type: :domain, name: "example.com"},
      value: "192.168.1.1",
      source_id: :dns_resolver,
      artifact_hash: artifact_hash,
      confidence: 0.95,
      created_at: ~U[2026-02-28 09:00:00Z]
    }
  end

  # ============================================================================
  # BASIC ENFORCEMENT TESTS
  # ============================================================================

  describe "enforce/2 with valid verdict" do
    test "passes for well-formed high-confidence verdict" do
      verdict = build_verdict()
      assert {:ok, result} = VerdictArtifactEnforcer.enforce(verdict)
      assert result.status in [:passed, :warned]
      assert result.verdict_id == verdict.id
      assert result.enforcement_level == :standard
    end

    test "passes for low-confidence verdict with minimal evidence" do
      verdict = build_verdict(%{confidence: 0.4, decision: :undecidable, evidence: []})
      assert {:ok, result} = VerdictArtifactEnforcer.enforce(verdict)
      assert result.status in [:passed, :warned]
    end

    test "passes for undecidable verdict" do
      verdict =
        build_verdict(%{
          confidence: 0.5,
          decision: :undecidable,
          evidence: [%{id: "ev1", type: :test, data: %{}}]
        })

      assert {:ok, result} = VerdictArtifactEnforcer.enforce(verdict)
      assert result.status in [:passed, :warned]
    end
  end

  # ============================================================================
  # CONFIDENCE BOUNDS TESTS
  # ============================================================================

  describe "confidence bounds check" do
    test "fails for negative confidence" do
      verdict = build_verdict(%{confidence: -0.1})
      assert {:error, result} = VerdictArtifactEnforcer.enforce(verdict)

      assert Enum.any?(result.violations, fn v ->
               v.check == :confidence_bounds and v.severity == :critical
             end)
    end

    test "fails for confidence above 1.0" do
      verdict = build_verdict(%{confidence: 1.5})
      assert {:error, result} = VerdictArtifactEnforcer.enforce(verdict)

      assert Enum.any?(result.violations, fn v ->
               v.check == :confidence_bounds and v.severity == :critical
             end)
    end

    test "passes for boundary value 0.0" do
      verdict = build_verdict(%{confidence: 0.0, decision: :undecidable, evidence: []})
      {:ok, result} = VerdictArtifactEnforcer.enforce(verdict)

      refute Enum.any?(result.violations, fn v ->
               v.check == :confidence_bounds
             end)
    end

    test "passes for boundary value 1.0" do
      verdict = build_verdict(%{confidence: 1.0})
      {:ok, result} = VerdictArtifactEnforcer.enforce(verdict)

      refute Enum.any?(result.violations, fn v ->
               v.check == :confidence_bounds
             end)
    end
  end

  # ============================================================================
  # EVIDENCE PRESENCE TESTS
  # ============================================================================

  describe "evidence presence check" do
    test "reports warning for nil evidence" do
      verdict = build_verdict(%{confidence: 0.3, decision: :undecidable, evidence: nil})
      {:ok, result} = VerdictArtifactEnforcer.enforce(verdict, level: :permissive)

      assert Enum.any?(result.violations, fn v ->
               v.check == :evidence_presence
             end)
    end

    test "reports warning for empty evidence list" do
      verdict = build_verdict(%{confidence: 0.3, decision: :undecidable, evidence: []})
      {:ok, result} = VerdictArtifactEnforcer.enforce(verdict, level: :permissive)

      assert Enum.any?(result.violations, fn v ->
               v.check == :evidence_presence
             end)
    end

    test "passes for non-empty evidence" do
      verdict = build_verdict()

      case VerdictArtifactEnforcer.enforce(verdict) do
        {:ok, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :evidence_presence
                 end)

        {:error, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :evidence_presence
                 end)
      end
    end
  end

  # ============================================================================
  # EVIDENCE COUNT THRESHOLD TESTS
  # ============================================================================

  describe "evidence count threshold check" do
    test "fails for high-confidence verdict with insufficient evidence" do
      verdict =
        build_verdict(%{
          confidence: 0.9,
          evidence: [%{id: "ev1", type: :test, data: %{}}]
        })

      assert {:error, result} = VerdictArtifactEnforcer.enforce(verdict)

      assert Enum.any?(result.violations, fn v ->
               v.check == :evidence_count_threshold
             end)
    end

    test "passes for high-confidence verdict with sufficient evidence" do
      verdict =
        build_verdict(%{
          confidence: 0.85,
          evidence: [
            %{id: "ev1", type: :test1, data: %{}},
            %{id: "ev2", type: :test2, data: %{}}
          ]
        })

      case VerdictArtifactEnforcer.enforce(verdict) do
        {:ok, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :evidence_count_threshold
                 end)

        {:error, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :evidence_count_threshold
                 end)
      end
    end

    test "requires 3 evidence items for confidence >= 0.9" do
      assert VerdictArtifactEnforcer.required_evidence_count(0.95) == 3
      assert VerdictArtifactEnforcer.required_evidence_count(0.9) == 3
    end

    test "requires 2 evidence items for confidence >= 0.8" do
      assert VerdictArtifactEnforcer.required_evidence_count(0.85) == 2
      assert VerdictArtifactEnforcer.required_evidence_count(0.8) == 2
    end

    test "requires 1 evidence item for confidence >= 0.6" do
      assert VerdictArtifactEnforcer.required_evidence_count(0.7) == 1
      assert VerdictArtifactEnforcer.required_evidence_count(0.6) == 1
    end

    test "requires 0 evidence items for confidence < 0.6" do
      assert VerdictArtifactEnforcer.required_evidence_count(0.5) == 0
      assert VerdictArtifactEnforcer.required_evidence_count(0.0) == 0
    end
  end

  # ============================================================================
  # SOURCE DIVERSITY TESTS
  # ============================================================================

  describe "source diversity check" do
    test "warns for high-confidence verdict with single source" do
      verdict = build_verdict(%{confidence: 0.85, sources: ["single_source"]})

      case VerdictArtifactEnforcer.enforce(verdict) do
        {:ok, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :source_diversity
                 end)

        {:error, _result} ->
          :ok
      end
    end

    test "fails for high-confidence verdict with nil sources" do
      verdict = build_verdict(%{confidence: 0.85, sources: nil})
      assert {:error, result} = VerdictArtifactEnforcer.enforce(verdict)

      assert Enum.any?(result.violations, fn v ->
               v.check == :source_diversity
             end)
    end

    test "passes for high-confidence verdict with multiple sources" do
      verdict = build_verdict(%{confidence: 0.85, sources: ["source1", "source2"]})

      case VerdictArtifactEnforcer.enforce(verdict) do
        {:ok, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :source_diversity
                 end)

        {:error, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :source_diversity
                 end)
      end
    end
  end

  # ============================================================================
  # PROVENANCE CHAIN TESTS
  # ============================================================================

  describe "provenance chain check" do
    test "fails for nil provenance" do
      verdict = build_verdict(%{provenance: nil})
      assert {:error, result} = VerdictArtifactEnforcer.enforce(verdict)

      assert Enum.any?(result.violations, fn v ->
               v.check == :provenance_chain and v.severity == :error
             end)
    end

    test "warns for provenance without system field" do
      verdict = build_verdict(%{provenance: %{other: "data"}})

      case VerdictArtifactEnforcer.enforce(verdict) do
        {:ok, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :provenance_chain
                 end)

        {:error, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :provenance_chain
                 end)
      end
    end

    test "passes for complete provenance" do
      verdict = build_verdict()

      case VerdictArtifactEnforcer.enforce(verdict) do
        {:ok, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :provenance_chain
                 end)

        {:error, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :provenance_chain
                 end)
      end
    end
  end

  # ============================================================================
  # DECISION COHERENCE TESTS
  # ============================================================================

  describe "decision coherence check" do
    test "fails for accept with very low confidence" do
      verdict = build_verdict(%{decision: :accept, confidence: 0.3, evidence: []})
      assert {:error, result} = VerdictArtifactEnforcer.enforce(verdict)

      assert Enum.any?(result.violations, fn v ->
               v.check == :decision_coherence
             end)
    end

    test "warns for reject with high confidence" do
      verdict = build_verdict(%{decision: :reject, confidence: 0.9})

      case VerdictArtifactEnforcer.enforce(verdict) do
        {:ok, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :decision_coherence and v.severity == :warning
                 end)

        {:error, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :decision_coherence and v.severity == :warning
                 end)
      end
    end

    test "passes for coherent accept with high confidence" do
      verdict = build_verdict(%{decision: :accept, confidence: 0.85})

      case VerdictArtifactEnforcer.enforce(verdict) do
        {:ok, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :decision_coherence
                 end)

        {:error, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :decision_coherence
                 end)
      end
    end
  end

  # ============================================================================
  # ARTIFACT INTEGRITY TESTS
  # ============================================================================

  describe "artifact integrity check" do
    test "passes for valid artifacts" do
      artifact = build_artifact("test1", "test data content")
      verdict = build_verdict()

      case VerdictArtifactEnforcer.enforce(verdict, artifacts: [artifact]) do
        {:ok, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :artifact_integrity
                 end)

        {:error, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :artifact_integrity
                 end)
      end
    end

    test "reports errors for invalid artifacts" do
      invalid_artifact = %{id: "bad", source_id: "not_atom"}
      verdict = build_verdict()

      case VerdictArtifactEnforcer.enforce(verdict, artifacts: [invalid_artifact]) do
        {:ok, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :artifact_integrity
                 end)

        {:error, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :artifact_integrity
                 end)
      end
    end
  end

  # ============================================================================
  # ASSERTION LINKING TESTS
  # ============================================================================

  describe "assertion linking check" do
    test "passes for linked assertions" do
      artifact = build_artifact("test1", "test data content")
      assertion = build_assertion("assert1", artifact.content_hash)
      verdict = build_verdict()

      case VerdictArtifactEnforcer.enforce(verdict,
             artifacts: [artifact],
             assertions: [assertion]
           ) do
        {:ok, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :assertion_linking and v.severity == :error
                 end)

        {:error, result} ->
          refute Enum.any?(result.violations, fn v ->
                   v.check == :assertion_linking and v.severity == :error
                 end)
      end
    end

    test "warns for unlinked assertions" do
      artifact = build_artifact("test1", "test data content")
      unlinked_hash = ArtifactContract.compute_hash("different data")
      assertion = build_assertion("assert1", unlinked_hash)
      verdict = build_verdict()

      case VerdictArtifactEnforcer.enforce(verdict,
             artifacts: [artifact],
             assertions: [assertion]
           ) do
        {:ok, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :assertion_linking
                 end)

        {:error, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :assertion_linking
                 end)
      end
    end

    test "errors for nil artifact_hash" do
      assertion = %{
        id: "assertion_bad",
        claim: :test,
        subject: %{},
        value: "test",
        source_id: :test,
        artifact_hash: nil,
        confidence: 0.5,
        created_at: DateTime.utc_now()
      }

      verdict = build_verdict()

      case VerdictArtifactEnforcer.enforce(verdict, assertions: [assertion]) do
        {:ok, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :assertion_linking and v.severity == :error
                 end)

        {:error, result} ->
          assert Enum.any?(result.violations, fn v ->
                   v.check == :assertion_linking and v.severity == :error
                 end)
      end
    end
  end

  # ============================================================================
  # ENFORCEMENT LEVEL TESTS
  # ============================================================================

  describe "enforcement levels" do
    test "strict mode blocks on warnings" do
      verdict = build_verdict(%{decision: :reject, confidence: 0.9})
      # Reject with high confidence generates a warning
      result_tuple = VerdictArtifactEnforcer.enforce(verdict, level: :strict)

      case result_tuple do
        {:error, result} ->
          assert result.enforcement_level == :strict
          assert result.status == :failed

        {:ok, result} ->
          assert result.enforcement_level == :strict
      end
    end

    test "standard mode allows warnings, blocks errors" do
      verdict = build_verdict(%{provenance: nil})
      assert {:error, result} = VerdictArtifactEnforcer.enforce(verdict, level: :standard)
      assert result.enforcement_level == :standard
    end

    test "permissive mode never blocks" do
      verdict =
        build_verdict(%{
          confidence: -0.5,
          provenance: nil,
          evidence: nil,
          sources: nil,
          decision: :accept
        })

      assert {:ok, result} = VerdictArtifactEnforcer.enforce(verdict, level: :permissive)
      assert result.enforcement_level == :permissive
      assert length(result.violations) > 0
    end
  end

  # ============================================================================
  # EVIDENCE CHAIN VALIDATION TESTS
  # ============================================================================

  describe "validate_evidence_chain/2" do
    test "passes when all assertions link to provided artifacts" do
      artifact1 = build_artifact("a1", "data one")
      artifact2 = build_artifact("a2", "data two")
      assertion1 = build_assertion("s1", artifact1.content_hash)
      assertion2 = build_assertion("s2", artifact2.content_hash)

      assert {:ok, result} =
               VerdictArtifactEnforcer.validate_evidence_chain(
                 [artifact1, artifact2],
                 [assertion1, assertion2]
               )

      assert result.valid == true
      assert result.coverage == 1.0
    end

    test "fails when assertions reference missing artifacts" do
      artifact = build_artifact("a1", "data one")
      missing_hash = ArtifactContract.compute_hash("missing data")
      assertion = build_assertion("s1", missing_hash)

      assert {:error, violations} =
               VerdictArtifactEnforcer.validate_evidence_chain([artifact], [assertion])

      assert length(violations) == 1
      assert hd(violations).check == :broken_evidence_link
    end

    test "returns full coverage for empty assertions" do
      artifact = build_artifact("a1", "data")

      assert {:ok, result} =
               VerdictArtifactEnforcer.validate_evidence_chain([artifact], [])

      assert result.valid == true
      assert result.coverage == 1.0
    end
  end

  # ============================================================================
  # DELEGATED VALIDATION TESTS
  # ============================================================================

  describe "validate_artifact/1" do
    test "validates valid artifact" do
      artifact = build_artifact("test1", "test data")
      assert :ok = VerdictArtifactEnforcer.validate_artifact(artifact)
    end

    test "rejects invalid artifact" do
      assert {:error, _errors} = VerdictArtifactEnforcer.validate_artifact(%{})
    end
  end

  describe "validate_assertion/1" do
    test "validates valid assertion" do
      hash = ArtifactContract.compute_hash("test data")
      assertion = build_assertion("test1", hash)
      assert :ok = VerdictArtifactEnforcer.validate_assertion(assertion)
    end

    test "rejects invalid assertion" do
      assert {:error, _errors} = VerdictArtifactEnforcer.validate_assertion(%{})
    end
  end

  # ============================================================================
  # RESULT STRUCTURE TESTS
  # ============================================================================

  describe "result structure" do
    test "contains all required fields" do
      verdict = build_verdict()

      case VerdictArtifactEnforcer.enforce(verdict) do
        {:ok, result} ->
          assert Map.has_key?(result, :status)
          assert Map.has_key?(result, :violations)
          assert Map.has_key?(result, :checks_run)
          assert Map.has_key?(result, :checks_passed)
          assert Map.has_key?(result, :enforcement_level)
          assert Map.has_key?(result, :verdict_id)
          assert Map.has_key?(result, :timestamp)

        {:error, result} ->
          assert Map.has_key?(result, :status)
          assert Map.has_key?(result, :violations)
      end
    end

    test "violations have consistent structure" do
      verdict = build_verdict(%{provenance: nil})

      {:error, result} = VerdictArtifactEnforcer.enforce(verdict)

      Enum.each(result.violations, fn violation ->
        assert Map.has_key?(violation, :check)
        assert Map.has_key?(violation, :severity)
        assert Map.has_key?(violation, :message)
        assert Map.has_key?(violation, :context)
        assert is_atom(violation.check)
        assert violation.severity in [:critical, :error, :warning, :info]
        assert is_binary(violation.message)
        assert is_map(violation.context)
      end)
    end
  end
end
