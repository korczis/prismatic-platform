defmodule PrismaticWeb.HawkeyeVisitorDetailLiveTest do
  @moduledoc """
  Tests for HAWKEYE Visitor Detail LiveView (Issue #292)

  Comprehensive tests for individual visitor session analysis including:
  - Session parameter handling
  - Visitor data display
  - Timeline events
  - Company enrichment data
  - Action buttons (export, alert, sync)
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # Visitor detail requires authentication
  setup [:register_and_log_in_user]

  @valid_session_id "sess_acme_001"

  describe "HAWKEYE Visitor Detail - Mount and Parameters" do
    test "renders visitor detail page with session_id", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Should display visitor information
      assert html =~ "Visitor Details"
    end

    test "handles session_id parameter correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # View should be alive and functioning
      assert Process.alive?(view.pid)
    end

    test "sets page title with company name", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Page title should include company name
      assert html =~ "Acme Corporation"
    end
  end

  describe "HAWKEYE Visitor Detail - Company Information Card" do
    test "displays company name prominently", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "Acme Corporation"
    end

    test "shows company domain", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "acme.com"
    end

    test "displays industry information", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Industry from company enrichment data
      assert html =~ "Enterprise Software"
    end

    test "shows company size", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "500-1000"
    end

    test "displays company location", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "San Francisco"
      # Headquarters field shows "San Francisco, CA"
      assert html =~ "CA"
    end
  end

  describe "HAWKEYE Visitor Detail - Session Metrics" do
    test "page renders successfully with session data", %{conn: conn} do
      {:ok, view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # View should be alive and rendering
      assert Process.alive?(view.pid)
      assert html =~ "Acme Corporation"
    end

    test "shows page view count", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "Page Views"
      assert html =~ "15"
    end

    test "displays total duration", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "Time on Site"
      # 420000ms = 7 minutes
      assert html =~ "7m"
    end

    test "shows engagement score with badge", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "Engagement Score"
      assert html =~ "85%"
      assert html =~ "High"
    end

    test "displays intent classification", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "Intent Level"
      assert html =~ "High Intent"
    end

    test "shows visitor location in header", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Location in visitor header
      assert html =~ "San Francisco"
      assert html =~ "US"
    end
  end

  describe "HAWKEYE Visitor Detail - Session Timeline" do
    test "renders timeline section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "Activity Timeline"
    end

    test "displays timeline events with timestamps", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Timeline events from mock data in visitor_detail_live.ex
      assert html =~ "Viewed homepage"
      assert html =~ "Viewed pricing page"
      assert html =~ "Viewed features page"
      assert html =~ "Viewed contact page"
    end

    test "timeline events have icons", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # SVG icons should be present
      assert html =~ "<svg"
    end

    test "timeline shows event types with colors", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Color-coded event types
      assert html =~ "bg-blue-500" or html =~ "bg-green-500" or html =~ "bg-purple-500"
    end
  end

  describe "HAWKEYE Visitor Detail - Company Enrichment" do
    test "displays enrichment section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "Company Details"
    end

    test "shows enrichment data fields", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Enrichment data from mock in visitor_detail_live.ex
      assert html =~ "Enterprise Software"
      assert html =~ "500-1000"
      assert html =~ "employees"
    end

    test "displays LinkedIn company URL if available", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "linkedin.com/company/acme"
    end
  end

  describe "HAWKEYE Visitor Detail - Action Buttons" do
    test "renders export session button", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert has_element?(view, "button", "Export") or
               has_element?(view, "[phx-click=\"export_session\"]")
    end

    test "renders create alert button", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert has_element?(view, "button", "Alert") or
               has_element?(view, "[phx-click=\"create_alert\"]")
    end

    test "renders sync to CRM button", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert has_element?(view, "button", "Sync") or
               has_element?(view, "button", "CRM") or
               has_element?(view, "[phx-click=\"sync_to_crm\"]")
    end

    test "export button triggers flash message", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Click export button
      view
      |> element("[phx-click=\"export_session\"]")
      |> render_click()

      html = render(view)
      assert html =~ "export" or html =~ "Session"
    end

    test "create alert button triggers flash message", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Click alert button
      view
      |> element("[phx-click=\"create_alert\"]")
      |> render_click()

      html = render(view)
      assert html =~ "alert" or html =~ "Alert"
    end

    test "sync button triggers flash message", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Click sync button
      view
      |> element("[phx-click=\"sync_to_crm\"]")
      |> render_click()

      html = render(view)
      assert html =~ "sync" or html =~ "CRM"
    end
  end

  describe "HAWKEYE Visitor Detail - Navigation" do
    test "displays back to dashboard link", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "/hawkeye/dashboard" or html =~ "Back"
    end

    test "renders within HAWKEYE app layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      # Should have sidebar navigation
      assert html =~ "HAWKEYE"
      assert html =~ "Visitor Intelligence"
    end
  end

  describe "HAWKEYE Visitor Detail - Dark Mode Support" do
    test "cards have dark mode classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"
    end

    test "timeline has dark mode support", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert html =~ "dark:border-gray-700" or html =~ "dark:bg-gray-"
    end
  end

  describe "HAWKEYE Visitor Detail - Authentication" do
    test "requires authentication", %{conn: _conn} do
      unauthenticated_conn = Phoenix.ConnTest.build_conn()

      {:error, {:redirect, %{to: redirect_path}}} =
        live(unauthenticated_conn, "/hawkeye/visitors/#{@valid_session_id}")

      assert redirect_path == "/login"
    end
  end

  describe "HAWKEYE Visitor Detail - Edge Cases" do
    test "handles different session_id formats", %{conn: conn} do
      # Test with different session ID
      {:ok, _view, html} = live(conn, "/hawkeye/visitors/sess_techstart_002")

      assert html =~ "TechStart" or html =~ "Visitor Details"
    end

    test "handles unknown session_id gracefully", %{conn: conn} do
      # Unknown session should still render with fallback data
      {:ok, view, _html} = live(conn, "/hawkeye/visitors/unknown_session_999")

      assert Process.alive?(view.pid)
    end
  end
end
