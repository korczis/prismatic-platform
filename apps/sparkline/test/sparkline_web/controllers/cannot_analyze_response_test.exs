defmodule SparklineWeb.CannotAnalyzeResponseTest do
  use SparklineWeb.ConnCase, async: false
  import Sparkline.Factory
  import Mox

  alias Sparkline.Vision.ImagePreflight

  describe "cannot_analyze response for oversized images" do
    setup do
      # Set up mocks
      verify_on_exit!()

      # Create test workspace and API key
      workspace = insert(:workspace)
      api_key = insert(:api_key, workspace: workspace)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("content-type", "application/json")

      {:ok, conn: conn, workspace: workspace, api_key: api_key}
    end

    test "resize timeout returns cannot_analyze with HTTP 200", %{conn: conn} do
      # Create oversized PNG that will trigger timeout
      oversized_png = create_oversized_png(6000, 4000)
      base64_data = Base.encode64(oversized_png)

      # Mock successful ingestion that returns the oversized image data
      expect(Sparkline.Image.IngestorMock, :ingest, fn _data_uri, _opts ->
        {:ok, oversized_png}
      end)

      # Mock vision analyzer to return preflight rejection for resize timeout
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:resize_timeout,
           %{
             status: :rejected,
             rejection_reason: :resize_timeout,
             error: "Image resize timed out after 100ms",
             resize_attempted: true,
             original_dimensions: {6000, 4000}
           }}}}
      end)

      request_params = %{
        "image_base64" => base64_data,
        "platform" => "instagram"
      }

      response =
        conn
        |> post("/api/sparkline/v1/analyze", request_params)

      # Should return HTTP 200 (not 400) for product consistency
      assert response.status == 200

      response_body = Jason.decode!(response.resp_body)

      # Verify cannot_analyze decision structure
      assert response_body["analysis"]["decision"] == "cannot_analyze"
      assert response_body["analysis"]["decision_label"] == "Cannot Analyze"
      assert response_body["analysis"]["reason"] == "image_too_large"

      # Verify clear user message
      message = response_body["analysis"]["message"]
      assert String.contains?(message, "We attempted to resize your image")
      assert String.contains?(message, "exceeded technical limits")
      assert String.contains?(message, "4096px or smaller")

      # Verify metadata correctness
      assert response_body["meta"]["input_type"] == "image_rejected"
      assert response_body["meta"]["vision_analyzed"] == false

      # Verify vision status
      vision = response_body["meta"]["vision"]
      assert vision["status"] == "not_analyzed"
      assert vision["reason"] in ["resize_timeout", "resize_failed"]
      assert is_nil(vision["provider"])
      assert is_nil(vision["confidence"])

      # Verify analysis fields are nil (no partial analysis)
      assert is_nil(response_body["analysis"]["score"])
      assert is_nil(response_body["analysis"]["confidence"])
      assert is_nil(response_body["analysis"]["uncertainty"])
    end

    test "resize failure returns cannot_analyze with HTTP 200", %{conn: conn} do
      # Create invalid oversized data that will fail resize (not just timeout)
      invalid_oversized_png = create_invalid_oversized_png(8000, 6000)
      base64_data = Base.encode64(invalid_oversized_png)

      # Mock successful ingestion that returns the oversized image data
      expect(Sparkline.Image.IngestorMock, :ingest, fn _data_uri, _opts ->
        {:ok, invalid_oversized_png}
      end)

      # Mock vision analyzer to return preflight rejection for resize failure
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:resize_failed,
           %{
             status: :rejected,
             rejection_reason: :resize_failed,
             error: "Failed to resize image: resize operation failed",
             resize_attempted: true,
             original_dimensions: {8000, 6000}
           }}}}
      end)

      request_params = %{
        "image_base64" => base64_data,
        "platform" => "linkedin"
      }

      response =
        conn
        |> post("/api/sparkline/v1/analyze", request_params)

      # Should return HTTP 200 (not 400) for product consistency
      assert response.status == 200

      response_body = Jason.decode!(response.resp_body)

      # Verify cannot_analyze decision structure
      assert response_body["analysis"]["decision"] == "cannot_analyze"
      assert response_body["analysis"]["reason"] == "image_too_large"

      # Verify vision was not analyzed
      assert response_body["meta"]["vision_analyzed"] == false
      assert response_body["meta"]["vision"]["status"] == "not_analyzed"
    end

    test "combined text + oversized image returns cannot_analyze (no fallback)", %{conn: conn} do
      oversized_png = create_oversized_png(5000, 4000)
      base64_data = Base.encode64(oversized_png)

      # Mock successful ingestion that returns the oversized image data
      expect(Sparkline.Image.IngestorMock, :ingest, fn _data_uri, _opts ->
        {:ok, oversized_png}
      end)

      # Mock vision analyzer to return preflight rejection for resize timeout
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:resize_timeout,
           %{
             status: :rejected,
             rejection_reason: :resize_timeout,
             error: "Image resize timed out after 100ms",
             resize_attempted: true,
             original_dimensions: {5000, 4000}
           }}}}
      end)

      request_params = %{
        "content" => "Check out this amazing data visualization!",
        "image_base64" => base64_data,
        "platform" => "x"
      }

      response =
        conn
        |> post("/api/sparkline/v1/analyze", request_params)

      # Should return HTTP 200 with cannot_analyze (NOT text-only fallback)
      assert response.status == 200

      response_body = Jason.decode!(response.resp_body)

      # CRITICAL: Should NOT fallback to text-only analysis
      assert response_body["analysis"]["decision"] == "cannot_analyze"
      assert response_body["meta"]["input_type"] == "image_rejected"

      # Should explain that entire request was rejected
      message = response_body["analysis"]["message"]
      assert String.contains?(message, "We attempted to resize your image")
    end

    test "response structure matches API contract", %{conn: conn} do
      oversized_png = create_oversized_png(5500, 3500)
      base64_data = Base.encode64(oversized_png)

      # Mock successful ingestion that returns the oversized image data
      expect(Sparkline.Image.IngestorMock, :ingest, fn _data_uri, _opts ->
        {:ok, oversized_png}
      end)

      # Mock vision analyzer to return preflight rejection
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:resize_failed,
           %{
             status: :rejected,
             rejection_reason: :resize_failed,
             error: "Failed to resize image: resize operation failed",
             resize_attempted: true,
             original_dimensions: {5500, 3500}
           }}}}
      end)

      request_params = %{
        "image_base64" => base64_data,
        "platform" => "tiktok"
      }

      response =
        conn
        |> post("/api/sparkline/v1/analyze", request_params)

      response_body = Jason.decode!(response.resp_body)

      # Verify all required fields are present
      assert Map.has_key?(response_body, "meta")
      assert Map.has_key?(response_body, "analysis")

      # Verify meta structure
      meta = response_body["meta"]
      assert Map.has_key?(meta, "engine_version")
      assert Map.has_key?(meta, "request_id")
      assert Map.has_key?(meta, "timestamp")
      assert Map.has_key?(meta, "vision_analyzed")
      assert Map.has_key?(meta, "vision")

      # Verify analysis structure
      analysis = response_body["analysis"]
      assert Map.has_key?(analysis, "decision")
      assert Map.has_key?(analysis, "decision_label")
      assert Map.has_key?(analysis, "reason")
      assert Map.has_key?(analysis, "message")

      # All JSON values should be serializable (no structs, atoms as strings, etc.)
      assert is_binary(analysis["decision"])
      assert is_binary(analysis["reason"])
      assert is_binary(analysis["message"])
    end

    test "user message is actionable and clear", %{conn: conn} do
      oversized_png = create_oversized_png(7000, 5000)
      base64_data = Base.encode64(oversized_png)

      # Mock successful ingestion that returns the oversized image data
      expect(Sparkline.Image.IngestorMock, :ingest, fn _data_uri, _opts ->
        {:ok, oversized_png}
      end)

      # Mock vision analyzer to return preflight rejection
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:resize_timeout,
           %{
             status: :rejected,
             rejection_reason: :resize_timeout,
             error: "Image resize timed out after 100ms",
             resize_attempted: true,
             original_dimensions: {7000, 5000}
           }}}}
      end)

      request_params = %{
        "image_base64" => base64_data,
        "platform" => "threads"
      }

      response =
        conn
        |> post("/api/sparkline/v1/analyze", request_params)

      response_body = Jason.decode!(response.resp_body)
      message = response_body["analysis"]["message"]

      # Message should be:
      # 1. Clear about what happened
      assert String.contains?(message, "attempted to resize")

      # 2. Explain why it failed
      assert String.contains?(message, "exceeded technical limits")

      # 3. Provide actionable next step
      assert String.contains?(message, "4096px or smaller")

      # 4. Professional and helpful tone (not blaming user)
      refute String.contains?(message, "invalid")
      refute String.contains?(message, "error")
      refute String.contains?(message, "failed")
    end
  end

  # Helper functions to create test PNG data
  defp create_oversized_png(width, height) do
    # Create minimal valid PNG header with specified dimensions (will trigger resize)
    <<
      # PNG signature
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      # IHDR chunk length (13 bytes)
      0x00,
      0x00,
      0x00,
      0x0D,
      # IHDR chunk type
      0x49,
      0x48,
      0x44,
      0x52,
      # Width (big-endian 32-bit)
      width::32,
      # Height (big-endian 32-bit)
      height::32,
      # Bit depth, color type, compression, filter, interlace
      0x08,
      0x02,
      0x00,
      0x00,
      0x00,
      # CRC (placeholder)
      0x00,
      0x00,
      0x00,
      0x00
    >>
  end

  defp create_invalid_oversized_png(width, height) do
    # Create PNG with invalid structure that will fail resize (not just timeout)
    base_png = create_oversized_png(width, height)
    # Corrupt the data slightly to ensure resize fails
    base_png <> <<0xFF, 0xFF, 0xFF, 0xFF>>
  end
end
