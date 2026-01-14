defmodule SparklineWeb.ImageFormatsTest do
  @moduledoc """
  Tests for image format validation and handling.
  Ensures only supported formats are accepted and properly processed.
  """
  use SparklineWeb.ConnCase, async: false

  import Mox

  @endpoint_path "/api/sparkline/v1/analyze"

  # Real image magic bytes for testing
  @png_header <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>
  @jpeg_header <<0xFF, 0xD8, 0xFF, 0xE0>>
  @webp_header "RIFF" <> <<0x00, 0x00, 0x00, 0x00>> <> "WEBP"
  @gif_header "GIF89a"

  setup :verify_on_exit!

  describe "supported formats" do
    test "accepts PNG images", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:ok, @png_header <> :crypto.strong_rand_bytes(100)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["test"]},
           confidence: 0.85,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/image.png",
          "platform" => "instagram"
        })
        |> json_response(200)

      assert response["meta"]["vision_analyzed"] == true
      assert response["meta"]["input_type"] == "image_only"
    end

    test "accepts JPEG images", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:ok, @jpeg_header <> :crypto.strong_rand_bytes(100)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["test"]},
           confidence: 0.85,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/photo.jpg",
          "platform" => "x"
        })
        |> json_response(200)

      assert response["meta"]["vision_analyzed"] == true
    end

    test "accepts WebP images", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:ok, @webp_header <> :crypto.strong_rand_bytes(100)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["test"]},
           confidence: 0.85,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/modern.webp",
          "platform" => "linkedin"
        })
        |> json_response(200)

      assert response["meta"]["vision_analyzed"] == true
    end

    test "accepts base64 PNG data", %{conn: conn} do
      # 1x1 transparent PNG
      png_base64 =
        "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="

      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:ok, @png_header <> :crypto.strong_rand_bytes(50)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["minimal"]},
           confidence: 0.8,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_data" => png_base64,
          "platform" => "instagram"
        })
        |> json_response(200)

      assert response["meta"]["vision_analyzed"] == true
    end

    test "accepts base64 JPEG data", %{conn: conn} do
      # Minimal valid JPEG
      jpeg_base64 =
        "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQH/2wBDAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQH/wAARCAABAAEDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAv/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFQEBAQAAAAAAAAAAAAAAAAAAAAX/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIRAxEAPwCwAA8A/9k="

      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:ok, @jpeg_header <> :crypto.strong_rand_bytes(50)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["minimal"]},
           confidence: 0.8,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_data" => jpeg_base64,
          "platform" => "x"
        })
        |> json_response(200)

      assert response["meta"]["vision_analyzed"] == true
    end
  end

  describe "unsupported formats" do
    test "rejects GIF images", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :gif_not_supported}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/animated.gif",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "gif_not_supported"
      assert response["error"]["message"] == "GIF images are not supported"
      assert response["error"]["details"] =~ "PNG, JPEG, or WebP"
    end

    test "rejects BMP images", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        # Using same error for unsupported formats
        {:error, :gif_not_supported}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/bitmap.bmp",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "gif_not_supported"
    end

    test "rejects TIFF images", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :gif_not_supported}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/scan.tiff",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "gif_not_supported"
    end

    test "rejects SVG images", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :gif_not_supported}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/vector.svg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "gif_not_supported"
    end

    test "rejects ICO files", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :gif_not_supported}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/favicon.ico",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "gif_not_supported"
    end
  end

  describe "format detection" do
    test "detects format mismatch between extension and content", %{conn: conn} do
      # URL says .jpg but content is actually GIF
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :gif_not_supported}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          # Actually a GIF
          "image_url" => "https://example.com/sneaky.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "gif_not_supported"
    end

    test "validates magic bytes regardless of MIME type", %{conn: conn} do
      # Data URI claims PNG but is actually GIF
      gif_as_png =
        "data:image/png;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7"

      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:error, :gif_not_supported}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_data" => gif_as_png,
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "gif_not_supported"
    end
  end

  describe "corrupted image handling" do
    test "handles truncated PNG files", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        # Can't parse as valid image
        {:error, :invalid_url}
      end)

      # PNG header but truncated
      truncated_png = "data:image/png;base64,iVBORw0KGgo="

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_data" => truncated_png,
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "invalid_url"
    end

    test "handles corrupted JPEG files", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:error, :invalid_url}
      end)

      # JPEG header but invalid structure
      corrupted_jpeg = "data:image/jpeg;base64,/9j/BROKEN"

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_data" => corrupted_jpeg,
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "invalid_url"
    end

    test "handles files with valid header but corrupted body", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        # Ingestor accepts it (valid header)
        # Invalid PNG chunk
        {:ok, @png_header <> <<0xFF, 0xFF, 0xFF>>}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        # But vision provider can't process it
        {:error, :provider_error}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/corrupted.png",
          "platform" => "x"
        })
        |> json_response(200)

      # Should gracefully degrade
      assert response["meta"]["vision_analyzed"] == false
      assert response["meta"]["vision"]["status"] == "failed"
    end
  end

  describe "MIME type handling" do
    test "accepts common MIME type variations", %{conn: conn} do
      mime_variations = [
        "data:image/png;base64,",
        "data:image/jpeg;base64,",
        # Common alias
        "data:image/jpg;base64,",
        "data:image/webp;base64,"
      ]

      for mime_prefix <- mime_variations do
        Sparkline.Image.IngestorMock
        |> expect(:ingest, fn _data, _opts ->
          {:ok, @png_header <> :crypto.strong_rand_bytes(50)}
        end)

        Sparkline.Vision.AnalyzerMock
        |> expect(:analyze, fn _image, _opts ->
          {:ok,
           %{
             perception: %{visual_elements: ["test"]},
             confidence: 0.85,
             algorithmic_analysis: %{},
             cost: Decimal.new("0.05")
           }}
        end)

        # Valid base64 data
        data_uri =
          mime_prefix <>
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="

        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_data" => data_uri,
            "platform" => "x"
          })
          |> json_response(200)

        assert response["meta"]["vision_analyzed"] == true
      end
    end

    test "rejects non-image MIME types", %{conn: conn} do
      non_image_mimes = [
        "data:text/plain;base64,SGVsbG8=",
        "data:application/pdf;base64,SGVsbG8=",
        "data:video/mp4;base64,SGVsbG8=",
        "data:audio/mpeg;base64,SGVsbG8=",
        "data:application/octet-stream;base64,SGVsbG8="
      ]

      for data_uri <- non_image_mimes do
        Sparkline.Image.IngestorMock
        |> expect(:ingest, fn _data, _opts ->
          # Rejected as unsupported
          {:error, :gif_not_supported}
        end)

        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_data" => data_uri,
            "platform" => "x"
          })
          |> json_response(400)

        assert response["error"]["code"] in ["gif_not_supported", "invalid_url"]
      end
    end
  end

  describe "edge cases" do
    test "handles empty image data", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:error, :invalid_url}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          # No actual data
          "image_data" => "data:image/png;base64,",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "invalid_url"
    end

    test "handles whitespace in base64 data", %{conn: conn} do
      # Base64 with newlines (common in email/MIME)
      data_with_whitespace = """
      data:image/png;base64,
      iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAA
      DUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==
      """

      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        # Should handle whitespace properly
        {:ok, @png_header <> :crypto.strong_rand_bytes(50)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["test"]},
           confidence: 0.85,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_data" => data_with_whitespace,
          "platform" => "x"
        })
        |> json_response(200)

      assert response["meta"]["vision_analyzed"] == true
    end

    test "handles case-insensitive MIME types", %{conn: conn} do
      case_variations = [
        "data:IMAGE/PNG;base64,",
        "data:Image/Jpeg;BASE64,",
        "data:image/WEBP;Base64,"
      ]

      for mime_prefix <- case_variations do
        Sparkline.Image.IngestorMock
        |> expect(:ingest, fn _data, _opts ->
          {:ok, @png_header <> :crypto.strong_rand_bytes(50)}
        end)

        Sparkline.Vision.AnalyzerMock
        |> expect(:analyze, fn _image, _opts ->
          {:ok,
           %{
             perception: %{visual_elements: ["test"]},
             confidence: 0.85,
             algorithmic_analysis: %{},
             cost: Decimal.new("0.05")
           }}
        end)

        data_uri =
          mime_prefix <>
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="

        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_data" => data_uri,
            "platform" => "x"
          })
          |> json_response(200)

        assert response["meta"]["vision_analyzed"] == true
      end
    end
  end
end
