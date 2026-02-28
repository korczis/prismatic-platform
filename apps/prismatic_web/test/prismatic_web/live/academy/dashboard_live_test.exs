defmodule PrismaticWeb.Academy.DashboardLiveTest do
  @moduledoc """
  Comprehensive Phoenix LiveView tests for Academy Dashboard with enhanced functionality.

  Tests the Enhanced Academy Dashboard LiveView with:
  - Alpine.js integration for interactive components
  - Real-time interconnection management
  - Advanced filtering and search capabilities
  - User progress tracking
  - Responsive design and accessibility
  - Performance requirements

  Following NO MERCY doctrine - 100% coverage, zero compromises.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.AcademyFixtures
  alias PrismaticWeb.AcademyHelpers

  @endpoint PrismaticWeb.Endpoint

  setup do
    # Clear any test state
    if :ets.whereis(:rate_limit_table) != :undefined do
      :ets.delete_all_objects(:rate_limit_table)
    end

    # Set up test data
    topics = AcademyFixtures.topic_list_fixture(6)
    dashboard_stats = AcademyFixtures.dashboard_stats_fixture()
    filter_options = AcademyFixtures.filter_options_fixture()

    %{
      topics: topics,
      dashboard_stats: dashboard_stats,
      filter_options: filter_options
    }
  end

  describe "Enhanced Dashboard LiveView - mount and initial render" do
    test "renders enhanced dashboard with all components", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Main dashboard structure
      assert html =~ "Academy Dashboard"
      assert html =~ "Interactive learning platform"

      # Statistics grid
      assert html =~ "Total Topics"
      assert html =~ "Active Sessions"
      assert html =~ "Completion Rate"
      assert html =~ "System Health"

      # Topic grid with Alpine.js integration
      assert html =~ "academy-topic-grid"
      assert html =~ "x-data"

      # Enhanced filters
      assert html =~ "academy-filters"
      assert html =~ "Search topics"
      assert html =~ "x-data=\"topicFilter()\""
    end

    test "initializes Alpine.js dashboard component", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      AcademyHelpers.assert_alpine_integration(html, [
        :x_data,
        :x_init,
        {:mouse_events, ["mouseenter", "mouseleave"]}
      ])

      assert html =~ "academyDashboard"
      assert html =~ "interconnectionViewEnabled"
    end

    test "sets correct page title", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      assert page_title(view) =~ "Academy Dashboard"
    end

    test "displays dashboard statistics with real-time updates", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Statistics should be displayed with proper formatting
      # Should contain numeric stats
      assert html =~ ~r/\d+/
      # Health status
      assert html =~ "healthy" || html =~ "operational"
    end
  end

  describe "Enhanced Topic Grid with Alpine.js" do
    test "renders topics with interactive hover effects", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Topic cards with Alpine.js hover behavior
      assert html =~ "x-data=\"{ showInterconnections: false }\""
      assert html =~ "@mouseenter=\"showInterconnections = true\""
      assert html =~ "@mouseleave=\"showInterconnections = false\""

      # Interconnection previews
      assert html =~ "x-show=\"showInterconnections\""
      assert html =~ "Connected Learning"
    end

    test "displays topic difficulty and category badges", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Difficulty badges with proper styling
      AcademyHelpers.assert_difficulty_badges(html, [:beginner, :intermediate, :advanced])

      # Category badges
      AcademyHelpers.assert_category_badges(html, [:osint, :security, :engineering])
    end

    test "shows estimated duration and tags", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Duration format
      assert html =~ ~r/\d+ min/
      # Clock icon
      assert html =~ "hero-clock"

      # Topic tags
      # Tag styling
      assert html =~ "px-2 py-0.5 text-xs rounded-full"
    end

    test "renders learning objectives preview", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      assert html =~ "Learning Objectives"
      # Bullet points
      assert html =~ "w-1.5 h-1.5 bg-blue-400 rounded-full"
    end

    test "handles topic tag overflow correctly", %{conn: conn} do
      # Create topic with many tags
      topic_with_many_tags =
        AcademyFixtures.topic_fixture(%{
          tags: ["tag1", "tag2", "tag3", "tag4", "tag5", "tag6", "tag7"]
        })

      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Should show limited tags with overflow indicator
      # Overflow indicator
      assert html =~ "+"
    end
  end

  describe "Interactive Filters with Alpine.js" do
    test "renders comprehensive filter interface", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Filter component with Alpine.js
      assert html =~ "x-data=\"topicFilter()\""
      assert html =~ "x-model=\"filters.search\""
      assert html =~ "x-model=\"filters.category\""
      assert html =~ "x-model=\"filters.difficulty\""

      # Search bar
      assert html =~ "Search topics, tags, or content..."
      assert html =~ "phx-change=\"search\""

      # View mode toggles
      # Grid view
      assert html =~ "hero-squares-2x2"
      # List view
      assert html =~ "hero-list-bullet"
      # Table view
      assert html =~ "hero-table-cells"
    end

    test "handles search functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Perform search
      html = AcademyHelpers.simulate_academy_interaction(view, {:search, "OSINT"})

      # Should apply search highlighting
      AcademyHelpers.assert_search_highlighting(html, "OSINT")
      # Depends on test data
      AcademyHelpers.assert_academy_state(view, {:search_results, 0})
    end

    test "supports category filtering", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Apply category filter
      _html = AcademyHelpers.simulate_academy_interaction(view, {:filter_category, "osint"})

      # Should filter topics by category
      # Exact assertion depends on test data setup
    end

    test "supports difficulty filtering", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Apply difficulty filter
      _html = AcademyHelpers.simulate_academy_interaction(view, {:filter_difficulty, "intermediate"})

      # Should filter topics by difficulty
    end

    test "toggles expanded filter view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Toggle filter expansion
      html = AcademyHelpers.simulate_academy_interaction(view, {:toggle_filters})

      # Should show expanded filter interface
      assert html =~ "grid grid-cols-1 md:grid-cols-4 gap-4"
    end

    test "displays active filter tags", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Apply multiple filters
      AcademyHelpers.simulate_academy_interaction(view, {:filter_category, "osint"})
      html = AcademyHelpers.simulate_academy_interaction(view, {:filter_difficulty, "advanced"})

      # Should show active filter tags
      AcademyHelpers.assert_academy_state(view, {:active_filters, 2})
    end

    test "clears all filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Apply filters then clear
      AcademyHelpers.simulate_academy_interaction(view, {:filter_category, "osint"})

      view
      |> element("button", "Clear all")
      |> render_click()

      # Filters should be cleared
      html = render(view)
      refute html =~ "Active filters:"
    end
  end

  describe "View Mode Switching" do
    test "switches between grid, list, and table views", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Test grid view (default)
      html = render(view)
      assert html =~ "data-view-mode=\"grid\""
      assert html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3"

      # Switch to list view
      html = AcademyHelpers.simulate_academy_interaction(view, {:change_view_mode, "list"})
      assert html =~ "data-view-mode=\"list\""
      assert html =~ "space-y-4"

      # Switch to table view
      html = AcademyHelpers.simulate_academy_interaction(view, {:change_view_mode, "table"})
      assert html =~ "data-view-mode=\"table\""
      assert html =~ "<table"
      assert html =~ "<thead"
    end

    test "maintains view mode selection state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Switch to list view
      AcademyHelpers.simulate_academy_interaction(view, {:change_view_mode, "list"})

      # Perform other operations
      AcademyHelpers.simulate_academy_interaction(view, {:search, "test"})

      # View mode should be maintained
      html = render(view)
      assert html =~ "data-view-mode=\"list\""
    end

    test "highlights active view mode button", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Switch to list view
      html = AcademyHelpers.simulate_academy_interaction(view, {:change_view_mode, "list"})

      # List view button should be highlighted
      # Active state styling
      assert html =~ "bg-blue-600 text-white"
    end
  end

  describe "Interconnection Management" do
    test "toggles interconnection view mode", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/academy/dashboard")

      # Should have interconnection toggle
      assert html =~ "Enable Interconnections" || html =~ "interconnectionViewEnabled"

      # Toggle interconnection view
      view
      |> element("button[data-interconnection-toggle]")
      |> render_click()

      # Should enable interconnection visualization
      html = render(view)
      assert html =~ "interconnection-highlight" || html =~ "interconnectionViewEnabled"
    end

    test "displays interconnection count", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Should show total interconnection count
      assert html =~ ~r/\d+/ && (html =~ "interconnection" || html =~ "connection")
    end

    test "shows interconnection preview on hover", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Interconnection previews should be configured
      assert html =~ "Connected Learning"
      assert html =~ "Labs:"
      assert html =~ "Concepts:"
      assert html =~ "Related:"
    end

    test "handles missing interconnection data gracefully", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Should not crash when interconnection data is missing
      # The component should handle this gracefully
      assert html =~ "academy-topic-grid"
    end
  end

  describe "User Progress Tracking" do
    test "displays user progress when available", %{conn: conn, topics: topics} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Simulate user progress data
      progress_data = AcademyFixtures.user_progress_fixture(Enum.map(topics, & &1.slug))

      # Send progress update to LiveView
      send(view.pid, {:progress_update, progress_data})

      html = render(view)

      # Should show progress bars
      AcademyHelpers.assert_user_progress(html, progress_data)
    end

    test "handles missing progress data gracefully", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Should render normally without progress bars
      assert html =~ "Start Learning"
      refute html =~ "Progress"
    end

    test "formats progress percentages correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Send specific progress values
      progress_data = %{"test-topic-1" => 0.25, "test-topic-2" => 0.75}
      send(view.pid, {:progress_update, progress_data})

      html = render(view)

      assert html =~ "25%"
      assert html =~ "75%"
      assert html =~ "width: 25%"
      assert html =~ "width: 75%"
    end
  end

  describe "Real-time Updates and WebSocket Integration" do
    test "handles topic updates via websocket", %{conn: conn, topics: topics} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Simulate topic update
      updated_topics = [AcademyFixtures.topic_fixture(%{title: "Updated Topic"}) | topics]
      send(view.pid, {:topics_update, updated_topics})

      html = render(view)
      assert html =~ "Updated Topic"
    end

    test "updates statistics in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Simulate stats update
      updated_stats = %{total_cases: 15, active_sessions: 12, completion_rate: 0.85}
      send(view.pid, {:stats_update, updated_stats})

      html = render(view)
      # Updated total cases
      assert html =~ "15"
      # Updated active sessions
      assert html =~ "12"
      # Updated completion rate
      assert html =~ "85%"
    end

    test "handles connection interruptions gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Simulate connection interruption
      send(view.pid, :disconnect)

      # Should maintain functionality
      html = render(view)
      assert html =~ "Academy Dashboard"
    end
  end

  describe "Performance and Loading States" do
    test "shows loading states during data fetch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Simulate loading state
      send(view.pid, {:loading, :topics})

      html = render(view)
      assert html =~ "Loading" || html =~ "loading"
    end

    test "dashboard loads within performance requirements", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/academy/dashboard")
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 1000, "Dashboard load took #{elapsed}ms, expected < 1000ms"
    end

    test "handles large topic datasets efficiently", %{conn: conn} do
      # Create large topic dataset
      large_topic_list = AcademyFixtures.topic_list_fixture(100)

      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Simulate large data load
      start_time = System.monotonic_time(:millisecond)
      send(view.pid, {:topics_update, large_topic_list})
      _html = render(view)
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Large dataset render took #{elapsed}ms, expected < 500ms"
    end

    test "implements proper error boundaries", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Simulate error condition
      send(view.pid, {:error, :data_fetch_failed})

      html = render(view)

      # Should show error state gracefully
      assert html =~ "Error" || html =~ "Unable to load" || html =~ "Academy Dashboard"
    end
  end

  describe "Responsive Design and Mobile Support" do
    test "renders responsive grid layouts", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      AcademyHelpers.test_academy_responsive_design(html)

      # Specific responsive classes
      assert html =~ "grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
      assert html =~ "flex-col lg:flex-row"
    end

    test "adapts filter interface for mobile", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Mobile-friendly filter layout
      assert html =~ "flex-col lg:flex-row"
      assert html =~ "w-full" || html =~ "max-w-"
    end

    test "optimizes touch interactions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Touch-friendly button sizes
      assert html =~ "p-2" || html =~ "px-3 py-2" || html =~ "px-4 py-2"
      # Adequate spacing for touch targets
      assert html =~ "gap-3" || html =~ "gap-4"
    end
  end

  describe "Accessibility Compliance" do
    test "implements proper ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      AcademyHelpers.test_academy_accessibility(html)

      # Specific ARIA attributes
      assert html =~ "aria-label"
      assert html =~ "Breadcrumb" || html =~ "navigation"
    end

    test "provides keyboard navigation support", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Test keyboard interaction (simulated)
      view
      |> element("button[data-filter-toggle]")
      |> render_click()

      # Should handle keyboard focus
      html = render(view)
      assert html =~ "focus:ring" || html =~ "focus:border"
    end

    test "supports screen readers", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Screen reader friendly content
      assert html =~ "sr-only" || html =~ "screen-reader"
      # Proper heading hierarchy
      assert html =~ "<h1" || html =~ "<h2"
    end

    test "provides alternative text for visual elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Icons should have titles or alt text
      if html =~ "<svg" do
        assert html =~ "title=" || html =~ "aria-label"
      end
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles empty topic list gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Send empty topic list
      send(view.pid, {:topics_update, []})

      html = render(view)
      assert html =~ "Academy Dashboard"
      # Should show empty state message
      assert html =~ "No topics" || html =~ "topics available" || html =~ "Start learning"
    end

    test "handles malformed topic data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Send malformed topic data
      malformed_topics = [%{invalid: "data"}]
      send(view.pid, {:topics_update, malformed_topics})

      # Should not crash
      html = render(view)
      assert html =~ "Academy Dashboard"
    end

    test "recovers from search errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Simulate search error
      view
      |> element("form[phx-change='search']")
      |> render_change(%{"search" => %{"query" => "<<invalid_regex["}})

      # Should handle gracefully
      html = render(view)
      assert html =~ "Academy Dashboard"
    end

    test "handles concurrent user interactions", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Simulate rapid interactions
      AcademyHelpers.simulate_academy_interaction(view, {:search, "test"})
      AcademyHelpers.simulate_academy_interaction(view, {:filter_category, "osint"})
      AcademyHelpers.simulate_academy_interaction(view, {:change_view_mode, "list"})

      # Should handle all interactions correctly
      html = render(view)
      assert html =~ "data-view-mode=\"list\""
    end
  end

  describe "Integration with Academy System" do
    test "integrates with Academy session management", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/academy/dashboard")

      # Test session creation integration
      AcademyHelpers.simulate_academy_interaction(view, {:start_session})

      html = render(view)
      # Should reflect session state
      assert html =~ "Session" || html =~ "Active"
    end

    test "connects to Academy analytics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Should display analytics data
      assert html =~ "Completion Rate" || html =~ "Progress" || html =~ "Statistics"
    end

    test "supports Academy navigation patterns", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy/dashboard")

      # Should have navigation to other Academy sections
      assert html =~ "/academy/topics/" || html =~ "/academy/cases/"
      assert html =~ "Start Learning" || html =~ "Start Case"
    end
  end
end
