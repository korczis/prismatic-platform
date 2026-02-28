defmodule Sparkline.Analysis.VisionMetadataFixTest do
  use ExUnit.Case, async: false

  alias Sparkline.Analysis.ResponseFormatter
  alias Sparkline.Analysis.Input

  describe "vision metadata response formatting" do
    test "text-only input shows correct metadata" do
      input = %Input{
        content: "Just some text content",
        input_type: :text,
        platform: "x",
        input_metadata: %{
          "platform" => "x"
        },
        request_id: "test-123"
      }

      result = %{
        confidence_score: 0.75,
        epistemic: %{confidence: 0.8},
        distribution_simulation: %{viral_probability: 0.3},
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          virality_scores: %{viral_potential: 0.65},
          trait_profile: %{}
        }
      }

      response = ResponseFormatter.format_response(result, input, false)

      # Verify text-only metadata
      assert response.meta.input_type == "text"
      assert response.meta.vision_analyzed == false
      assert response.meta.vision.status == "skipped"
      assert response.meta.vision.provider == nil
    end

    test "combined input with successful vision shows correct metadata" do
      input = %Input{
        content: "Text with image",
        image_url: "https://example.com/image.jpg",
        input_type: :combined,
        platform: "x",
        input_metadata: %{
          "platform" => "x",
          "image_url" => "https://example.com/image.jpg",
          "vision_status" => "success",
          "vision_analyzed" => true,
          "vision_duration_ms" => 1400,
          "vision_results" => %{
            confidence: 0.85,
            perception: %{confidence: 0.9},
            epistemic_assessment: %{confidence: 0.8}
          }
        },
        has_image: true,
        request_id: "test-456"
      }

      result = %{
        confidence_score: 0.85,
        epistemic: %{confidence: 0.9},
        distribution_simulation: %{viral_probability: 0.5},
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          virality_scores: %{viral_potential: 0.75},
          trait_profile: %{}
        },
        vision_analysis: %{
          confidence: 0.85,
          status: "success"
        },
        has_vision: true
      }

      response = ResponseFormatter.format_response(result, input, false)

      # Verify combined input with vision metadata
      assert response.meta.input_type == "combined"
      assert response.meta.vision_analyzed == true
      assert response.meta.vision.status == "success"
      assert response.meta.vision.provider == "anthropic"
      assert response.meta.vision.duration_ms == 1400
      assert response.meta.vision.confidence == 0.85
    end

    test "image input with failed vision shows correct metadata" do
      input = %Input{
        content: nil,
        image_url: "https://example.com/image.jpg",
        input_type: :image,
        platform: "instagram",
        input_metadata: %{
          "platform" => "instagram",
          "image_url" => "https://example.com/image.jpg",
          "vision_status" => "failed",
          "vision_analyzed" => false,
          "vision_error" => "Vision provider unavailable"
        },
        has_image: true,
        request_id: "test-789"
      }

      result = %{
        confidence_score: 0.3,
        epistemic: %{confidence: 0.3},
        distribution_simulation: %{viral_probability: 0.1},
        counterfactuals: %{scenarios: []},
        vision_analysis: %{
          status: :failed,
          reason: "Vision provider unavailable"
        }
      }

      response = ResponseFormatter.format_response(result, input, false)

      # Verify image input with failed vision metadata
      assert response.meta.input_type == "image_degraded"
      assert response.meta.vision_analyzed == false
      assert response.meta.vision.status == "failed"
      assert response.meta.vision.provider == nil
      assert response.meta.vision.confidence == nil
    end

    test "combined input without vision processing shows text_with_rejected_image" do
      input = %Input{
        content: "Text content",
        image_url: "https://example.com/image.jpg",
        input_type: :combined,
        platform: "x",
        input_metadata: %{
          "platform" => "x",
          "image_url" => "https://example.com/image.jpg",
          "vision_status" => "skipped",
          "vision_analyzed" => false
        },
        has_image: true,
        request_id: "test-000"
      }

      result = %{
        confidence_score: 0.6,
        epistemic: %{confidence: 0.6},
        distribution_simulation: %{viral_probability: 0.3},
        counterfactuals: %{scenarios: []}
      }

      response = ResponseFormatter.format_response(result, input, false)

      # Verify combined input without vision processing
      assert response.meta.input_type == "text_with_rejected_image"
      assert response.meta.vision_analyzed == false
      assert response.meta.vision.status == "skipped"
      assert response.meta.vision.provider == nil
    end
  end
end
