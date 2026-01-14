defmodule SparklineWeb.App.HomeLiveWebSocketTest do
  @moduledoc """
  Tests for WebSocket optimistic enablement in HomeLive.

  These tests verify the fix for the WebSocket detection issue where:
  - WebSocket detection was happening too early in mount/3
  - UI incorrectly blocked uploads with warnings
  - Transport mode was defaulting to :longpoll even when WebSocket was active

  The fix implements optimistic enablement: assume WebSocket available
  and only show errors if uploads actually fail at runtime.
  """
  use SparklineWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias Sparkline.Auth

  setup do
    # Create a test user with proper password requirements
    {:ok, user} =
      Auth.register_user(%{
        email: "websocket_test_#{System.unique_integer([:positive])}@example.com",
        password: "TestPassword123!@#"
      })

    %{user: user}
  end

  describe "WebSocket optimistic enablement" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      %{conn: conn}
    end

    test "mount sets websocket_available? to true (optimistic)", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/app")

      # Upload zone should always be visible (no blocking warnings)
      assert html =~ "Image (Optional)"
      assert html =~ "upload-zone"

      # Should NOT contain any WebSocket warning message
      refute html =~ "Image uploads require WebSocket"
      refute html =~ "longpoll"
      refute html =~ "WebSocket unavailable"
    end

    test "upload zone is always enabled without WebSocket check", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/app")

      # Upload input should be functional
      assert html =~ "phx-drop-target"

      # Should be able to interact with upload zone
      # (No disabled state from transport detection)
      refute html =~ ~r/disabled.*image.*upload/i
    end

    test "form can be rendered with content", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/app")

      html =
        lv
        |> form("#analysis-form", %{content: "Test content", platform: "x"})
        |> render_change()

      # Content should be updated
      assert html =~ "Test content"
    end
  end

  describe "no transport mode detection" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      %{conn: conn}
    end

    test "does not expose transport_mode in assigns", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/app")

      # There should be no references to transport_mode in the UI
      refute html =~ "transport_mode"
      refute html =~ ":longpoll"
      refute html =~ ":websocket"
    end

    test "no transport detection warning banner", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/app")

      # These warning messages should never appear
      refute html =~ "Image uploads require WebSocket"
      refute html =~ "connection using fallback"
      refute html =~ "Real-time upload progress"
    end
  end

  describe "upload UX scenarios" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      %{conn: conn}
    end

    test "scenario A: no image - analyze runs immediately", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/app")

      html =
        lv
        |> form("#analysis-form", %{content: "Scenario A test", platform: "x"})
        |> render_submit()

      assert html =~ "Analyzing" or html =~ "Analysis"
    end

    test "form submit works without image", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/app")

      html =
        lv
        |> form("#analysis-form", %{content: "Text only analysis content", platform: "linkedin"})
        |> render_submit()

      # Should immediately start analysis
      assert html =~ "Analyzing" or html =~ "Analysis Result" or html =~ "Verdict"
    end

    test "upload zone shows file size limits", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/app")

      # Should show the size limits from Security module
      assert html =~ "Max 6.0MB" or html =~ "6.0MB"
      assert html =~ "4096" or html =~ "4096×4096px"
    end
  end

  describe "analyze functionality" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      %{conn: conn}
    end

    test "analyze button is enabled with content", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/app")

      # Button should be present and not disabled initially
      assert html =~ "Analyze Content"
      refute html =~ ~r/disabled.*Analyze Content/s
    end

    test "platform selection changes correctly", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/app")

      html =
        lv
        |> form("#analysis-form", %{content: "Test", platform: "linkedin"})
        |> render_change()

      assert html =~ "selected=\"\">LinkedIn"
    end
  end

  # Helper function to log in user
  defp log_in_user(conn, user) do
    token = Auth.generate_user_session_token(user)

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_token, token)
  end
end
