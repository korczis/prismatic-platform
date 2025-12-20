defmodule PrismaticNabla.Levels.FormalValidationTest do
  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.FormalValidation

  describe "level metadata" do
    test "returns correct level number" do
      assert FormalValidation.level() == 13
    end

    test "returns level name" do
      assert FormalValidation.name() == "Formal Validation"
    end

    test "returns description" do
      assert FormalValidation.description() =~ "Lean4"
    end
  end

  describe "epistemic_invariants/0" do
    test "returns all 5 epistemic invariants" do
      invariants = FormalValidation.epistemic_invariants()

      assert length(invariants) == 5
      assert :belief_consistency in invariants
      assert :identity_coherence in invariants
      assert :temporal_continuity in invariants
      assert :source_independence in invariants
      assert :provenance_validity in invariants
    end
  end

  describe "process/2" do
    test "processes empty input" do
      assert {:ok, result} = FormalValidation.process(%{})

      assert is_map(result.validation_results)
      assert is_float(result.validation_score)
      assert is_list(result.violations)
      assert is_map(result.formal_proofs)
      assert is_float(result.confidence)
    end

    test "processes input with beliefs" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{subject: "A", predicate: "exists"}, source: "source1"},
          %{id: "b2", content: %{subject: "B", predicate: "exists"}, source: "source2"}
        ]
      }

      assert {:ok, result} = FormalValidation.process(input)

      assert length(result.beliefs) == 2
      assert result.validation_score > 0
      assert result.metadata.invariants_checked == FormalValidation.epistemic_invariants()
    end

    test "processes input with identity model" do
      input = %{
        beliefs: [],
        identity_model: %{
          coherence: 0.8,
          stability: 0.7,
          traits: [%{trait: :analytical, strength: 0.9}]
        }
      }

      assert {:ok, result} = FormalValidation.process(input)

      assert result.validation_results[:identity_coherence].valid == true
    end

    test "detects provenance violations" do
      input = %{
        beliefs: [
          # No source or provenance
          %{id: "b1", content: %{subject: "A"}},
          # No source or provenance
          %{id: "b2", content: %{subject: "B"}}
        ]
      }

      assert {:ok, result} = FormalValidation.process(input)

      # With no provenance, there should be a violation
      provenance_result = result.validation_results[:provenance_validity]
      assert provenance_result.score < 1.0
    end

    test "annotates beliefs with validation info" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{subject: "A"}, source: "src1", provenance: %{origin: "test"}}
        ]
      }

      assert {:ok, result} = FormalValidation.process(input)

      [belief | _] = result.beliefs
      assert Map.has_key?(belief, :formal_validation)
      assert belief.formal_validation.level == 13
      assert belief.formal_validation.validated == true
    end

    test "generates recommendations for violations" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{subject: "A", predicate: "not exists"}},
          %{id: "b2", content: %{subject: "A", predicate: "exists"}}
        ],
        contradictions: [
          %{belief_a: "b1", belief_b: "b2", mapped: false}
        ]
      }

      assert {:ok, result} = FormalValidation.process(input)

      if length(result.violations) > 0 do
        assert length(result.recommendations) > 0
      end
    end

    test "includes execution metadata" do
      assert {:ok, result} = FormalValidation.process(%{})

      assert Map.has_key?(result.metadata, :processed_at)
      assert Map.has_key?(result.metadata, :execution_time_ms)
      assert Map.has_key?(result.metadata, :lean4_available)
      assert Map.has_key?(result.metadata, :validation_mode)
    end
  end

  describe "validate_invariant/3" do
    test "validates belief_consistency" do
      context = %{beliefs: [], contradictions: []}
      result = FormalValidation.validate_invariant(:belief_consistency, context, %{})

      assert result.invariant == :belief_consistency
      assert is_boolean(result.valid)
      assert is_float(result.score)
    end

    test "validates identity_coherence without model" do
      context = %{beliefs: [], identity_model: nil}
      result = FormalValidation.validate_invariant(:identity_coherence, context, %{})

      assert result.invariant == :identity_coherence
      assert result.score == 0.5
      assert result.proof_applicable == false
    end

    test "validates source_independence" do
      context = %{
        beliefs: [
          %{id: "b1", source: "src1"},
          %{id: "b2", source: "src2"},
          %{id: "b3", source: "src3"}
        ]
      }

      result = FormalValidation.validate_invariant(:source_independence, context, %{})

      assert result.invariant == :source_independence
      assert result.details.unique_sources == 3
    end

    test "validates provenance_validity" do
      context = %{
        beliefs: [
          %{id: "b1", provenance: %{source: "test"}},
          %{id: "b2", source: "manual"}
        ]
      }

      result = FormalValidation.validate_invariant(:provenance_validity, context, %{})

      assert result.invariant == :provenance_validity
      assert result.details.beliefs_with_provenance == 2
    end

    test "validates temporal_continuity" do
      now = DateTime.utc_now()
      earlier = DateTime.add(now, -3600, :second)

      context = %{
        beliefs: [
          %{id: "b1", timestamp: earlier},
          %{id: "b2", timestamp: now}
        ]
      }

      result = FormalValidation.validate_invariant(:temporal_continuity, context, %{})

      assert result.invariant == :temporal_continuity
      assert result.details.temporal_beliefs == 2
    end
  end

  describe "integration with NABLA pipeline" do
    test "can be processed via LevelCoordinator" do
      alias PrismaticNabla.Core.LevelCoordinator

      # Verify Level 13 is registered
      modules = LevelCoordinator.level_modules()
      assert Map.has_key?(modules, 13)
      assert modules[13] == PrismaticNabla.Levels.FormalValidation
    end

    test "Level 13 depends on Level 12" do
      alias PrismaticNabla.Core.LevelCoordinator

      deps = LevelCoordinator.level_dependencies(13)
      assert deps == [12]
    end

    test "Level infinity depends on Level 13" do
      alias PrismaticNabla.Core.LevelCoordinator

      deps = LevelCoordinator.level_dependencies(:infinity)
      assert deps == [13]
    end

    test "Level 13 has appropriate timeout" do
      alias PrismaticNabla.Core.LevelCoordinator

      timeout = LevelCoordinator.level_timeout(13)
      assert timeout == 50_000
    end
  end
end
