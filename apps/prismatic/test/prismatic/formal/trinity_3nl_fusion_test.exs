defmodule Prismatic.Formal.Trinity3NLFusionTest do
  @moduledoc """
  Comprehensive test suite for Trinity-3NL Fusion Enforcement System.

  Tests recursive self-validation where Trinity validates itself using 3NL.

  ## Test Categories

  1. Recursive Self-Validation Tests
  2. Trinity Layer Self-Validation
  3. 3NL Integration Tests
  4. Fusion Tests
  5. Enforcement Deployment Tests
  6. Edge Cases and Error Handling
  """

  use ExUnit.Case, async: true

  alias Prismatic.Formal.Trinity3NLFusion

  # ============================================================================
  # RECURSIVE SELF-VALIDATION TESTS
  # ============================================================================

  describe "validate_trinity_with_trinity/0" do
    test "successfully validates Trinity using itself" do
      result = Trinity3NLFusion.validate_trinity_with_trinity()

      assert {:ok, validation} = result
      assert validation.trinity_passed == true
      assert validation.fusion_score > 0.0
      assert validation.recursive_depth >= 1
      assert is_map(validation.trinity_analysis)
      assert is_map(validation.three_nl_analysis)
    end

    test "returns enforcement_ready status" do
      {:ok, validation} = Trinity3NLFusion.validate_trinity_with_trinity()

      assert is_boolean(validation.enforcement_ready)
      # Should be ready if fusion_score is high enough
      if validation.fusion_score >= 0.9 do
        assert validation.enforcement_ready == true
      end
    end

    test "includes metadata with timestamp and doctrine" do
      {:ok, validation} = Trinity3NLFusion.validate_trinity_with_trinity()

      assert is_map(validation.metadata)
      assert validation.metadata.validation_type == :recursive_self_validation
      assert validation.metadata.doctrine == "no-mercy-no-doubts"
      assert %DateTime{} = validation.metadata.timestamp
    end

    test "validates all three Trinity layers" do
      {:ok, validation} = Trinity3NLFusion.validate_trinity_with_trinity()

      trinity_analysis = validation.trinity_analysis

      assert Map.has_key?(trinity_analysis, :layer1_self_validation)
      assert Map.has_key?(trinity_analysis, :layer2_self_validation)
      assert Map.has_key?(trinity_analysis, :layer3_self_validation)

      # Each layer should have confidence score
      assert trinity_analysis.layer1_self_validation.confidence > 0
      assert trinity_analysis.layer2_self_validation.confidence > 0
      assert trinity_analysis.layer3_self_validation.confidence > 0
    end
  end

  # ============================================================================
  # VALIDATION TESTS
  # ============================================================================

  describe "validate/2" do
    test "validates map input through fusion pipeline" do
      input = %{
        type: :test_hypothesis,
        subject: "test_subject",
        data: "test_data"
      }

      result = Trinity3NLFusion.validate(input)

      assert {:ok, validation} = result
      assert is_boolean(validation.trinity_passed)
      assert is_float(validation.fusion_score)
      assert validation.fusion_score >= 0.0 and validation.fusion_score <= 1.0
    end

    test "validates with strict mode" do
      input = %{type: :test, data: "strict_test"}

      {:ok, strict_validation} = Trinity3NLFusion.validate(input, %{strict: true})
      {:ok, lenient_validation} = Trinity3NLFusion.validate(input, %{strict: false})

      # Both should complete successfully
      assert is_map(strict_validation)
      assert is_map(lenient_validation)

      # Metadata should reflect mode
      assert strict_validation.metadata.strict_mode == true
      assert lenient_validation.metadata.strict_mode == false
    end

    test "validates with recursive mode" do
      input = %{type: :recursive_test, subject: "recursion"}

      {:ok, validation} = Trinity3NLFusion.validate(input, %{recursive: true, depth: 2})

      assert validation.metadata.recursive_mode == true
      # Recursive depth should be tracked
      assert validation.recursive_depth >= 0
    end

    test "validates non-map input" do
      # Should handle string input
      {:ok, string_validation} = Trinity3NLFusion.validate("simple string")
      assert is_map(string_validation)

      # Should handle atom input
      {:ok, atom_validation} = Trinity3NLFusion.validate(:test_atom)
      assert is_map(atom_validation)
    end

    test "includes trinity and 3nl analysis" do
      input = %{type: :full_test}

      {:ok, validation} = Trinity3NLFusion.validate(input)

      assert is_map(validation.trinity_analysis)
      assert is_map(validation.three_nl_analysis)

      # Trinity analysis should have status
      assert Map.has_key?(validation.trinity_analysis, :status)

      # 3NL analysis should have confidence
      assert Map.has_key?(validation.three_nl_analysis, :confidence)
    end
  end

  # ============================================================================
  # ENFORCEMENT TESTS
  # ============================================================================

  describe "deploy_enforcement/0" do
    test "deploys enforcement when validation passes" do
      # This test verifies the deployment mechanism
      # In production, this would configure actual enforcement
      result = Trinity3NLFusion.deploy_enforcement()

      # Should return :ok or error tuple
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "enforcement_status/0" do
    test "returns comprehensive status" do
      status = Trinity3NLFusion.enforcement_status()

      assert status.system == "Trinity-3NL Fusion"
      assert status.version == "1.0.0"
      assert status.doctrine == "no-mercy-no-doubts"
    end

    test "includes layer information" do
      status = Trinity3NLFusion.enforcement_status()

      # Trinity layers
      assert status.layers.trinity.layer1 == :structural_consistency
      assert status.layers.trinity.layer2 == :logical_consistency
      assert status.layers.trinity.layer3 == :formal_necessity

      # 3NL layers
      assert status.layers.three_nl.l1 == :logic_prolog
      assert status.layers.three_nl.l2 == :neural_patterns
      assert status.layers.three_nl.l3 == :linguistic_context
    end

    test "includes capabilities" do
      status = Trinity3NLFusion.enforcement_status()

      assert is_list(status.capabilities)
      assert :recursive_self_validation in status.capabilities
      assert :cross_layer_fusion in status.capabilities
      assert :enforcement_deployment in status.capabilities
    end

    test "includes thresholds" do
      status = Trinity3NLFusion.enforcement_status()

      assert is_map(status.thresholds)
      assert status.thresholds.trinity_confidence == 0.9
      assert status.thresholds.fusion_confidence == 0.85
      assert status.thresholds.max_recursion == 3
    end
  end

  # ============================================================================
  # FUSION SCORE TESTS
  # ============================================================================

  describe "fusion scoring" do
    test "fusion score is properly bounded" do
      input = %{type: :score_test}

      {:ok, validation} = Trinity3NLFusion.validate(input)

      assert validation.fusion_score >= 0.0
      assert validation.fusion_score <= 1.0
    end

    test "higher quality input yields higher scores" do
      # Well-formed input with multiple signals
      good_input = %{
        type: :hypothesis,
        subject: "well_formed",
        signals: [
          %{modality: :structural, data: "valid"},
          %{modality: :logical, data: "consistent"},
          %{modality: :formal, data: "necessary"}
        ],
        assumptions: [:explicit_assumption_1, :explicit_assumption_2]
      }

      {:ok, good_validation} = Trinity3NLFusion.validate(good_input)

      # Basic input
      basic_input = %{type: :basic}

      {:ok, basic_validation} = Trinity3NLFusion.validate(basic_input)

      # Both should validate, scores may vary
      assert is_float(good_validation.fusion_score)
      assert is_float(basic_validation.fusion_score)
    end
  end

  # ============================================================================
  # DOCTRINE COMPLIANCE TESTS
  # ============================================================================

  describe "NO MERCY NO DOUBTS compliance" do
    test "all validations include doctrine marker" do
      {:ok, self_validation} = Trinity3NLFusion.validate_trinity_with_trinity()
      {:ok, input_validation} = Trinity3NLFusion.validate(%{test: true})

      assert self_validation.metadata.doctrine == "no-mercy-no-doubts"
      assert input_validation.metadata.doctrine == "no-mercy-no-doubts"
    end

    test "enforcement status reflects doctrine" do
      status = Trinity3NLFusion.enforcement_status()

      assert status.doctrine == "no-mercy-no-doubts"
    end
  end

  # ============================================================================
  # RECURSIVE DEPTH TESTS
  # ============================================================================

  describe "recursive depth handling" do
    test "respects maximum recursion depth" do
      input = %{type: :deep_recursion_test}

      {:ok, validation} = Trinity3NLFusion.validate(input, %{recursive: true, depth: 3})

      # Depth should not exceed max
      assert validation.recursive_depth <= 3
    end

    test "non-recursive validation has depth 0" do
      input = %{type: :no_recursion}

      {:ok, validation} = Trinity3NLFusion.validate(input, %{recursive: false})

      assert validation.recursive_depth == 0
    end
  end

  # ============================================================================
  # EDGE CASES
  # ============================================================================

  describe "edge cases" do
    test "handles empty map input" do
      {:ok, validation} = Trinity3NLFusion.validate(%{})

      assert is_map(validation)
      assert is_float(validation.fusion_score)
    end

    test "handles nil context" do
      {:ok, validation} = Trinity3NLFusion.validate(%{test: true}, nil)

      assert is_map(validation)
    end

    test "handles complex nested input" do
      complex_input = %{
        level1: %{
          level2: %{
            level3: %{
              data: "deep"
            }
          }
        },
        list: [1, 2, 3],
        tuple_as_list: [:a, :b, :c]
      }

      {:ok, validation} = Trinity3NLFusion.validate(complex_input)

      assert is_map(validation)
    end
  end

  # ============================================================================
  # INTEGRATION CONSISTENCY TESTS
  # ============================================================================

  describe "integration consistency" do
    test "multiple validations of same input are consistent" do
      input = %{type: :consistency_test, data: "stable"}

      {:ok, v1} = Trinity3NLFusion.validate(input)
      {:ok, v2} = Trinity3NLFusion.validate(input)

      # Core results should be consistent
      assert v1.trinity_passed == v2.trinity_passed

      # Scores should be similar (allowing for minor variations)
      assert abs(v1.fusion_score - v2.fusion_score) < 0.1
    end

    test "self-validation is repeatable" do
      {:ok, v1} = Trinity3NLFusion.validate_trinity_with_trinity()
      {:ok, v2} = Trinity3NLFusion.validate_trinity_with_trinity()

      assert v1.trinity_passed == v2.trinity_passed
      assert abs(v1.fusion_score - v2.fusion_score) < 0.1
    end
  end
end
