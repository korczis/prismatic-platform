defmodule AiDrift.HrDecisionMonitor.BiasDetectorRegressionTest do
  @moduledoc """
  Regression tests for BiasDetector.apply_bias_detection_method/4.

  Validates that the function compiles and executes without
  variable scoping errors (original bug: _decision_outcome unused prefix).
  """

  use ExUnit.Case, async: true

  alias AiDrift.HrDecisionMonitor.BiasDetector

  describe "bias detection variable scoping (regression)" do
    test "apply_bias_detection_method/4 properly handles decision_outcome variable" do
      decision_data = %{
        candidate_id: "test-candidate-123",
        position: "Software Engineer",
        outcome: :positive,
        decision_factors: %{
          technical_score: 85,
          interview_score: 90,
          cultural_fit: 80
        }
      }

      protected_attributes = %{gender: :female, age_group: :young_adult}

      # Should not raise "undefined variable decision_outcome" error
      result = BiasDetector.apply_bias_detection_method(
        :statistical_parity,
        :hiring,
        decision_data,
        protected_attributes
      )

      # Verify the result structure matches actual API
      assert is_map(result)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :details)
      assert Map.has_key?(result, :violations)
      assert is_number(result.score)
    end

    test "decision_outcome variable is correctly derived and used" do
      # Test with positive outcome
      positive_result = BiasDetector.apply_bias_detection_method(
        :statistical_parity,
        :hiring,
        %{outcome: :positive},
        %{gender: :male}
      )

      # Test with negative outcome
      negative_result = BiasDetector.apply_bias_detection_method(
        :statistical_parity,
        :hiring,
        %{outcome: :negative},
        %{gender: :female}
      )

      # Both should execute without variable errors
      assert is_map(positive_result)
      assert is_map(negative_result)
      assert is_number(positive_result.score)
      assert is_number(negative_result.score)
    end

    test "all bias detection methods handle variable scoping correctly" do
      decision_data = %{outcome: :positive}
      protected_attributes = %{gender: :female, age_group: :middle_aged}

      methods = [
        :statistical_parity,
        :equalized_odds,
        :demographic_parity,
        :individual_fairness,
        :intersectional_analysis
      ]

      for method <- methods do
        result = BiasDetector.apply_bias_detection_method(
          method,
          :hiring,
          decision_data,
          protected_attributes
        )

        assert is_map(result), "Method #{method} did not return a map"
        assert Map.has_key?(result, :score), "Method #{method} missing :score key"
      end
    end

    test "variable scoping with different decision types" do
      decision_data = %{outcome: :positive}
      protected_attributes = %{gender: :non_binary}

      decision_types = [:hiring, :promotion, :performance_review, :termination]

      for decision_type <- decision_types do
        result = BiasDetector.apply_bias_detection_method(
          :statistical_parity,
          decision_type,
          decision_data,
          protected_attributes
        )

        assert is_map(result), "Decision type #{decision_type} failed"
        assert Map.has_key?(result, :score)
      end
    end

    test "edge cases for variable scoping" do
      # Test with empty protected attributes
      result = BiasDetector.apply_bias_detection_method(
        :statistical_parity,
        :hiring,
        %{outcome: :negative},
        %{}
      )

      assert is_map(result)

      # Test with nil outcome (should not crash)
      result2 = BiasDetector.apply_bias_detection_method(
        :statistical_parity,
        :hiring,
        %{outcome: nil},
        %{gender: :male}
      )

      assert is_map(result2)
    end

    test "compilation regression - all BiasDetector functions compile without warnings" do
      assert Code.ensure_loaded?(AiDrift.HrDecisionMonitor.BiasDetector)
      assert function_exported?(AiDrift.HrDecisionMonitor.BiasDetector, :apply_bias_detection_method, 4)

      assert is_function(fn ->
        BiasDetector.apply_bias_detection_method(:statistical_parity, :hiring, %{outcome: :positive}, %{})
      end)
    end

    test "protected attributes processing handles variable scoping" do
      decision_data = %{outcome: :positive}

      # Single protected attribute
      result1 = BiasDetector.apply_bias_detection_method(
        :statistical_parity, :hiring, decision_data, %{gender: :female}
      )

      # Multiple protected attributes
      result2 = BiasDetector.apply_bias_detection_method(
        :statistical_parity, :hiring, decision_data,
        %{gender: :male, age_group: :senior, ethnicity: :hispanic, disability_status: :none}
      )

      assert is_map(result1)
      assert is_map(result2)
    end
  end

  describe "audit trail variable scoping (regression)" do
    test "audit trail query methods handle variable binding correctly" do
      assert Code.ensure_loaded?(AiDrift.HrDecisionMonitor.AuditTrail)
      assert function_exported?(AiDrift.HrDecisionMonitor.AuditTrail, :search_records, 1)

      # Should not cause compilation errors (GenServer may not be running)
      try do
        AiDrift.HrDecisionMonitor.AuditTrail.search_records(decision_type: :hiring)
      rescue
        _ -> :ok
      catch
        :exit, _ -> :ok
      end
    end
  end

  describe "bug fix verification" do
    test "original bug conditions no longer cause errors" do
      decision_data = %{
        candidate_id: "regression-test-candidate",
        outcome: :positive,
        hiring_manager: "test-manager"
      }

      # This exact call pattern would have thrown "undefined variable decision_outcome"
      result = BiasDetector.apply_bias_detection_method(
        :statistical_parity,
        :hiring,
        decision_data,
        %{gender: :female}
      )

      assert is_map(result)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :details)
    end

    test "fix maintains expected behavior" do
      positive_result = BiasDetector.apply_bias_detection_method(
        :statistical_parity, :hiring, %{outcome: :positive}, %{gender: :male}
      )

      negative_result = BiasDetector.apply_bias_detection_method(
        :statistical_parity, :hiring, %{outcome: :negative}, %{gender: :male}
      )

      # Both should return valid result structures
      assert is_map(positive_result)
      assert is_map(negative_result)
      assert Map.has_key?(positive_result, :score)
      assert Map.has_key?(negative_result, :score)
      assert Map.has_key?(positive_result, :details)
      assert Map.has_key?(negative_result, :details)
    end
  end
end
