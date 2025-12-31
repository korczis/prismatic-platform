defmodule Sparkline.Analysis.EpistemicSplitIntegrationTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.CoreEngine
  alias Sparkline.Core.EpistemicConfidence

  describe "epistemic confidence split integration" do
    test "CORE engine includes epistemic split in analysis result" do
      input = %{
        content:
          "5 proven social media strategies: 1) Post consistently 2) Engage with followers 3) Use trending hashtags 4) Share visual content 5) Track analytics. Studies show 47% higher engagement. #marketing #socialmedia",
        platform: "linkedin",
        deterministic_seed: 12345,
        target_audience: "professional",
        content_goal: "engagement",
        simulation_iterations: 1000,
        counterfactual_depth: 2
      }

      features = %{
        content: input.content,
        length: String.length(input.content),
        hashtags: ["marketing", "socialmedia"],
        has_call_to_action: false,
        has_numbered_list: true,
        contains_how_to: true,
        emotion_words: 0,
        has_question: false,
        numbers_count: 6,
        link_count: 0,
        has_paragraphs: false,
        avg_sentence_length: 10,
        contains_specific_claims: true,
        contains_imperatives: true,
        strong_opening: true,
        quality_score: 0.75
      }

      weak_signals = [
        %{type: :positive, confidence: 0.8, description: "Numbered list increases readability"},
        %{type: :positive, confidence: 0.7, description: "Data-driven content"},
        %{type: :negative, confidence: 0.5, description: "No call-to-action"}
      ]

      result = CoreEngine.analyze(input, features, weak_signals)

      # Verify epistemic split is included
      assert Map.has_key?(result, :epistemic_split)
      assert is_map(result.epistemic_split)

      # Check structure of epistemic split
      split = result.epistemic_split
      assert is_float(split.content_confidence)
      assert is_float(split.model_confidence)
      assert is_float(split.total_confidence)
      assert is_list(split.epistemic_warnings)
      assert is_map(split.confidence_factors)

      # Verify confidence values are in valid range
      assert split.content_confidence >= 0.0 and split.content_confidence <= 1.0
      assert split.model_confidence >= 0.0 and split.model_confidence <= 1.0
      assert split.total_confidence >= 0.0 and split.total_confidence <= 1.0

      # Check that total confidence is geometric mean
      expected_total = :math.sqrt(split.content_confidence * split.model_confidence)
      assert_in_delta(split.total_confidence, expected_total, 0.001)

      # Professional LinkedIn content should have good model confidence
      assert split.model_confidence > 0.6

      # Well-structured content should have good content confidence
      assert split.content_confidence > 0.6

      # Check confidence factors breakdown
      assert Map.has_key?(split.confidence_factors, :content)
      assert Map.has_key?(split.confidence_factors, :model)
      assert is_map(split.confidence_factors.content)
      assert is_map(split.confidence_factors.model)
    end

    test "epistemic warnings appear for unfamiliar content domains" do
      input = %{
        content:
          "Квантовые вычисления революционизируют криптографию через топологические кубиты",
        platform: "academic_platform_xyz",
        deterministic_seed: 99999,
        target_audience: "general",
        content_goal: "education",
        simulation_iterations: 1000,
        counterfactual_depth: 2
      }

      features = %{
        content: input.content,
        length: String.length(input.content),
        hashtags: [],
        has_call_to_action: false,
        emotion_words: 0,
        has_question: false,
        numbers_count: 0,
        link_count: 0
      }

      weak_signals = []

      result = CoreEngine.analyze(input, features, weak_signals)

      split = result.epistemic_split

      # Model should be less confident with unfamiliar content
      assert split.model_confidence < 0.6

      # Should have epistemic warnings
      assert length(split.epistemic_warnings) > 0

      # Warnings should mention platform or model confidence
      warnings_text = Enum.join(split.epistemic_warnings, " ")

      assert String.contains?(warnings_text, "Platform") or
               String.contains?(warnings_text, "Model confidence") or
               String.contains?(warnings_text, "training")
    end

    test "high-quality familiar content has high confidence and no warnings" do
      input = %{
        content:
          "Boost your Instagram engagement with these proven strategies: Post during peak hours (7-9am, 5-7pm), use 5-7 relevant hashtags, engage with comments within the first hour, and share behind-the-scenes content. Our data shows 67% higher reach. #instagram #socialmedia #marketing #engagement #growth",
        platform: "instagram",
        deterministic_seed: 55555,
        target_audience: "creative",
        content_goal: "engagement",
        simulation_iterations: 1000,
        counterfactual_depth: 2
      }

      features = %{
        content: input.content,
        length: String.length(input.content),
        hashtags: ["instagram", "socialmedia", "marketing", "engagement", "growth"],
        has_call_to_action: true,
        has_numbered_list: false,
        contains_how_to: true,
        emotion_words: 2,
        has_question: false,
        numbers_count: 8,
        link_count: 0,
        has_paragraphs: true,
        avg_sentence_length: 12,
        contains_specific_claims: true,
        contains_imperatives: true,
        strong_opening: true,
        quality_score: 0.85
      }

      weak_signals = [
        %{type: :positive, confidence: 0.9, description: "Peak time recommendations"},
        %{type: :positive, confidence: 0.8, description: "Optimal hashtag count"},
        %{type: :positive, confidence: 0.85, description: "Specific data point"}
      ]

      result = CoreEngine.analyze(input, features, weak_signals)

      split = result.epistemic_split

      # Both confidences should be high for quality familiar content
      assert split.content_confidence > 0.7
      assert split.model_confidence > 0.7
      assert split.total_confidence > 0.7

      # Should have no or minimal warnings
      assert length(split.epistemic_warnings) <= 1

      # Should have few recommendations (content is already good)
      assert length(split.recommendations) <= 3
    end

    test "performance benchmark - epistemic split stays within budget" do
      input = %{
        content: "Test content for performance benchmarking",
        platform: "twitter",
        deterministic_seed: 11111,
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 100,
        counterfactual_depth: 1
      }

      features = %{
        content: input.content,
        length: 42,
        hashtags: ["test"],
        quality_score: 0.5
      }

      weak_signals = []

      # Measure just the epistemic split calculation
      context = %{
        platform: input.platform,
        target_audience: input.target_audience,
        content_goal: input.content_goal
      }

      start_time = System.monotonic_time(:millisecond)
      result = EpistemicConfidence.split_confidence(features, context)
      elapsed_time = System.monotonic_time(:millisecond) - start_time

      # Should complete within 25ms budget
      assert elapsed_time < 25
      assert result.processing_time_ms < 25

      # Result should be valid even for minimal input
      assert is_float(result.content_confidence)
      assert is_float(result.model_confidence)
      assert is_float(result.total_confidence)
    end
  end
end
