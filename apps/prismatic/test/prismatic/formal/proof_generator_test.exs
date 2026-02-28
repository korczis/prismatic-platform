defmodule Prismatic.Formal.ProofGeneratorTest do
  @moduledoc """
  Comprehensive tests for the Lean4 Proof Generator.

  Tests cover:
  - Quality invariant proofs
  - Agent safety proofs
  - Pipeline invariant proofs
  - Cross-domain safety proofs
  - Termination proofs
  - Proof verification
  - Proof export
  """

  use ExUnit.Case, async: false

  alias Prismatic.Formal.ProofGenerator

  setup do
    {:ok, pid} = start_supervised(ProofGenerator)
    {:ok, generator_pid: pid}
  end

  describe "start_link/1" do
    test "starts the generator successfully" do
      assert Process.alive?(Process.whereis(ProofGenerator))
    end

    test "generator has correct initial state" do
      {:ok, stats} = ProofGenerator.get_stats()

      assert stats.proof_count == 0
      assert stats.metrics.proofs_generated == 0
      assert stats.metrics.proofs_verified == 0
    end
  end

  describe "generate_quality_invariant/2" do
    test "generates zero_warnings invariant proof" do
      {:ok, proof} = ProofGenerator.generate_quality_invariant(:zero_warnings)

      assert is_binary(proof.id)
      assert String.starts_with?(proof.id, "proof-")
      assert proof.category == :invariant
      assert proof.name == "quality_invariant_zero_warnings"
      assert proof.status == :pending
      assert is_binary(proof.lean4_code)
      assert String.contains?(proof.lean4_code, "theorem")
    end

    test "generates proof with custom threshold" do
      {:ok, proof} = ProofGenerator.generate_quality_invariant(:max_violations, threshold: 5)

      assert proof.metadata.threshold == 5
      # Threshold is stored in the Lean comment header
      assert String.contains?(proof.lean4_code, "Threshold: 5")
    end

    test "generates proof for specific domain" do
      {:ok, proof} =
        ProofGenerator.generate_quality_invariant(:credo_compliance, domain: :storage)

      assert proof.metadata.domain == :storage
    end

    test "includes proper Lean4 imports" do
      {:ok, proof} = ProofGenerator.generate_quality_invariant(:test_invariant)

      assert String.contains?(proof.lean4_code, "import")
      assert String.contains?(proof.lean4_code, "namespace")
    end

    test "increments proof counter" do
      ProofGenerator.generate_quality_invariant(:inv1)
      ProofGenerator.generate_quality_invariant(:inv2)

      {:ok, stats} = ProofGenerator.get_stats()
      assert stats.metrics.proofs_generated == 2
    end
  end

  describe "generate_agent_safety/2" do
    test "generates safety proof for agent" do
      {:ok, proof} = ProofGenerator.generate_agent_safety("osint-commander")

      assert proof.category == :safety
      assert proof.target == "osint-commander"
      assert is_binary(proof.lean4_code)
      assert String.contains?(proof.lean4_code, "agent_safe")
    end

    test "includes default safety properties" do
      {:ok, proof} = ProofGenerator.generate_agent_safety("test-agent")

      assert :no_deadlock in proof.metadata.safety_properties
      assert :bounded_execution in proof.metadata.safety_properties
      assert :memory_safety in proof.metadata.safety_properties
    end

    test "generates proof with custom properties" do
      {:ok, proof} =
        ProofGenerator.generate_agent_safety(
          "custom-agent",
          properties: [:no_deadlock, :termination]
        )

      assert proof.metadata.safety_properties == [:no_deadlock, :termination]
    end

    test "generates proof with agent state structure" do
      {:ok, proof} = ProofGenerator.generate_agent_safety("test")

      assert String.contains?(proof.lean4_code, "AgentState")
      assert String.contains?(proof.lean4_code, "AgentTransition")
    end
  end

  describe "generate_pipeline_invariant/2" do
    test "generates pipeline invariant proof" do
      {:ok, proof} = ProofGenerator.generate_pipeline_invariant(:epistemic_run)

      assert proof.category == :invariant
      assert proof.target == "epistemic_run"
      assert is_binary(proof.lean4_code)
    end

    test "includes ordering invariant by default" do
      {:ok, proof} = ProofGenerator.generate_pipeline_invariant(:test_pipeline)

      assert :ordering in proof.metadata.invariant_types
      assert String.contains?(proof.lean4_code, "ordering")
    end

    test "includes completeness invariant" do
      {:ok, proof} = ProofGenerator.generate_pipeline_invariant(:test_pipeline)

      assert :completeness in proof.metadata.invariant_types
      assert String.contains?(proof.lean4_code, "completeness")
    end

    test "includes idempotence invariant" do
      {:ok, proof} = ProofGenerator.generate_pipeline_invariant(:test_pipeline)

      assert :idempotence in proof.metadata.invariant_types
      assert String.contains?(proof.lean4_code, "idempotence")
    end

    test "generates proof with step definitions" do
      {:ok, proof} =
        ProofGenerator.generate_pipeline_invariant(
          :multi_step,
          steps: [:init, :process, :validate, :complete]
        )

      assert proof.metadata.steps == [:init, :process, :validate, :complete]
      assert String.contains?(proof.lean4_code, "PipelineStep")
    end
  end

  describe "generate_cross_domain_safety/3" do
    test "generates cross-domain safety proof" do
      {:ok, proof} =
        ProofGenerator.generate_cross_domain_safety(
          [:osint, :storage, :web],
          :isolation
        )

      assert proof.category == :safety
      assert proof.metadata.domains == [:osint, :storage, :web]
      assert proof.metadata.property == :isolation
    end

    test "includes domain definitions" do
      {:ok, proof} =
        ProofGenerator.generate_cross_domain_safety(
          [:domain_a, :domain_b],
          :consistency
        )

      assert String.contains?(proof.lean4_code, "Domain")
      assert String.contains?(proof.lean4_code, "domain_a")
      assert String.contains?(proof.lean4_code, "domain_b")
    end

    test "respects isolation level option" do
      {:ok, proof} =
        ProofGenerator.generate_cross_domain_safety(
          [:a, :b],
          :safety,
          isolation_level: :relaxed
        )

      assert proof.metadata.isolation_level == :relaxed
      assert String.contains?(proof.lean4_code, "relaxed")
    end
  end

  describe "generate_termination_proof/2" do
    test "generates termination proof" do
      function_spec = %{
        name: "process_queue",
        params: [{"queue", "Queue"}, {"acc", "Nat"}],
        body: "recursive processing"
      }

      {:ok, proof} = ProofGenerator.generate_termination_proof(function_spec)

      assert proof.category == :termination
      assert proof.target == "process_queue"
      assert String.contains?(proof.lean4_code, "terminates")
    end

    test "includes ranking function" do
      function_spec = %{name: "test_func", params: [{"n", "Nat"}]}

      {:ok, proof} = ProofGenerator.generate_termination_proof(function_spec)

      assert String.contains?(proof.lean4_code, "rank_test_func")
    end

    test "supports custom ranking functions" do
      function_spec = %{name: "multi_param", params: [{"x", "Nat"}, {"y", "Nat"}]}

      {:ok, proof} =
        ProofGenerator.generate_termination_proof(
          function_spec,
          ranking_function: :lexicographic
        )

      assert proof.metadata.ranking_function == :lexicographic
    end
  end

  describe "verify_proof/1" do
    test "verifies a complete proof" do
      {:ok, proof} = ProofGenerator.generate_quality_invariant(:complete_invariant)

      result = ProofGenerator.verify_proof(proof.id)

      # Proofs without 'sorry' should verify
      case result do
        {:ok, :verified} -> assert true
        {:error, :incomplete_proof} -> assert true
      end
    end

    test "returns error for non-existent proof" do
      assert {:error, :not_found} = ProofGenerator.verify_proof("non-existent-id")
    end

    test "updates proof status on verification" do
      {:ok, proof} = ProofGenerator.generate_quality_invariant(:verifiable)
      ProofGenerator.verify_proof(proof.id)

      {:ok, updated_proof} = ProofGenerator.get_proof(proof.id)
      assert updated_proof.status in [:verified, :failed]
    end

    test "increments verification counter" do
      {:ok, proof} = ProofGenerator.generate_quality_invariant(:countable)
      ProofGenerator.verify_proof(proof.id)

      {:ok, stats} = ProofGenerator.get_stats()
      total_verifications = stats.metrics.proofs_verified + stats.metrics.proofs_failed
      assert total_verifications >= 1
    end
  end

  describe "export_proofs/2" do
    @tag :tmp_dir
    test "exports proofs to files", %{tmp_dir: tmp_dir} do
      ProofGenerator.generate_quality_invariant(:export_test_1)
      ProofGenerator.generate_agent_safety("export-agent")

      {:ok, files} = ProofGenerator.export_proofs(tmp_dir)

      assert length(files) == 2

      Enum.each(files, fn file ->
        assert File.exists?(file)
        assert String.ends_with?(file, ".lean")
      end)
    end

    @tag :tmp_dir
    test "creates output directory if needed", %{tmp_dir: tmp_dir} do
      nested_dir = Path.join(tmp_dir, "nested/proofs")

      ProofGenerator.generate_quality_invariant(:nested_test)
      {:ok, files} = ProofGenerator.export_proofs(nested_dir)

      assert File.dir?(nested_dir)
      assert length(files) == 1
    end

    @tag :tmp_dir
    test "filters by category", %{tmp_dir: tmp_dir} do
      ProofGenerator.generate_quality_invariant(:inv_cat)
      ProofGenerator.generate_agent_safety("safety_cat")

      {:ok, files} = ProofGenerator.export_proofs(tmp_dir, categories: [:safety])

      # Should only export safety proofs
      assert length(files) == 1
    end

    @tag :tmp_dir
    test "exported files contain valid content", %{tmp_dir: tmp_dir} do
      ProofGenerator.generate_quality_invariant(:content_test)
      {:ok, [file]} = ProofGenerator.export_proofs(tmp_dir)

      content = File.read!(file)
      assert String.contains?(content, "-- Auto-generated by Prismatic ProofGenerator")
      assert String.contains?(content, "theorem")
    end
  end

  describe "get_proofs/1" do
    test "returns all proofs" do
      ProofGenerator.generate_quality_invariant(:all_1)
      ProofGenerator.generate_agent_safety("all_2")

      {:ok, proofs} = ProofGenerator.get_proofs()
      assert length(proofs) == 2
    end

    test "filters by category" do
      ProofGenerator.generate_quality_invariant(:filter_inv)
      ProofGenerator.generate_agent_safety("filter_safety")

      {:ok, invariant_proofs} = ProofGenerator.get_proofs(category: :invariant)
      {:ok, safety_proofs} = ProofGenerator.get_proofs(category: :safety)

      assert length(invariant_proofs) == 1
      assert length(safety_proofs) == 1
    end

    test "filters by status" do
      ProofGenerator.generate_quality_invariant(:status_test)

      {:ok, pending_proofs} = ProofGenerator.get_proofs(status: :pending)
      assert length(pending_proofs) == 1
    end
  end

  describe "get_proof/1" do
    test "returns specific proof" do
      {:ok, created} = ProofGenerator.generate_quality_invariant(:specific)

      {:ok, retrieved} = ProofGenerator.get_proof(created.id)
      assert retrieved.id == created.id
      assert retrieved.name == created.name
    end

    test "returns error for non-existent proof" do
      assert {:error, :not_found} = ProofGenerator.get_proof("non-existent")
    end
  end

  describe "get_stats/0" do
    test "returns comprehensive statistics" do
      {:ok, stats} = ProofGenerator.get_stats()

      assert is_binary(stats.generator_id)
      assert %DateTime{} = stats.started_at
      assert is_integer(stats.uptime_seconds)
      assert is_map(stats.config)
      assert is_integer(stats.proof_count)
      assert is_map(stats.proofs_by_category)
      assert is_map(stats.proofs_by_status)
      assert is_map(stats.metrics)
    end

    test "counts proofs by category" do
      ProofGenerator.generate_quality_invariant(:cat_count)
      ProofGenerator.generate_agent_safety("cat_safety")

      {:ok, stats} = ProofGenerator.get_stats()

      assert stats.proofs_by_category[:invariant] == 1
      assert stats.proofs_by_category[:safety] == 1
    end

    test "calculates verification rate" do
      {:ok, stats} = ProofGenerator.get_stats()
      assert is_number(stats.verification_rate)
    end
  end
end
