defmodule PrismaticDd.Decision.RecommendationEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.RecommendationEngine

  describe "derive_verdict/2" do
    test "low score + high confidence = proceed" do
      assert RecommendationEngine.derive_verdict(20, 0.7) == "proceed"
    end

    test "moderate score + moderate confidence = proceed_with_conditions" do
      assert RecommendationEngine.derive_verdict(45, 0.5) == "proceed_with_conditions"
    end

    test "high score = caution" do
      assert RecommendationEngine.derive_verdict(65, 0.6) == "caution"
    end

    test "very high score = halt" do
      assert RecommendationEngine.derive_verdict(80, 0.8) == "halt"
    end

    test "very low confidence forces caution" do
      assert RecommendationEngine.derive_verdict(20, 0.1) == "caution"
    end

    test "low confidence prevents proceed" do
      assert RecommendationEngine.derive_verdict(30, 0.35) == "proceed_with_conditions"
    end
  end

  describe "derive_risk_level/1" do
    test "maps scores to risk levels" do
      assert RecommendationEngine.derive_risk_level(15) == "low"
      assert RecommendationEngine.derive_risk_level(40) == "medium"
      assert RecommendationEngine.derive_risk_level(60) == "high"
      assert RecommendationEngine.derive_risk_level(85) == "critical"
    end

    test "boundary values" do
      assert RecommendationEngine.derive_risk_level(30) == "low"
      assert RecommendationEngine.derive_risk_level(31) == "medium"
      assert RecommendationEngine.derive_risk_level(50) == "medium"
      assert RecommendationEngine.derive_risk_level(51) == "high"
      assert RecommendationEngine.derive_risk_level(70) == "high"
      assert RecommendationEngine.derive_risk_level(71) == "critical"
    end
  end
end
