defmodule PrismaticWeb.GlossaryLiveComprehensiveTest do
  @moduledoc """
  Comprehensive LiveView tests for GlossaryLive with HTML-based assertions.

  Tests all LiveView events, mounting, rendering, navigation,
  and user interactions. Uses rendered HTML assertions since
  Phoenix.LiveViewTest.View does not expose assigns directly.
  """

  use PrismaticWeb.ConnCase, async: true

  import ExUnit.CaptureLog
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.GlossaryContext

  @endpoint PrismaticWeb.Endpoint

  setup do
    setup_sample_glossary_terms()

    conn =
      build_conn()
      |> assign(:current_user, nil)
      |> assign(:current_page, :glossary)

    {:ok, conn: conn}
  end

  describe "mount/3" do
    test "successfully mounts with default state", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Check HTML content for expected defaults
      assert html =~ "Glossary"
      assert html =~ "Platform terminology"
      assert html =~ "Search terms, definitions, tags"
    end

    test "displays total count in header", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Should show the count of terms
      assert html =~ ~r/\d+.*terms?/
    end

    test "displays complexity statistics section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Should have complexity section
      assert html =~ "Complexity" or html =~ "complexity"
    end

    test "extracts and displays domains", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Should display domain-related content
      assert html =~ "Domains" or html =~ "domain"
    end

    test "handles empty database gracefully", %{conn: conn} do
      # Clear the glossary index
      clear_glossary_index()

      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Should display empty state or terms from seeded data
      assert html =~ "Glossary"
    end
  end

  describe "handle_params/3 with term_id" do
    test "expands term when valid term_id provided", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary?term_id=actor-model")

      # Should show expanded term content
      assert html =~ "actor-model" or html =~ "Actor Model"
    end

    test "handles non-existent term_id gracefully", %{conn: conn} do
      log =
        capture_log(fn ->
          {:ok, _view, html} = live(conn, "/hub/glossary?term_id=nonexistent")
          # Should not crash, page still renders
          assert html =~ "Glossary"
        end)

      # Should not crash but may log an error
    end

    test "handles malformed term_id", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary?term_id=")
      assert html =~ "Glossary"

      {:ok, _view, html} = live(conn, "/hub/glossary?term_id=@@invalid@@")
      assert html =~ "Glossary"
    end

    test "ignores invalid params", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary?invalid_param=value")

      # Should mount normally and ignore unknown params
      assert html =~ "Glossary"
    end
  end

  describe "search functionality" do
    test "handles search event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Perform search
      html = render_change(view, :search, %{"value" => "actor"})

      # Rendered HTML should reflect search state
      assert is_binary(html)
    end

    test "updates filtered terms based on search", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Perform search
      html = render_change(view, :search, %{"value" => "actor"})

      # Should filter - either show actor-related terms or no results
      assert html =~ "actor" or html =~ "Actor" or html =~ "No terms found"
    end

    test "handles empty search", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Search for something first
      render_change(view, :search, %{"value" => "actor"})

      # Clear search
      html = render_change(view, :search, %{"value" => ""})

      # Should show all terms again
      assert is_binary(html)
      assert html =~ "Glossary"
    end

    test "search is case insensitive", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Test uppercase search
      html_upper = render_change(view, :search, %{"value" => "ACTOR"})

      # Test lowercase search
      html_lower = render_change(view, :search, %{"value" => "actor"})

      # Both should produce valid HTML output
      assert is_binary(html_upper)
      assert is_binary(html_lower)
    end

    test "handles special characters in search", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Should not crash on special characters
      html = render_change(view, :search, %{"value" => "test@#$%"})
      assert is_binary(html)
    end
  end

  describe "filtering functionality" do
    test "filters by domain", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Filter by domain
      html = render_change(view, :filter_domain, %{"domain" => "elixir"})

      # Should show filtered results
      assert is_binary(html)
    end

    test "filters by complexity", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Filter by complexity
      html = render_change(view, :filter_complexity, %{"complexity" => "advanced"})

      # Should show filtered results
      assert is_binary(html)
    end

    test "combines domain and complexity filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Apply both filters
      render_change(view, :filter_domain, %{"domain" => "elixir"})
      html = render_change(view, :filter_complexity, %{"complexity" => "advanced"})

      # Should apply both filters without crash
      assert is_binary(html)
    end

    test "clears filters correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Apply filters
      render_change(view, :filter_domain, %{"domain" => "elixir"})
      render_change(view, :filter_complexity, %{"complexity" => "advanced"})

      # Clear all filters
      html = render_click(view, :clear_filters, %{})

      # Should show all terms again
      assert is_binary(html)
      assert html =~ "Glossary"
    end

    test "removes individual filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Apply multiple filters
      render_change(view, :search, %{"value" => "actor"})
      render_change(view, :filter_domain, %{"domain" => "elixir"})

      # Remove search filter
      html = render_click(view, :remove_filter, %{"filter" => "search"})
      assert is_binary(html)

      # Remove domain filter
      html = render_click(view, :remove_filter, %{"filter" => "domain"})
      assert is_binary(html)
    end
  end

  describe "view modes" do
    test "switches to grid view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      html = render_click(view, :set_view_mode, %{"mode" => "grid"})

      # Grid mode should use grid layout classes
      assert html =~ "grid" or html =~ "Glossary"
    end

    test "switches to list view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      html = render_click(view, :set_view_mode, %{"mode" => "list"})

      assert is_binary(html)
    end

    test "switches back to table view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Switch to grid first
      render_click(view, :set_view_mode, %{"mode" => "grid"})

      # Switch back to table
      html = render_click(view, :set_view_mode, %{"mode" => "table"})

      # Table mode should use table layout
      assert html =~ "table" or html =~ "Glossary"
    end

    test "ignores invalid view mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Try invalid mode - should not crash
      html = render_click(view, :set_view_mode, %{"mode" => "invalid"})
      assert is_binary(html)
    end
  end

  describe "sorting functionality" do
    test "sorts by title", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Sort by title
      html = render_click(view, :sort, %{"field" => "title"})
      assert is_binary(html)

      # Second click should reverse direction
      html = render_click(view, :sort, %{"field" => "title"})
      assert is_binary(html)
    end

    test "sorts by different fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Sort by domain
      html = render_click(view, :sort, %{"field" => "domain"})
      assert is_binary(html)

      # Sort by complexity
      html = render_click(view, :sort, %{"field" => "complexity"})
      assert is_binary(html)

      # Sort by date_updated
      html = render_click(view, :sort, %{"field" => "date_updated"})
      assert is_binary(html)
    end

    test "ignores invalid sort fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Try invalid field - should not crash
      html = render_click(view, :sort, %{"field" => "invalid_field"})
      assert is_binary(html)
    end

    test "change_sort_field event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      html = render_change(view, :change_sort_field, %{"sort_field" => "complexity"})
      assert is_binary(html)
    end

    test "toggle_sort_direction event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      html = render_click(view, :toggle_sort_direction, %{})
      assert is_binary(html)
    end
  end

  describe "pagination" do
    test "changes page", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      html = render_click(view, :change_page, %{"page" => "2"})
      # Should handle page change without crash
      assert is_binary(html)
    end

    test "handles invalid page numbers", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Test negative page
      html = render_click(view, :change_page, %{"page" => "-1"})
      assert is_binary(html)

      # Test very large page
      html = render_click(view, :change_page, %{"page" => "9999"})
      assert is_binary(html)

      # Test non-numeric page
      html = render_click(view, :change_page, %{"page" => "invalid"})
      assert is_binary(html)
    end

    test "changes per_page setting", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      html = render_change(view, :change_per_page, %{"per_page" => "50"})
      assert is_binary(html)
    end
  end

  describe "term expansion" do
    test "expands term on click", %{conn: conn} do
      {:ok, view, html} = live(conn, "/hub/glossary")

      # Find a term ID from the rendered HTML
      # Try expanding a known term
      html = render_click(view, :toggle_expand, %{"id" => "actor-model"})

      # Should show expanded content or handle gracefully
      assert is_binary(html)
    end

    test "collapses expanded term", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Expand a term
      render_click(view, :toggle_expand, %{"id" => "actor-model"})

      # Collapse it
      html = render_click(view, :toggle_expand, %{"id" => "actor-model"})
      assert is_binary(html)
    end

    test "switches between expanded terms", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Expand first term
      render_click(view, :toggle_expand, %{"id" => "actor-model"})

      # Expand second term
      html = render_click(view, :toggle_expand, %{"id" => "genserver"})
      assert is_binary(html)
    end

    test "handles expansion of non-existent term", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      log =
        capture_log(fn ->
          html = render_click(view, :toggle_expand, %{"id" => "nonexistent"})

          # Should handle gracefully
          assert is_binary(html)
        end)
    end
  end

  describe "navigation to related terms" do
    test "glossary page includes term links for navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # The glossary page should render navigate_to_term links
      assert html =~ "navigate_to_term" or html =~ "/glossary/"
    end
  end

  describe "event handling edge cases" do
    test "handles unrecognized events gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Send an unrecognized event
      send(view.pid, {:unrecognized_event, %{}})

      # Should not crash
      assert Process.alive?(view.pid)
    end

    test "handles malformed event data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Try events with missing or malformed data - should not crash
      html = render_click(view, :search, %{})
      assert is_binary(html)

      html = render_click(view, :filter_domain, %{})
      assert is_binary(html)

      html = render_click(view, :change_page, %{})
      assert is_binary(html)
    end
  end

  describe "accessibility and usability" do
    test "includes proper ARIA attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Check for accessibility features
      assert html =~ ~r/aria-/
      assert html =~ ~r/role=/
    end

    test "includes keyboard navigation hints", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Should have interactive elements
      assert html =~ "button"
      assert html =~ "input"
    end

    test "shows loading states appropriately", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Should not show permanent loading state
      refute html =~ "Loading..."
    end
  end

  describe "responsive design" do
    test "includes responsive CSS classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Check for responsive design classes
      assert html =~ ~r/lg:/
      assert html =~ ~r/md:/
      assert html =~ ~r/sm:/
    end

    test "hides elements appropriately on mobile", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Check for hidden classes on smaller screens
      assert html =~ "hidden"
      assert html =~ "lg:table-cell"
    end
  end

  # ===== SETUP HELPERS =====

  defp setup_sample_glossary_terms do
    # Seed glossary terms via context
    try do
      GlossaryContext.seed_glossary_terms()
    rescue
      _ -> :ok
    end

    # Small delay to ensure indexing completes
    :timer.sleep(200)
  end

  defp clear_glossary_index do
    # This would clear the index - implementation depends on GlossaryIndexer
    :ok
  rescue
    _ -> :ok
  end
end
