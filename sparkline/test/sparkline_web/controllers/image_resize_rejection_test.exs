defmodule SparklineWeb.ImageResizeRejectionTest do
  @moduledoc """
  ALPHA SQUAD: Tests explicit rejection behavior for image resize failures.

  PRODUCT DECISION: When image resize fails or times out, we MUST reject
  the entire request. NO fallback to text-only analysis.
  """
  use SparklineWeb.ConnCase
  import Mox

  setup :verify_on_exit!

  describe "image format rejection" do
    test "returns explicit error for invalid image format", %{conn: conn} do
      # Create invalid image data
      invalid_image = "not an image, just text"

      # Mock the Ingestor to return the invalid image data
      expect(Sparkline.Image.IngestorMock, :ingest, fn _source, _opts ->
        {:ok, invalid_image}
      end)

      # Mock the VisionAnalyzer to return preflight rejection
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:invalid_format,
           %{
             status: :rejected,
             rejection_reason: :invalid_format,
             error: "Could not detect image format"
           }}}}
      end)

      # Make request with invalid image
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Check this out!",
          "image_base64" => Base.encode64(invalid_image),
          "platform" => "instagram"
        })
        |> json_response(400)

      # Verify explicit rejection
      assert response["error"]["code"] == "image_invalid_format"

      # Ensure NO analysis attempted
      refute Map.has_key?(response, "analysis")
      refute Map.has_key?(response, "traits")
    end

    test "returns explicit error for empty image data", %{conn: conn} do
      # Mock the Ingestor to return empty data
      expect(Sparkline.Image.IngestorMock, :ingest, fn _source, _opts ->
        {:ok, ""}
      end)

      # Mock the VisionAnalyzer to return preflight rejection for empty data
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:invalid_input,
           %{
             status: :rejected,
             rejection_reason: :invalid_input,
             error: "Empty image data provided"
           }}}}
      end)

      # Make request with empty base64
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Look at this!",
          "image_base64" => Base.encode64(""),
          "platform" => "instagram"
        })
        |> json_response(400)

      # Verify rejection - image preflight will reject empty data
      assert response["error"]["code"] == "image_invalid_input"

      # No partial results
      refute Map.has_key?(response, "analysis")
    end
  end

  describe "combined text+image rejection behavior" do
    test "rejects entire request when image is invalid even with valid text", %{conn: conn} do
      # Mock the Ingestor to return invalid image
      expect(Sparkline.Image.IngestorMock, :ingest, fn _source, _opts ->
        {:ok, "definitely not an image"}
      end)

      # Mock the VisionAnalyzer to return preflight rejection
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:invalid_format,
           %{
             status: :rejected,
             rejection_reason: :invalid_format,
             error: "Could not detect image format"
           }}}}
      end)

      # Combined text + invalid image request
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "This is great text content that could be analyzed independently!",
          "image_base64" => Base.encode64("definitely not an image"),
          "platform" => "linkedin"
        })
        |> json_response(400)

      # Verify ENTIRE request rejected - no text-only fallback
      assert response["error"]["code"] == "image_invalid_format"

      # Ensure text was NOT analyzed separately
      refute Map.has_key?(response, "analysis")
      refute Map.has_key?(response, "text_analysis")
      refute Map.has_key?(response, "partial_results")
      refute Map.has_key?(response, "traits")
    end
  end

  describe "image-only rejection" do
    test "completely rejects image-only request when image is invalid", %{conn: conn} do
      # Mock the Ingestor to return invalid image
      expect(Sparkline.Image.IngestorMock, :ingest, fn _source, _opts ->
        {:ok, "not_an_image"}
      end)

      # Mock the VisionAnalyzer to return preflight rejection
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:invalid_format,
           %{
             status: :rejected,
             rejection_reason: :invalid_format,
             error: "Could not detect image format"
           }}}}
      end)

      # Image-only request (no text content) with invalid image
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "image_base64" => Base.encode64("not_an_image"),
          "platform" => "instagram"
        })
        |> json_response(400)

      # Verify complete rejection
      assert response["error"]["code"] == "image_invalid_format"

      # NO partial results or degraded mode
      refute Map.has_key?(response, "analysis")
      refute Map.has_key?(response, "degraded_mode")
    end
  end

  describe "resize failure behavior" do
    test "rejects request when resize timeout occurs", %{conn: conn} do
      # Create a valid PNG header that claims to be 5000x5000
      large_png = create_large_test_png()

      # Mock the Ingestor to return the large PNG
      expect(Sparkline.Image.IngestorMock, :ingest, fn _source, _opts ->
        {:ok, large_png}
      end)

      # Mock the VisionAnalyzer to simulate resize timeout
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:resize_timeout,
           %{
             status: :rejected,
             rejection_reason: :resize_timeout,
             error: "Image resize timed out after 100ms",
             resize_attempted: true,
             original_dimensions: {5000, 5000}
           }}}}
      end)

      # Make request with oversized image
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Check out this high-res photo!",
          "image_base64" => Base.encode64(large_png),
          "platform" => "instagram"
        })
        |> json_response(400)

      # Should get explicit resize timeout rejection
      assert response["error"]["code"] == "image_resize_timeout"
      assert response["error"]["details"] =~ "4096px"

      # Ensure NO fallback analysis
      refute Map.has_key?(response, "analysis")
      refute Map.has_key?(response, "traits")
    end

    test "rejects request when resize fails", %{conn: conn} do
      # Mock the Ingestor
      expect(Sparkline.Image.IngestorMock, :ingest, fn _source, _opts ->
        {:ok, <<1, 2, 3, 4>>}
      end)

      # Mock the VisionAnalyzer to simulate resize failure
      expect(Sparkline.Vision.AnalyzerMock, :analyze, fn _image_data, _opts ->
        {:error,
         {:vision_rejected,
          {:resize_failed,
           %{
             status: :rejected,
             rejection_reason: :resize_failed,
             error: "Failed to resize image: Vix operation failed",
             resize_attempted: true
           }}}}
      end)

      # Make request
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Beautiful sunset!",
          "image_base64" => Base.encode64(<<1, 2, 3, 4>>),
          "platform" => "instagram"
        })
        |> json_response(400)

      # Should get explicit resize failure rejection
      assert response["error"]["code"] == "image_resize_failed"

      # Ensure NO fallback analysis
      refute Map.has_key?(response, "analysis")
    end
  end

  # Helper to create a large test PNG
  defp create_large_test_png do
    # Create a minimal valid PNG that claims to be large
    # PNG signature
    signature = <<137, 80, 78, 71, 13, 10, 26, 10>>

    # IHDR chunk for 5000x5000 image
    # 5000 in big-endian
    width = <<0, 0, 19, 136>>
    # 5000 in big-endian
    height = <<0, 0, 19, 136>>
    bit_depth = <<8>>
    # RGB
    color_type = <<2>>
    compression = <<0>>
    filter = <<0>>
    interlace = <<0>>

    ihdr_data = width <> height <> bit_depth <> color_type <> compression <> filter <> interlace
    ihdr_crc = :erlang.crc32(<<"IHDR", ihdr_data::binary>>)
    ihdr_chunk = <<13::32>> <> "IHDR" <> ihdr_data <> <<ihdr_crc::32>>

    # IEND chunk
    iend_crc = :erlang.crc32("IEND")
    iend_chunk = <<0::32>> <> "IEND" <> <<iend_crc::32>>

    # Combine to make minimal PNG
    signature <> ihdr_chunk <> iend_chunk
  end
end
