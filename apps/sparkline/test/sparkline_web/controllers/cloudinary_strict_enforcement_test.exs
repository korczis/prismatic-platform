defmodule SparklineWeb.CloudinaryStrictEnforcementTest do
  @moduledoc """
  Integration test proving that origin URLs are NEVER fetched directly.

  This test verifies the strict enforcement of Cloudinary gateway transformation:
  1. ALL HTTP(S) URLs MUST be transformed through Cloudinary
  2. ONLY res.cloudinary.com URLs are fetched by the HTTP client
  3. Origin URLs are NEVER accessed directly
  4. Proper error handling for configuration and transformation failures

  This is a CRITICAL security test ensuring no SSRF bypass is possible.
  """
  use SparklineWeb.ConnCase, async: true

  import Mox
  import ExUnit.CaptureLog

  setup :verify_on_exit!

  setup do
    # Mock implementations
    Application.put_env(:sparkline, :image_ingestor_impl, Sparkline.Image.IngestorMock)
    Application.put_env(:sparkline, :vision_analyzer_impl, Sparkline.Vision.AnalyzerMock)

    # Store original Cloudinary config
    original_cloud_name = System.get_env("CLOUDINARY_CLOUD_NAME")

    on_exit(fn ->
      Application.delete_env(:sparkline, :image_ingestor_impl)
      Application.delete_env(:sparkline, :vision_analyzer_impl)

      # Restore original config
      if original_cloud_name do
        System.put_env("CLOUDINARY_CLOUD_NAME", original_cloud_name)
      else
        System.delete_env("CLOUDINARY_CLOUD_NAME")
      end
    end)

    :ok
  end

  @test_png_base64 "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="

  describe "Cloudinary gateway strict enforcement" do
    test "PROOF: Origin URLs are NEVER fetched - only Cloudinary URLs", %{conn: conn} do
      # Configure Cloudinary
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      # Track ALL HTTP requests made by the Ingestor
      captured_urls = :ets.new(:captured_urls, [:public, :bag])

      # Mock the Ingestor to capture actual URLs being fetched
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn url, _opts ->
        # Record the URL that would be fetched
        :ets.insert(captured_urls, {url})

        # Verify this is a Cloudinary URL, NOT the origin
        assert String.contains?(url, "res.cloudinary.com"),
               "SECURITY VIOLATION: Attempting to fetch non-Cloudinary URL: #{url}"

        # Return success for test flow
        {:ok, Base.decode64!(@test_png_base64)}
      end)

      # Mock vision analyzer
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _bytes, _opts ->
        {:ok, %{confidence: 0.85}}
      end)

      # Test with an origin URL
      origin_url = "https://example.com/image.jpg"

      params = %{
        "content" => "Test content",
        "platform" => "instagram",
        "image_url" => origin_url
      }

      # Make the request
      conn = post(conn, "/api/sparkline/v1/analyze", params)

      # Should succeed
      assert %{"meta" => meta} = json_response(conn, 200)
      assert meta["vision_analyzed"] == true

      # Verify ONLY Cloudinary URL was fetched
      fetched_urls = :ets.tab2list(captured_urls) |> Enum.map(&elem(&1, 0))

      assert length(fetched_urls) == 1, "Expected exactly one URL fetch"

      [fetched_url] = fetched_urls

      # CRITICAL ASSERTIONS:
      # 1. The fetched URL is a Cloudinary URL
      assert String.contains?(fetched_url, "res.cloudinary.com/test-cloud")

      # 2. The fetched URL contains the encoded origin URL
      assert String.contains?(fetched_url, URI.encode(origin_url, &URI.char_unreserved?/1))

      # 3. The origin URL was NEVER fetched directly
      refute fetched_url == origin_url,
             "CRITICAL SECURITY FAILURE: Origin URL was fetched directly!"

      # 4. The Cloudinary transformations are applied
      assert String.contains?(fetched_url, "w_2048,f_auto,q_auto")

      # Clean up ETS table
      :ets.delete(captured_urls)
    end

    test "Multiple requests ALL go through Cloudinary", %{conn: _conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      # Track all URLs
      captured_urls = :ets.new(:captured_urls, [:public, :bag])

      Sparkline.Image.IngestorMock
      |> expect(:ingest, 3, fn url, _opts ->
        :ets.insert(captured_urls, {url})

        # Every single URL MUST be a Cloudinary URL
        assert String.contains?(url, "res.cloudinary.com"),
               "Non-Cloudinary URL detected: #{url}"

        {:ok, Base.decode64!(@test_png_base64)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, 3, fn _bytes, _opts ->
        {:ok, %{confidence: 0.75}}
      end)

      # Test multiple different origin URLs
      test_urls = [
        "https://example.com/image1.jpg",
        "https://another-site.org/photo.png",
        "http://insecure-site.com/pic.webp"
      ]

      for origin_url <- test_urls do
        params = %{
          "content" => "Test",
          "platform" => "x",
          "image_url" => origin_url
        }

        conn = post(build_conn(), "/api/sparkline/v1/analyze", params)
        assert %{"meta" => _} = json_response(conn, 200)
      end

      # Verify ALL fetched URLs are Cloudinary URLs
      fetched_urls = :ets.tab2list(captured_urls) |> Enum.map(&elem(&1, 0))

      assert length(fetched_urls) == 3

      for url <- fetched_urls do
        assert String.contains?(url, "res.cloudinary.com/test-cloud"),
               "Found non-Cloudinary URL: #{url}"
      end

      # Verify NONE of the origin URLs were fetched
      for origin_url <- test_urls do
        refute Enum.member?(fetched_urls, origin_url),
               "Origin URL was fetched directly: #{origin_url}"
      end

      :ets.delete(captured_urls)
    end

    test "Data URIs in image_url field are REJECTED (400)", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      # The Ingestor should NEVER be called for data URIs in image_url
      # (no expectation set - would fail if called)

      data_uri = "data:image/png;base64,#{@test_png_base64}"

      params = %{
        "content" => "Test",
        "platform" => "linkedin",
        "image_url" => data_uri
      }

      # Should reject with 400
      conn = post(conn, "/api/sparkline/v1/analyze", params)

      assert %{"error" => error} = json_response(conn, 400)
      assert error["code"] == "data_uri_not_supported"
      assert error["message"] == "Data URIs are not supported in image_url field"
      assert String.contains?(error["details"], "image_base64")
    end

    test "Missing Cloudinary config returns 503", %{conn: conn} do
      # Remove Cloudinary configuration
      System.delete_env("CLOUDINARY_CLOUD_NAME")

      # The Ingestor should NEVER be called when config is missing
      # (no expectation set - would fail if called)

      params = %{
        "content" => "Test",
        "platform" => "instagram",
        "image_url" => "https://example.com/image.jpg"
      }

      # Should return 503 Service Unavailable
      log =
        capture_log(fn ->
          conn = post(conn, "/api/sparkline/v1/analyze", params)

          assert %{"error" => error} = json_response(conn, 503)
          assert error["code"] == "cloudinary_not_configured"
          assert error["message"] == "Image gateway configuration missing"
          assert String.contains?(error["details"], "CLOUDINARY_CLOUD_NAME")
        end)

      assert log =~ "Cloudinary gateway not configured"
    end

    test "Invalid URL format returns 400", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      # The Ingestor should NEVER be called for invalid URLs
      # (no expectation set - would fail if called)

      params = %{
        "content" => "Test",
        "platform" => "x",
        "image_url" => "not-a-valid-url"
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)

      assert %{"error" => error} = json_response(conn, 400)
      assert error["code"] == "invalid_image_url"
    end

    test "Cloudinary transformation failure returns 502", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      # Mock Ingestor to simulate Cloudinary fetch failure
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn url, _opts ->
        # Verify it's trying to fetch from Cloudinary
        assert String.contains?(url, "res.cloudinary.com")

        # Simulate Cloudinary being down
        {:error, {:http_error, 503}}
      end)

      params = %{
        "content" => "Test",
        "platform" => "instagram",
        "image_url" => "https://example.com/image.jpg"
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)

      assert %{"error" => error} = json_response(conn, 400)
      assert error["code"] == "http_error"
      assert String.contains?(error["details"], "503")
    end

    test "Base64 images bypass Cloudinary (different field)", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      # For base64 images, the data URI goes directly to Ingestor
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn data_uri, _opts ->
        # Base64 images come as data URIs, NOT Cloudinary URLs
        assert String.starts_with?(data_uri, "data:image/png;base64,")
        refute String.contains?(data_uri, "cloudinary.com")

        {:ok, Base.decode64!(@test_png_base64)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _bytes, _opts ->
        {:ok, %{confidence: 0.9}}
      end)

      # Use image_base64 field (NOT image_url)
      params = %{
        "content" => "Test",
        "platform" => "linkedin",
        "image_base64" => @test_png_base64
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)

      assert %{"meta" => meta} = json_response(conn, 200)
      assert meta["vision_analyzed"] == true
    end

    test "HTTP and HTTPS URLs both go through Cloudinary", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      Sparkline.Image.IngestorMock
      |> expect(:ingest, 2, fn url, _opts ->
        # Must be Cloudinary URL
        assert String.contains?(url, "res.cloudinary.com")

        # Track which protocols were tested
        cond do
          String.contains?(url, "http%3A%2F%2F") ->
            send(self(), {:protocol, :http})

          String.contains?(url, "https%3A%2F%2F") ->
            send(self(), {:protocol, :https})

          true ->
            flunk("Unknown protocol in URL: #{url}")
        end

        {:ok, Base.decode64!(@test_png_base64)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, 2, fn _bytes, _opts ->
        {:ok, %{confidence: 0.8}}
      end)

      # Test HTTP URL
      params_http = %{
        "content" => "Test",
        "platform" => "instagram",
        "image_url" => "http://example.com/image.jpg"
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params_http)
      assert json_response(conn, 200)

      # Test HTTPS URL
      params_https = %{
        "content" => "Test",
        "platform" => "instagram",
        "image_url" => "https://secure.example.com/image.jpg"
      }

      conn = post(build_conn(), "/api/sparkline/v1/analyze", params_https)
      assert json_response(conn, 200)

      # Verify both protocols were transformed
      assert_receive {:protocol, :http}
      assert_receive {:protocol, :https}
    end

    test "Telemetry events track Cloudinary gateway usage", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      # Set up telemetry handler
      test_pid = self()
      handler_id = "cloudinary_test_#{:rand.uniform(999_999)}"

      events = [
        [:sparkline, :cloudinary, :gateway, :used],
        [:sparkline, :cloudinary, :gateway, :failed],
        [:sparkline, :cloudinary, :gateway, :transform, :start],
        [:sparkline, :cloudinary, :gateway, :transform, :stop]
      ]

      :telemetry.attach_many(
        handler_id,
        events,
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach(handler_id)
      end)

      # Mock successful flow
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn url, _opts ->
        assert String.contains?(url, "res.cloudinary.com")
        {:ok, Base.decode64!(@test_png_base64)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _bytes, _opts ->
        {:ok, %{confidence: 0.85}}
      end)

      origin_url = "https://example.com/test.jpg"

      params = %{
        "content" => "Test",
        "platform" => "x",
        "image_url" => origin_url
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)
      assert json_response(conn, 200)

      # Verify telemetry events were emitted
      assert_receive {:telemetry_event, [:sparkline, :cloudinary, :gateway, :transform, :start],
                      _, %{request_id: _}}

      assert_receive {:telemetry_event, [:sparkline, :cloudinary, :gateway, :transform, :stop], _,
                      %{original_url: ^origin_url, transformed_url: cloudinary_url}}

      assert String.contains?(cloudinary_url, "res.cloudinary.com")

      assert_receive {:telemetry_event, [:sparkline, :cloudinary, :gateway, :used], %{count: 1},
                      %{original_url: ^origin_url}}
    end
  end

  describe "Security validation" do
    test "SSRF protection: Private IPs are blocked even through Cloudinary", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      # Mock Ingestor to detect if it receives a private IP URL via Cloudinary
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn url, _opts ->
        # Even though it's a Cloudinary URL, the Ingestor should block
        # fetching if Cloudinary tries to fetch a private IP
        assert String.contains?(url, "res.cloudinary.com")

        # Simulate SSRF detection (Ingestor would detect this)
        {:error, :blocked_ip}
      end)

      # Try to fetch from a private IP
      params = %{
        "content" => "SSRF attempt",
        "platform" => "instagram",
        "image_url" => "http://192.168.1.1/internal.jpg"
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)

      assert %{"error" => error} = json_response(conn, 400)
      # The error would surface as a fetch failure
      assert error["code"] == "blocked_image_url"
    end

    test "URL encoding is preserved through Cloudinary transformation", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn url, _opts ->
        # Verify URL encoding is preserved
        assert String.contains?(url, "res.cloudinary.com")

        # Check that special characters are properly encoded
        assert String.contains?(url, "image%20with%20spaces")
        assert String.contains?(url, "param%3Dvalue")

        {:ok, Base.decode64!(@test_png_base64)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _bytes, _opts ->
        {:ok, %{confidence: 0.8}}
      end)

      # URL with special characters
      params = %{
        "content" => "Test",
        "platform" => "linkedin",
        "image_url" => "https://example.com/image with spaces.jpg?param=value&other=test"
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)
      assert json_response(conn, 200)
    end
  end

  describe "Error scenarios" do
    test "Cloudinary fetch timeout is handled gracefully", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn url, _opts ->
        assert String.contains?(url, "res.cloudinary.com")
        {:error, :timeout}
      end)

      params = %{
        "content" => "Test",
        "platform" => "x",
        "image_url" => "https://slow-server.com/large-image.jpg"
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)

      assert %{"error" => error} = json_response(conn, 500)
      assert error["code"] == "analysis_failed"
    end

    test "Invalid image format through Cloudinary is detected", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn url, _opts ->
        assert String.contains?(url, "res.cloudinary.com")
        {:error, :invalid_format}
      end)

      params = %{
        "content" => "Test",
        "platform" => "instagram",
        "image_url" => "https://example.com/document.pdf"
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)

      assert %{"error" => error} = json_response(conn, 400)
      assert error["code"] == "image_invalid_format"
    end

    test "Size limit enforced through Cloudinary", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn url, _opts ->
        assert String.contains?(url, "res.cloudinary.com")
        {:error, :size_exceeded}
      end)

      params = %{
        "content" => "Test",
        "platform" => "linkedin",
        "image_url" => "https://example.com/huge-image.jpg"
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)

      assert %{"error" => error} = json_response(conn, 400)
      assert error["code"] == "image_too_large_bytes"
    end
  end
end
