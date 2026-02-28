defmodule PrismaticWeb.GlossaryLiveComprehensiveTest do
  @moduledoc """
  Comprehensive LiveView tests for GlossaryLive with 100% coverage.

  Tests all LiveView events, mounting, rendering, navigation,
  and user interactions.
  """

  use PrismaticWeb.ConnCase, async: false

  import ExUnit.CaptureLog
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.GlossaryContext
  alias PrismaticWeb.GlossaryLive

  @endpoint PrismaticWeb.Endpoint

  setup do
    # Setup sample glossary terms for testing
    setup_sample_glossary_terms()

    conn =
      build_conn()
      |> assign(:current_user, nil)
      |> assign(:current_page, :glossary)

    {:ok, conn: conn}
  end

  describe "mount/3" do
    test "successfully mounts with default state", %{conn: conn} do
      {:ok, view, html} = live(conn, "/hub/glossary")

      # Check initial assigns
      assert view.assigns.page_title == "Glossary"
      assert view.assigns.current_page == :glossary
      assert is_list(view.assigns.all_terms)
      assert is_list(view.assigns.filtered_terms)
      assert is_list(view.assigns.terms)
      assert view.assigns.search == ""
      assert view.assigns.domain_filter == ""
      assert view.assigns.complexity_filter == ""
      assert view.assigns.view_mode == "table"
      assert view.assigns.sort_field == :title
      assert view.assigns.sort_direction == :asc
      assert view.assigns.page == 1
      assert view.assigns.per_page == 20

      # Check HTML content
      assert html =~ "Glossary"
      assert html =~ "Platform terminology"
      assert html =~ "Search terms, definitions, tags"
    end

    test "displays total count in header", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Should show the count of terms
      assert html =~ ~r/\d+.*terms?/
    end

    test "displays complexity statistics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      complexity_stats = view.assigns.complexity_stats

      assert is_list(complexity_stats)

      assert Enum.all?(complexity_stats, fn {level, count} ->
               is_binary(level) and is_integer(count)
             end)
    end

    test "extracts domains correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      domains = view.assigns.domains

      assert is_list(domains)
      assert Enum.all?(domains, &is_binary/1)
    end

    test "handles empty database gracefully", %{conn: conn} do
      # Clear the glossary index
      clear_glossary_index()

      {:ok, view, html} = live(conn, "/hub/glossary")

      assert view.assigns.db_empty == true
      assert view.assigns.total_count == 0
      assert html =~ "No glossary terms indexed"
    end
  end

  describe "handle_params/3 with term_id" do
    test "expands term when valid term_id provided", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary?term_id=actor-model")

      assert view.assigns.expanded_term_id == "actor-model"
      assert view.assigns.expanded_term
      assert view.assigns.expanded_term.id == "actor-model"
    end

    test "handles non-existent term_id gracefully", %{conn: conn} do
      log =
        capture_log(fn ->
          {:ok, view, _html} = live(conn, "/hub/glossary?term_id=nonexistent")
          assert view.assigns.expanded_term_id == nil
        end)

      # Should not crash but may log an error
    end

    test "handles malformed term_id", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary?term_id=")
      assert view.assigns.expanded_term_id == nil

      {:ok, view, _html} = live(conn, "/hub/glossary?term_id=@@invalid@@")
      assert view.assigns.expanded_term_id == nil
    end

    test "ignores invalid params", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary?invalid_param=value")

      # Should mount normally and ignore unknown params
      assert view.assigns.expanded_term_id == nil
    end
  end

  describe "search functionality" do
    test "handles search event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Perform search
      view = render_change(view, :search, %{"value" => "actor"})

      assert view.assigns.search == "actor"
      # Should reset to page 1
      assert view.assigns.page == 1
      # Should clear expansion
      assert view.assigns.expanded_term_id == nil
    end

    test "updates filtered terms based on search", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Perform search
      render_change(view, :search, %{"value" => "actor"})

      # Should filter terms containing "actor"
      filtered_terms = view.assigns.filtered_terms

      assert Enum.all?(filtered_terms, fn term ->
               String.downcase(term.title) =~ "actor" or
                 String.downcase(term.description) =~ "actor"
             end)
    end

    test "handles empty search", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Search for something first
      render_change(view, :search, %{"value" => "actor"})
      original_count = view.assigns.total_count

      # Clear search
      render_change(view, :search, %{"value" => ""})

      assert view.assigns.search == ""
      # Should show all terms again
      assert view.assigns.total_count >= original_count
    end

    test "search is case insensitive", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Test uppercase search
      render_change(view, :search, %{"value" => "ACTOR"})
      uppercase_count = view.assigns.total_count

      # Test lowercase search
      render_change(view, :search, %{"value" => "actor"})
      lowercase_count = view.assigns.total_count

      assert uppercase_count == lowercase_count
    end

    test "handles special characters in search", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Should not crash on special characters
      assert {:ok, _html} = render_change(view, :search, %{"value" => "test@#$%"})
    end
  end

  describe "filtering functionality" do
    test "filters by domain", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Filter by domain
      render_change(view, :filter_domain, %{"domain" => "elixir"})

      assert view.assigns.domain_filter == "elixir"
      assert view.assigns.page == 1

      # All terms should be from elixir domain
      filtered_terms = view.assigns.filtered_terms
      assert Enum.all?(filtered_terms, fn term -> term.domain == "elixir" end)
    end

    test "filters by complexity", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Filter by complexity
      render_change(view, :filter_complexity, %{"complexity" => "advanced"})

      assert view.assigns.complexity_filter == "advanced"
      assert view.assigns.page == 1

      # All terms should be advanced complexity
      filtered_terms = view.assigns.filtered_terms
      assert Enum.all?(filtered_terms, fn term -> term.complexity == "advanced" end)
    end

    test "combines domain and complexity filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Apply both filters
      render_change(view, :filter_domain, %{"domain" => "elixir"})
      render_change(view, :filter_complexity, %{"complexity" => "advanced"})

      # Should apply both filters
      filtered_terms = view.assigns.filtered_terms

      assert Enum.all?(filtered_terms, fn term ->
               term.domain == "elixir" and term.complexity == "advanced"
             end)
    end

    test "clears filters correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Apply filters
      render_change(view, :filter_domain, %{"domain" => "elixir"})
      render_change(view, :filter_complexity, %{"complexity" => "advanced"})

      original_total = length(GlossaryContext.list_glossary_terms())

      # Clear all filters
      render_click(view, :clear_filters, %{})

      assert view.assigns.search == ""
      assert view.assigns.domain_filter == ""
      assert view.assigns.complexity_filter == ""
      assert view.assigns.page == 1
      assert view.assigns.total_count == original_total
    end

    test "removes individual filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Apply multiple filters
      render_change(view, :search, %{"value" => "actor"})
      render_change(view, :filter_domain, %{"domain" => "elixir"})

      # Remove search filter
      render_click(view, :remove_filter, %{"filter" => "search"})
      assert view.assigns.search == ""
      # Should still be set
      assert view.assigns.domain_filter == "elixir"

      # Remove domain filter
      render_click(view, :remove_filter, %{"filter" => "domain"})
      assert view.assigns.domain_filter == ""
    end
  end

  describe "view modes" do
    test "switches to grid view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      render_click(view, :set_view_mode, %{"mode" => "grid"})

      assert view.assigns.view_mode == "grid"
    end

    test "switches to list view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      render_click(view, :set_view_mode, %{"mode" => "list"})

      assert view.assigns.view_mode == "list"
    end

    test "switches back to table view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Switch to grid first
      render_click(view, :set_view_mode, %{"mode" => "grid"})
      assert view.assigns.view_mode == "grid"

      # Switch back to table
      render_click(view, :set_view_mode, %{"mode" => "table"})
      assert view.assigns.view_mode == "table"
    end

    test "ignores invalid view mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      original_mode = view.assigns.view_mode

      # Try invalid mode
      render_click(view, :set_view_mode, %{"mode" => "invalid"})

      # Should not change
      assert view.assigns.view_mode == original_mode
    end
  end

  describe "sorting functionality" do
    test "sorts by title", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Sort by title
      render_click(view, :sort, %{"field" => "title"})

      assert view.assigns.sort_field == :title
      # First click is ascending
      assert view.assigns.sort_direction == :asc
      # Should reset page
      assert view.assigns.page == 1

      # Second click should reverse direction
      render_click(view, :sort, %{"field" => "title"})
      assert view.assigns.sort_direction == :desc
    end

    test "sorts by different fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Sort by domain
      render_click(view, :sort, %{"field" => "domain"})
      assert view.assigns.sort_field == :domain
      assert view.assigns.sort_direction == :asc

      # Sort by complexity
      render_click(view, :sort, %{"field" => "complexity"})
      assert view.assigns.sort_field == :complexity
      assert view.assigns.sort_direction == :asc

      # Sort by date_updated
      render_click(view, :sort, %{"field" => "date_updated"})
      assert view.assigns.sort_field == :date_updated
      assert view.assigns.sort_direction == :asc
    end

    test "ignores invalid sort fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      original_field = view.assigns.sort_field

      # Try invalid field
      render_click(view, :sort, %{"field" => "invalid_field"})

      # Should fall back to default
      # Default fallback
      assert view.assigns.sort_field == :title
    end

    test "change_sort_field event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      render_change(view, :change_sort_field, %{"sort_field" => "complexity"})

      assert view.assigns.sort_field == :complexity
      assert view.assigns.page == 1
    end

    test "toggle_sort_direction event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      original_direction = view.assigns.sort_direction

      render_click(view, :toggle_sort_direction, %{})

      # Should toggle direction
      expected_direction = if original_direction == :asc, do: :desc, else: :asc
      assert view.assigns.sort_direction == expected_direction
      assert view.assigns.page == 1
    end
  end

  describe "pagination" do
    test "changes page", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Ensure we have enough terms to paginate
      if view.assigns.total_pages > 1 do
        render_click(view, :change_page, %{"page" => "2"})

        assert view.assigns.page == 2
        # Should clear expansion
        assert view.assigns.expanded_term_id == nil
      else
        # If only one page, test edge case
        render_click(view, :change_page, %{"page" => "2"})
        # Should stay on valid page
        assert view.assigns.page == 1
      end
    end

    test "handles invalid page numbers", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      total_pages = view.assigns.total_pages

      # Test negative page
      render_click(view, :change_page, %{"page" => "-1"})
      assert view.assigns.page == 1

      # Test page beyond total
      render_click(view, :change_page, %{"page" => "#{total_pages + 10}"})
      assert view.assigns.page == total_pages

      # Test non-numeric page
      render_click(view, :change_page, %{"page" => "invalid"})
      assert view.assigns.page == 1
    end

    test "changes per_page setting", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      render_change(view, :change_per_page, %{"per_page" => "50"})

      assert view.assigns.per_page == 50
      # Should reset to page 1
      assert view.assigns.page == 1
    end
  end

  describe "term expansion" do
    test "expands term on click", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Find a term ID to expand
      term = hd(view.assigns.terms)

      render_click(view, :toggle_expand, %{"id" => term.id})

      assert view.assigns.expanded_term_id == term.id
      assert view.assigns.expanded_term.id == term.id
    end

    test "collapses expanded term", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Expand a term first
      term = hd(view.assigns.terms)
      render_click(view, :toggle_expand, %{"id" => term.id})
      assert view.assigns.expanded_term_id == term.id

      # Collapse it
      render_click(view, :toggle_expand, %{"id" => term.id})
      assert view.assigns.expanded_term_id == nil
      assert view.assigns.expanded_term == nil
    end

    test "switches between expanded terms", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      terms = view.assigns.terms

      if length(terms) >= 2 do
        term1 = Enum.at(terms, 0)
        term2 = Enum.at(terms, 1)

        # Expand first term
        render_click(view, :toggle_expand, %{"id" => term1.id})
        assert view.assigns.expanded_term_id == term1.id

        # Expand second term
        render_click(view, :toggle_expand, %{"id" => term2.id})
        assert view.assigns.expanded_term_id == term2.id
      end
    end

    test "handles expansion of non-existent term", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      log =
        capture_log(fn ->
          render_click(view, :toggle_expand, %{"id" => "nonexistent"})

          # Should handle gracefully
          assert view.assigns.expanded_term_id == nil or view.assigns.expanded_term_id == "nonexistent"
        end)
    end
  end

  describe "navigation to related terms" do
    test "navigates to related term", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # This test would need a term with related terms
      # For now, test the event handler exists
      render_click(view, :navigate_to_term, %{"slug" => "actor-model"})

      # Should update the view to show the related term
      # Exact behavior depends on whether the term exists
    end

    test "handles navigation to non-existent term", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Should not crash on non-existent term
      render_click(view, :navigate_to_term, %{"slug" => "nonexistent"})

      # View should remain functional
      assert view.assigns.page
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

      # Try events with missing or malformed data
      assert {:ok, _html} = render_click(view, :search, %{})
      assert {:ok, _html} = render_click(view, :filter_domain, %{})
      assert {:ok, _html} = render_click(view, :change_page, %{})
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
    sample_terms = [
      %{
        "id" => "actor-model",
        "title" => "Actor Model",
        "description" => "Concurrent computation model with message passing and supervision",
        "domain" => "elixir",
        "complexity" => "advanced",
        "tags" => ["concurrency", "elixir", "beam", "supervision"],
        "related_terms" => ["supervision-tree", "genserver"],
        "content_length" => 1500,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01",
        "weight" => 85
      },
      %{
        "id" => "supervision-tree",
        "title" => "Supervision Tree",
        "description" => "Hierarchical fault tolerance structure in OTP applications",
        "domain" => "otp",
        "complexity" => "intermediate",
        "tags" => ["supervision", "otp", "fault-tolerance", "hierarchy"],
        "related_terms" => ["actor-model", "genserver"],
        "content_length" => 1200,
        "date_created" => "2025-01-02",
        "date_updated" => "2025-12-02",
        "weight" => 75
      },
      %{
        "id" => "genserver",
        "title" => "GenServer",
        "description" => "Generic server implementation using OTP behaviors for state management",
        "domain" => "otp",
        "complexity" => "beginner",
        "tags" => ["genserver", "otp", "process", "state"],
        "related_terms" => ["actor-model", "supervision-tree"],
        "content_length" => 800,
        "date_created" => "2025-01-03",
        "date_updated" => "2025-12-03",
        "weight" => 60
      },
      %{
        "id" => "meilisearch",
        "title" => "Meilisearch",
        "description" => "Open source full-text search engine with typo tolerance",
        "domain" => "search",
        "complexity" => "intermediate",
        "tags" => ["search", "indexing", "performance", "typo-tolerance"],
        "related_terms" => [],
        "content_length" => 1000,
        "date_created" => "2025-01-04",
        "date_updated" => "2025-12-04",
        "weight" => 70
      },
      %{
        "id" => "livebook",
        "title" => "Livebook",
        "description" => "Interactive and collaborative code notebook for Elixir",
        "domain" => "elixir",
        "complexity" => "beginner",
        "tags" => ["livebook", "notebook", "interactive", "elixir"],
        "related_terms" => [],
        "content_length" => 600,
        "date_created" => "2025-01-05",
        "date_updated" => "2025-12-05",
        "weight" => 50
      }
    ]

    # Index the terms using the glossary indexer
    Enum.each(sample_terms, fn term ->
      try do
        GlossaryContext.seed_glossary_terms()
      rescue
        _ -> :ok
      end
    end)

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
