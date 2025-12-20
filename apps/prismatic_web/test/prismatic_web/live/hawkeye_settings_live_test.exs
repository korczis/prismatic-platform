defmodule PrismaticWeb.HawkeyeSettingsLiveTest do
  @moduledoc """
  Tests for HAWKEYE Settings LiveView (Issue #293)

  Comprehensive tests for HAWKEYE configuration interface including:
  - Tab navigation (Tracking, Notifications, Integrations, Data & Privacy)
  - Form submissions for each settings section
  - API key generation
  - Settings persistence
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # Settings requires authentication
  setup [:register_and_log_in_user]

  describe "HAWKEYE Settings - Mount and Layout" do
    test "renders settings page with page title", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      assert html =~ "Settings"
      assert html =~ "Manage your HAWKEYE configuration"
    end

    test "displays 4-tab navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      assert html =~ "Tracking"
      assert html =~ "Notifications"
      assert html =~ "Integrations"
      assert html =~ "Data &amp; Privacy"
    end

    test "tracking tab is active by default", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      # Active tab styling
      assert html =~ "border-blue-500"
      assert html =~ "Tracking Configuration"
    end

    test "renders within HAWKEYE app layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      # Should have sidebar
      assert html =~ "HAWKEYE"
      assert html =~ "Visitor Intelligence"
    end
  end

  describe "HAWKEYE Settings - Tab Navigation" do
    test "switches to tracking section", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      html =
        view
        |> element("[phx-click=\"change_section\"][phx-value-section=\"tracking\"]")
        |> render_click()

      assert html =~ "Tracking Configuration"
    end

    test "switches to notifications section", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      html =
        view
        |> element("[phx-click=\"change_section\"][phx-value-section=\"notifications\"]")
        |> render_click()

      assert html =~ "Notification Preferences"
    end

    test "switches to integrations section", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      html =
        view
        |> element("[phx-click=\"change_section\"][phx-value-section=\"integrations\"]")
        |> render_click()

      assert html =~ "API &amp; Integrations"
      assert html =~ "Salesforce"
      assert html =~ "HubSpot"
    end

    test "switches to data privacy section", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      html =
        view
        |> element("[phx-click=\"change_section\"][phx-value-section=\"data\"]")
        |> render_click()

      assert html =~ "Data &amp; Privacy"
      assert html =~ "Data Retention"
    end

    test "active tab has highlighted styling", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      # Default active tab styling
      assert html =~ "border-blue-500"
    end
  end

  describe "HAWKEYE Settings - Tracking Configuration" do
    test "displays tracking code snippet", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      assert html =~ "Tracking Code"
      assert html =~ "hawkeye.yoursite.com/track.js"
      assert html =~ "HAWK-123456"
    end

    test "shows allowed domains textarea", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      assert html =~ "Allowed Domains"
      assert html =~ "example.com"
    end

    test "displays tracking options checkboxes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      assert html =~ "Track page views"
      assert html =~ "Track button clicks"
      assert html =~ "Track form submissions"
    end

    test "save tracking settings submits successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      # Submit tracking form - should not crash
      result =
        view
        |> form("[phx-submit=\"save_tracking\"]", %{tracking: %{allowed_domains: "example.com"}})
        |> render_submit()

      # Form submission should succeed
      assert is_binary(result)
      assert Process.alive?(view.pid)
    end
  end

  describe "HAWKEYE Settings - Notifications Configuration" do
    test "displays email address field", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      # Switch to notifications section
      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"notifications\"]")
      |> render_click()

      html = render(view)
      assert html =~ "Email Address"
      assert html =~ "user@example.com"
    end

    test "shows notification type options", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"notifications\"]")
      |> render_click()

      html = render(view)
      assert html =~ "High-intent visitors"
      assert html =~ "New companies"
      assert html =~ "Weekly summary"
    end

    test "save notifications submits successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"notifications\"]")
      |> render_click()

      result =
        view
        |> form("[phx-submit=\"save_notifications\"]", %{notifications: %{email: "test@example.com"}})
        |> render_submit()

      # Form submission should succeed
      assert is_binary(result)
      assert Process.alive?(view.pid)
    end
  end

  describe "HAWKEYE Settings - Integrations" do
    test "displays API key field", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"integrations\"]")
      |> render_click()

      html = render(view)
      assert html =~ "API Key"
      assert html =~ "hawk_"
    end

    test "shows CRM integration options", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"integrations\"]")
      |> render_click()

      html = render(view)
      assert html =~ "CRM Integration"
      assert html =~ "Salesforce"
      assert html =~ "HubSpot"
    end

    test "displays connect buttons for CRMs", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"integrations\"]")
      |> render_click()

      html = render(view)
      assert html =~ "Connect"
      assert html =~ "Not connected"
    end

    test "generate API key button works", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"integrations\"]")
      |> render_click()

      # Click generate key button - should not crash and view should stay alive
      result =
        view
        |> element("[phx-click=\"generate_api_key\"]")
        |> render_click()

      # Button click should succeed
      assert is_binary(result)
      assert Process.alive?(view.pid)
      # API key should still be visible
      assert result =~ "hawk_"
    end
  end

  describe "HAWKEYE Settings - Data & Privacy" do
    test "displays data retention options", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"data\"]")
      |> render_click()

      html = render(view)
      assert html =~ "Data Retention Period"
      assert html =~ "30 days"
      assert html =~ "90 days"
      assert html =~ "1 year"
    end

    test "shows privacy compliance options", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"data\"]")
      |> render_click()

      html = render(view)
      assert html =~ "Privacy Compliance"
      assert html =~ "GDPR Compliance"
      assert html =~ "Cookie Consent"
    end

    test "displays danger zone for data deletion", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"data\"]")
      |> render_click()

      html = render(view)
      assert html =~ "Danger Zone"
      assert html =~ "Delete All Data"
    end
  end

  describe "HAWKEYE Settings - Dark Mode Support" do
    test "settings container has dark mode classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"
    end

    test "form inputs have dark mode classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      assert html =~ "dark:bg-gray-700"
      assert html =~ "dark:border-gray-600"
    end
  end

  describe "HAWKEYE Settings - Form Structure" do
    test "tracking form has submit event", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      assert html =~ "phx-submit=\"save_tracking\""
    end

    test "save buttons are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/settings")

      assert html =~ "Save Changes"
      assert html =~ "type=\"submit\""
    end
  end

  describe "HAWKEYE Settings - Authentication" do
    test "requires authentication", %{conn: _conn} do
      unauthenticated_conn = Phoenix.ConnTest.build_conn()

      {:error, {:redirect, %{to: redirect_path}}} =
        live(unauthenticated_conn, "/hawkeye/settings")

      assert redirect_path == "/login"
    end
  end

  describe "HAWKEYE Settings - State Management" do
    test "settings state persists across section switches", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/settings")

      # Switch to notifications
      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"notifications\"]")
      |> render_click()

      # Switch back to tracking
      view
      |> element("[phx-click=\"change_section\"][phx-value-section=\"tracking\"]")
      |> render_click()

      # Should still show tracking content
      html = render(view)
      assert html =~ "Tracking Configuration"
    end
  end
end
