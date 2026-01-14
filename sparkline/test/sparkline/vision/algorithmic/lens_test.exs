defmodule Sparkline.Vision.Algorithmic.LensTest do
  use ExUnit.Case, async: true

  alias Sparkline.Vision.Algorithmic.Lens
  alias Sparkline.Vision.PerceptionResult

  describe "analyze_amplification/2" do
    setup do
      # Create a sample perception result with various elements
      perception_result = %PerceptionResult{
        text_regions: [
          %{
            text: "BREAKING NEWS",
            confidence: 0.95,
            bbox: %{x: 10, y: 10, width: 200, height: 50}
          },
          %{
            text: "Click here to learn more",
            confidence: 0.90,
            bbox: %{x: 100, y: 200, width: 150, height: 30}
          }
        ],
        scene_description:
          "A bright colorful infographic showing a person smiling at the camera with charts and data visualization in the background",
        ocr_confidence: 0.92,
        vision_confidence: 0.95,
        cost_breakdown: %{ocr: 0.0, vision: 0.05, total: 0.05, currency: "USD"},
        provider_metadata: %{
          ocr: %{provider: :tesseract},
          vision: %{provider: :openai, model: "gpt-4-vision"}
        }
      }

      {:ok, perception_result: perception_result}
    end

    test "returns educational analysis with disclaimer", %{perception_result: perception_result} do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      assert is_binary(result.disclaimer)
      assert String.contains?(result.disclaimer, "EDUCATIONAL")
      assert String.contains?(result.disclaimer, "NOT OPTIMIZATION ADVICE")
    end

    test "detects human faces signal", %{perception_result: perception_result} do
      perception_with_faces = %{
        perception_result
        | scene_description: "A group of people looking directly at the camera with eye contact"
      }

      assert {:ok, result} = Lens.analyze_amplification(perception_with_faces)

      assert Map.has_key?(result.detected_signals, :human_faces)
      assert result.detected_signals.human_faces.detected == true
      assert result.detected_signals.human_faces.count > 0
    end

    test "detects emotional content", %{perception_result: perception_result} do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      # Scene description includes "smiling"
      assert Map.has_key?(result.detected_signals, :emotional_expression)
      assert result.detected_signals.emotional_expression.detected == true
      assert :happy in result.detected_signals.emotional_expression.emotions
    end

    test "detects bright colors", %{perception_result: perception_result} do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      # Scene description includes "bright colorful"
      assert Map.has_key?(result.detected_signals, :bright_colors)
      assert result.detected_signals.bright_colors.detected == true
    end

    test "detects text overlay", %{perception_result: perception_result} do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      # Has text regions from OCR
      assert Map.has_key?(result.detected_signals, :text_overlay)
      assert result.detected_signals.text_overlay.detected == true
    end

    test "detects data visualization", %{perception_result: perception_result} do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      # Scene description includes "charts and data visualization"
      assert Map.has_key?(result.detected_signals, :data_visualization)
      assert result.detected_signals.data_visualization.detected == true
    end

    test "calculates amplification potential", %{perception_result: perception_result} do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      assert is_float(result.amplification_potential)
      assert result.amplification_potential >= 0.0
      assert result.amplification_potential <= 1.0
    end

    test "provides educational insights", %{perception_result: perception_result} do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      assert is_list(result.educational_insights)
      assert length(result.educational_insights) > 0

      # Should have insights about detected features
      insights_text = Enum.join(result.educational_insights, " ")

      assert String.contains?(insights_text, "Human faces") or
               String.contains?(insights_text, "Text overlay") or
               String.contains?(insights_text, "Professional quality")
    end

    test "includes ethical warnings", %{perception_result: perception_result} do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      assert is_list(result.warnings)
      assert length(result.warnings) > 0

      # Should always include the general warning
      warnings_text = Enum.join(result.warnings, " ")
      assert String.contains?(warnings_text, "manipulate algorithms")
    end

    test "provides platform-specific analysis", %{perception_result: perception_result} do
      # Test Instagram
      assert {:ok, instagram_result} =
               Lens.analyze_amplification(perception_result, platform: :instagram)

      assert instagram_result.metadata.platform == :instagram

      # Test Twitter
      assert {:ok, twitter_result} =
               Lens.analyze_amplification(perception_result, platform: :twitter)

      assert twitter_result.metadata.platform == :twitter

      # Platform should affect weights
      instagram_face_weight =
        get_in(instagram_result.detected_signals, [:human_faces, :weight]) || 0

      twitter_face_weight = get_in(twitter_result.detected_signals, [:human_faces, :weight]) || 0

      # Instagram generally favors faces more than Twitter
      if Map.has_key?(instagram_result.detected_signals, :human_faces) do
        assert instagram_face_weight != twitter_face_weight
      end
    end

    test "generates separate recommendations for creators and consumers", %{
      perception_result: perception_result
    } do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      assert is_map(result.recommendations)
      assert Map.has_key?(result.recommendations, :for_creators)
      assert Map.has_key?(result.recommendations, :for_consumers)

      assert is_list(result.recommendations.for_creators)
      assert is_list(result.recommendations.for_consumers)

      # Creator recommendations should focus on authenticity
      creator_recs_text = Enum.join(result.recommendations.for_creators, " ")

      assert String.contains?(creator_recs_text, "genuine") or
               String.contains?(creator_recs_text, "authentic") or
               String.contains?(creator_recs_text, "value")

      # Consumer recommendations should focus on verification
      consumer_recs_text = Enum.join(result.recommendations.for_consumers, " ")

      assert String.contains?(consumer_recs_text, "verify") or
               String.contains?(consumer_recs_text, "accuracy") or
               String.contains?(consumer_recs_text, "engagement")
    end

    test "verbose mode includes detailed explanations", %{perception_result: perception_result} do
      assert {:ok, verbose_result} = Lens.analyze_amplification(perception_result, verbose: true)
      assert {:ok, normal_result} = Lens.analyze_amplification(perception_result, verbose: false)

      # Verbose should have more insights
      assert length(verbose_result.educational_insights) >=
               length(normal_result.educational_insights)
    end

    test "skips warnings when requested", %{perception_result: perception_result} do
      assert {:ok, with_warnings} =
               Lens.analyze_amplification(perception_result, include_warnings: true)

      assert {:ok, without_warnings} =
               Lens.analyze_amplification(perception_result, include_warnings: false)

      assert length(with_warnings.warnings) > 0
      assert length(without_warnings.warnings) == 0
    end

    test "handles perception results without text" do
      perception_without_text = %PerceptionResult{
        text_regions: [],
        scene_description: "A landscape photo with mountains and a sunset",
        ocr_confidence: 0.0,
        vision_confidence: 0.90,
        cost_breakdown: %{ocr: 0.0, vision: 0.05, total: 0.05, currency: "USD"},
        provider_metadata: %{vision: %{provider: :openai}}
      }

      assert {:ok, result} = Lens.analyze_amplification(perception_without_text)

      # Should not detect text overlay
      refute Map.has_key?(result.detected_signals, :text_overlay)
    end

    test "identifies meme format" do
      meme_perception = %PerceptionResult{
        text_regions: [
          %{text: "WHEN YOU REALIZE", confidence: 0.95, bbox: %{x: 10, y: 10}},
          %{text: "IT'S MONDAY TOMORROW", confidence: 0.95, bbox: %{x: 10, y: 400}}
        ],
        scene_description: "A reaction meme with text at top and bottom",
        ocr_confidence: 0.95,
        vision_confidence: 0.90,
        cost_breakdown: %{total: 0.05},
        provider_metadata: %{}
      }

      assert {:ok, result} = Lens.analyze_amplification(meme_perception)

      assert Map.has_key?(result.detected_signals, :meme_format)
      assert result.detected_signals.meme_format.detected == true
    end

    test "categorizes signals correctly", %{perception_result: perception_result} do
      assert {:ok, result} = Lens.analyze_amplification(perception_result)

      assert is_map(result.category_scores)

      # Check for expected categories
      categories = Map.keys(result.category_scores)

      assert Enum.any?(
               categories,
               &(&1 in [
                   :engagement_triggers,
                   :authority_signals,
                   :viral_patterns,
                   :accessibility_features
                 ])
             )

      # Each category should have required fields
      Enum.each(result.category_scores, fn {_category, data} ->
        assert Map.has_key?(data, :score)
        assert Map.has_key?(data, :normalized_score)
        assert Map.has_key?(data, :name)
        assert Map.has_key?(data, :educational_value)
      end)
    end

    test "generates human-readable report", %{perception_result: perception_result} do
      assert {:ok, analysis} = Lens.analyze_amplification(perception_result)

      report = Lens.generate_report(analysis)

      assert is_binary(report)
      assert String.contains?(report, "ALGORITHMIC AMPLIFICATION ANALYSIS")
      assert String.contains?(report, "EDUCATIONAL")
      assert String.contains?(report, "DETECTED SIGNALS")
      assert String.contains?(report, "AMPLIFICATION POTENTIAL")
      assert String.contains?(report, "EDUCATIONAL RECOMMENDATIONS")
    end

    test "handles nil scene_description without crashing" do
      # This is specifically for the production crash where scene_description was nil
      perception_with_nil = %PerceptionResult{
        text_regions: [],
        # This was causing String.downcase to crash
        scene_description: nil,
        ocr_confidence: 0.0,
        vision_confidence: 0.0,
        cost_breakdown: %{ocr: 0.0, vision: 0.0, total: 0.0, currency: "USD"},
        provider_metadata: %{
          ocr: %{provider: :mock},
          vision: %{provider: :mock}
        }
      }

      # Should not crash, should return analysis with low scores
      assert {:ok, result} = Lens.analyze_amplification(perception_with_nil)

      # Should have basic structure even with nil scene
      assert is_map(result.detected_signals)

      # If human_faces signal exists, it should be false
      if Map.has_key?(result.detected_signals, :human_faces) do
        assert result.detected_signals.human_faces.detected == false
        assert result.detected_signals.human_faces.count == 0
      end

      # Low potential for empty content
      assert result.amplification_potential < 0.3
    end

    test "handles non-binary scene_description without crashing" do
      # Additional edge case: non-string values
      perception_with_invalid = %PerceptionResult{
        text_regions: [],
        # Non-binary value
        scene_description: 123,
        ocr_confidence: 0.0,
        vision_confidence: 0.0,
        cost_breakdown: %{ocr: 0.0, vision: 0.0, total: 0.0, currency: "USD"},
        provider_metadata: %{
          ocr: %{provider: :mock},
          vision: %{provider: :mock}
        }
      }

      # Should not crash, should handle gracefully
      assert {:ok, result} = Lens.analyze_amplification(perception_with_invalid)

      # Should have basic structure even with invalid scene
      assert is_map(result.detected_signals)

      # If human_faces signal exists, it should be false
      if Map.has_key?(result.detected_signals, :human_faces) do
        assert result.detected_signals.human_faces.detected == false
      end
    end

    test "handles high amplification potential with appropriate warnings" do
      high_amp_perception = %PerceptionResult{
        text_regions: [
          %{text: "SHOCKING TRUTH REVEALED", confidence: 0.95},
          %{text: "You won't believe what happens next", confidence: 0.95}
        ],
        scene_description:
          "Multiple people with emotional expressions, bright colors, professional quality infographic with charts",
        ocr_confidence: 0.95,
        vision_confidence: 0.98,
        cost_breakdown: %{total: 0.05},
        provider_metadata: %{vision: %{provider: :openai, confidence: 0.98}}
      }

      assert {:ok, result} = Lens.analyze_amplification(high_amp_perception)

      # Should have high amplification potential
      assert result.amplification_potential > 0.6

      # Should include warnings (content may vary based on implementation)
      assert is_list(result.warnings)
      assert length(result.warnings) > 0
    end
  end

  describe "generate_report/1" do
    test "formats analysis into readable report" do
      analysis = %{
        disclaimer: "Test disclaimer",
        detected_signals: %{
          human_faces: %{detected: true, count: 2, score: 0.8},
          text_overlay: %{detected: true, readability: :good, score: 0.7}
        },
        category_scores: %{
          engagement_triggers: %{
            name: "Engagement Triggers",
            normalized_score: 0.75,
            educational_value: "Understanding attention"
          }
        },
        amplification_potential: 0.65,
        educational_insights: [
          "Human faces detected (2), which naturally increase engagement",
          "Text overlay present, making content more shareable"
        ],
        recommendations: %{
          for_creators: ["Focus on genuine value"],
          for_consumers: ["Verify claims independently"]
        },
        warnings: ["Using this analysis to manipulate algorithms violates platform terms"],
        metadata: %{platform: :general}
      }

      report = Lens.generate_report(analysis)

      assert is_binary(report)
      assert String.contains?(report, "Test disclaimer")
      assert String.contains?(report, "Human faces")
      assert String.contains?(report, "0.65")
      assert String.contains?(report, "genuine value")
      assert String.contains?(report, "Verify claims")
    end
  end
end
