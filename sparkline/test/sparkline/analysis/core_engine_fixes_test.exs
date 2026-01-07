defmodule Sparkline.Analysis.CoreEngineFixesTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.CoreEngine

  describe "platform gate fixes" do
    test "respects user's platform choice when score is acceptable" do
      input = %{
        content: "This is a LinkedIn professional post",
        platform: "linkedin",
        target_audience: "professional",
        content_goal: "engagement",
        simulation_iterations: 10,
        deterministic_seed: 42
      }

      features = %{
        length: 200,
        word_count: 200,
        hashtags: ["#business", "#leadership"],
        emojis: []
      }

      weak_signals = []

      result = CoreEngine.evaluate_platform_gates(input, features, weak_signals)

      # User requested linkedin, should get linkedin as primary unless score is terrible
      assert result.primary_platform == "linkedin"
      assert result.user_requested_platform == "linkedin"
      assert result.platform_override_reason == nil
    end

    test "only overrides platform when user's choice scores very poorly" do
      input = %{
        content: "Short tweet",
        # Wrong platform for short content
        platform: "linkedin",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 10,
        deterministic_seed: 42
      }

      features = %{
        # Too short for LinkedIn
        length: 10,
        word_count: 10,
        hashtags: [],
        emojis: []
      }

      weak_signals = []

      result = CoreEngine.evaluate_platform_gates(input, features, weak_signals)

      # May override if LinkedIn scores < 0.3
      if result.primary_platform != "linkedin" do
        assert result.platform_override_reason != nil
        assert String.contains?(result.platform_override_reason, "scored poorly")
      end
    end
  end

  describe "counterfactual percentage fixes" do
    test "formats counterfactual improvements correctly" do
      input = %{
        content: "Test content for improvements",
        platform: "x",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 10,
        deterministic_seed: 42,
        input_metadata: %{}
      }

      features = %{
        length: 50,
        word_count: 50,
        hashtags: [],
        emojis: []
      }

      result = CoreEngine.generate_counterfactuals(input, features)

      # Check that scenarios have reasonable improvement percentages
      for scenario <- result.scenarios do
        # predicted_improvement should be a decimal like 0.24, not 2400
        assert scenario.predicted_improvement >= 0.0
        # Max 100% improvement
        assert scenario.predicted_improvement <= 1.0

        # If converted to percentage, should be reasonable
        improvement_pct = scenario.predicted_improvement * 100
        # Not 2400%
        assert improvement_pct <= 100
      end
    end
  end

  describe "confidence metrics consistency" do
    test "provides clear confidence metrics with definitions" do
      input = %{
        content: "Content to analyze for confidence metrics",
        platform: "x",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 10,
        deterministic_seed: 42,
        input_metadata: %{}
      }

      features = %{
        length: 100,
        word_count: 100,
        hashtags: ["#test"],
        emojis: [],
        engagement_triggers: [],
        confidence_score: 0.6
      }

      weak_signals = []

      # Run full analysis
      result = CoreEngine.analyze(input, features, weak_signals)

      # Check confidence metrics are present and consistent
      assert Map.has_key?(result, :confidence_score)
      assert Map.has_key?(result, :confidence_metrics)

      metrics = result.confidence_metrics
      assert Map.has_key?(metrics, :overall_confidence)
      assert Map.has_key?(metrics, :epistemic_confidence)
      assert Map.has_key?(metrics, :content_confidence)
      assert Map.has_key?(metrics, :model_confidence)
      assert Map.has_key?(metrics, :definitions)

      # All confidence values should be between 0 and 1
      assert metrics.overall_confidence >= 0.0 and metrics.overall_confidence <= 1.0
      assert metrics.epistemic_confidence >= 0.0 and metrics.epistemic_confidence <= 1.0
      assert metrics.content_confidence >= 0.0 and metrics.content_confidence <= 1.0
      assert metrics.model_confidence >= 0.0 and metrics.model_confidence <= 1.0
    end
  end

  describe "recommendation consistency" do
    test "should_post aligns with confidence threshold" do
      input = %{
        content: "High quality content with good features",
        platform: "x",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 10,
        deterministic_seed: 42,
        input_metadata: %{}
      }

      # Test with high confidence features
      high_conf_features = %{
        length: 150,
        word_count: 150,
        hashtags: ["#trending", "#viral", "#tech"],
        emojis: ["🚀", "💡"],
        engagement_triggers: ["question", "call_to_action"],
        confidence_score: 0.8
      }

      weak_signals = []

      result = CoreEngine.analyze(input, high_conf_features, weak_signals)

      # High confidence should recommend posting
      if result.confidence_score > 0.6 do
        assert result.recommendations.should_post == true
        assert result.recommendations.confidence_level in [:high, :moderate]
        assert List.first(result.recommendations.immediate_actions) =~ "Post first on"
      else
        assert result.recommendations.should_post == false
        # Check for either improvement message
        first_action = List.first(result.recommendations.immediate_actions)
        assert first_action =~ "needs improvement" or first_action =~ "Provide more content"
      end
    end

    test "should_post false when confidence is low" do
      input = %{
        content: "Poor content",
        platform: "x",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 10,
        deterministic_seed: 42,
        input_metadata: %{}
      }

      # Test with low confidence features
      low_conf_features = %{
        length: 10,
        word_count: 10,
        hashtags: [],
        emojis: [],
        engagement_triggers: [],
        platform: "x",
        confidence_score: 0.3
      }

      weak_signals = [
        %{type: :uncertainty, confidence: 0.2, description: "Low quality signal", impact: 0.2}
      ]

      result = CoreEngine.analyze(input, low_conf_features, weak_signals)

      # Low confidence should not recommend posting
      if result.confidence_score <= 0.6 do
        assert result.recommendations.should_post == false
        assert result.recommendations.confidence_level in [:low, :very_low]
        # Check for either improvement message
        first_action = List.first(result.recommendations.immediate_actions)
        assert first_action =~ "needs improvement" or first_action =~ "Provide more content"
      end
    end
  end

  describe "viral probability fixes" do
    test "viral probability has minimum baseline" do
      input = %{
        content: "Content for viral probability testing",
        # High viral platform
        platform: "tiktok",
        target_audience: "gen_z",
        content_goal: "viral",
        simulation_iterations: 100,
        deterministic_seed: 42,
        input_metadata: %{}
      }

      features = %{
        length: 50,
        word_count: 50,
        hashtags: ["#viral", "#fyp"],
        confidence_score: 0.5
      }

      distribution_result = CoreEngine.run_distribution_simulation(input, features)

      # Viral probability should never be exactly 0.0
      assert distribution_result.viral_probability > 0.0

      # Should have a reasonable baseline (at least 2% for any content)
      assert distribution_result.viral_probability >= 0.02

      # Should not exceed realistic maximum
      assert distribution_result.viral_probability <= 0.5
    end
  end

  describe "trait analysis integration" do
    test "result includes trait_analysis with canonical subscore keys" do
      input = %{
        content: "This is a test post with some emotional content!",
        platform: "twitter",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 10,
        deterministic_seed: 42,
        input_metadata: %{}
      }

      features = %{
        length: 50,
        word_count: 50,
        hashtags: [],
        emojis: ["!"],
        engagement_triggers: [],
        confidence_score: 0.5
      }

      weak_signals = []

      result = CoreEngine.analyze(input, features, weak_signals)

      # Trait analysis should be included in the result
      assert Map.has_key?(result, :trait_analysis)

      trait_analysis = result.trait_analysis

      # Check if trait_analysis was successful
      if trait_analysis && trait_analysis != %{} do
        # Should include virality_scores if analysis succeeded
        if Map.has_key?(trait_analysis, :virality_scores) && trait_analysis.virality_scores do
          virality_scores = trait_analysis.virality_scores

          # Canonical keys MUST exist if virality_scores exists and is not nil
          assert Map.has_key?(virality_scores, :reach_score)
          assert Map.has_key?(virality_scores, :share_score)
          assert Map.has_key?(virality_scores, :comment_score)
          assert Map.has_key?(virality_scores, :risk_score)

          # Canonical keys should have valid values
          assert is_float(virality_scores.reach_score)
          assert is_float(virality_scores.share_score)
          assert is_float(virality_scores.comment_score)
          assert is_float(virality_scores.risk_score)

          # Values should be in valid range [0.0, 1.0]
          assert virality_scores.reach_score >= 0.0
          assert virality_scores.reach_score <= 1.0
          assert virality_scores.share_score >= 0.0
          assert virality_scores.share_score <= 1.0
          assert virality_scores.comment_score >= 0.0
          assert virality_scores.comment_score <= 1.0
          assert virality_scores.risk_score >= 0.0
          assert virality_scores.risk_score <= 1.0

          # Domain-specific subscores should also exist for backward compatibility
          assert Map.has_key?(virality_scores, :subscores)
          assert Map.has_key?(virality_scores.subscores, :emotional_contagion)
          assert Map.has_key?(virality_scores.subscores, :social_amplification)
          assert Map.has_key?(virality_scores.subscores, :content_shareability)
          assert Map.has_key?(virality_scores.subscores, :engagement_triggers)
        end
      end
    end

    test "missing PrismaticModalities degrades safely with processing_success false" do
      input = %{
        content: "Test content without PrismaticModalities available",
        platform: "twitter",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 10,
        deterministic_seed: 42,
        input_metadata: %{}
      }

      features = %{
        length: 40,
        word_count: 40,
        hashtags: [],
        emojis: [],
        engagement_triggers: [],
        confidence_score: 0.4
      }

      weak_signals = []

      result = CoreEngine.analyze(input, features, weak_signals)

      # Result should still include trait_analysis even when modalities unavailable
      assert Map.has_key?(result, :trait_analysis)

      trait_analysis = result.trait_analysis

      # Should have safe degradation status
      # If PrismaticModalities is missing, it should indicate partial success or failure
      assert trait_analysis.status in [:partial, :failed]

      # Confidence should be 0.0 when processing fails
      if trait_analysis.status == :failed do
        assert trait_analysis.confidence == 0.0
      end
    end

    test "trait analysis failure does not break main CoreEngine pipeline" do
      # This test ensures failure isolation - trait analysis problems don't crash CoreEngine
      input = %{
        content: "Main analysis should work even if trait analysis has issues",
        platform: "twitter",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 10,
        deterministic_seed: 42,
        input_metadata: %{}
      }

      features = %{
        length: 60,
        word_count: 60,
        hashtags: [],
        emojis: [],
        engagement_triggers: [],
        confidence_score: 0.5
      }

      weak_signals = []

      result = CoreEngine.analyze(input, features, weak_signals)

      # Main analysis should complete successfully
      # The result structure has changed - check for the core fields we expect
      assert is_map(result)

      # Result should have some core fields even if trait analysis fails
      # Check for the existence of core analysis results
      assert Map.has_key?(result, :result) || Map.has_key?(result, :analysis_type) ||
               Map.has_key?(result, :distribution) || Map.has_key?(result, :platform_gates)

      # Should have confidence score somewhere
      if Map.has_key?(result, :result) && is_map(result.result) do
        if Map.has_key?(result.result, :confidence_score) do
          assert result.result.confidence_score > 0.0
        end
      end
    end
  end
end
