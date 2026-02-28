defmodule SparklineWeb.SparklineAnalyzeController.ImageErrorsTest do
  @moduledoc """
  Tests for image-related error handling in the Sparkline Analyze Controller.

  Ensures all image ingestion errors are properly categorized and return
  appropriate HTTP status codes and error messages.
  """
  use SparklineWeb.ConnCase

  describe "image ingestion error handling" do
    test "returns proper error for invalid content-type", %{conn: conn} do
      # Mock the ingestor to return invalid_content_type error
      mock_ingestor = fn _url, _opts ->
        {:error, :invalid_content_type}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "https://example.com/page.html",
          "platform" => "linkedin"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "image_invalid_content_type"
      assert response["error"]["message"] =~ "Invalid Content-Type"
      assert response["error"]["details"] =~ "image/*"
    end

    test "returns proper error for size exceeded", %{conn: conn} do
      mock_ingestor = fn _url, _opts ->
        {:error, :size_exceeded}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "https://example.com/huge.png",
          "platform" => "instagram"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "image_too_large_bytes"
      assert response["error"]["message"] =~ "too large"
      assert response["error"]["details"] =~ "10MB"
    end

    test "returns proper error for blocked IP", %{conn: conn} do
      mock_ingestor = fn _url, _opts ->
        {:error, :blocked_ip}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "http://192.168.1.1/image.png",
          "platform" => "x"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "blocked_image_url"
      assert response["error"]["message"] =~ "blocked IP"
      assert response["error"]["details"] =~ "private or local"
    end

    test "returns proper error for GIF format", %{conn: conn} do
      mock_ingestor = fn _url, _opts ->
        {:error, :gif_not_supported}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "https://example.com/animation.gif",
          "platform" => "tiktok"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "gif_not_supported"
      assert response["error"]["message"] =~ "GIF"
      assert response["error"]["details"] =~ "PNG, JPEG"
    end

    test "returns proper error for network fetch failure", %{conn: conn} do
      mock_ingestor = fn _url, _opts ->
        {:error, :fetch_failed}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "https://unreachable.example.com/image.png",
          "platform" => "threads"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "image_fetch_failed"
      assert response["error"]["message"] =~ "Failed to fetch"
      assert response["error"]["details"] =~ "Network error"
    end

    test "returns proper error for DNS resolution failure", %{conn: conn} do
      mock_ingestor = fn _url, _opts ->
        {:error, :dns_failed}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "https://nonexistent-xyz-domain.com/image.png",
          "platform" => "linkedin"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "dns_resolution_failed"
      assert response["error"]["message"] =~ "resolve"
      assert response["error"]["details"] =~ "DNS"
    end

    test "returns proper error for HTTP status errors", %{conn: conn} do
      mock_ingestor = fn _url, _opts ->
        {:error, {:http_error, 404}}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "https://example.com/missing.png",
          "platform" => "instagram"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "http_error"
      assert response["error"]["message"] =~ "HTTP error"
      assert response["error"]["details"] =~ "404"
    end

    test "returns proper error for too many redirects", %{conn: conn} do
      mock_ingestor = fn _url, _opts ->
        {:error, :too_many_redirects}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "https://example.com/redirect-loop.png",
          "platform" => "x"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "too_many_redirects"
      assert response["error"]["message"] =~ "redirects"
      assert response["error"]["details"] =~ "exceeded"
    end

    test "returns proper error for invalid image format", %{conn: conn} do
      mock_ingestor = fn _url, _opts ->
        {:error, :invalid_format}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "https://example.com/document.pdf",
          "platform" => "tiktok"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "image_invalid_format"
      assert response["error"]["message"] =~ "Invalid or corrupted"
      assert response["error"]["details"] =~ "format"
    end

    test "returns proper error for invalid base64", %{conn: conn} do
      mock_ingestor = fn _data, _opts ->
        {:error, :invalid_base64}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_base64" => "not-valid-base64!@#$",
          "platform" => "threads"
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "image_base64_invalid"
      assert response["error"]["message"] =~ "Invalid base64"
      assert response["error"]["details"] =~ "raw base64"
    end

    test "fallback handles unknown errors gracefully", %{conn: conn} do
      mock_ingestor = fn _url, _opts ->
        {:error, :some_unknown_error}
      end

      Application.put_env(:sparkline, :image_ingestor_impl, __MODULE__.MockIngestor)
      Application.put_env(:sparkline, :mock_ingest_fn, mock_ingestor)

      on_exit(fn ->
        Application.delete_env(:sparkline, :image_ingestor_impl)
        Application.delete_env(:sparkline, :mock_ingest_fn)
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "image_url" => "https://example.com/image.png",
          "platform" => "linkedin"
        })

      assert json_response(conn, 500)
      response = json_response(conn, 500)

      assert response["error"]["code"] == "analysis_failed"
      assert response["error"]["message"] =~ "encountered an error"
    end
  end

  # Mock module for testing
  defmodule MockIngestor do
    def ingest(url_or_data, opts) do
      # Call the mock function from application env
      case Application.get_env(:sparkline, :mock_ingest_fn) do
        # Default PNG bytes
        nil -> {:ok, <<137, 80, 78, 71>>}
        fun -> fun.(url_or_data, opts)
      end
    end
  end
end
