defmodule PrismaticCompetitiveIntelligence.AnalyzerTest do
  use ExUnit.Case

  alias PrismaticCompetitiveIntelligence.Analyzer

  describe "predict_moves/2" do
    test "generates predictions with default options" do
      assert {:ok, result} = Analyzer.predict_moves(:crowdstrike)

      assert result.vendor == :crowdstrike
      assert is_list(result.predictions)
      assert is_list(result.strategic_implications)
      assert Map.has_key?(result, :analysis_metadata)
      assert result.analysis_metadata.model_version == "v2.1.0"
    end

    test "respects custom horizon parameter" do
      opts = %{horizon: "3-months"}
      assert {:ok, result} = Analyzer.predict_moves(:sentinelone, opts)

      assert result.horizon == "3-months"
      assert result.vendor == :sentinelone
    end

    test "filters predictions by confidence threshold" do
      opts = %{confidence_threshold: 0.9}
      assert {:ok, result} = Analyzer.predict_moves(:palo_alto, opts)

      # All returned predictions should meet the confidence threshold
      assert Enum.all?(result.predictions, &(&1.confidence >= 0.9))
    end

    test "includes analysis metadata" do
      assert {:ok, result} = Analyzer.predict_moves(:crowdstrike)

      metadata = result.analysis_metadata
      assert Map.has_key?(metadata, :generated_at)
      assert Map.has_key?(metadata, :confidence_threshold)
      assert Map.has_key?(metadata, :data_sources)
      assert is_list(metadata.data_sources)
    end
  end

  describe "analyze_weaknesses/1" do
    test "analyzes weaknesses for single vendor" do
      vendors = [:crowdstrike]

      assert {:ok, result} = Analyzer.analyze_weaknesses(vendors)

      assert result.vendors_analyzed == vendors
      assert is_list(result.weaknesses)
      assert Map.has_key?(result, :weakness_patterns)
      assert Map.has_key?(result, :exploitation_strategies)
      assert Map.has_key?(result, :strategic_priority_ranking)
    end

    test "analyzes weaknesses for multiple vendors" do
      vendors = [:crowdstrike, :sentinelone, :palo_alto]

      assert {:ok, result} = Analyzer.analyze_weaknesses(vendors)

      assert result.vendors_analyzed == vendors
      assert length(result.weaknesses) <= length(vendors)
      assert is_list(result.exploitation_strategies)
      assert is_list(result.strategic_priority_ranking)
    end

    test "handles empty vendor list" do
      assert {:ok, result} = Analyzer.analyze_weaknesses([])

      assert result.vendors_analyzed == []
      assert result.weaknesses == []
      assert is_list(result.exploitation_strategies)
    end

    test "includes priority ranking for exploitation strategies" do
      vendors = [:crowdstrike, :sentinelone]

      assert {:ok, result} = Analyzer.analyze_weaknesses(vendors)

      # Check that strategies are ranked (have priority_score)
      assert Enum.all?(result.strategic_priority_ranking, &Map.has_key?(&1, :priority_score))

      # Check that they're sorted by priority (highest first)
      scores = Enum.map(result.strategic_priority_ranking, & &1.priority_score)
      assert scores == Enum.sort(scores, :desc)
    end
  end

  describe "identify_tech_gaps/1" do
    test "identifies technology gaps with default options" do
      assert {:ok, result} = Analyzer.identify_tech_gaps()

      assert result.domain == :all
      assert Map.has_key?(result, :technology_gaps)
      assert Map.has_key?(result, :advantage_opportunities)
      assert Map.has_key?(result, :investment_recommendations)
      assert Map.has_key?(result, :breakthrough_potential)
      assert Map.has_key?(result, :analysis_metadata)
    end

    test "filters by innovation threshold" do
      opts = %{innovation_threshold: 0.9}

      assert {:ok, result} = Analyzer.identify_tech_gaps(opts)

      # All opportunities should meet the innovation threshold
      # strategic_value = innovation_potential * market_size_factor
      assert Enum.all?(result.advantage_opportunities, &(&1.strategic_value >= 0.9 * 0.8))
    end

    test "supports domain-specific analysis" do
      opts = %{domain: :ai_security}

      assert {:ok, result} = Analyzer.identify_tech_gaps(opts)

      assert result.domain == :ai_security
      assert Map.has_key?(result, :technology_gaps)
      assert Map.has_key?(result, :advantage_opportunities)
    end

    test "includes investment recommendations" do
      assert {:ok, result} = Analyzer.identify_tech_gaps()

      recommendations = result.investment_recommendations
      assert is_list(recommendations)

      if length(recommendations) > 0 do
        recommendation = hd(recommendations)
        assert Map.has_key?(recommendation, :technology)
        assert Map.has_key?(recommendation, :recommended_investment)
        assert Map.has_key?(recommendation, :expected_roi)
        assert Map.has_key?(recommendation, :timeline)
        assert Map.has_key?(recommendation, :risk_level)
      end
    end

    test "assesses breakthrough potential" do
      assert {:ok, result} = Analyzer.identify_tech_gaps()

      breakthrough = result.breakthrough_potential
      assert Map.has_key?(breakthrough, :overall_score)
      assert Map.has_key?(breakthrough, :breakthrough_likelihood)
      assert Map.has_key?(breakthrough, :key_breakthrough_areas)
      assert is_list(breakthrough.key_breakthrough_areas)
    end
  end

  describe "prediction accuracy and consistency" do
    test "predictions are consistent across multiple calls" do
      # Note: This test might be flaky if there's true randomness
      # In a real implementation, you'd want to control randomness for testing
      {:ok, result1} = Analyzer.predict_moves(:crowdstrike, %{horizon: "6-months"})
      {:ok, result2} = Analyzer.predict_moves(:crowdstrike, %{horizon: "6-months"})

      # Basic structure should be consistent
      assert result1.vendor == result2.vendor
      assert result1.horizon == result2.horizon
      assert is_list(result1.predictions)
      assert is_list(result2.predictions)
    end

    test "different vendors produce different analyses" do
      {:ok, result1} = Analyzer.predict_moves(:crowdstrike)
      {:ok, result2} = Analyzer.predict_moves(:sentinelone)

      assert result1.vendor != result2.vendor
      # Both should have predictions, but content may vary
      assert is_list(result1.predictions)
      assert is_list(result2.predictions)
    end
  end

  describe "error handling and edge cases" do
    test "handles unknown vendor gracefully" do
      # Should not crash even with unknown vendor
      assert {:ok, result} = Analyzer.predict_moves(:unknown_vendor)
      assert result.vendor == :unknown_vendor
      assert is_list(result.predictions)
    end

    test "handles extreme confidence thresholds" do
      # Very high threshold should filter most/all predictions
      opts = %{confidence_threshold: 0.99}
      assert {:ok, result} = Analyzer.predict_moves(:crowdstrike, opts)
      assert is_list(result.predictions)

      # Very low threshold should include all predictions
      opts = %{confidence_threshold: 0.01}
      assert {:ok, result} = Analyzer.predict_moves(:crowdstrike, opts)
      assert is_list(result.predictions)
    end

    test "handles invalid horizon values gracefully" do
      opts = %{horizon: "invalid-horizon"}
      assert {:ok, result} = Analyzer.predict_moves(:crowdstrike, opts)
      assert result.horizon == "invalid-horizon"
      # Should still generate some form of response
      assert is_list(result.predictions)
    end
  end
end
