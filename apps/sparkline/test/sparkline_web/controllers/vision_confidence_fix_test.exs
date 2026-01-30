defmodule SparklineWeb.Controllers.VisionConfidenceFixTest do
  use SparklineWeb.ConnCase, async: false
  import Mox

  alias Sparkline.Vision.AnalysisResult

  setup :verify_on_exit!

  describe "vision status and rejection reason fixes" do
    test "reports vision.status='failed' with rejection_reason when image fetch fails", %{
      conn: conn
    } do
      # Mock the image ingestor to simulate fetch failure
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, "Failed to fetch image from URL"}
      end)

      params = %{
        "content" => "Test content with image",
        "image_url" => "https://invalid.example.com/fake.jpg",
        "platform" => "instagram"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", params)
        |> json_response(200)

      # Verify vision status is 'failed' not 'skipped'
      assert response["meta"]["vision"]["status"] == "failed"
      assert response["meta"]["vision"]["provider"] == "anthropic"
      assert response["meta"]["vision"]["rejection_reason"] == "fetch_failed"
      assert response["meta"]["vision_analyzed"] == false
      assert response["meta"]["input_type"] == "text_with_rejected_image"
    end

    test "reports vision.status='skipped' when no image_url provided", %{conn: conn} do
      params = %{
        "content" => "Test content without image",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", params)
        |> json_response(200)

      # Verify vision is truly skipped
      assert response["meta"]["vision"]["status"] == "skipped"
      assert response["meta"]["vision"]["provider"] == nil
      assert response["meta"]["vision"]["rejection_reason"] == nil
      assert response["meta"]["vision_analyzed"] == false
      assert response["meta"]["input_type"] == "text"
    end

    test "reports vision.status='failed' with API key missing reason", %{conn: conn} do
      # Mock the image ingestor to succeed
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:ok, "fake_image_bytes"}
      end)

      # Mock vision analyzer to fail with API key error
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        {:error, {:vision_failed, "ANTHROPIC_API_KEY not found"}}
      end)

      params = %{
        "content" => "Test content",
        "image_url" => "https://example.com/image.jpg",
        "platform" => "instagram"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", params)
        |> json_response(200)

      assert response["meta"]["vision"]["status"] == "failed"
      assert response["meta"]["vision"]["provider"] == "anthropic"
      assert response["meta"]["vision"]["rejection_reason"] == "api_key_missing"
      assert response["meta"]["vision_analyzed"] == false
    end

    test "includes confidence_semantics to clarify different confidence meanings", %{conn: conn} do
      params = %{
        "content" => "Amazing viral content that will trend!",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", params)
        |> json_response(200)

      # Verify confidence semantics are present
      semantics = response["analysis"]["confidence_semantics"]
      assert semantics != nil

      # Check analysis confidence semantics
      analysis_conf = semantics["analysis_confidence"]
      assert is_number(analysis_conf["value"])
      assert analysis_conf["meaning"] =~ "Posting decision confidence"
      assert analysis_conf["usage"] =~ "posting threshold"
      assert analysis_conf["source"] == "epistemic_framework"

      # Check trait confidence semantics
      trait_conf = semantics["trait_confidence"]
      assert trait_conf != nil

      if trait_conf["value"] != nil do
        assert is_number(trait_conf["value"])
        assert trait_conf["meaning"] =~ "Trait detection reliability"
        assert trait_conf["usage"] =~ "measurement quality"
        assert trait_conf["source"] == "virality_scorer"
      else
        assert trait_conf["meaning"] =~ "not performed"
      end

      # Verify clarification message
      assert semantics["clarification"] =~ "distinct metrics"
    end

    test "populates vision.provider='anthropic' even when vision fails", %{conn: conn} do
      # Mock image fetch success but vision analysis failure
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:ok, "fake_image_bytes"}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        {:error, {:vision_failed, "Request timeout after 5000ms"}}
      end)

      params = %{
        "content" => "Test with timeout",
        "image_url" => "https://example.com/slow.jpg",
        "platform" => "instagram"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", params)
        |> json_response(200)

      # Provider should be set since we attempted with Anthropic
      assert response["meta"]["vision"]["status"] == "failed"
      assert response["meta"]["vision"]["provider"] == "anthropic"
      assert response["meta"]["vision"]["rejection_reason"] == "timeout"
    end
  end

  describe "backward compatibility" do
    test "maintains all existing fields in response structure", %{conn: conn} do
      params = %{
        "content" => "Test backward compatibility",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", params)
        |> json_response(200)

      # Verify all standard fields are present
      assert Map.has_key?(response, "meta")
      assert Map.has_key?(response, "analysis")
      assert Map.has_key?(response["meta"], "vision")
      assert Map.has_key?(response["analysis"], "score")
      assert Map.has_key?(response["analysis"], "confidence")
      assert Map.has_key?(response["analysis"], "decision")

      # New fields should be additive only
      assert Map.has_key?(response["analysis"], "confidence_semantics")

      # rejection_reason only appears when there's a rejection
      if response["meta"]["vision"]["status"] in ["failed", "rejected", "error"] do
        assert Map.has_key?(response["meta"]["vision"], "rejection_reason")
      end
    end
  end
end
