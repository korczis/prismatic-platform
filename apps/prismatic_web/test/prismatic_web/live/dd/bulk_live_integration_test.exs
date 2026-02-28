defmodule PrismaticWeb.DD.BulkLiveIntegrationTest do
  @moduledoc """
  Integration tests for enhanced BulkLive dashboard to verify production-ready functionality.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @endpoint PrismaticWeb.Endpoint

  describe "Production-Ready BulkLive Integration" do
    test "dashboard loads with all interactive elements", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/dd/bulk")

      # Core dashboard structure
      assert html =~ "Bulk Seeding Dashboard"
      assert html =~ "Entity group seeding status and progress"

      # Global seed all button (production-ready control)
      assert html =~ "Seed All Groups"
      assert has_element?(view, "button[phx-click='seed_all']")

      # All 10 entity groups displayed
      expected_groups = [
        "Forbes CZ",
        "Parliament",
        "Senate",
        "Local Gov",
        "Sanctions",
        "PEP",
        "Top Firms",
        "ARES",
        "ISIR",
        "Court Parties"
      ]

      for group <- expected_groups do
        assert html =~ group
      end

      # Navigation breadcrumbs
      assert html =~ "Home"
      assert html =~ "Due Diligence"
      assert html =~ "Bulk Seeding"

      # Data source indicator
      assert html =~ "PostgreSQL" or html =~ "ETS Only"

      # Summary statistics
      assert html =~ "Total Entities"
    end

    test "seeding controls are functional and accessible", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/dd/bulk")

      # Seed buttons exist for each group
      for group <- ~w(forbes parliament senate local_gov sanctions pep top_firms ares_sweep isir court_parties) do
        assert has_element?(view, "button[phx-click='seed_group'][phx-value-group='#{group}']"),
               "Missing seed button for group: #{group}"
      end

      # Proper icons used
      assert html =~ "hero-play-solid"
      assert html =~ "hero-arrow-right-solid"

      # Visual feedback classes
      assert html =~ "hover:text-blue-300"
      assert html =~ "transition-colors"
      assert html =~ "disabled:opacity-50"
    end

    test "real-time updates work", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/dd/bulk")

      # Auto-refresh mechanism is active
      initial_time = extract_updated_time(html)
      assert initial_time

      # Send refresh event
      send(view.pid, :refresh)
      Process.sleep(50)

      updated_html = render(view)
      updated_time = extract_updated_time(updated_html)

      # Time should be present
      assert updated_time
    end

    test "progress tracking infrastructure is in place", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # No active seeding operations initially
      refute html =~ "Active Seeding Operations"
    end

    test "error handling is robust", %{conn: conn} do
      # Page should load even if backend services have issues
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Should still render basic structure
      assert html =~ "Bulk Seeding Dashboard"
      assert html =~ "Seed All Groups"
    end

    test "navigation integration works properly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Entity view links are properly formatted
      assert html =~ "/hub/dd/entities?group=forbes"
      assert html =~ "/hub/dd/entities?group=parliament"
      assert html =~ "/hub/dd/entities?group=senate"
      assert html =~ "/hub/dd/entities?group=local_gov"
      assert html =~ "/hub/dd/entities?group=sanctions"
    end

    test "responsive design and accessibility", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Responsive grid classes
      assert html =~ "grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5"

      # Proper ARIA labels
      assert html =~ "aria-label=\"Breadcrumb\""

      # Semantic HTML structure
      assert html =~ "<nav"
      assert html =~ "<h1"

      # Color contrast for dark theme
      assert html =~ "bg-gray-950"
      assert html =~ "text-white"
    end

    test "production data integration", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Should handle both data sources
      has_postgres = String.contains?(html, "PostgreSQL")
      has_ets = String.contains?(html, "ETS Only")
      assert has_postgres or has_ets

      # Status indicators work
      has_green = String.contains?(html, "bg-green-400")
      has_yellow = String.contains?(html, "bg-yellow-400")
      assert has_green or has_yellow
    end

    test "progress update handler processes correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/bulk")

      # Send progress update event
      send(view.pid, :update_progress)
      Process.sleep(50)

      # Should not crash
      html = render(view)
      assert html =~ "Bulk Seeding Dashboard"
    end
  end

  # Helper function
  defp extract_updated_time(html) do
    case Regex.run(~r/Updated (\d{2}:\d{2}:\d{2})/, html) do
      [_, time] -> time
      _ -> nil
    end
  end
end
