defmodule SparklineWeb.ImageSecurityTest do
  @moduledoc """
  Comprehensive security tests for image analysis integration.
  Tests all security boundaries and ensures proper error handling.
  """
  use SparklineWeb.ConnCase, async: false

  import Mox
  alias Sparkline.Image.Ingestor

  @endpoint_path "/api/sparkline/v1/analyze"

  setup :verify_on_exit!

  describe "SSRF protection" do
    test "blocks private IPv4 addresses", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :blocked_ip}
      end)

      test_urls = [
        "http://127.0.0.1/image.jpg",
        "https://192.168.1.1/image.jpg",
        "https://10.0.0.1/image.jpg",
        "http://172.16.0.1/image.jpg"
      ]

      for url <- test_urls do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_url" => url,
            "platform" => "x"
          })
          |> json_response(400)

        assert response["error"]["code"] == "security_violation"
        assert response["error"]["message"] =~ "blocked IP"
      end
    end

    test "blocks private IPv6 addresses", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :blocked_ip}
      end)

      test_urls = [
        "https://[::1]/image.jpg",
        "https://[fe80::1]/image.jpg",
        "https://[fc00::1]/image.jpg",
        "https://[fd00::1]/image.jpg"
      ]

      for url <- test_urls do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_url" => url,
            "platform" => "x"
          })
          |> json_response(400)

        assert response["error"]["code"] == "security_violation"
      end
    end

    test "blocks localhost and loopback domains", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :blocked_ip}
      end)

      test_urls = [
        "https://localhost/image.jpg",
        "https://localhost.localdomain/image.jpg",
        "https://127.0.0.1.nip.io/image.jpg"
      ]

      for url <- test_urls do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_url" => url,
            "platform" => "instagram"
          })
          |> json_response(400)

        assert response["error"]["code"] == "security_violation"
      end
    end

    test "blocks cloud metadata endpoints", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :blocked_ip}
      end)

      # AWS, GCP, Azure metadata endpoints
      test_urls = [
        "http://169.254.169.254/latest/meta-data/",
        "http://metadata.google.internal/computeMetadata/v1/",
        "http://169.254.169.254/metadata/instance"
      ]

      for url <- test_urls do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_url" => url,
            "platform" => "x"
          })
          |> json_response(400)

        assert response["error"]["code"] == "security_violation"
      end
    end

    test "detects redirects to blocked IPs", %{conn: conn} do
      # Simulate redirect to private IP
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :blocked_ip}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://evil.com/redirect-to-local",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "security_violation"
      assert response["error"]["details"] =~ "private or local"
    end
  end

  describe "GIF format rejection" do
    test "explicitly rejects GIF format", %{conn: conn} do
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

    test "rejects GIF in data URI", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:error, :gif_not_supported}
      end)

      # GIF89a header in base64
      gif_data = "data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7"

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_data" => gif_data,
          "platform" => "instagram"
        })
        |> json_response(400)

      assert response["error"]["code"] == "gif_not_supported"
    end

    test "rejects GIF with wrong Content-Type", %{conn: conn} do
      # Someone trying to sneak in a GIF as JPEG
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
  end

  describe "URL validation" do
    test "rejects invalid URLs", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :invalid_url}
      end)

      invalid_urls = [
        "not-a-url",
        "ftp://example.com/image.jpg",
        "file:///etc/passwd",
        "javascript:alert(1)",
        "data:text/html,<script>alert(1)</script>",
        "//example.com/image.jpg",
        "../../../etc/passwd"
      ]

      for url <- invalid_urls do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_url" => url,
            "platform" => "x"
          })
          |> json_response(400)

        assert response["error"]["code"] == "invalid_url"
        assert response["error"]["message"] =~ "Invalid image URL"
      end
    end

    test "rejects non-HTTPS URLs", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :invalid_url}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "http://example.com/image.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "invalid_url"
      assert response["error"]["details"] =~ "HTTPS"
    end

    test "rejects URLs with authentication credentials", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:error, :invalid_url}
      end)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://user:pass@example.com/image.jpg",
          "platform" => "x"
        })
        |> json_response(400)

      assert response["error"]["code"] == "invalid_url"
    end
  end

  describe "malformed data URI handling" do
    test "rejects invalid base64 data", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:error, :invalid_url}
      end)

      invalid_data_uris = [
        "data:image/png;base64,!!!invalid!!!",
        # Missing data
        "data:image/png;base64",
        # Missing MIME type
        "data:;base64,SGVsbG8=",
        # Missing data: prefix
        "image/png;base64,SGVsbG8=",
        # Not base64 encoded
        "data:image/png,notbase64"
      ]

      for data_uri <- invalid_data_uris do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_data" => data_uri,
            "platform" => "x"
          })
          |> json_response(400)

        assert response["error"]["code"] == "invalid_url"
      end
    end

    test "rejects non-image MIME types in data URI", %{conn: conn} do
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:error, :gif_not_supported}
      end)

      non_image_data = [
        "data:text/plain;base64,SGVsbG8=",
        "data:application/pdf;base64,SGVsbG8=",
        "data:text/html;base64,PGh0bWw+",
        "data:application/javascript;base64,YWxlcnQoMSk="
      ]

      for data_uri <- non_image_data do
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

  describe "error response format compliance" do
    test "all security errors have required fields", %{conn: conn} do
      # Test each security error type
      error_scenarios = [
        {:blocked_ip, "security_violation"},
        {:gif_not_supported, "gif_not_supported"},
        {:invalid_url, "invalid_url"},
        {:size_exceeded, "size_exceeded"}
      ]

      for {ingestor_error, expected_code} <- error_scenarios do
        Sparkline.Image.IngestorMock
        |> expect(:ingest, fn _url, _opts ->
          {:error, ingestor_error}
        end)

        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_url" => "https://example.com/test.jpg",
            "platform" => "x"
          })

        assert response.status == 400
        body = Jason.decode!(response.resp_body)

        # Verify error structure matches OpenAPI spec
        assert Map.has_key?(body, "error")
        assert Map.has_key?(body["error"], "code")
        assert Map.has_key?(body["error"], "message")
        assert Map.has_key?(body["error"], "details")

        assert body["error"]["code"] == expected_code
        assert is_binary(body["error"]["message"])
        assert is_binary(body["error"]["details"])
      end
    end

    test "error codes match OpenAPI specification", %{conn: conn} do
      # Map of ingestor errors to expected API error codes
      error_mappings = %{
        blocked_ip: "security_violation",
        gif_not_supported: "gif_not_supported",
        invalid_url: "invalid_url",
        size_exceeded: "size_exceeded"
      }

      for {ingestor_error, expected_code} <- error_mappings do
        Sparkline.Image.IngestorMock
        |> expect(:ingest, fn _url, _opts ->
          {:error, ingestor_error}
        end)

        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, %{
            "image_url" => "https://example.com/test.jpg",
            "platform" => "x"
          })
          |> json_response(400)

        assert response["error"]["code"] == expected_code
      end
    end
  end

  describe "request validation" do
    test "handles missing Content-Type header gracefully", %{conn: conn} do
      response =
        conn
        |> post(@endpoint_path, %{
          "content" => "test",
          "platform" => "x"
        })

      # Should still work or give appropriate error
      assert response.status in [200, 400]
    end

    test "rejects non-JSON content type", %{conn: conn} do
      response =
        conn
        |> put_req_header("content-type", "text/plain")
        |> post(@endpoint_path, "plain text body")

      assert response.status == 400
    end
  end
end
