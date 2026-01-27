defmodule Sparkline.Core.EpistemicConfidenceTest do
  use ExUnit.Case, async: true

  alias Sparkline.Core.EpistemicConfidence

  @performance_budget_ms 25

  describe "split_confidence/3" do
    test "returns both content and model confidence scores" do
      features = %{
        content:
          "Check out this amazing product! It will change your life. #amazing #productlaunch",
        length: 80,
        hashtags: ["amazing", "productlaunch"],
        has_call_to_action: true,
        emotion_words: 2,
        has_question: false,
        numbers_count: 0
      }

      context = %{
        platform: "instagram",
        target_audience: "general"
      }

      result = EpistemicConfidence.split_confidence(features, context)

      assert is_float(result.content_confidence)
      assert is_float(result.model_confidence)
      assert is_float(result.total_confidence)
      assert result.content_confidence >= 0.0 and result.content_confidence <= 1.0
      assert result.model_confidence >= 0.0 and result.model_confidence <= 1.0
      assert is_list(result.epistemic_warnings)
      assert is_map(result.confidence_factors)
    end

    test "high-quality content gets high content confidence" do
      features = %{
        content:
          "5 proven strategies to improve your marketing ROI: 1) Track metrics religiously 2) A/B test everything 3) Focus on customer retention 4) Optimize conversion funnels 5) Invest in quality content. Our data shows 47% improvement in engagement. Learn more at example.com #marketing #growth",
        length: 280,
        hashtags: ["marketing", "growth"],
        has_call_to_action: true,
        has_numbered_list: true,
        contains_how_to: true,
        emotion_words: 0,
        has_question: false,
        numbers_count: 5,
        link_count: 1,
        has_paragraphs: true,
        avg_sentence_length: 12,
        contains_specific_claims: true,
        contains_imperatives: true,
        strong_opening: true
      }

      context = %{platform: "linkedin"}

      result = EpistemicConfidence.split_confidence(features, context)

      assert result.content_confidence > 0.7
      assert length(result.recommendations) <= 5
    end

    test "low-quality content gets low content confidence" do
      features = %{
        content: "stuff",
        length: 5,
        hashtags: [],
        has_call_to_action: false,
        emotion_words: 0,
        has_question: false,
        numbers_count: 0,
        link_count: 0,
        has_paragraphs: false,
        contains_specific_claims: false,
        strong_opening: false
      }

      context = %{platform: "twitter"}

      result = EpistemicConfidence.split_confidence(features, context)

      assert result.content_confidence < 0.5
      assert length(result.recommendations) > 0
    end

    test "familiar domain content gets high model confidence" do
      features = %{
        content:
          "Boost your social media engagement with these viral content strategies. Learn how to create trending posts that get more impressions and reach on Instagram and TikTok. Perfect for marketing professionals looking to grow their audience.",
        length: 200,
        hashtags: ["socialmedia", "marketing", "viral"],
        platform: "instagram"
      }

      context = %{platform: "instagram"}

      result = EpistemicConfidence.split_confidence(features, context)

      assert result.model_confidence > 0.6
      # Should have few or no warnings for familiar content
      assert length(result.epistemic_warnings) <= 1
    end

    test "unfamiliar domain content gets low model confidence with warnings" do
      features = %{
        content: "Ẋ̷̲ṕ̸̹ḽ̷̌ȯ̶̩r̴̺̈́ë̸́ͅ ̷̱̏t̸͇̾h̶̬̋ë̵̜́ ̶̱̎q̷̱̈ṵ̷̈́a̷͎̽n̶̰̈t̴̟̄ū̵̩m̵̱̌ ̸͇̾r̶̜̈́ë̸́ͅä̷́͜l̶̰̏m̵̟̄",
        length: 50,
        hashtags: [],
        platform: "unknown"
      }

      context = %{platform: "unknown"}

      result = EpistemicConfidence.split_confidence(features, context)

      assert result.model_confidence < 0.6
      assert length(result.epistemic_warnings) > 0
      assert Enum.any?(result.epistemic_warnings, &String.contains?(&1, "Model confidence low"))
    end

    test "edge cases reduce model confidence" do
      features = %{
        # Very long repetitive content
        content: String.duplicate("A", 10001),
        length: 10001,
        # Too many hashtags
        hashtags: Enum.map(1..35, fn i -> "hashtag#{i}" end)
      }

      context = %{platform: "twitter"}

      result = EpistemicConfidence.split_confidence(features, context)

      assert result.model_confidence < 0.5

      assert Enum.any?(
               result.epistemic_warnings,
               &String.contains?(&1, "Unusual content patterns")
             )
    end

    test "total confidence uses geometric mean" do
      features = %{
        content: "Test content for confidence calculation",
        length: 100,
        hashtags: ["test"]
      }

      context = %{platform: "twitter"}

      result = EpistemicConfidence.split_confidence(features, context)

      # Total should be geometric mean of content and model confidence
      expected_total = :math.sqrt(result.content_confidence * result.model_confidence)
      assert_in_delta(result.total_confidence, expected_total, 0.001)
    end

    test "performance stays within budget" do
      features = %{
        content: "Performance test content with some reasonable length to test processing speed",
        length: 150,
        hashtags: ["performance", "test", "speed"],
        has_call_to_action: true,
        numbers_count: 3,
        link_count: 2
      }

      context = %{platform: "linkedin"}

      result = EpistemicConfidence.split_confidence(features, context)

      assert result.processing_time_ms < @performance_budget_ms
    end

    test "generates appropriate recommendations" do
      features = %{
        # Low quality content
        content: "Buy now!",
        length: 8,
        hashtags: [],
        # Has CTA but nothing else
        has_call_to_action: true,
        numbers_count: 0,
        link_count: 0
      }

      context = %{platform: "twitter"}

      result = EpistemicConfidence.split_confidence(features, context)

      assert is_list(result.recommendations)
      assert length(result.recommendations) > 0
      # Should recommend improvements for low quality content
      assert Enum.any?(result.recommendations, fn rec ->
               String.contains?(rec, "evidence") or
                 String.contains?(rec, "structure") or
                 String.contains?(rec, "call-to-action")
             end)
    end

    test "confidence factors provide detailed breakdown" do
      features = %{
        content: "Quality content with structure and evidence",
        length: 200,
        hashtags: ["quality"],
        has_paragraphs: true,
        numbers_count: 2,
        link_count: 1,
        has_call_to_action: true
      }

      context = %{platform: "linkedin"}

      result = EpistemicConfidence.split_confidence(features, context)

      assert Map.has_key?(result.confidence_factors, :content)
      assert Map.has_key?(result.confidence_factors, :model)

      assert is_float(result.confidence_factors.content.structure)
      assert is_float(result.confidence_factors.content.evidence)
      assert is_float(result.confidence_factors.content.actionability)
      assert is_float(result.confidence_factors.content.engagement_potential)

      assert is_float(result.confidence_factors.model.domain_familiarity)
      assert is_float(result.confidence_factors.model.input_quality)
      assert is_float(result.confidence_factors.model.edge_case_risk)
    end
  end

  describe "batch_split_confidence/3" do
    test "processes multiple items in parallel" do
      features_list =
        Enum.map(1..10, fn i ->
          %{
            content: "Batch test content #{i}",
            length: 50 * i,
            hashtags: ["batch#{i}"]
          }
        end)

      context = %{platform: "twitter"}

      results = EpistemicConfidence.batch_split_confidence(features_list, context)

      assert length(results) == 10

      assert Enum.all?(results, fn r ->
               is_float(r.content_confidence) and
                 is_float(r.model_confidence) and
                 is_float(r.total_confidence)
             end)
    end

    test "batch processing maintains performance" do
      features_list =
        Enum.map(1..20, fn i ->
          %{
            content: "Performance batch test #{i} with reasonable content",
            length: 100,
            hashtags: ["perf", "test#{i}"]
          }
        end)

      context = %{platform: "linkedin"}

      start_time = System.monotonic_time(:millisecond)
      results = EpistemicConfidence.batch_split_confidence(features_list, context)
      total_time = System.monotonic_time(:millisecond) - start_time

      assert length(results) == 20
      # Should process 20 items in under 500ms with parallelization
      assert total_time < 500
    end
  end

  describe "epistemic honesty" do
    test "provides clear warnings for low model confidence" do
      features = %{
        content: "🔥🔥🔥 AMAZING DEAL 🔥🔥🔥 $$$$$$$$$$$$$$$$$$$$",
        length: 45,
        hashtags: [],
        # Unknown platform
        platform: "cryptochain"
      }

      context = %{platform: "cryptochain"}

      result = EpistemicConfidence.split_confidence(features, context)

      assert length(result.epistemic_warnings) > 0
      warnings_text = Enum.join(result.epistemic_warnings, " ")

      # Should warn about various issues
      assert String.contains?(warnings_text, "Platform") or
               String.contains?(warnings_text, "Model confidence") or
               String.contains?(warnings_text, "Unusual")
    end

    test "no warnings for high-quality familiar content" do
      features = %{
        content:
          "Here are 5 proven marketing strategies to boost ROI: Focus on customer retention, optimize conversion funnels, test everything, track metrics, and create quality content. #marketing #growth",
        length: 180,
        hashtags: ["marketing", "growth"],
        has_call_to_action: true,
        numbers_count: 5,
        link_count: 0,
        has_paragraphs: true,
        avg_sentence_length: 15,
        contains_specific_claims: true,
        strong_opening: true,
        platform: "linkedin"
      }

      context = %{platform: "linkedin", target_audience: "professional"}

      result = EpistemicConfidence.split_confidence(features, context)

      # Should have no or minimal warnings for high-quality familiar content
      assert length(result.epistemic_warnings) == 0
    end

    test "appropriate recommendations when content good but model uncertain" do
      features = %{
        # Non-English reduces model confidence
        content:
          "Обсуждение топологических кубитов и квантовой коррекции ошибок с использованием поверхностных кодов.",
        length: 120,
        # Non-English hashtags
        hashtags: ["квантовый", "вычисления", "физика"],
        has_paragraphs: true,
        numbers_count: 0,
        link_count: 0,
        contains_specific_claims: true,
        # Clearly unknown platform
        platform: "academic_journal_xyz"
      }

      context = %{platform: "academic_journal_xyz"}

      result = EpistemicConfidence.split_confidence(features, context)

      # Content should be decent but model should be uncertain due to unfamiliar domain/language
      # Some quality indicators present
      assert result.content_confidence > 0.4
      # Should be low due to unknown platform and non-English
      assert result.model_confidence < 0.6

      # Should recommend monitoring due to uncertainty OR get general improvement recommendations
      # Should have some recommendations
      assert length(result.recommendations) > 0
      # At least one recommendation should be relevant
      assert Enum.any?(result.recommendations, fn rec ->
               String.contains?(rec, "monitor") or
                 String.contains?(rec, "uncertain") or
                 String.contains?(rec, "data") or
                 String.contains?(rec, "evidence")
             end)
    end
  end
end
