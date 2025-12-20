defmodule PrismaticNabla.Lean4IntegrationTest do
  @moduledoc """
  Tests for Lean4 formal verification integration.
  """
  use ExUnit.Case, async: true

  alias PrismaticNabla.Lean4Integration

  describe "available?/0" do
    test "returns boolean" do
      result = Lean4Integration.available?()
      assert is_boolean(result)
    end
  end

  describe "source_reliability/0" do
    test "returns 0.99 (highest reliability)" do
      assert Lean4Integration.source_reliability() == 0.99
    end
  end

  describe "epistemic_invariants/0" do
    test "returns all 5 invariants" do
      invariants = Lean4Integration.epistemic_invariants()

      assert length(invariants) == 5
      assert :belief_consistency in invariants
      assert :identity_coherence in invariants
      assert :temporal_continuity in invariants
      assert :source_independence in invariants
      assert :provenance_validity in invariants
    end
  end

  describe "verify_conclusion/2" do
    test "verifies conclusion in heuristic mode" do
      conclusion = %{
        content: "Test conclusion",
        supporting_evidence: [
          %{source: :kuzu, type: :graph_validation, valid: true}
        ],
        confidence: 0.7
      }

      assert {:ok, result} =
               Lean4Integration.verify_conclusion(conclusion, force_heuristic: true)

      assert result.status == :heuristic
      assert result.mode == :heuristic
      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
      assert is_binary(result.theorem_name)
    end

    test "handles conclusion with no evidence" do
      conclusion = %{content: "Bare assertion"}

      assert {:ok, result} =
               Lean4Integration.verify_conclusion(conclusion, force_heuristic: true)

      assert result.status == :heuristic
      # Lower confidence without evidence
      assert result.confidence < 0.7
    end

    test "handles conclusion with beliefs" do
      conclusion = %{
        content: "Belief-based conclusion",
        beliefs: [
          %{id: "b1", content: "Supporting belief", confidence: 0.8}
        ]
      }

      assert {:ok, result} =
               Lean4Integration.verify_conclusion(conclusion, force_heuristic: true)

      assert result.status == :heuristic
      assert result.details.belief_count == 1
    end
  end

  describe "calculate_proof_confidence/1" do
    test "proved formal gives highest confidence" do
      result = %{status: :proved, confidence: 1.0, mode: :formal}
      assert Lean4Integration.calculate_proof_confidence(result) == 0.99
    end

    test "incomplete formal gives reduced confidence" do
      result = %{status: :incomplete, confidence: 0.7, mode: :formal}
      confidence = Lean4Integration.calculate_proof_confidence(result)
      assert confidence < 0.99
      assert confidence > 0.5
    end

    test "heuristic gives discounted confidence" do
      result = %{status: :heuristic, confidence: 0.7, mode: :heuristic}
      confidence = Lean4Integration.calculate_proof_confidence(result)
      # 0.7 * 0.8 = 0.56
      assert confidence == 0.56
    end

    test "failed gives zero confidence" do
      result = %{status: :failed, confidence: 0.5, mode: :formal}
      assert Lean4Integration.calculate_proof_confidence(result) == 0.0
    end
  end

  describe "validate_epistemic_invariants/1" do
    test "validates empty state" do
      state = %{beliefs: [], identity_model: nil}

      assert {:ok, results} = Lean4Integration.validate_epistemic_invariants(state)

      assert is_boolean(results.all_valid)
      assert is_float(results.overall_score)
      assert results.validation_mode in [:formal, :heuristic]
      assert map_size(results.results) == 5
    end

    test "validates state with beliefs" do
      state = %{
        beliefs: [
          %{
            id: "b1",
            content: "Fact A",
            confidence: 0.8,
            source: :osint,
            provenance: %{source: :osint}
          },
          %{
            id: "b2",
            content: "Fact B",
            confidence: 0.9,
            source: :kuzu,
            provenance: %{source: :kuzu}
          }
        ],
        identity_model: %{coherence: 0.85, stability: 0.9, traits: []}
      }

      assert {:ok, results} = Lean4Integration.validate_epistemic_invariants(state)

      assert results.overall_score > 0.5
      # Check individual invariants
      assert Map.has_key?(results.results, :belief_consistency)
      assert Map.has_key?(results.results, :identity_coherence)
    end

    test "detects belief consistency issues" do
      state = %{
        beliefs: [
          %{id: "b1", content: "X is true", confidence: 0.8, source: :osint}
        ],
        contradictions: [
          %{mapped: false}
        ]
      }

      assert {:ok, results} = Lean4Integration.validate_epistemic_invariants(state)

      bc_result = results.results[:belief_consistency]
      assert bc_result.details.unresolved_contradictions == 1
    end

    test "validates identity coherence" do
      state = %{
        beliefs: [],
        identity_model: %{
          coherence: 0.9,
          stability: 0.85,
          traits: [%{strength: 0.8}]
        }
      }

      assert {:ok, results} = Lean4Integration.validate_epistemic_invariants(state)

      ic_result = results.results[:identity_coherence]
      assert ic_result.valid == true
      assert ic_result.score > 0.8
    end

    test "generates recommendations for failures" do
      state = %{
        beliefs: [],
        contradictions: [%{mapped: false}, %{mapped: false}]
      }

      assert {:ok, results} = Lean4Integration.validate_epistemic_invariants(state)

      # Should have recommendations for failed invariants
      assert is_list(results.recommendations)
    end
  end

  describe "generate_proof_metadata/2" do
    test "generates metadata for verified conclusion" do
      conclusion = %{content: "Test", confidence: 0.7}
      result = %{status: :proved, confidence: 0.99, mode: :formal, theorem_name: "test_theorem"}

      metadata = Lean4Integration.generate_proof_metadata(conclusion, result)

      assert metadata.verified == true
      assert metadata.verification_mode == :formal
      assert metadata.theorem_name == "test_theorem"
      assert metadata.proof_status == :proved
      assert is_float(metadata.confidence_boost)
      assert %DateTime{} = metadata.verification_timestamp
    end

    test "generates metadata for failed verification" do
      conclusion = %{content: "Test"}
      result = %{status: :failed, confidence: 0.0, mode: :formal}

      metadata = Lean4Integration.generate_proof_metadata(conclusion, result)

      assert metadata.verified == false
      assert metadata.proof_status == :failed
      assert metadata.confidence_boost == 0.0
    end
  end

  describe "to_bayesian_evidence/1" do
    test "converts proved result to evidence" do
      result = %{status: :proved, confidence: 0.99, mode: :formal, theorem_name: "test"}

      evidence = Lean4Integration.to_bayesian_evidence(result)

      assert evidence.source == :lean4
      assert evidence.confidence == 0.99
      assert evidence.supports == true
      assert %DateTime{} = evidence.timestamp
      assert is_map(evidence.metadata)
    end

    test "converts heuristic result to evidence" do
      result = %{status: :heuristic, confidence: 0.7, mode: :heuristic}

      evidence = Lean4Integration.to_bayesian_evidence(result)

      assert evidence.source == :heuristic_lean4
      assert evidence.supports == true
      # 0.7 * 0.8 = 0.56
      assert evidence.confidence == 0.56
    end

    test "converts failed result to non-supporting evidence" do
      result = %{status: :failed, confidence: 0.0, mode: :formal}

      evidence = Lean4Integration.to_bayesian_evidence(result)

      assert evidence.supports == false
      assert evidence.confidence == 0.0
    end
  end
end
