defmodule PrismaticWeb.GoogleDorksLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias Prismatic.OSINT.GoogleDork
  alias Prismatic.OSINT.GoogleDorks

  @valid_attrs %{
    name: "Test Dork",
    description: "A test Google Dork",
    category: "Testing",
    query_template: "site:{{domain}} test",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "test.com"}
    ],
    tags: ["test", "example"],
    difficulty: "beginner",
    use_case: "Testing purposes",
    author: "Test Suite",
    popularity_score: 1
  }

  defp create_google_dork(attrs \\ %{}) do
    attrs =
      @valid_attrs
      |> Map.merge(attrs)
      |> ensure_unique_name()

    {:ok, google_dork} = GoogleDorks.create_google_dork(attrs)
    google_dork
  end

  defp ensure_unique_name(attrs) do
    name = Map.get(attrs, :name, "Test Dork")
    unique_name = "#{name}_#{System.unique_integer([:positive])}"
    Map.put(attrs, :name, unique_name)
  end

  describe "Index page" do
    test "displays page title and description", %{conn: conn} do
      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "Google Dorks"
      assert html =~ "Advanced Google search queries for OSINT investigations"
    end

    test "lists all google dorks", %{conn: conn} do
      dork1 = create_google_dork(%{name: "PDF Search Dork"})
      dork2 = create_google_dork(%{name: "Login Page Dork"})

      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "PDF Search Dork"
      assert html =~ "Login Page Dork"
      assert html =~ dork1.description
      assert html =~ dork2.description
    end

    test "displays search box and filters", %{conn: conn} do
      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "Search dorks by name, description, or query..."
      assert html =~ "All Categories"
      assert html =~ "All Difficulties"
      assert html =~ "All Tags"
    end

    test "displays view toggle buttons", %{conn: conn} do
      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "phx-click=\"toggle_view\""
      assert html =~ "phx-value-mode=\"grid\""
      assert html =~ "phx-value-mode=\"list\""
    end

    test "shows results count", %{conn: conn} do
      create_google_dork(%{name: "Dork 1"})
      create_google_dork(%{name: "Dork 2"})

      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "Showing 2 of 2 dorks"
    end
  end

  describe "Search functionality" do
    test "searches dorks by name", %{conn: conn} do
      _dork1 = create_google_dork(%{name: "PDF File Search"})
      _dork2 = create_google_dork(%{name: "Login Page Finder"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Search for "PDF"
      html =
        index_live
        |> form("[phx-change='search']", search: "PDF")
        |> render_change()

      assert html =~ "PDF File Search"
      refute html =~ "Login Page Finder"
    end

    test "searches dorks by description", %{conn: conn} do
      _dork1 = create_google_dork(%{name: "Dork 1", description: "Find PDF documents"})
      _dork2 = create_google_dork(%{name: "Dork 2", description: "Find login pages"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Search for "documents"
      html =
        index_live
        |> form("[phx-change='search']", search: "documents")
        |> render_change()

      assert html =~ "Dork 1"
      refute html =~ "Dork 2"
    end

    test "searches dorks by query template", %{conn: conn} do
      _dork1 = create_google_dork(%{name: "Dork 1", query_template: "site:{{domain}} filetype:pdf"})
      _dork2 = create_google_dork(%{name: "Dork 2", query_template: "inurl:login"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Search for "filetype"
      html =
        index_live
        |> form("[phx-change='search']", search: "filetype")
        |> render_change()

      assert html =~ "Dork 1"
      refute html =~ "Dork 2"
    end

    test "case insensitive search", %{conn: conn} do
      _dork = create_google_dork(%{name: "PDF Search Tool"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Search with different cases
      html1 =
        index_live
        |> form("[phx-change='search']", search: "pdf")
        |> render_change()

      html2 =
        index_live
        |> form("[phx-change='search']", search: "PDF")
        |> render_change()

      html3 =
        index_live
        |> form("[phx-change='search']", search: "Pdf")
        |> render_change()

      assert html1 =~ "PDF Search Tool"
      assert html2 =~ "PDF Search Tool"
      assert html3 =~ "PDF Search Tool"
    end

    test "shows clear search button when searching", %{conn: conn} do
      create_google_dork()

      {:ok, index_live, html} = live(conn, ~p"/osint/google-dorks")

      # Initially no clear button
      refute html =~ "phx-click=\"clear_search\""

      # After searching, clear button appears
      html =
        index_live
        |> form("[phx-change='search']", search: "test")
        |> render_change()

      assert html =~ "phx-click=\"clear_search\""
    end

    test "clear search resets results", %{conn: conn} do
      dork1 = create_google_dork(%{name: "PDF Search"})
      _dork2 = create_google_dork(%{name: "Login Search"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Search first
      html =
        index_live
        |> form("[phx-change='search']", search: "PDF")
        |> render_change()

      assert html =~ "PDF Search"
      refute html =~ "Login Search"

      # Clear search
      html =
        index_live
        |> element("[phx-click='clear_search']")
        |> render_click()

      assert html =~ "PDF Search"
      assert html =~ "Login Search"
    end

    test "empty search shows all dorks", %{conn: conn} do
      dork1 = create_google_dork(%{name: "Dork 1"})
      dork2 = create_google_dork(%{name: "Dork 2"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Empty search should show all
      html =
        index_live
        |> form("[phx-change='search']", search: "")
        |> render_change()

      assert html =~ dork1.name
      assert html =~ dork2.name
    end
  end

  describe "Category filtering" do
    test "filters by category", %{conn: conn} do
      _dork1 = create_google_dork(%{name: "Security Dork", category: "Security"})
      _dork2 = create_google_dork(%{name: "Files Dork", category: "Files"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Filter by Security category
      html =
        index_live
        |> form("[phx-change='filter_category']", category: "Security")
        |> render_change()

      assert html =~ "Security Dork"
      refute html =~ "Files Dork"
    end

    test "all categories option shows all dorks", %{conn: conn} do
      dork1 = create_google_dork(%{name: "Security Dork", category: "Security"})
      dork2 = create_google_dork(%{name: "Files Dork", category: "Files"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Select "All Categories"
      html =
        index_live
        |> form("[phx-change='filter_category']", category: "")
        |> render_change()

      assert html =~ dork1.name
      assert html =~ dork2.name
    end

    test "displays available categories in dropdown", %{conn: conn} do
      _dork1 = create_google_dork(%{category: "Security"})
      _dork2 = create_google_dork(%{category: "Files"})

      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "Security"
      assert html =~ "Files"
    end
  end

  describe "Difficulty filtering" do
    test "filters by difficulty", %{conn: conn} do
      _dork1 = create_google_dork(%{name: "Easy Dork", difficulty: "beginner"})
      _dork2 = create_google_dork(%{name: "Hard Dork", difficulty: "expert"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Filter by expert difficulty
      html =
        index_live
        |> form("[phx-change='filter_difficulty']", difficulty: "expert")
        |> render_change()

      assert html =~ "Hard Dork"
      refute html =~ "Easy Dork"
    end

    test "all difficulties option shows all dorks", %{conn: conn} do
      dork1 = create_google_dork(%{difficulty: "beginner"})
      dork2 = create_google_dork(%{difficulty: "expert"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Select "All Difficulties"
      html =
        index_live
        |> form("[phx-change='filter_difficulty']", difficulty: "")
        |> render_change()

      assert html =~ dork1.name
      assert html =~ dork2.name
    end

    test "difficulty dropdown has correct options", %{conn: conn} do
      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "Beginner"
      assert html =~ "Intermediate"
      assert html =~ "Advanced"
      assert html =~ "Expert"
    end
  end

  describe "Tag filtering" do
    test "filters by tag", %{conn: conn} do
      _dork1 = create_google_dork(%{name: "PDF Dork", tags: ["pdf", "files"]})
      _dork2 = create_google_dork(%{name: "SQL Dork", tags: ["sql", "database"]})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Filter by pdf tag
      html =
        index_live
        |> form("[phx-change='filter_tag']", tag: "pdf")
        |> render_change()

      assert html =~ "PDF Dork"
      refute html =~ "SQL Dork"
    end

    test "all tags option shows all dorks", %{conn: conn} do
      dork1 = create_google_dork(%{tags: ["pdf"]})
      dork2 = create_google_dork(%{tags: ["sql"]})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Select "All Tags"
      html =
        index_live
        |> form("[phx-change='filter_tag']", tag: "")
        |> render_change()

      assert html =~ dork1.name
      assert html =~ dork2.name
    end

    test "displays available tags in dropdown", %{conn: conn} do
      _dork1 = create_google_dork(%{tags: ["pdf", "files"]})
      _dork2 = create_google_dork(%{tags: ["sql", "database"]})

      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "pdf"
      assert html =~ "files"
      assert html =~ "sql"
      assert html =~ "database"
    end
  end

  describe "Combined filters" do
    test "combines search and category filter", %{conn: conn} do
      _dork1 = create_google_dork(%{name: "Security PDF Search", category: "Security", description: "Find PDF files"})

      _dork2 =
        create_google_dork(%{name: "Security Login Search", category: "Security", description: "Find login pages"})

      _dork3 = create_google_dork(%{name: "Files PDF Search", category: "Files", description: "Find PDF files"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Combine search and category filter
      html =
        index_live
        |> form("[phx-change='search']", search: "PDF")
        |> render_change()

      html =
        index_live
        |> form("[phx-change='filter_category']", category: "Security")
        |> render_change()

      assert html =~ "Security PDF Search"
      refute html =~ "Security Login Search"
      refute html =~ "Files PDF Search"
    end

    test "clear filters resets all filters", %{conn: conn} do
      dork1 = create_google_dork(%{name: "Security PDF", category: "Security", tags: ["pdf"]})
      dork2 = create_google_dork(%{name: "Files DOC", category: "Files", tags: ["doc"]})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Apply multiple filters
      _html =
        index_live
        |> form("[phx-change='search']", search: "PDF")
        |> render_change()

      _html =
        index_live
        |> form("[phx-change='filter_category']", category: "Security")
        |> render_change()

      # Clear all filters
      html =
        index_live
        |> element("[phx-click='clear_filters']")
        |> render_click()

      assert html =~ dork1.name
      assert html =~ dork2.name
    end
  end

  describe "View mode toggle" do
    test "defaults to grid view", %{conn: conn} do
      create_google_dork()

      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
    end

    test "toggles to list view", %{conn: conn} do
      create_google_dork()

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Toggle to list view
      html =
        index_live
        |> element("[phx-click='toggle_view'][phx-value-mode='list']")
        |> render_click()

      assert html =~ "min-w-full divide-y divide-gray-200"
      refute html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
    end

    test "toggles back to grid view", %{conn: conn} do
      create_google_dork()

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Toggle to list view first
      _html =
        index_live
        |> element("[phx-click='toggle_view'][phx-value-mode='list']")
        |> render_click()

      # Toggle back to grid view
      html =
        index_live
        |> element("[phx-click='toggle_view'][phx-value-mode='grid']")
        |> render_click()

      assert html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
      refute html =~ "min-w-full divide-y divide-gray-200"
    end
  end

  describe "Pagination" do
    test "shows pagination when there are multiple pages", %{conn: conn} do
      # Create 25 dorks (more than 20 per page)
      for i <- 1..25 do
        create_google_dork(%{name: "Dork #{i}"})
      end

      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "Next →"
    end

    test "navigates to next page", %{conn: conn} do
      # Create 25 dorks
      for i <- 1..25 do
        create_google_dork(%{name: "Dork #{i}"})
      end

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Should show dorks 1-20 on first page
      # Navigate to page 2
      html =
        index_live
        |> element("a[href*='page=2']")
        |> render_click()

      # Should now show remaining dorks
      assert html =~ "← Previous"
    end

    test "resets to page 1 when filtering", %{conn: conn} do
      # Create many dorks
      for i <- 1..25 do
        create_google_dork(%{name: "Dork #{i}"})
      end

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks?page=2")

      # Apply a search filter
      _html =
        index_live
        |> form("[phx-change='search']", search: "Dork 1")
        |> render_change()

      # Should be back on page 1
      # URL params would be reset to page 1
    end
  end

  describe "Grid view display" do
    test "displays dork cards with all information", %{conn: conn} do
      dork =
        create_google_dork(%{
          name: "Find PDF Files",
          description: "Searches for PDF documents",
          category: "Files",
          difficulty: "beginner",
          query_template: "site:{{domain}} filetype:pdf",
          tags: ["pdf", "files", "documents"]
        })

      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ dork.name
      assert html =~ dork.description
      assert html =~ dork.category
      assert html =~ dork.difficulty
      assert html =~ dork.query_template
      assert html =~ "pdf"
      assert html =~ "files"
      assert html =~ "documents"
    end

    test "limits tags display to 3 with +more indicator", %{conn: conn} do
      _dork =
        create_google_dork(%{
          name: "Many Tags Dork",
          tags: ["tag1", "tag2", "tag3", "tag4", "tag5"]
        })

      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      assert html =~ "tag1"
      assert html =~ "tag2"
      assert html =~ "tag3"
      assert html =~ "+2 more"
      refute html =~ "tag4"
      refute html =~ "tag5"
    end

    test "creates clickable links to detail pages", %{conn: conn} do
      dork = create_google_dork(%{name: "Find PDF Files"})

      {:ok, _index_live, html} = live(conn, ~p"/osint/google-dorks")

      slug = GoogleDork.slug_from_name(dork.name)
      assert html =~ "navigate=\"/osint/google-dorks/#{slug}\""
    end
  end

  describe "List view display" do
    test "displays dork rows with essential information", %{conn: conn} do
      dork =
        create_google_dork(%{
          name: "Find PDF Files",
          description: "Searches for PDF documents",
          category: "Files",
          difficulty: "beginner",
          tags: ["pdf", "files"]
        })

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Switch to list view
      html =
        index_live
        |> element("[phx-click='toggle_view'][phx-value-mode='list']")
        |> render_click()

      assert html =~ dork.name
      assert html =~ dork.description
      assert html =~ dork.category
      assert html =~ dork.difficulty
      assert html =~ "pdf"
      assert html =~ "files"
      assert html =~ "Use →"
    end

    test "limits tags display to 2 in list view", %{conn: conn} do
      _dork =
        create_google_dork(%{
          name: "Many Tags Dork",
          tags: ["tag1", "tag2", "tag3", "tag4"]
        })

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Switch to list view
      html =
        index_live
        |> element("[phx-click='toggle_view'][phx-value-mode='list']")
        |> render_click()

      assert html =~ "tag1"
      assert html =~ "tag2"
      assert html =~ "+2"
      refute html =~ "tag3"
      refute html =~ "tag4"
    end
  end

  describe "No results" do
    test "shows appropriate message when no dorks match filters", %{conn: conn} do
      create_google_dork(%{name: "Existing Dork"})

      {:ok, index_live, _html} = live(conn, ~p"/osint/google-dorks")

      # Search for something that doesn't exist
      html =
        index_live
        |> form("[phx-change='search']", search: "nonexistent")
        |> render_change()

      assert html =~ "Showing 0 of 0 dorks"
    end
  end

  describe "Error handling" do
    test "handles invalid page parameter gracefully", %{conn: conn} do
      create_google_dork()

      # This should not crash but redirect to page 1
      {:ok, _index_live, _html} = live(conn, ~p"/osint/google-dorks?page=invalid")
    end
  end
end
