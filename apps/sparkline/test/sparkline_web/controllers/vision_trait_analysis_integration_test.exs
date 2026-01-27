defmodule SparklineWeb.VisionTraitAnalysisIntegrationTest do
  use SparklineWeb.ConnCase, async: false
  import Mox

  alias Sparkline.Analysis.CoreEngine
  alias Sparkline.Vision.AnalysisResult
  alias Sparkline.Analysis.Input

  setup :verify_on_exit!

  describe "vision analysis with trait analysis" do
    test "trait analysis doesn't crash when processing vision-only content" do
      # Simulate a vision analysis result (structured properly)
      vision_result = %AnalysisResult{
        image_url: "https://example.com/sunset.jpg",
        perception: %{
          scene_description: "A beautiful sunset over mountains",
          detected_objects: ["mountain", "sunset", "sky"],
          colors: ["orange", "purple", "blue"],
          composition: "landscape orientation with rule of thirds",
          extracted_text: "Beautiful Vista",
          text_regions: []
        },
        confidence: 0.95,
        processing_time_ms: 1234,
        base_epistemic_confidence: 0.9,
        epistemic_context: %{},
        vision_input: nil,
        ocr_results: nil,
        vision_llm_results: nil,
        hallucination_guard: nil,
        truth_laundering: nil,
        algorithmic_analysis: nil,
        cost: nil,
        warnings: [],
        recommendations: [],
        timestamp: DateTime.utc_now(),
        request_id: "test-request-123"
      }

      # Create input that would trigger the issue
      input = %Input{
        # This could be nil with image-only input
        content: nil,
        image_url: "https://example.com/sunset.jpg",
        image_base64: nil,
        input_type: :image,
        platform: "instagram",
        # noon
        timing: 12,
        input_metadata: %{
          "vision_traits" => %{
            "visual_appeal" => 0.9,
            "composition_quality" => 0.85
          }
        },
        has_image: true,
        request_id: "test-123"
      }

      # Extract features from vision result (might return minimal features)
      features = %{
        hashtags: [],
        mentions: [],
        # From extracted_text
        word_count: 2,
        # Empty or nil content
        content: ""
      }

      # This should NOT crash with ArgumentError
      weak_signals = Sparkline.Analysis.WeakSignalDetector.detect(nil, features)
      assert is_list(weak_signals)

      # Build trait profile - should handle nil/empty inputs
      trait_profile = Sparkline.Analysis.TraitProfileBuilder.build(features, weak_signals)
      assert is_map(trait_profile)

      # Run trait analysis - should complete without crash
      result = CoreEngine.run_trait_analysis(features, weak_signals, input.input_metadata)

      assert is_map(result)
      assert result.status in [:complete, :failed]

      if result.status == :complete do
        assert is_map(result.trait_profile)
        assert is_map(result.virality_scores) or is_nil(result.virality_scores)
        assert is_list(result.insights)
      end
    end

    test "full vision + trait analysis pipeline doesn't crash", %{conn: conn} do
      # Mock image ingestor
      expect(Sparkline.Image.IngestorMock, :ingest, fn _url, _opts ->
        # Return just the binary data, not a map
        # PNG header
        {:ok, <<137, 80, 78, 71, 13, 10, 26, 10>>}
      end)

      # Mock vision analyzer to return a result
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _url, _opts ->
        {:ok,
         %AnalysisResult{
           image_url: "https://example.com/cat.jpg",
           perception: %{
             scene_description: "A cat sitting on a keyboard",
             detected_objects: ["cat", "keyboard", "computer"],
             colors: ["gray", "black", "white"],
             extracted_text: "",
             text_regions: []
           },
           confidence: 0.92,
           processing_time_ms: 850,
           base_epistemic_confidence: 0.85,
           epistemic_context: %{},
           vision_input: nil,
           ocr_results: nil,
           vision_llm_results: nil,
           hallucination_guard: nil,
           truth_laundering: nil,
           algorithmic_analysis: nil,
           cost: nil,
           warnings: [],
           recommendations: [],
           timestamp: DateTime.utc_now(),
           request_id: "test-request-456"
         }}
      end)

      # Make request with image URL only (no text content)
      params = %{
        "input_type" => "image",
        "image_url" => "https://example.com/cat.jpg",
        "mode" => "CORE"
      }

      # This should complete successfully without trait analysis crash
      conn = post(conn, "/api/sparkline/v1/analyze", params)

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Verify trait analysis was attempted (even if it failed gracefully)
      assert Map.has_key?(response, "trait_analysis") or
               Map.has_key?(response, "virality_analysis") or
               Map.has_key?(response, "analysis")
    end
  end

  describe "mixed content handling" do
    test "handles image with text caption correctly" do
      input = %Input{
        content: "Check out this amazing sunset! #photography #nature",
        image_url: "https://example.com/sunset2.jpg",
        image_base64: nil,
        # The correct enum value for mixed content
        input_type: :combined,
        platform: "instagram",
        # evening
        timing: 18,
        input_metadata: %{
          "vision_traits" => %{
            "visual_appeal" => 0.95,
            "composition_quality" => 0.88
          }
        },
        has_image: true,
        request_id: "test-789"
      }

      features = %{
        hashtags: ["#photography", "#nature"],
        mentions: [],
        word_count: 6,
        content: input.content
      }

      # Should handle mixed content properly
      weak_signals = Sparkline.Analysis.WeakSignalDetector.detect(input.content, features)
      assert length(weak_signals) > 0

      # Build comprehensive trait profile
      trait_profile = Sparkline.Analysis.TraitProfileBuilder.build(features, weak_signals)
      # Hashtags should increase openness
      assert trait_profile.openness > 0.5

      # Run trait analysis with vision metadata
      result = CoreEngine.run_trait_analysis(features, weak_signals, input.input_metadata)

      assert result.status == :complete
      assert is_map(result.trait_profile)
      assert Map.has_key?(result.trait_profile, :openness)
    end
  end
end
