defmodule Sparkline.Analysis.ContentModeClassifierTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.ContentModeClassifier

  describe "classify/1" do
    test "classifies pure text content as text_first" do
      analysis = %{
        has_image: false,
        input_type: "text",
        input_content: "This is a long text post about important topics",
        input_metadata: %{}
      }

      assert {:ok, :text_first} = ContentModeClassifier.classify(analysis)
    end

    test "classifies pure image with minimal caption as image_first" do
      analysis = %{
        has_image: true,
        input_type: "image",
        input_content: "Cool pic!",
        input_metadata: %{
          "vision_caption" => "A sunset",
          "platform" => "instagram"
        }
      }

      assert {:ok, :image_first} = ContentModeClassifier.classify(analysis)
    end

    test "classifies Instagram posts as image_first" do
      analysis = %{
        has_image: true,
        input_type: "combined",
        input_content: "Check out this amazing sunset! #photography #nature",
        input_metadata: %{
          "platform" => "instagram"
        }
      }

      assert {:ok, :image_first} = ContentModeClassifier.classify(analysis)
    end

    test "classifies LinkedIn posts with images as text_first" do
      analysis = %{
        has_image: true,
        input_type: "combined",
        input_content: String.duplicate("Professional insights about market trends. ", 20),
        input_metadata: %{
          "platform" => "linkedin"
        }
      }

      assert {:ok, :text_first} = ContentModeClassifier.classify(analysis)
    end

    test "classifies Twitter/X posts with images and short text as image_first" do
      analysis = %{
        has_image: true,
        input_type: "combined",
        input_content: "This is wild! 🔥",
        input_metadata: %{
          "platform" => "x"
        }
      }

      assert {:ok, :image_first} = ContentModeClassifier.classify(analysis)
    end

    test "classifies long-form content with image as text_first" do
      analysis = %{
        has_image: true,
        input_type: "combined",
        input_content:
          String.duplicate("This is a comprehensive analysis of the current situation. ", 30),
        input_metadata: %{}
      }

      assert {:ok, :text_first} = ContentModeClassifier.classify(analysis)
    end

    test "classifies ambiguous content as hybrid" do
      analysis = %{
        has_image: true,
        input_type: "combined",
        input_content:
          "Here's an interesting perspective on recent events. What do you think about this approach?",
        input_metadata: %{
          "platform" => "facebook"
        }
      }

      assert {:ok, :hybrid} = ContentModeClassifier.classify(analysis)
    end
  end

  describe "get_scoring_strategy/2" do
    test "provides generous scoring for image_first content when vision fails" do
      strategy = ContentModeClassifier.get_scoring_strategy(:image_first, :failed)

      assert strategy.base_confidence_boost == 0.15
      assert strategy.weak_caption_tolerance == true
      assert strategy.apply_visual_heuristics == true
      assert strategy.min_confidence_floor == 0.45
      assert strategy.reason =~ "Image-dominant"
    end

    test "provides vision-weighted scoring for image_first with successful vision" do
      strategy = ContentModeClassifier.get_scoring_strategy(:image_first, :ok)

      assert strategy.vision_weight == 0.7
      assert strategy.text_weight == 0.3
      assert strategy.weak_caption_tolerance == true
    end

    test "provides text-weighted scoring for text_first content" do
      strategy = ContentModeClassifier.get_scoring_strategy(:text_first, :ok)

      assert strategy.vision_weight == 0.3
      assert strategy.text_weight == 0.7
      assert strategy.weak_caption_tolerance == false
    end

    test "provides balanced scoring for hybrid content with vision" do
      strategy = ContentModeClassifier.get_scoring_strategy(:hybrid, :ok)

      assert strategy.vision_weight == 0.5
      assert strategy.text_weight == 0.5
    end

    test "provides text-heavy scoring for hybrid when vision fails" do
      strategy = ContentModeClassifier.get_scoring_strategy(:hybrid, :failed)

      assert strategy.text_weight == 0.8
      assert strategy.vision_weight == 0.2
      assert strategy.apply_visual_heuristics == true
      assert strategy.min_confidence_floor == 0.4
    end
  end

  describe "apply_image_heuristics/2" do
    test "boosts confidence for image_first content" do
      result = %{
        confidence_score: 0.3,
        top_reasons: ["Existing reason"]
      }

      updated = ContentModeClassifier.apply_image_heuristics(result, :image_first)

      assert updated.confidence_score == 0.5
      assert updated.content_mode == :image_first
      assert length(updated.top_reasons) == 4
      assert updated.scoring_note =~ "Image-first scoring applied"
    end

    test "preserves higher confidence if already above floor" do
      result = %{
        confidence_score: 0.7,
        top_reasons: []
      }

      updated = ContentModeClassifier.apply_image_heuristics(result, :image_first)

      assert updated.confidence_score == 0.7
    end

    test "does not modify non-image_first content" do
      result = %{
        confidence_score: 0.3,
        top_reasons: ["Text analysis"]
      }

      updated = ContentModeClassifier.apply_image_heuristics(result, :text_first)

      assert updated == result
    end
  end
end
