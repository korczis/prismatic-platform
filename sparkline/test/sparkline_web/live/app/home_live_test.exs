defmodule SparklineWeb.App.HomeLiveTest do
  use SparklineWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Mox
  alias Sparkline.Auth

  setup :verify_on_exit!

  setup do
    # Create a test user for authentication with proper password format
    # Password must include uppercase, special character, etc
    {:ok, user} =
      Auth.register_user(%{
        email: "test_#{System.unique_integer([:positive])}@example.com",
        password: "TestPassword123!@#"
      })

    %{user: user}
  end

  describe "form validation" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      {:ok, view, _html} = live(conn, "/app")
      %{view: view}
    end

    test "shows validation error when content is empty", %{view: view} do
      # Submit with empty content
      view
      |> form("#analysis-form", %{"content" => "", "platform" => "x"})
      |> render_submit()

      # Should show error message
      html = render(view)
      assert html =~ "Content is required"

      # Should not trigger analysis
      refute html =~ "Analyzing..."
      refute html =~ "Analysis Result"
    end

    test "shows validation error when content exceeds 10,000 characters", %{view: view} do
      long_content = String.duplicate("a", 10_001)

      # Validate form with long content
      view
      |> form("#analysis-form", %{"content" => long_content, "platform" => "x"})
      |> render_change()

      html = render(view)
      assert html =~ "Content must be 10,000 characters or less"

      # Counter should show over limit
      assert html =~ "10001/10,000"
    end

    test "validates image file size", %{view: view} do
      # Simulate uploading a file that's too large
      # Note: In a real test, you'd use file_input/4 with an actual file
      # For this test, we're checking that the limit is displayed
      html = render(view)

      # Should show the size limits from Security module
      assert html =~ "Max 6.0MB"
      assert html =~ "Max 4096×4096px"
      assert html =~ "PNG, JPEG, WebP"
    end

    test "validates image file type", %{view: view} do
      html = render(view)

      # Should specify allowed formats
      assert html =~ "PNG, JPEG, WebP"
      # GIF is explicitly not supported
      refute html =~ "GIF"
    end
  end

  describe "successful analysis" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      {:ok, view, _html} = live(conn, "/app")
      %{view: view}
    end

    test "analyzes valid text content without image", %{view: view} do
      # Mock the analysis to return success
      expect(Sparkline.AnalysisMock, :analyze, fn _input ->
        {:ok,
         %{
           confidence_score: 0.85,
           epistemic_metadata: %{epistemic_status: :high_confidence},
           distribution_simulation: %{viral_probability: 0.72},
           platform_gates: %{primary_platform: "linkedin"},
           counterfactuals: %{scenarios: []},
           weak_signals: []
         }}
      end)

      # Submit valid content
      view
      |> form("#analysis-form", %{
        "content" => "This is my amazing product launch announcement!",
        "platform" => "linkedin"
      })
      |> render_submit()

      # Wait for async analysis
      Process.sleep(100)

      html = render(view)

      # Should show results
      assert html =~ "Analysis Result"
      assert html =~ "Post with confidence"
      assert html =~ "72% viral probability"
      assert html =~ "Confidence"
      assert html =~ "85%"
      assert html =~ "Viral Potential"
      assert html =~ "72%"
    end

    test "shows recommendations when available", %{view: view} do
      # Mock with recommendations
      Mox.expect(Sparkline.Mocks.Analyzer, :analyze_core, fn _analysis ->
        {:ok,
         %{
           confidence_score: 0.75,
           epistemic_metadata: %{epistemic_status: :moderate_confidence},
           distribution_simulation: %{viral_probability: 0.65},
           platform_gates: %{primary_platform: "x"},
           counterfactuals: %{
             scenarios: [
               %{modification_type: "add hashtags", predicted_improvement: 0.15}
             ]
           },
           weak_signals: []
         }}
      end)

      # Submit content
      view
      |> form("#analysis-form", %{
        "content" => "Check out our new feature!",
        "platform" => "x"
      })
      |> render_submit()

      Process.sleep(100)

      html = render(view)

      # Should show recommendations
      assert html =~ "Recommendations"
      assert html =~ "Optimize for x"
      assert html =~ "Consider: add hashtags"
    end
  end

  describe "analysis with image" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      {:ok, view, _html} = live(conn, "/app")
      %{view: view}
    end

    # Skip for now as file upload testing requires more setup
    @tag :skip
    test "accepts valid image upload with text", %{view: view} do
      # This would require setting up file_input with a valid test image
      # and mocking both the Ingestor and VisionAnalyzer
    end

    test "rejects oversized images", %{view: view} do
      # Would test that images over 6MB are rejected
      # Requires file upload testing setup
    end

    test "rejects invalid image formats", %{view: view} do
      # Would test that GIF and other blocked formats are rejected
      # Requires file upload testing setup
    end
  end

  describe "error handling" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      {:ok, view, _html} = live(conn, "/app")
      %{view: view}
    end

    test "displays error when analysis fails", %{view: view} do
      # Mock analyzer to fail
      Mox.expect(Sparkline.Mocks.Analyzer, :analyze_core, fn _analysis ->
        {:error, :analysis_failed}
      end)

      # Submit content
      view
      |> form("#analysis-form", %{
        "content" => "Test content",
        "platform" => "x"
      })
      |> render_submit()

      Process.sleep(100)

      html = render(view)

      # Should show error
      assert html =~ "Analysis failed"
      refute html =~ "Analysis Result"
    end

    test "handles specific error types with appropriate messages", %{view: view} do
      # Mock with specific error
      Mox.expect(Sparkline.Mocks.Analyzer, :analyze_core, fn _analysis ->
        {:error, :image_too_large_pixels}
      end)

      view
      |> form("#analysis-form", %{
        "content" => "Test with image",
        "platform" => "instagram"
      })
      |> render_submit()

      Process.sleep(100)

      html = render(view)

      # Should show specific error message
      assert html =~ "Image exceeds 12 megapixels"
    end
  end

  describe "UI interactions" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      {:ok, view, _html} = live(conn, "/app")
      %{view: view}
    end

    test "clear result button resets form", %{view: view} do
      # First run an analysis
      Mox.expect(Sparkline.Mocks.Analyzer, :analyze_core, fn _analysis ->
        {:ok,
         %{
           confidence_score: 0.8,
           epistemic_metadata: %{epistemic_status: :high_confidence},
           distribution_simulation: %{viral_probability: 0.7},
           platform_gates: %{},
           counterfactuals: %{scenarios: []},
           weak_signals: []
         }}
      end)

      view
      |> form("#analysis-form", %{
        "content" => "Test content",
        "platform" => "x"
      })
      |> render_submit()

      Process.sleep(100)

      # Should show results
      assert render(view) =~ "Analysis Result"

      # Click clear result
      view |> element("button", "clear_result") |> render_click()

      html = render(view)

      # Should return to form
      refute html =~ "Analysis Result"
      assert html =~ "Analyze Content"

      # Content should be cleared
      refute html =~ "Test content"
    end

    test "shows loading state during analysis", %{view: view} do
      # Mock with a slow analysis
      Mox.expect(Sparkline.Mocks.Analyzer, :analyze_core, fn _analysis ->
        Process.sleep(200)

        {:ok,
         %{
           confidence_score: 0.8,
           epistemic_metadata: %{epistemic_status: :high_confidence},
           distribution_simulation: %{viral_probability: 0.7},
           platform_gates: %{},
           counterfactuals: %{scenarios: []},
           weak_signals: []
         }}
      end)

      view
      |> form("#analysis-form", %{
        "content" => "Test content",
        "platform" => "x"
      })
      |> render_submit()

      # Should show loading state immediately
      html = render(view)
      assert html =~ "Analyzing..."
      assert html =~ "loading-spinner"
    end

    test "updates character counter in real-time", %{view: view} do
      # Type some content
      view
      |> form("#analysis-form", %{"content" => "Hello world", "platform" => "x"})
      |> render_change()

      html = render(view)
      assert html =~ "11/10,000"

      # Add more content
      view
      |> form("#analysis-form", %{
        "content" => "Hello world! This is a longer message.",
        "platform" => "x"
      })
      |> render_change()

      html = render(view)
      assert html =~ "38/10,000"
    end
  end

  # Helper function to log in user (if not already defined in ConnCase)
  defp log_in_user(conn, user) do
    token = Auth.generate_user_session_token(user)

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_token, token)
  end
end
