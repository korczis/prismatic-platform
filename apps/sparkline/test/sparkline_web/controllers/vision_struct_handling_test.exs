defmodule SparklineWeb.SparklineAnalyzeController.VisionStructHandlingTest do
  @moduledoc """
  Integration test to verify that the SparklineAnalyzeController properly handles
  Vision.AnalysisResult structs without crashing.

  This test specifically addresses the bug where the controller was trying to
  access struct fields using map Access syntax, which caused an UndefinedFunctionError.
  """
  use SparklineWeb.ConnCase, async: true

  import Mox

  alias Sparkline.Vision.AnalysisResult

  setup :verify_on_exit!

  describe "analyze endpoint with Vision.AnalysisResult struct" do
    test "handles real Vision.AnalysisResult struct without crashing", %{conn: conn} do
      # Mock the image ingestor to return success
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url_or_data, _opts ->
        {:ok, "fake_image_bytes"}
      end)

      # Mock the vision analyzer to return a real AnalysisResult struct
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        # Create a real Vision.AnalysisResult struct like Anthropic would return
        analysis_result = %AnalysisResult{
          confidence: %{
            base: 0.75,
            final: 0.85,
            adjustments: [
              %{type: "vision_clarity", value: 0.05},
              %{type: "content_quality", value: 0.05}
            ],
            provenance: "anthropic_vision",
            transparency_report: "High confidence based on clear visual elements"
          },
          perception: %{
            text_regions: [
              %{text: "Hello World", confidence: 0.95, bbox: [10, 10, 100, 50]}
            ],
            scene_description: "A motivational poster with text",
            ocr_confidence: 0.92,
            vision_confidence: 0.88,
            visual_elements: %{
              "colors" => ["blue", "white", "red"],
              "objects" => ["text", "background", "border"]
            },
            extracted_content: %{
              "main_text" => "Hello World",
              "theme" => "motivational"
            }
          },
          hallucination_guard: %{
            detected: false,
            confidence: 0.90,
            signals: []
          },
          truth_laundering: %{
            detected: false,
            confidence: 0.88,
            patterns: []
          },
          cost: %{
            total: Decimal.new("0.15"),
            breakdown: %{
              vision: Decimal.new("0.10"),
              ocr: Decimal.new("0.05")
            }
          },
          warnings: [],
          recommendations: %{
            content: ["Add more visual contrast"],
            timing: ["Post during peak hours"]
          },
          timestamp: DateTime.utc_now(),
          request_id: "test-request-123",
          processing_time_ms: 1500
        }

        {:ok, analysis_result}
      end)

      # Set up the mock analysis result for the controller
      mock_analysis_result = %{
        score: 75.5,
        confidence: 0.85,
        uncertainty: 0.15,
        decision: "recommended",
        epistemic_status: "high_confidence",
        processing_time_ms: 100,
        had_vision: true,
        analysis_traits: %{},
        counterfactuals: [],
        explanations: %{
          why: %{},
          decision_factors: [],
          confidence_factors: []
        }
      }

      Application.put_env(:sparkline, :test_mock_analysis, mock_analysis_result)

      on_exit(fn ->
        Application.delete_env(:sparkline, :test_mock_analysis)
      end)

      # Make the request with an image URL
      params = %{
        "image_url" => "https://example.com/test-image.jpg",
        "platform" => "instagram"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", params)
        |> json_response(200)

      # Verify the response structure
      assert response["meta"]["engine_version"]
      assert response["meta"]["vision"]["status"] == "success"
      assert response["meta"]["vision"]["provider"] == "openai"
      assert response["meta"]["vision"]["confidence"] == 0.85
      assert response["meta"]["vision"]["duration_ms"]
      assert response["meta"]["vision_analyzed"] == true
      assert response["analysis"]["score"]
      assert response["analysis"]["decision"]
    end

    test "handles Vision.AnalysisResult with nil confidence field", %{conn: conn} do
      # Mock the image ingestor
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url_or_data, _opts ->
        {:ok, "fake_image_bytes"}
      end)

      # Mock vision analyzer to return struct with nil confidence
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        analysis_result = %AnalysisResult{
          # This should not crash
          confidence: nil,
          perception: nil,
          timestamp: DateTime.utc_now(),
          request_id: "test-nil-confidence"
        }

        {:ok, analysis_result}
      end)

      # Set up mock analysis result
      mock_analysis_result = %{
        score: 50.0,
        confidence: 0.5,
        uncertainty: 0.5,
        decision: "neutral",
        epistemic_status: "uncertain",
        processing_time_ms: 50,
        analysis_traits: %{},
        counterfactuals: [],
        explanations: %{
          why: %{},
          decision_factors: [],
          confidence_factors: []
        }
      }

      Application.put_env(:sparkline, :test_mock_analysis, mock_analysis_result)

      on_exit(fn ->
        Application.delete_env(:sparkline, :test_mock_analysis)
      end)

      params = %{
        "image_url" => "https://example.com/test-image2.jpg",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", params)
        |> json_response(200)

      # Should handle nil confidence gracefully
      assert response["meta"]["vision"]["status"] == "success"
      assert response["meta"]["vision"]["confidence"] == nil
    end

    test "backwards compatibility: handles plain map vision results", %{conn: conn} do
      # Test that the fix still works with plain maps (backwards compatibility)

      # Mock the image ingestor
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url_or_data, _opts ->
        {:ok, "fake_image_bytes"}
      end)

      # Mock to return a plain map instead of struct (old behavior)
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        # Return a plain map that looks like the struct
        plain_map_result = %{
          confidence: %{
            final: 0.72
          },
          perception: %{
            scene_description: "A landscape photo"
          }
        }

        {:ok, plain_map_result}
      end)

      # Set up mock analysis result
      mock_analysis_result = %{
        score: 65.0,
        confidence: 0.72,
        uncertainty: 0.28,
        decision: "recommended",
        epistemic_status: "moderate_confidence",
        processing_time_ms: 75,
        analysis_traits: %{},
        counterfactuals: [],
        explanations: %{
          why: %{},
          decision_factors: [],
          confidence_factors: []
        }
      }

      Application.put_env(:sparkline, :test_mock_analysis, mock_analysis_result)

      on_exit(fn ->
        Application.delete_env(:sparkline, :test_mock_analysis)
      end)

      params = %{
        "image_url" => "https://example.com/landscape.jpg",
        "platform" => "linkedin"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", params)
        |> json_response(200)

      # Should handle plain maps correctly
      assert response["meta"]["vision"]["status"] == "success"
      assert response["meta"]["vision"]["confidence"] == 0.72
    end
  end
end
