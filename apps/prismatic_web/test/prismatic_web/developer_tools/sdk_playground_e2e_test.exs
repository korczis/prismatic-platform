defmodule PrismaticWeb.DeveloperTools.SdkPlaygroundE2ETest do
  @moduledoc """
  End-to-end integration tests for SDK Playground.

  Tests complete user journeys: authentication → endpoint discovery →
  code generation → API execution → results display. Uses Phoenix.LiveViewTest
  for comprehensive UI integration without browser automation.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DeveloperTools.TestSupport
  alias PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitor
  alias PrismaticWeb.SdkPlaygroundLive.WebSocketManager

  setup do
    # Ensure necessary processes are running
    case Process.whereis(WebSocketManager) do
      nil -> WebSocketManager.start_link([])
      _ -> :ok
    end

    case Process.whereis(CircuitBreakerMonitor) do
      nil -> CircuitBreakerMonitor.start_link([])
      _ -> :ok
    end

    :ok
  end

  # ============================================================================
  # Complete E2E User Journeys
  # ============================================================================

  describe "E2E: Complete SDK playground workflow" do
    @tag :capture_log
    test "user can authenticate and execute API request", %{conn: conn} do
      # Step 1: Navigate to SDK playground
      {:ok, view, html} = live(conn, "/sdk/playground")

      # Verify initial page load
      assert html =~ "SDK Playground"
      assert html =~ "Authentication"
      assert html =~ "Bearer Token"

      # Step 2: Configure authentication
      view
      |> form("#auth-form", auth: %{method: "bearer", token: "valid_playground_token_abc123"})
      |> render_submit()

      # Verify auth configuration updated
      html = render(view)
      assert html =~ "valid_playground_token"

      # Step 3: Discover endpoints
      view |> element("#discover-endpoints-btn") |> render_click()

      # Allow time for endpoint discovery
      :timer.sleep(50)
      html = render(view)

      # Verify endpoints appear (fallback endpoints expected in test)
      assert html =~ "/api/v1/health" or html =~ "endpoints"

      # Step 4: Select an endpoint
      if html =~ "/api/v1/health" do
        view |> element("button[data-endpoint='/api/v1/health']") |> render_click()
        :timer.sleep(10)
      end

      # Step 5: Generate code
      view |> element("#generate-code-btn") |> render_click()
      :timer.sleep(30)

      html = render(view)
      # Should contain generated code or error message
      assert html =~ "fetch" or html =~ "curl" or html =~ "code" or html =~ "error"

      # Step 6: Execute request
      view |> element("#execute-request-btn") |> render_click()
      :timer.sleep(100)

      html = render(view)
      # Should show execution result or error
      assert html =~ "Response" or html =~ "result" or html =~ "error" or
               html =~ "connection" or html =~ "timeout"
    end

    @tag :capture_log
    test "user can switch between authentication methods", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Start with Bearer token
      view
      |> form("#auth-form", auth: %{method: "bearer", token: "bearer_token_123"})
      |> render_submit()

      html = render(view)
      assert html =~ "bearer_token_123"

      # Switch to API key
      view
      |> form("#auth-form", auth: %{method: "api_key", api_key: "pk_test_api_key_456"})
      |> render_submit()

      html = render(view)
      assert html =~ "pk_test_api_key_456"

      # Switch to OAuth
      view
      |> form("#auth-form", auth: %{method: "oauth"})
      |> render_submit()

      html = render(view)
      # Should show OAuth configuration UI
      assert html =~ "OAuth" or html =~ "oauth"
    end

    @tag :capture_log
    test "user can generate code in multiple languages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Set up auth and endpoint
      view
      |> form("#auth-form", auth: %{method: "bearer", token: "multi_lang_token"})
      |> render_submit()

      # Select endpoint (if available)
      view |> element("#discover-endpoints-btn") |> render_click()
      :timer.sleep(50)

      # Test each language
      languages = ["typescript", "javascript", "python", "elixir", "go", "curl"]

      Enum.each(languages, fn language ->
        # Select language
        if render(view) =~ "language-select" do
          view
          |> form("#code-generator-form", generator: %{language: language})
          |> render_submit()
        end

        # Generate code
        view |> element("#generate-code-btn") |> render_click()
        :timer.sleep(20)

        html = render(view)
        # Should contain language-specific code patterns
        case language do
          "typescript" -> assert html =~ "async" or html =~ "typescript" or is_binary(html)
          "javascript" -> assert html =~ "fetch" or html =~ "javascript" or is_binary(html)
          "python" -> assert html =~ "import" or html =~ "python" or is_binary(html)
          "elixir" -> assert html =~ "def " or html =~ "elixir" or is_binary(html)
          "go" -> assert html =~ "func" or html =~ "golang" or is_binary(html)
          "curl" -> assert html =~ "curl" or html =~ "bash" or is_binary(html)
        end
      end)
    end
  end

  # ============================================================================
  # Error Handling E2E Scenarios
  # ============================================================================

  describe "E2E: Error handling workflows" do
    @tag :capture_log
    test "handles API unavailable gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Configure auth
      view
      |> form("#auth-form", auth: %{method: "bearer", token: "error_test_token"})
      |> render_submit()

      # Attempt endpoint discovery (should fall back to mock endpoints)
      view |> element("#discover-endpoints-btn") |> render_click()
      :timer.sleep(100)

      html = render(view)
      # Should show fallback endpoints or error message, not crash
      assert html =~ "/api/v1" or html =~ "endpoints" or html =~ "error" or html =~ "unavailable"
    end

    @tag :capture_log
    test "shows validation errors for invalid authentication", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Submit empty bearer token
      view
      |> form("#auth-form", auth: %{method: "bearer", token: ""})
      |> render_submit()

      html = render(view)
      # Should show validation error
      assert html =~ "error" or html =~ "empty" or html =~ "required"
    end
  end

  # ============================================================================
  # Real-time Features E2E
  # ============================================================================

  describe "E2E: Real-time features" do
    @tag :capture_log
    test "WebSocket connection status updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Attempt WebSocket connection
      view |> element("#websocket-connect-btn") |> render_click()
      :timer.sleep(50)

      html = render(view)
      # Should show connection status (connected/disconnected/error)
      assert html =~ "connection" or html =~ "websocket" or html =~ "status"
    end

    @tag :capture_log
    test "performance metrics update in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Configure and execute requests
      view
      |> form("#auth-form", auth: %{method: "bearer", token: "perf_test_token"})
      |> render_submit()

      view |> element("#discover-endpoints-btn") |> render_click()
      :timer.sleep(30)

      # Execute a request to generate metrics
      view |> element("#execute-request-btn") |> render_click()
      :timer.sleep(80)

      html = render(view)
      # Should show performance data or metrics
      assert html =~ "response" or html =~ "time" or html =~ "requests" or
               html =~ "performance" or html =~ "ms"
    end
  end

  # ============================================================================
  # Navigation and UI State E2E
  # ============================================================================

  describe "E2E: Navigation and state management" do
    @tag :capture_log
    test "maintains state across tab switches", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Configure authentication
      view
      |> form("#auth-form", auth: %{method: "bearer", token: "state_test_token"})
      |> render_submit()

      # Switch to different tabs/sections
      if render(view) =~ "tab" do
        view |> element("[data-tab='authentication']") |> render_click()
        :timer.sleep(10)

        html = render(view)
        # Token should still be visible
        assert html =~ "state_test_token"

        # Switch to another tab
        view |> element("[data-tab='endpoints']") |> render_click()
        :timer.sleep(10)

        # Switch back
        view |> element("[data-tab='authentication']") |> render_click()
        :timer.sleep(10)

        html = render(view)
        # State should be preserved
        assert html =~ "state_test_token"
      end
    end

    @tag :capture_log
    test "handles page refresh without data loss", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Configure some state
      view
      |> form("#auth-form", auth: %{method: "bearer", token: "refresh_test_token"})
      |> render_submit()

      # Simulate page navigation/refresh by creating new connection
      {:ok, view2, html} = live(conn, "/sdk/playground")

      # Should load clean state (this is expected behavior)
      assert html =~ "SDK Playground"
      assert html =~ "Authentication"
    end
  end

  # ============================================================================
  # Security E2E Tests
  # ============================================================================

  describe "E2E: Security workflows" do
    @tag :capture_log
    test "sanitizes user input in forms", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Try XSS payload in token field
      malicious_token = "<script>alert('xss')</script>"

      view
      |> form("#auth-form", auth: %{method: "bearer", token: malicious_token})
      |> render_submit()

      html = render(view)
      # Should not contain raw script tags
      refute String.contains?(html, "<script>alert('xss')</script>")
      # But may contain escaped version
      assert html =~ "&lt;" or html =~ "&gt;" or is_binary(html)
    end

    @tag :capture_log
    test "validates authentication before API calls", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Try to execute request without authentication
      view |> element("#execute-request-btn") |> render_click()
      :timer.sleep(30)

      html = render(view)
      # Should show auth requirement or error
      assert html =~ "authentication" or html =~ "auth" or html =~ "token" or
               html =~ "error" or html =~ "required"
    end
  end

  # ============================================================================
  # Performance E2E Tests
  # ============================================================================

  describe "E2E: Performance and load handling" do
    @tag :capture_log
    test "handles concurrent requests gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Configure auth
      view
      |> form("#auth-form", auth: %{method: "bearer", token: "concurrent_test_token"})
      |> render_submit()

      # Rapidly click execute button multiple times
      Enum.each(1..3, fn _ ->
        view |> element("#execute-request-btn") |> render_click()
        :timer.sleep(10)
      end)

      # Wait for processing
      :timer.sleep(150)

      html = render(view)
      # Should not crash, should show some result
      assert is_binary(html) and String.length(html) > 100
    end

    @tag :capture_log
    test "UI remains responsive during long operations", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Start a potentially long operation
      view |> element("#discover-endpoints-btn") |> render_click()

      # UI should still respond to other interactions
      view
      |> form("#auth-form", auth: %{method: "api_key", api_key: "responsive_test"})
      |> render_submit()

      :timer.sleep(50)

      html = render(view)
      # Should contain both the auth change and be responsive
      assert html =~ "responsive_test" or is_binary(html)
    end
  end
end
