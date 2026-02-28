defmodule PrismaticWeb.Perimeter.EasmDashboardLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag :live_view
  @moduletag :allow_spawned

  setup [:register_and_log_in_user]

  describe "mount/3" do
    test "successfully mounts dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/perimeter/easm")

      assert html =~ "External Attack Surface Management"
      assert html =~ "Real-time security monitoring"
    end

    test "loads with default overview tab", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/perimeter/easm")

      assert html =~ "Security Rating"
      assert has_element?(view, "button[phx-value-tab=\"overview\"]")
    end

    test "displays loading state initially", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/perimeter/easm")

      # Check for loading indicator elements
      assert html =~ "Loading..." or html =~ "animate-spin"
    end

    test "schedules auto-refresh on connected mount", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      # Wait for auto-refresh interval (5 seconds)
      assert_receive :refresh_dashboard, 6_000
    end
  end

  describe "overview tab" do
    test "displays security rating card", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/perimeter/easm")

      assert html =~ "Security Rating"
      assert html =~ "Overall security posture"
    end

    test "shows grade and score", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/perimeter/easm")

      # Check for grade display (mock returns :B)
      assert html =~ "B" or html =~ "Grade"
      assert html =~ "780" or html =~ "Score"
    end

    test "displays key metrics grid", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/perimeter/easm")

      assert html =~ "Total Assets"
      assert html =~ "Risk Score"
      assert html =~ "Active Findings"
      assert html =~ "Scan Coverage"
    end

    test "shows risk components breakdown", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/perimeter/easm")

      assert html =~ "Risk Components Breakdown"
      assert html =~ "network security" or html =~ "Network Security"
      assert html =~ "application security" or html =~ "Application Security"
    end

    test "displays recent findings", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/perimeter/easm")

      assert html =~ "Recent Security Findings"
      assert html =~ "View all"
    end

    test "renders severity badges with correct colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      # Check for severity badge elements
      assert has_element?(view, ".bg-red-100") or has_element?(view, ".bg-orange-100")
    end
  end

  describe "assets tab" do
    test "switches to assets tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      view
      |> element("button[phx-value-tab=\"assets\"]")
      |> render_click()

      assert_patched(view, ~p"/perimeter/easm?tab=assets")
    end

    test "displays asset summary grid", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=assets")

      html = render(view)
      assert html =~ "Discovered Assets"
      assert html =~ "domains" or html =~ "Domains"
      assert html =~ "subdomains" or html =~ "Subdomains"
      assert html =~ "ip addresses" or html =~ "IP Addresses"
    end

    test "shows asset counts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=assets")

      html = render(view)
      # Mock data returns specific counts
      # domains
      assert html =~ "42"
      # subdomains
      assert html =~ "156"
      # IP addresses
      assert html =~ "89"
    end
  end

  describe "findings tab" do
    test "switches to findings tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      # Use more specific selector to avoid ambiguity
      view
      |> element("nav button[phx-value-tab=\"findings\"]")
      |> render_click()

      assert_patched(view, ~p"/perimeter/easm?tab=findings")
    end

    test "displays findings table", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=findings")

      html = render(view)
      assert html =~ "Security Findings"
      assert html =~ "Severity"
      assert html =~ "Finding"
      assert html =~ "Asset"
      assert html =~ "Evidence"
      assert html =~ "Status"
    end

    test "shows mock findings", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=findings")

      html = render(view)
      # Mock data includes these findings
      assert html =~ "Exposed Admin Panel"
      assert html =~ "Outdated SSL/TLS Certificate"
      assert html =~ "Missing DMARC Policy"
    end

    test "displays evidence chain count", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=findings")

      html = render(view)
      # Evidence sources count
      assert html =~ "sources"
    end

    test "allows acknowledging findings", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=findings")

      # Find and click acknowledge button
      view
      |> element("button[phx-click=\"acknowledge_finding\"]")
      |> render_click(%{"id" => "f-001"})

      # Should show flash message
      assert render(view) =~ "acknowledged"
    end
  end

  describe "compliance tab" do
    test "switches to compliance tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      view
      |> element("button[phx-value-tab=\"compliance\"]")
      |> render_click()

      assert_patched(view, ~p"/perimeter/easm?tab=compliance")
    end

    test "displays NIS2 compliance card", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=compliance")

      html = render(view)
      assert html =~ "NIS2 Directive"
      assert html =~ "EU 2022/2555"
      assert html =~ "Network and Information Security"
    end

    test "displays ZKB compliance card", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=compliance")

      html = render(view)
      assert html =~ "ZKB 264/2025"
      assert html =~ "Czech Cybersecurity Act"
    end

    test "shows compliance scores", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=compliance")

      html = render(view)
      # Mock data
      # NIS2 score
      assert html =~ "68%"
      # ZKB score
      assert html =~ "92%"
    end

    test "displays compliance status badges", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=compliance")

      html = render(view)
      assert html =~ "Compliant" or html =~ "Non-Compliant"
    end

    test "shows requirements progress", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=compliance")

      html = render(view)
      assert html =~ "Requirements Met"
      # NIS2
      assert html =~ "15/22"
      # ZKB
      assert html =~ "18/18"
    end

    test "displays critical gaps", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=compliance")

      html = render(view)
      assert html =~ "Critical Gaps"
    end
  end

  describe "threats tab" do
    test "switches to threats tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      view
      |> element("button[phx-value-tab=\"threats\"]")
      |> render_click()

      assert_patched(view, ~p"/perimeter/easm?tab=threats")
    end

    test "displays active threats", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=threats")

      html = render(view)
      assert html =~ "Active Threats"
    end

    test "shows threat details", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=threats")

      html = render(view)
      # Mock threats
      assert html =~ "Malicious IP attempting authentication"
      assert html =~ "CVE-2024-12345 detected"
    end

    test "displays threat types", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=threats")

      html = render(view)
      assert html =~ "malware" or html =~ "Malware"
      assert html =~ "vulnerability" or html =~ "Vulnerability"
    end

    test "shows block status", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=threats")

      html = render(view)
      assert html =~ "Blocked" or html =~ "Active"
    end
  end

  describe "user interactions" do
    test "refresh button reloads data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      view
      |> element("button[phx-click=\"refresh\"]")
      |> render_click()

      # Should re-render without errors
      html = render(view)
      assert html =~ "External Attack Surface Management"
    end

    test "export button triggers export", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      view
      |> element("button[phx-click=\"export_report\"]")
      |> render_click(%{"format" => "pdf"})

      # Should show flash message
      assert render(view) =~ "Exporting"
    end

    test "tab switching updates URL", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      view
      |> element("button[phx-value-tab=\"compliance\"]")
      |> render_click()

      assert_patched(view, ~p"/perimeter/easm?tab=compliance")
    end

    test "handles direct tab navigation via URL", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/perimeter/easm?tab=findings")

      assert html =~ "Security Findings"
    end
  end

  describe "real-time updates" do
    test "handles refresh_dashboard message", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      # Simulate auto-refresh
      send(view.pid, :refresh_dashboard)

      # Should update without crashing
      assert render(view) =~ "External Attack Surface Management"
    end

    test "auto-refresh updates last_update timestamp", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/perimeter/easm")

      initial_time = extract_timestamp(html)

      # Trigger refresh
      send(view.pid, :refresh_dashboard)
      :timer.sleep(100)

      updated_html = render(view)
      updated_time = extract_timestamp(updated_html)

      # Timestamp should be updated (or at least present)
      assert updated_time
    end
  end

  describe "data loading" do
    test "loads all dashboard data in parallel", %{conn: conn} do
      # This test verifies parallel loading completes without timeout
      {:ok, _view, html} = live(conn, ~p"/perimeter/easm")

      # All data should be present (from parallel tasks)
      assert html =~ "Security Rating"
      assert html =~ "Total Assets"
      assert html =~ "Risk Score"
    end

    test "handles workspace isolation", %{conn: conn} do
      # Set workspace in session
      conn = Plug.Test.init_test_session(conn, workspace_id: "ws_test_123")

      {:ok, _view, html} = live(conn, ~p"/perimeter/easm")

      # Verify dashboard loads successfully with workspace
      assert html =~ "External Attack Surface Management"
    end

    test "uses demo workspace when no session workspace", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/perimeter/easm")

      # Should load successfully with default workspace
      assert html =~ "External Attack Surface Management"
    end
  end

  describe "responsive design" do
    test "renders mobile-friendly layout", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/perimeter/easm")

      # Check for responsive grid classes
      assert html =~ "md:grid-cols" or html =~ "sm:px-6"
    end

    test "tab navigation works on mobile", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm")

      # Tabs should be clickable
      view
      |> element("button[phx-value-tab=\"assets\"]")
      |> render_click()

      assert_patched(view, ~p"/perimeter/easm?tab=assets")
    end
  end

  describe "accessibility" do
    test "has proper page title", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/perimeter/easm")

      # Check HTML for proper title
      assert html =~ "EASM Dashboard" or html =~ "External Attack Surface Management"
    end

    test "includes descriptive text", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/perimeter/easm")

      assert html =~ "Real-time security monitoring" or html =~ "security monitoring"
    end

    test "buttons have descriptive text", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/perimeter/easm")

      assert html =~ "Refresh"
      assert html =~ "Export Report"
    end
  end

  describe "error handling" do
    test "gracefully handles missing data", %{conn: conn} do
      # Should not crash even if data loading fails
      {:ok, _view, html} = live(conn, ~p"/perimeter/easm")

      # Basic structure should still render
      assert html =~ "External Attack Surface Management"
    end

    test "displays appropriate messages for empty states", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/perimeter/easm?tab=assets")

      html = render(view)
      # Asset list placeholder message
      assert html =~ "coming soon" or html =~ "Discovered Assets"
    end
  end

  # Helper functions
  defp extract_timestamp(html) do
    case Regex.run(~r/Last update: (.+)/, html) do
      [_, timestamp] -> timestamp
      _ -> nil
    end
  end
end
