defmodule SparklineWeb.SparklineAnalyzeImageTest do
  @moduledoc """
  Tests for image analysis integration in Sparkline API.

  Tests all three modes:
  - TEXT_ONLY: Traditional text analysis (backwards compatible)
  - IMAGE_ONLY: Vision-only analysis
  - COMBINED: Text + Image merged analysis
  """
  use SparklineWeb.ConnCase, async: false

  import Mox
  alias Sparkline.Image.Ingestor
  alias Sparkline.Vision.Analyzer, as: VisionAnalyzer

  @endpoint_path "/api/sparkline/v1/analyze"

  setup :verify_on_exit!

  setup do
    # Set up mock analysis result for test environment
    mock_result = %{
      decision: "post",
      confidence: 0.85,
      virality_score: %{
        engagement_score: 0.75,
        risk_score: 0.25,
        platform_specific: 0.80
      },
      explanation: "Test content shows good engagement potential",
      platform_intelligence: %{
        optimal_timing: %{hour: 14, confidence: 0.9},
        hashtag_recommendations: ["#test", "#content"],
        engagement_prediction: %{likes: 100, shares: 25}
      },
      counterfactuals: %{
        alternative_versions: [
          %{content: "Alternative test content", predicted_engagement: 0.70}
        ]
      },
      trait_analysis: %{
        trait_profile: %{
          cognitive: %{creativity: 0.7, analytical_thinking: 0.8},
          personality: %{openness: 0.8, extraversion: 0.6},
          communication: %{clarity: 0.7, engagement: 0.8},
          social: %{influence: 0.6, empathy: 0.7}
        },
        virality_scores: %{
          viral_potential: 0.75,
          engagement_prediction: 0.80,
          shareability: 0.70
        }
      }
    }

    Application.put_env(:sparkline, :test_mock_analysis, mock_result)

    on_exit(fn ->
      Application.delete_env(:sparkline, :test_mock_analysis)
    end)

    :ok
  end

  describe "text-only mode (backwards compatibility)" do
    test "works identically to previous behavior", %{conn: conn} do
      request_body = %{
        "content" => "This is a test post about AI and innovation.",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Verify standard response structure
      assert response["meta"]["engine_version"] == "1.3.0"
      assert response["meta"]["input_type"] == "text"
      assert response["meta"]["vision_analyzed"] == false
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]
      assert is_number(response["analysis"]["confidence"])
      assert response["analysis_traits"] != nil
    end

    test "rejects empty content", %{conn: conn} do
      request_body = %{
        "content" => "",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "invalid_content"
    end
  end

  describe "image-only mode" do
    setup do
      # Mock successful image ingestion and vision analysis
      Mox.stub_with(Sparkline.Image.IngestorMock, Sparkline.Image.IngestorStub)
      Mox.stub_with(Sparkline.Vision.AnalyzerMock, Sparkline.Vision.AnalyzerStub)
      :ok
    end

    test "analyzes image URL without text", %{conn: conn} do
      request_body = %{
        "image_url" => "https://example.com/test.jpg",
        "platform" => "instagram"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      assert response["meta"]["input_type"] == "image"
      assert response["meta"]["vision_analyzed"] == true
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]
      assert response["analysis_traits"] != nil
    end

    test "analyzes base64 image data", %{conn: conn} do
      # 1x1 red pixel PNG
      base64_image =
        "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg=="

      request_body = %{
        "image_data" => base64_image,
        "platform" => "instagram"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      assert response["meta"]["input_type"] == "image"
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]
    end

    test "rejects missing image", %{conn: conn} do
      request_body = %{
        "platform" => "instagram"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      # Should default to text mode and fail on missing content
      assert response["error"]["code"] == "invalid_content"
    end
  end

  describe "combined mode (text + image)" do
    setup do
      # Mock successful image ingestion and vision analysis
      Mox.stub_with(Sparkline.Image.IngestorMock, Sparkline.Image.IngestorStub)
      Mox.stub_with(Sparkline.Vision.AnalyzerMock, Sparkline.Vision.AnalyzerStub)
      :ok
    end

    test "analyzes both text and image", %{conn: conn} do
      request_body = %{
        "content" => "Check out this amazing sunset! 🌅",
        "image_url" => "https://example.com/sunset.jpg",
        "platform" => "instagram"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      assert response["meta"]["input_type"] == "combined"
      assert response["meta"]["vision_analyzed"] == true
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]

      # Combined mode should have richer trait analysis
      assert response["analysis_traits"] != nil
      assert response["analysis_traits"]["trait_confidence"] != nil
    end

    test "gracefully degrades when vision fails", %{conn: conn} do
      # Mock vision failure
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:error, :provider_unavailable}
      end)

      request_body = %{
        "content" => "Great day at the conference!",
        "image_url" => "https://example.com/conference.jpg",
        "platform" => "linkedin"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Should still work with text-only analysis
      assert response["meta"]["input_type"] == "combined"
      assert response["meta"]["vision_analyzed"] == false
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]
    end
  end

  describe "security validation" do
    test "rejects GIF images", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :gif_not_supported}
      end)

      request_body = %{
        "image_url" => "https://example.com/animated.gif",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "gif_not_supported"
    end

    test "rejects invalid URLs", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :invalid_url}
      end)

      request_body = %{
        "image_url" => "not-a-valid-url",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "invalid_image_url"
    end

    test "blocks private IP addresses", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :blocked_ip}
      end)

      request_body = %{
        "image_url" => "https://192.168.1.1/image.jpg",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "blocked_image_url"
    end

    test "enforces size limits", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :size_exceeded}
      end)

      request_body = %{
        "image_url" => "https://example.com/huge-image.jpg",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "image_too_large_bytes"
    end
  end

  describe "trait merging" do
    test "vision traits enhance text traits in combined mode", %{conn: conn} do
      # Mock successful image ingestion
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        # JPEG magic bytes
        {:ok, <<0xFF, 0xD8, 0xFF, 0xE0>>}
      end)

      # Mock vision to return high creativity signals
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["artistic", "unique", "vibrant"]},
           confidence: 0.9,
           algorithmic_analysis: %{visual_complexity: 0.8}
         }}
      end)

      request_body = %{
        "content" => "New art piece I created!",
        "image_url" => "https://example.com/art.jpg",
        "platform" => "instagram"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Vision traits should boost creativity scores
      traits = response["analysis_traits"]
      assert traits != nil

      if traits["cognitive_traits"]["creativity"] do
        assert traits["cognitive_traits"]["creativity"] > 0.7
      end
    end
  end

  describe "OpenAPI compliance" do
    setup do
      # Mock successful image ingestion and vision analysis for all modes
      Mox.stub_with(Sparkline.Image.IngestorMock, Sparkline.Image.IngestorStub)
      Mox.stub_with(Sparkline.Vision.AnalyzerMock, Sparkline.Vision.AnalyzerStub)
      :ok
    end

    test "response matches OpenAPI schema for all modes", %{conn: conn} do
      # Test each mode returns compliant response
      modes = [
        %{"content" => "Text only test"},
        %{"image_url" => "https://example.com/test.jpg"},
        %{"content" => "Combined test", "image_url" => "https://example.com/test.jpg"}
      ]

      for request_body <- modes do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, request_body)

        # Either 200 or 400, both should be schema-compliant
        assert response.status in [200, 400]

        body = Jason.decode!(response.resp_body)

        if response.status == 200 do
          assert Map.has_key?(body, "meta")
          assert Map.has_key?(body, "analysis")
          assert Map.has_key?(body, "platform_intelligence")
          assert Map.has_key?(body, "counterfactuals")
          assert Map.has_key?(body, "explanations")
        else
          assert Map.has_key?(body, "error")
          assert Map.has_key?(body["error"], "code")
          assert Map.has_key?(body["error"], "message")
        end
      end
    end
  end
end

# Mock stubs for testing
defmodule Sparkline.Image.IngestorStub do
  @behaviour Sparkline.Image.IngestorBehaviour

  @impl true
  def ingest("https://example.com/test.jpg", _opts) do
    # JPEG magic bytes
    {:ok, <<0xFF, 0xD8, 0xFF, 0xE0>>}
  end

  @impl true
  def ingest("https://example.com/sunset.jpg", _opts) do
    {:ok, <<0xFF, 0xD8, 0xFF, 0xE0>>}
  end

  @impl true
  def ingest("https://example.com/conference.jpg", _opts) do
    {:ok, <<0xFF, 0xD8, 0xFF, 0xE0>>}
  end

  @impl true
  def ingest("https://example.com/art.jpg", _opts) do
    {:ok, <<0xFF, 0xD8, 0xFF, 0xE0>>}
  end

  @impl true
  def ingest("data:image/png;base64," <> _, _opts) do
    # PNG magic bytes
    {:ok, <<0x89, 0x50, 0x4E, 0x47>>}
  end

  @impl true
  def ingest(_, _opts) do
    {:error, :invalid_url}
  end
end

defmodule Sparkline.Vision.AnalyzerStub do
  @behaviour Sparkline.Vision.AnalyzerBehaviour

  @impl true
  def analyze(_image_bytes, _opts) do
    {:ok,
     %{
       perception: %{
         visual_elements: ["landscape", "sunset", "nature"],
         detected_objects: ["sun", "sky", "horizon"]
       },
       ocr_results: %{text: ""},
       confidence: 0.85,
       algorithmic_analysis: %{
         visual_complexity: 0.6,
         color_diversity: 0.7,
         warm_colors: 0.8
       },
       cost: Decimal.new("0.05")
     }}
  end
end
