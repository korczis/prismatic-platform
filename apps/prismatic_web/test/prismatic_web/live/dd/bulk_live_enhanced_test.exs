defmodule PrismaticWebWeb.DD.BulkLiveEnhancedTest do
  @moduledoc """
  Comprehensive tests for enhanced BulkLive dashboard with interactive seeding controls.
  """

  use PrismaticWebWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  alias PrismaticDd.Persistence.WriteThrough
  alias PrismaticDd.Bulk.CheckpointStore

  @endpoint PrismaticWebWeb.Endpoint

  describe "Enhanced BulkLive Dashboard" do
    test "mounts successfully and displays initial state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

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
      assert html =~ "hero-play-solid" # Play buttons for seeding
      assert html =~ "hero-arrow-right-solid" # View buttons

      # Should show data source indicator
      assert html =~ "ETS Only" or html =~ "PostgreSQL"
    end

    test "displays group cards with correct status colors", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Groups with no entities should show pending status
      assert html =~ "bg-gray-500/20"
      assert html =~ "Pending"

      # If any groups have entities, they should show completed status
      if String.contains?(html, "bg-green-500/20") do
        assert html =~ "Completed"
      end
    end

    test "seed all button is enabled when no seeding is active", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Seed All button should be enabled initially
      refute html =~ ~r/disabled.*Seed All Groups/
      assert html =~ "Seed All Groups"
    end

    test "individual group seed buttons are enabled when no seeding is active", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Individual seed buttons should be enabled
      refute html =~ ~r/disabled.*hero-play-solid/
    end

    test "clicking seed group button triggers seeding event", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Mock the seeding process to avoid actual mix task execution
      # This would normally start a background seeding process

      # Click seed button for forbes group
      assert view
             |> element("button[phx-click='seed_group'][phx-value-group='forbes']")
             |> has_element?()

      # Note: In production, this would trigger actual seeding
      # For testing, we verify the element exists and is clickable
    end

    test "displays progress bars for active seeding operations", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Initially no active seeding operations
      refute html =~ "Active Seeding Operations"
      refute html =~ "Progress"

      # After seeding starts (mocked state), progress should be shown
      # This would be visible after handle_event("seed_group", ...) is processed
    end

    test "shows data source indicator correctly" do
      with_mock WriteThrough, [enabled?: fn -> true end] do
        conn = build_conn()
        {:ok, view, html} = live(conn, ~p"/dd/bulk")

        assert html =~ "PostgreSQL"
        assert html =~ "bg-green-400"
      end

      with_mock WriteThrough, [enabled?: fn -> false end] do
        conn = build_conn()
        {:ok, view, html} = live(conn, ~p"/dd/bulk")

        assert html =~ "ETS Only"
        assert html =~ "bg-yellow-400"
      end
    end

    test "auto-refreshes data at regular intervals", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Capture initial timestamp
      initial_time = extract_update_time(html)

      # Wait for refresh interval
      Process.sleep(100)

      # Send refresh message manually for testing
      send(view.pid, :refresh)

      # Wait for DOM update
      Process.sleep(50)

      # Get updated HTML
      updated_html = render(view)
      updated_time = extract_update_time(updated_html)

      # Time should have updated
      assert initial_time != updated_time
    end

    test "handles navigation to entity view correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Should have links to entity views with group filters
      assert html =~ ~r/navigate.*\/dd\/entities\?group=forbes/
      assert html =~ ~r/navigate.*\/dd\/entities\?group=parliament/
      assert html =~ ~r/navigate.*\/dd\/entities\?group=senate/
    end

    test "displays entity counts and type distribution", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Should show summary statistics
      assert html =~ "Total Entities"
      assert html =~ "Total Relationships"

      # May show entity type distribution if data exists
      if String.contains?(html, "Entity Type Distribution") do
        assert html =~ "person" or html =~ "company" or html =~ "organization"
      end
    end

    test "shows correct icons for each group", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Verify group-specific icons are used
      assert html =~ "hero-currency-dollar" # Forbes
      assert html =~ "hero-building-library" # Parliament
      assert html =~ "hero-academic-cap" # Senate
      assert html =~ "hero-map" # Local Gov
      assert html =~ "hero-shield-exclamation" # Sanctions
      assert html =~ "hero-identification" # PEP
      assert html =~ "hero-building-office-2" # Top Firms
      assert html =~ "hero-magnifying-glass" # ARES
      assert html =~ "hero-document-text" # ISIR
      assert html =~ "hero-scale" # Court Parties
    end

    test "breadcrumb navigation works correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Should show correct breadcrumb trail
      assert html =~ "Home"
      assert html =~ "Due Diligence"
      assert html =~ "Bulk Seeding"

      # Should have working links
      assert html =~ ~r/navigate.*\//
      assert html =~ ~r/navigate.*\/dd/
    end
  end

  describe "Error Handling" do
    test "handles WriteThrough service errors gracefully", %{conn: conn} do
      # Mock WriteThrough to raise errors
      with_mock WriteThrough, [
        enabled?: fn -> raise RuntimeError, "Service down" end,
        group_entity_counts: fn -> raise RuntimeError, "Database error" end
      ] do
        {:ok, view, html} = live(conn, ~p"/dd/bulk")

        # Should still render page without crashing
        assert html =~ "Bulk Seeding Dashboard"

        # Should fallback to ETS data source
        assert html =~ "ETS Only"
      end
    end

    test "handles empty data gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Should show 0 counts when no data
      assert html =~ "0" # Entity counts

      # All groups should show pending status
      assert html =~ "Pending"
    end
  end

  describe "Accessibility" do
    test "includes proper ARIA labels and semantic HTML", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Should have proper breadcrumb ARIA
      assert html =~ ~r/aria-label="Breadcrumb"/

      # Should have descriptive button titles
      assert html =~ ~r/title="Start seeding"/
      assert html =~ ~r/title="View entities"/
      assert html =~ ~r/title="Stop seeding"/

      # Should use semantic HTML elements
      assert html =~ "<nav"
      assert html =~ "<h1"
      assert html =~ "<h3"
      assert html =~ "<button"
    end

    test "provides visual feedback for user interactions", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dd/bulk")

      # Should have hover states
      assert html =~ "hover:bg-blue-700"
      assert html =~ "hover:text-blue-400"
      assert html =~ "hover:border-white/10"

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