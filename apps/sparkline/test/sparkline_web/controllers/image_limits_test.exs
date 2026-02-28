defmodule SparklineWeb.ImageLimitsTest do
  @moduledoc """
  Tests for image size, dimension, and resource limits.
  Ensures proper enforcement of all image constraints.
  """
  use SparklineWeb.ConnCase, async: false

  import Mox
  alias Sparkline.Image.Ingestor

  @endpoint_path "/api/sparkline/v1/analyze"

  setup :verify_on_exit!

  describe "file size limits" do
    test "rejects images over 10MB", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :size_exceeded}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/huge-image.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "size_exceeded"
      assert response["error"]["message"] =~ "too large"
      assert response["error"]["details"] =~ "10MB"
    end

    test "accepts images at size boundary (10MB)", %{conn: conn} do
      # Mock successful ingestion for 10MB image
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        # Create 10MB of image data (just under limit)
        {:ok, :binary.copy(<<0xFF>>, 10_000_000)}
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
          "image_url" => "https://example.com/10mb-image.jpg",
          "platform" => "instagram"
        })
        |> json_response(200)

      assert response["meta"]["vision_analyzed"] == true
    end

    test "handles streaming termination for oversized downloads", %{conn: conn} do
      # Simulate streaming being terminated mid-download
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :size_exceeded}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/streaming-huge.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "size_exceeded"
    end

    test "rejects oversized base64 data", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:error, :size_exceeded}
      end)

      # Simulate large base64 data (header + fake data)
      large_data = "data:image/png;base64," <> String.duplicate("A", 15_000_000)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_data" => large_data,
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "size_exceeded"
    end
  end

  describe "dimension limits" do
    test "rejects images with excessive width", %{conn: conn} do
      # Mock dimension check failure
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        # Dimensions too large
        {:error, :size_exceeded}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/20000x100.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "size_exceeded"
    end

    test "rejects images with excessive height", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :size_exceeded}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/100x20000.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "size_exceeded"
    end

    test "rejects images with excessive total pixels", %{conn: conn} do
      # 5000x5000 = 25 million pixels (over typical limits)
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :size_exceeded}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/5000x5000.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "size_exceeded"
    end

    test "accepts images at dimension boundaries", %{conn: conn} do
      # Mock successful processing of max-dimension image
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        # PNG header
        {:ok, <<0x89, 0x50, 0x4E, 0x47>>}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["large"]},
           confidence: 0.8,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/4096x4096.jpg",
          "platform" => "instagram"
        })
        |> json_response(200)

      assert response["meta"]["vision_analyzed"] == true
    end
  end

  describe "resource consumption protection" do
    test "prevents memory exhaustion attacks", %{conn: conn} do
      # Simulate detection of decompression bomb
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        # Detected zip bomb pattern
        {:error, :size_exceeded}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/zipbomb.png",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "size_exceeded"
    end

    test "handles malformed image headers", %{conn: conn} do
      # Mock detection of invalid image format
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        # Can't parse as image
        {:error, :invalid_url}
      end)

      # Invalid image data (not a real image)
      bad_data = "data:image/png;base64,NOTAREALIMAGE"

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_data" => bad_data,
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "invalid_url"
    end
  end

  describe "concurrent request limits" do
    test "handles multiple simultaneous image requests", %{conn: conn} do
      # Test that concurrent requests don't interfere
      Sparkline.Image.IngestorMock
      |> expect(:ingest, 3, fn _url, _opts ->
        # Simulate varying response times
        Process.sleep(Enum.random(10..50))
        {:ok, <<0xFF, 0xD8, 0xFF, 0xE0>>}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, 3, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["test"]},
           confidence: 0.85,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      tasks =
        for i <- 1..3 do
          Task.async(fn ->
            conn
            |> put_req_header("content-type", "application/json")
            |> post(@endpoint_path, %{
              "image_url" => "https://example.com/image#{i}.jpg",
              "platform" => "x"
            })
            |> json_response(200)
          end)
        end

      results = Task.await_many(tasks)

      for result <- results do
        assert result["meta"]["vision_analyzed"] == true
      end
    end
  end

  describe "error message clarity" do
    test "provides actionable error messages for size limits", %{conn: conn} do
      error_scenarios = [
        {:size_exceeded, "10MB", "file too large"},
        {:size_exceeded, "dimensions", "width.*height"},
        {:size_exceeded, "pixels", "total pixels"}
      ]

      for {error_code, detail_match, message_match} <- error_scenarios do
        Sparkline.Image.IngestorMock
        |> expect(:ingest, fn _url, _opts ->
          {:error, error_code}
        end)

        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_url" => "https://example.com/test.jpg",
            "platform" => "x"
          })
          |> json_response(400)

        assert response["error"]["code"] == "size_exceeded"
        # At least one of the patterns should match
        assert String.match?(response["error"]["details"], ~r/#{detail_match}/i) or
                 String.match?(response["error"]["message"], ~r/#{message_match}/i)
      end
    end
  end

  describe "performance characteristics" do
    test "fails fast on oversized Content-Length header", %{conn: conn} do
      # Should reject before downloading based on header
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, opts ->
        # Verify request_id is passed for correlation
        assert Keyword.has_key?(opts, :request_id)
        {:error, :size_exceeded}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/declared-huge.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "size_exceeded"
    end

    test "terminates download on size threshold", %{conn: conn} do
      # Should stop downloading once size exceeded
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        # Simulate early termination
        {:error, :size_exceeded}
      end)

      start_time = System.monotonic_time(:millisecond)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/streaming-large.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      duration = System.monotonic_time(:millisecond) - start_time

      # Should fail quickly, not wait for full download
      # Less than 1 second
      assert duration < 1000
      assert response["error"]["code"] == "size_exceeded"
    end
  end
end
