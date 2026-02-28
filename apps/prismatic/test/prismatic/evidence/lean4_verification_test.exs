defmodule Prismatic.Evidence.Lean4VerificationTest do
  @moduledoc """
  Tests for Lean4 formal verification of Evidence.Ref determinism.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evidence.{Lean4Verification, Ref}

  describe "generate_determinism_proof/1" do
    test "generates valid Lean4 proof for Evidence.Ref" do
      evidence_ref = %Ref{
        type: :conversation,
        ref: "abc123def456",
        visibility: :anon,
        tenant_id: "tenant-test-001",
        metadata: %{source: "test"},
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        expires_at: nil
      }

      {:ok, proof_record} = Lean4Verification.generate_determinism_proof(evidence_ref)

      assert proof_record.category == :determinism
      assert proof_record.evidence_ref == evidence_ref.ref
      assert String.contains?(proof_record.lean4_code, "theorem ref_")
      assert String.contains?(proof_record.lean4_code, "_deterministic")
      assert proof_record.status == :generated
    end

    test "proof contains tenant isolation verification" do
      evidence_ref = %Ref{
        type: :session,
        ref: "session123",
        visibility: :internal,
        tenant_id: "isolated-tenant",
        metadata: %{},
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        expires_at: nil
      }

      {:ok, proof_record} = Lean4Verification.generate_determinism_proof(evidence_ref)

      assert String.contains?(proof_record.lean4_code, "tenant_isolated")
      assert String.contains?(proof_record.lean4_code, "isolated-tenant")
    end

    test "proof includes visibility specification" do
      evidence_ref = %Ref{
        type: :document,
        ref: "doc456",
        visibility: :public,
        tenant_id: "public-tenant",
        metadata: %{},
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        expires_at: nil
      }

      {:ok, proof_record} = Lean4Verification.generate_determinism_proof(evidence_ref)

      assert String.contains?(proof_record.lean4_code, "Visibility.public")
    end
  end

  describe "verify_tenant_isolation/1" do
    test "verifies tenant isolation for valid tenant" do
      {:ok, result} = Lean4Verification.verify_tenant_isolation("valid-tenant-123")

      assert result == :verified
    end

    test "caches verification results" do
      tenant_id = "cached-tenant-#{System.unique_integer([:positive])}"

      # First call - generates proof
      {:ok, :verified} = Lean4Verification.verify_tenant_isolation(tenant_id)

      # Second call - should hit cache
      {:ok, :verified} = Lean4Verification.verify_tenant_isolation(tenant_id)

      # Check cache hit in stats
      {:ok, stats} = Lean4Verification.get_stats()
      assert stats.metrics.cache_hits >= 1
    end
  end

  describe "generate_replay_proof/1" do
    test "generates replay determinism proof" do
      replay_context = %{
        original_timestamp: 1_702_500_000,
        replay_timestamp: 1_702_600_000,
        evidence_refs: [],
        idempotent_mode: true
      }

      {:ok, proof_record} = Lean4Verification.generate_replay_proof(replay_context)

      assert proof_record.category == :replay_determinism
      assert String.contains?(proof_record.lean4_code, "replay_produces_same_hash")
      assert String.contains?(proof_record.lean4_code, "1_702_500_000")
    end

    test "proof includes idempotent effect safety" do
      replay_context = %{
        original_timestamp: 1_702_500_000,
        replay_timestamp: 1_702_600_000,
        evidence_refs: [],
        idempotent_mode: true
      }

      {:ok, proof_record} = Lean4Verification.generate_replay_proof(replay_context)

      assert String.contains?(proof_record.lean4_code, "idempotent_effects_safe_replay")
    end
  end

  describe "verify_effect_idempotency/2" do
    test "verifies idempotent effect for external_issue_tracking" do
      effect_params = %{
        target: :gitlab,
        operation: :create_issue,
        idempotency_key: "key-123"
      }

      {:ok, result} =
        Lean4Verification.verify_effect_idempotency(:external_issue_tracking, effect_params)

      assert result == :verified
    end

    test "verifies idempotent effect for git_commit" do
      effect_params = %{
        target: :github,
        operation: :commit,
        commit_sha: "abc123"
      }

      {:ok, result} = Lean4Verification.verify_effect_idempotency(:git_commit, effect_params)

      assert result == :verified
    end
  end

  describe "export_verification_proofs/1" do
    @tag :tmp_dir
    test "exports proofs to Lean4 files", %{tmp_dir: tmp_dir} do
      output_dir = Path.join(tmp_dir, "lean4_proofs")

      # Generate some proofs first
      evidence_ref = %Ref{
        type: :investigation,
        ref: "export-test-123",
        visibility: :anon,
        tenant_id: "export-tenant",
        metadata: %{},
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        expires_at: nil
      }

      {:ok, _} = Lean4Verification.generate_determinism_proof(evidence_ref)

      # Export proofs
      {:ok, files} = Lean4Verification.export_verification_proofs(output_dir)

      assert !Enum.empty?(files)
      assert Enum.any?(files, &String.ends_with?(&1, ".lean"))
      assert Enum.any?(files, &String.contains?(&1, "EvidenceRefComplete.lean"))

      # Verify file contents
      complete_file = Enum.find(files, &String.contains?(&1, "EvidenceRefComplete.lean"))
      content = File.read!(complete_file)
      assert String.contains?(content, "Evidence.Ref Complete Verification Library")
      assert String.contains?(content, "evidence_ref_fully_deterministic")
    end
  end

  describe "generate_evidence_ref_library/0" do
    test "generates complete Lean4 library" do
      {:ok, library_code} = Lean4Verification.generate_evidence_ref_library()

      # Check library structure
      assert String.contains?(library_code, "Evidence.Ref Complete Verification Library")
      assert String.contains?(library_code, "namespace Prismatic.Evidence.Ref.Complete")

      # Check core theorems
      assert String.contains?(library_code, "evidence_ref_fully_deterministic")
      assert String.contains?(library_code, "universal_tenant_isolation")
      assert String.contains?(library_code, "replay_always_deterministic")
      assert String.contains?(library_code, "external_ops_traceable")
      assert String.contains?(library_code, "complete_system_safe")
    end
  end

  describe "get_stats/0" do
    test "returns verification statistics" do
      {:ok, stats} = Lean4Verification.get_stats()

      assert Map.has_key?(stats, :service_id)
      assert Map.has_key?(stats, :started_at)
      assert Map.has_key?(stats, :uptime_seconds)
      assert Map.has_key?(stats, :metrics)
      assert Map.has_key?(stats.metrics, :proofs_generated)
      assert Map.has_key?(stats.metrics, :verifications_passed)
    end
  end
end
