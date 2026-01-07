defmodule SparklineWeb.AppAnalyzeControllerTest do
  use SparklineWeb.ConnCase, async: false

  import Mox
  import Sparkline.TestHelpers

  setup :verify_on_exit!

  describe "POST /app/analyze" do
    setup do
      # Create a logged-in user session
      user = %{id: "user_123", email: "test@example.com"}

      conn =
        build_conn()
        |> init_test_session(%{})
        |> put_session(:user_token, "valid_token")
        |> assign(:current_user, user)

      {:ok, conn: conn}
    end

    test "analyzes text-only content successfully", %{conn: conn} do
      # Mock the analysis
      expect(Sparkline.MockAnalyzer, :analyze_core, fn _analysis ->
        {:ok,
         %{
           confidence_score: 0.85,
           distribution_simulation: %{viral_probability: 0.65},
           epistemic_metadata: %{epistemic_status: :high_confidence},
           weak_signals: [%{description: "trending topic"}],
           platform_gates: %{primary_platform: "x"},
           counterfactuals: %{scenarios: []}
         }}
      end)

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Great content for social media",
          "platform" => "x"
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :info) == "Analysis completed successfully"

      # Check session has results
      session_result = get_session(conn, :analysis_result)
      assert session_result.verdict == "Post with confidence"
      assert session_result.confidence == 0.85
      assert session_result.viral_potential == 0.65
    end

    test "analyzes content with image URL", %{conn: conn} do
      # Mock the ingestor to return image bytes
      expect(Sparkline.MockIngestor, :ingest, fn "https://example.com/image.jpg" ->
        {:ok, "fake_image_bytes"}
      end)

      # Mock vision analyzer
      expect(Sparkline.MockVisionAnalyzer, :analyze, fn _bytes, _opts ->
        {:ok, %{labels: ["cat", "pet"], confidence: 0.9}}
      end)

      # Mock core analyzer
      expect(Sparkline.MockAnalyzer, :analyze_core, fn _analysis ->
        {:ok,
         %{
           confidence_score: 0.9,
           distribution_simulation: %{viral_probability: 0.75},
           epistemic_metadata: %{epistemic_status: :high_confidence},
           weak_signals: [],
           platform_gates: %{},
           counterfactuals: %{scenarios: []}
         }}
      end)

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Check out this image!",
          "platform" => "instagram",
          "image_url" => "https://example.com/image.jpg"
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :info) == "Analysis completed successfully"
    end

    test "handles uploaded file with priority over URL", %{conn: conn} do
      upload = %Plug.Upload{
        path: "test/fixtures/sample.jpg",
        content_type: "image/jpeg",
        filename: "sample.jpg"
      }

      # Create a temporary test file
      File.mkdir_p!("test/fixtures")
      File.write!("test/fixtures/sample.jpg", "fake_image_content")

      # Mock vision analyzer
      expect(Sparkline.MockVisionAnalyzer, :analyze, fn _bytes, _opts ->
        {:ok, %{labels: ["nature", "landscape"], confidence: 0.95}}
      end)

      # Mock core analyzer
      expect(Sparkline.MockAnalyzer, :analyze_core, fn _analysis ->
        {:ok,
         %{
           confidence_score: 0.88,
           distribution_simulation: %{viral_probability: 0.7},
           epistemic_metadata: %{epistemic_status: :moderate_confidence},
           weak_signals: [],
           platform_gates: %{},
           counterfactuals: %{scenarios: []}
         }}
      end)

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Beautiful landscape",
          "platform" => "instagram",
          "image" => upload,
          # Should be ignored
          "image_url" => "https://example.com/ignored.jpg"
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :info) == "Analysis completed successfully"

      session_result = get_session(conn, :analysis_result)
      assert session_result.verdict == "Consider improvements"

      # Cleanup
      File.rm!("test/fixtures/sample.jpg")
    end

    test "rejects invalid file types", %{conn: conn} do
      upload = %Plug.Upload{
        path: "test/fixtures/sample.gif",
        content_type: "image/gif",
        filename: "sample.gif"
      }

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Content with invalid image",
          "platform" => "x",
          "image" => upload
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :error) == "Only PNG, JPEG, and WebP images are supported"
    end

    test "handles file size limits", %{conn: conn} do
      upload = %Plug.Upload{
        path: "test/fixtures/large.jpg",
        content_type: "image/jpeg",
        filename: "large.jpg"
      }

      # Create a large file (simulated)
      File.mkdir_p!("test/fixtures")
      # Simulate a file that's too large (over 10MB)
      File.write!("test/fixtures/large.jpg", String.duplicate("x", 11_000_000))

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Content with large image",
          "platform" => "x",
          "image" => upload
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :error) == "File size exceeds maximum allowed"

      # Cleanup
      File.rm!("test/fixtures/large.jpg")
    end

    test "falls back to text-only when image URL fails", %{conn: conn} do
      # Mock failed image fetch
      expect(Sparkline.MockIngestor, :ingest, fn "https://broken.com/404.jpg" ->
        {:error, :not_found}
      end)

      # Mock text-only analysis
      expect(Sparkline.MockAnalyzer, :analyze_core, fn _analysis ->
        {:ok,
         %{
           confidence_score: 0.75,
           distribution_simulation: %{viral_probability: 0.5},
           epistemic_metadata: %{epistemic_status: :moderate_confidence},
           weak_signals: [],
           platform_gates: %{},
           counterfactuals: %{scenarios: []}
         }}
      end)

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Content with broken image URL",
          "platform" => "linkedin",
          "image_url" => "https://broken.com/404.jpg"
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :info) == "Analysis completed successfully"

      session_result = get_session(conn, :analysis_result)
      assert session_result.confidence == 0.75
    end

    test "validates content is required", %{conn: conn} do
      # Mock to ensure validation happens before analysis
      expect(Sparkline.MockAnalyzer, :analyze_core, 0, fn _analysis ->
        {:ok, %{}}
      end)

      conn =
        post(conn, "/app/analyze", %{
          "content" => "",
          "platform" => "x"
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :error) == "Content is required and must be non-empty"
    end

    test "handles analysis errors gracefully", %{conn: conn} do
      # Mock analysis failure
      expect(Sparkline.MockAnalyzer, :analyze_core, fn _analysis ->
        {:error, :analysis_failed}
      end)

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Content that fails analysis",
          "platform" => "x"
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :error) == "Analysis failed. Please try again."
    end

    test "requires authentication", %{conn: _conn} do
      # Create unauthenticated connection
      unauth_conn = build_conn()

      unauth_conn =
        post(unauth_conn, "/app/analyze", %{
          "content" => "Test content",
          "platform" => "x"
        })

      assert redirected_to(unauth_conn) == "/auth/log-in"
      assert get_flash(unauth_conn, :error) == "You must be logged in to access this page"
    end
  end
end
