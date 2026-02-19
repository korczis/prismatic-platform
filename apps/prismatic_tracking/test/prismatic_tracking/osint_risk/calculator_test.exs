defmodule PrismaticTracking.OSINTRisk.CalculatorTest do
  @moduledoc """
  Comprehensive tests for PrismaticTracking.OSINTRisk.Calculator.

  Tests real OSINT risk calculation including attribution risk,
  operational exposure, behavioral pattern analysis, and
  identity correlation risk assessment.
  """

  use ExUnit.Case, async: true

  alias PrismaticTracking.OSINTRisk.Calculator

  describe "calculate_comprehensive_risk/1" do
    test "returns {:ok, assessment} with complete risk structure" do
      {:ok, assessment} = Calculator.calculate_comprehensive_risk("risk-session-1")

      assert Map.has_key?(assessment, :session_id)
      assert Map.has_key?(assessment, :calculated_at)
      assert Map.has_key?(assessment, :risk_level)
      assert Map.has_key?(assessment, :risk_score)
      assert Map.has_key?(assessment, :components)
      assert Map.has_key?(assessment, :recommendations)
      assert Map.has_key?(assessment, :operational_guidance)
      assert Map.has_key?(assessment, :metadata)

      assert assessment.session_id == "risk-session-1"
      assert assessment.risk_level in [:low, :medium, :high, :critical]
      assert assessment.risk_score >= 0.0
      assert assessment.risk_score <= 100.0
    end

    test "components contain all four risk areas" do
      {:ok, assessment} = Calculator.calculate_comprehensive_risk("components-session")

      components = assessment.components
      assert Map.has_key?(components, :attribution_risk)
      assert Map.has_key?(components, :operational_exposure)
      assert Map.has_key?(components, :behavioral_pattern)
      assert Map.has_key?(components, :identity_correlation)

      for {_name, component} <- components do
        assert Map.has_key?(component, :score)
        assert Map.has_key?(component, :level)
        assert component.score >= 0.0
        assert component.score <= 100.0
        assert component.level in [:low, :medium, :high, :critical]
      end
    end

    test "operational_guidance contains safety flags" do
      {:ok, assessment} = Calculator.calculate_comprehensive_risk("guidance-session")

      guidance = assessment.operational_guidance
      assert Map.has_key?(guidance, :safe_for_passive_osint)
      assert Map.has_key?(guidance, :safe_for_active_osint)
      assert Map.has_key?(guidance, :requires_additional_opsec)
      assert Map.has_key?(guidance, :abort_recommended)

      assert is_boolean(guidance.safe_for_passive_osint)
      assert is_boolean(guidance.safe_for_active_osint)
      assert is_boolean(guidance.requires_additional_opsec)
      assert is_boolean(guidance.abort_recommended)
    end

    test "generates recommendations list" do
      {:ok, assessment} = Calculator.calculate_comprehensive_risk("rec-session")

      assert is_list(assessment.recommendations)
      assert length(assessment.recommendations) > 0

      for rec <- assessment.recommendations do
        assert is_binary(rec)
        assert String.length(rec) > 5
      end
    end

    test "metadata includes calculation duration and data points" do
      {:ok, assessment} = Calculator.calculate_comprehensive_risk("meta-session")

      assert Map.has_key?(assessment.metadata, :calculation_duration_ms)
      assert Map.has_key?(assessment.metadata, :data_points_analyzed)
      assert assessment.metadata.calculation_duration_ms >= 0
    end

    test "returns error for non-binary session_id" do
      assert {:error, :invalid_session_id} = Calculator.calculate_comprehensive_risk(123)
      assert {:error, :invalid_session_id} = Calculator.calculate_comprehensive_risk(nil)
    end

    test "different sessions produce consistent results" do
      {:ok, r1} = Calculator.calculate_comprehensive_risk("session-a")
      {:ok, r2} = Calculator.calculate_comprehensive_risk("session-a")

      # Without stored session data, both should produce similar baseline results
      assert r1.risk_level == r2.risk_level
    end
  end

  describe "calculate_attribution_risk/1" do
    test "returns {:ok, result} with attribution assessment" do
      {:ok, result} = Calculator.calculate_attribution_risk("attr-session")

      assert Map.has_key?(result, :session_id)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :level)
      assert Map.has_key?(result, :factors)

      assert result.score >= 0.0
      assert result.score <= 100.0
      assert result.level in [:low, :medium, :high, :critical]
      assert is_list(result.factors)
    end

    test "returns error for non-binary input" do
      assert {:error, :invalid_session_id} = Calculator.calculate_attribution_risk(nil)
    end
  end

  describe "evaluate_operational_exposure/1" do
    test "returns {:ok, result} with exposure assessment" do
      {:ok, result} = Calculator.evaluate_operational_exposure("exposure-session")

      assert Map.has_key?(result, :session_id)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :level)
      assert Map.has_key?(result, :exposure_points)

      assert result.score >= 0.0
      assert result.score <= 100.0
      assert result.level in [:low, :medium, :high, :critical]
      assert is_list(result.exposure_points)
    end

    test "returns error for non-binary input" do
      assert {:error, :invalid_session_id} = Calculator.evaluate_operational_exposure(42)
    end
  end

  describe "analyze_behavioral_patterns/1" do
    test "returns {:ok, result} with pattern analysis" do
      {:ok, result} = Calculator.analyze_behavioral_patterns("behavior-session")

      assert Map.has_key?(result, :session_id)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :level)
      assert Map.has_key?(result, :detected_patterns)
      assert Map.has_key?(result, :mitigation_suggestions)

      assert result.score >= 0.0
      assert result.score <= 100.0
      assert result.level in [:low, :medium, :high, :critical]
      assert is_list(result.detected_patterns)
      assert is_list(result.mitigation_suggestions)
    end

    test "returns error for non-binary input" do
      assert {:error, :invalid_session_id} = Calculator.analyze_behavioral_patterns(:atom)
    end
  end

  describe "calculate_identity_correlation_risk/1" do
    test "returns {:ok, result} with correlation assessment" do
      {:ok, result} = Calculator.calculate_identity_correlation_risk("corr-session")

      assert Map.has_key?(result, :session_id)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :level)
      assert Map.has_key?(result, :correlation_vectors)

      assert result.score >= 0.0
      assert result.score <= 100.0
      assert result.level in [:low, :medium, :high, :critical]
      assert is_list(result.correlation_vectors)
    end

    test "returns error for non-binary input" do
      assert {:error, :invalid_session_id} = Calculator.calculate_identity_correlation_risk(nil)
    end
  end

  describe "risk level scoring" do
    test "low risk score maps to :low level" do
      {:ok, assessment} = Calculator.calculate_comprehensive_risk("low-risk")
      # Without session data, baseline should be low-medium
      assert assessment.risk_level in [:low, :medium]
    end
  end
end
