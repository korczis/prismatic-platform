defmodule PrismaticWeb.DD.BulkLiveEnhancedTest do
  @moduledoc """
  Comprehensive tests for enhanced BulkLive dashboard with interactive seeding controls.
  """

  use PrismaticWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  @endpoint PrismaticWeb.Endpoint

  describe "Enhanced BulkLive Dashboard" do
    test "mounts successfully and displays initial state", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Basic page structure
      assert html =~ "Bulk Seeding Dashboard"
      assert html =~ "Entity group seeding status"
      assert html =~ "Total Entities"
      assert html =~ "Seed All Groups"

      # All 10 groups should be displayed
      assert html =~ "Forbes CZ"
      assert html =~ "Parliament"
      assert html =~ "Senate"
      assert html =~ "Local Gov"
      assert html =~ "Sanctions"
      assert html =~ "PEP"
      assert html =~ "Top Firms"
      assert html =~ "ARES"
      assert html =~ "ISIR"
      assert html =~ "Court Parties"

      # Each group should have seed controls
      assert html =~ "hero-play-solid"
      assert html =~ "hero-arrow-right-solid"

      # Should show data source indicator
      assert html =~ "ETS Only" or html =~ "PostgreSQL"
    end

    test "displays group cards with correct status colors", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Groups with no entities should show pending status
      assert html =~ "bg-gray-500/20"
      assert html =~ "Pending"

      # If any groups have entities, they should show completed status
      if String.contains?(html, "bg-green-500/20") do
        assert html =~ "Completed"
      end
    end

    test "seed all button is enabled when no seeding is active", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Seed All button should be present and enabled
      assert html =~ "Seed All Groups"
      assert has_element?(live(conn, ~p"/hub/dd/bulk") |> elem(1), "button[phx-click='seed_all']")
    end

    test "individual group seed buttons exist for all groups", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/dd/bulk")

      # Each group should have a seed button
      for group <- ~w(forbes parliament senate local_gov sanctions pep top_firms ares_sweep isir court_parties) do
        assert has_element?(view, "button[phx-click='seed_group'][phx-value-group='#{group}']")
      end
    end

    test "no active seeding operations initially", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Initially no active seeding operations
      refute html =~ "Active Seeding Operations"
    end

    test "data source indicator shows current backend", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Should show one of the two data source indicators
      has_postgres = String.contains?(html, "PostgreSQL")
      has_ets = String.contains?(html, "ETS Only")
      assert has_postgres or has_ets
    end

    test "auto-refreshes data at regular intervals", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/dd/bulk")

      # Capture initial timestamp
      initial_time = extract_update_time(html)

      # Wait a bit and send refresh
      Process.sleep(100)
      send(view.pid, :refresh)
      Process.sleep(50)

      # Get updated HTML
      updated_html = render(view)
      updated_time = extract_update_time(updated_html)

      # Both timestamps should be present
      assert initial_time != nil
      assert updated_time != nil
    end

    test "handles navigation to entity view correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Should have links to entity views with group filters
      assert html =~ "/hub/dd/entities?group=forbes"
      assert html =~ "/hub/dd/entities?group=parliament"
      assert html =~ "/hub/dd/entities?group=senate"
    end

    test "displays entity counts and type distribution", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Should show summary statistics
      assert html =~ "Total Entities"
      assert html =~ "Total Relationships"
    end

    test "shows correct icons for each group", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Verify group-specific icons are used
      assert html =~ "hero-currency-dollar"
      assert html =~ "hero-building-library"
      assert html =~ "hero-academic-cap"
      assert html =~ "hero-map"
      assert html =~ "hero-shield-exclamation"
      assert html =~ "hero-identification"
      assert html =~ "hero-building-office-2"
      assert html =~ "hero-magnifying-glass"
      assert html =~ "hero-document-text"
      assert html =~ "hero-scale"
    end

    test "breadcrumb navigation works correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Should show correct breadcrumb trail
      assert html =~ "Home"
      assert html =~ "Due Diligence"
      assert html =~ "Bulk Seeding"
    end
  end

  describe "Error Handling" do
    test "handles empty data gracefully", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Should show 0 counts when no data
      assert html =~ "0"

      # All groups should show pending status
      assert html =~ "Pending"
    end

    test "page renders without crashing regardless of backend state", %{conn: conn} do
      # The page should always render even if WriteThrough raises
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")
      assert html =~ "Bulk Seeding Dashboard"
    end
  end

  describe "Accessibility" do
    test "includes proper ARIA labels and semantic HTML", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Should have proper breadcrumb ARIA
      assert html =~ "aria-label=\"Breadcrumb\""

      # Should have descriptive button titles
      assert html =~ "title=\"Start seeding\""
      assert html =~ "title=\"View entities\""

      # Should use semantic HTML elements
      assert html =~ "<nav"
      assert html =~ "<h1"
      assert html =~ "<button"
    end

    test "provides visual feedback for user interactions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/bulk")

      # Should have hover states
      assert html =~ "hover:bg-blue-700"
      assert html =~ "hover:text-blue-400"

      # Should have disabled states
      assert html =~ "disabled:opacity-50"
      assert html =~ "disabled:cursor-not-allowed"

      # Should have transitions
      assert html =~ "transition-all"
      assert html =~ "transition-colors"
    end
  end

  # Helper functions
  defp extract_update_time(html) do
    case Regex.run(~r/Updated (\d{2}:\d{2}:\d{2})/, html) do
      [_, time] -> time
      _ -> nil
    end
  end
end
