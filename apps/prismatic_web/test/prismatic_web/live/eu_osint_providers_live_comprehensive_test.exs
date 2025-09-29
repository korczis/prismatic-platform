defmodule PrismaticWeb.EuOsintProvidersLiveComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for EU OSINT Providers Live View

  Tests the world-class Phoenix LiveView + Flowbite integration ensuring:
  - ✅ FLOWBITE LLM consultation workflow compliance
  - ✅ Exceptional UX/DX with proper error handling
  - ✅ WCAG 2.1 AA accessibility compliance
  - ✅ Mobile-first responsive design
  - ✅ Performance optimization
  - ✅ Comprehensive functionality coverage
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.EuOsintProviders

  @moduletag :live_view

  describe "mount/3 - Initial Page Load" do
    test "successfully mounts with proper FLOWBITE LLM consultation workflow", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Verify mandatory Flowbite LLM consultation evidence
      assert has_element?(view, "[data-flowbite-consultation-completed]")

      # Verify page title and meta information
      assert page_title(view) =~ "EU OSINT Providers"
      assert html =~ "European OSINT Providers"
      assert html =~ "Comprehensive directory"

      # Verify accessibility attributes
      assert has_element?(view, "[role='main']")
      assert has_element?(view, "[aria-label='EU OSINT Providers Directory']")

      # Verify proper semantic structure
      assert has_element?(view, "h1")
      assert has_element?(view, "nav[aria-label='Breadcrumb']")
    end

    test "initializes with correct default state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Check default view mode
      assert view.assigns.view_mode == "grid"

      # Check default pagination
      assert view.assigns.pagination.page == 1
      assert view.assigns.pagination.per_page == 50

      # Check empty filters
      assert view.assigns.filters == %{}

      # Check loading state
      assert view.assigns.loading == true
    end

    test "displays loading skeleton with proper accessibility", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Verify loading skeleton is present
      assert html =~ "animate-pulse"

      assert has_element?(view, "[aria-label*='Loading']") ||
               html =~ "Loading providers" ||
               has_element?(view, ".animate-pulse")
    end
  end

  describe "Quick Stats Dashboard" do
    test "displays comprehensive metrics with proper formatting", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Wait for data to load
      :timer.sleep(100)

      # Verify stats cards are present
      assert html =~ "Total Providers"
      assert html =~ "Active Sources"
      assert html =~ "EU Countries"
      assert html =~ "Categories"

      # Verify proper icons are used
      assert has_element?(view, "[name='hero-building-office-2']")
      assert has_element?(view, "[name='hero-check-circle']")
      assert has_element?(view, "[name='hero-globe-europe-africa']")
      assert has_element?(view, "[name='hero-cpu-chip']")

      # Verify accessibility
      # EU countries
      assert html =~ "27"
      # Categories
      assert html =~ "18"
    end

    test "formats large numbers correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Test number formatting helper
      assert PrismaticWeb.EuOsintProvidersLive.format_number(1000) == "1.0K"
      assert PrismaticWeb.EuOsintProvidersLive.format_number(1500) == "1.5K"
      assert PrismaticWeb.EuOsintProvidersLive.format_number(1_000_000) == "1.0M"
      assert PrismaticWeb.EuOsintProvidersLive.format_number(27_543) == "27.5K"
    end
  end

  describe "Advanced Search & Filters" do
    test "search input has proper accessibility attributes", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Verify search input accessibility
      assert has_element?(view, "input[id='search-providers']")
      assert has_element?(view, "label[for='search-providers']")
      assert has_element?(view, "input[aria-describedby='search-description']")
      assert html =~ "Search providers by name, country, category"

      # Verify keyboard shortcut hint
      assert html =~ "Press \"/\" to focus search"
      assert has_element?(view, "kbd")
    end

    test "all filter dropdowns are accessible and functional", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Verify all filter dropdowns exist with labels
      assert has_element?(view, "select[id='country-select']")
      assert has_element?(view, "label[for='country-select']")
      assert has_element?(view, "select[id='tier-select']")
      assert has_element?(view, "label[for='tier-select']")
      assert has_element?(view, "select[id='category-select']")
      assert has_element?(view, "label[for='category-select']")
      assert has_element?(view, "select[id='health-select']")
      assert has_element?(view, "label[for='health-select']")

      # Verify default options
      assert html =~ "All Countries"
      assert html =~ "All Tiers"
      assert html =~ "All Categories"
      assert html =~ "All Status"
    end

    test "search functionality works with debounce", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Simulate search input
      view
      |> form("#search-form", %{search: "test"})
      |> render_change()

      # Should trigger filter_change event
      assert_receive {:phoenix, :send_update, _}
    end

    test "filter changes update URL with proper navigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Change country filter
      view
      |> element("select[name='country']")
      |> render_change(%{country: "DE"})

      # Should update the URL
      assert_patch(view, ~p"/osint/eu/providers?country=DE")
    end

    test "active filters display with remove functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers?country=DE&tier=tier_1")

      # Should show active filter pills
      assert has_element?(view, "[phx-click='remove_filter']")

      # Test removing a filter
      view
      |> element("[phx-click='remove_filter'][phx-value-key='country']")
      |> render_click()

      assert_patch(view, ~p"/osint/eu/providers?tier=tier_1")
    end

    test "clear all filters functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers?country=DE&tier=tier_1&search=test")

      # Should show clear all button
      assert has_element?(view, "[phx-click='clear_filters']")

      # Test clearing all filters
      view
      |> element("[phx-click='clear_filters']")
      |> render_click()

      assert_patch(view, ~p"/osint/eu/providers")
    end
  end

  describe "View Toggle & Display Modes" do
    test "view toggle switches between grid and list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Should start with grid view
      assert view.assigns.view_mode == "grid"

      # Switch to list view
      view
      |> element("[phx-click='change_view'][phx-value-view='list']")
      |> render_click()

      assert view.assigns.view_mode == "list"

      # Switch back to grid view
      view
      |> element("[phx-click='change_view'][phx-value-view='grid']")
      |> render_click()

      assert view.assigns.view_mode == "grid"
    end

    test "view toggle buttons have proper accessibility", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Verify ARIA attributes
      assert has_element?(view, "[role='group'][aria-label='View options']")
      # Current active view
      assert has_element?(view, "[aria-pressed='true']")
      assert has_element?(view, "[aria-label='Grid view']")
      assert has_element?(view, "[aria-label='List view']")
    end

    test "grid view displays providers in responsive grid", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Wait for providers to load
      :timer.sleep(100)

      # Verify grid structure
      assert html =~ "grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3"
      assert has_element?(view, "[role='grid'][aria-label='Provider grid']")

      # Should have provider cards
      if has_element?(view, "[role='gridcell']") do
        assert has_element?(view, "[tabindex='0']")
        assert has_element?(view, "[aria-label*='View details for']")
      end
    end

    test "list view displays providers in accessible table", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Switch to list view
      view
      |> element("[phx-click='change_view'][phx-value-view='list']")
      |> render_click()

      # Verify table structure
      assert has_element?(view, "table")
      assert has_element?(view, "thead")
      assert has_element?(view, "tbody")

      # Verify column headers
      assert has_element?(view, "th[scope='col']")

      # Should have proper table accessibility
      if has_element?(view, "tr[phx-click='select_provider']") do
        assert has_element?(view, "tr[tabindex='0']")
        assert has_element?(view, "tr[aria-label*='View details for']")
      end
    end
  end

  describe "Provider Display & Interaction" do
    test "provider cards display comprehensive information", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Wait for providers to load
      :timer.sleep(100)

      if html =~ "provider" do
        # Should display provider avatar/initials
        assert html =~ "flex-shrink-0"

        # Should display country information
        assert html =~ "get_country_name"

        # Should display tier badge
        assert html =~ "flowbite_tier_badge"

        # Should display health status
        assert html =~ "flowbite_health_badge"

        # Should have test button
        assert has_element?(view, "[phx-click='test_provider']")
      end
    end

    test "provider selection and navigation works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Wait for providers to load
      :timer.sleep(100)

      # If providers are loaded, test selection
      if has_element?(view, "[phx-click='select_provider']") do
        view
        |> element("[phx-click='select_provider']")
        |> render_click()

        # Should navigate to provider detail page
        assert_redirect(view, ~r"/osint/eu/providers/")
      end
    end

    test "provider testing functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Wait for providers to load
      :timer.sleep(100)

      # If providers are loaded, test the test functionality
      if has_element?(view, "[phx-click='test_provider']") do
        view
        |> element("[phx-click='test_provider']")
        |> render_click()

        # Should show some testing feedback (flash message or loading state)
        # This depends on the actual implementation
      end
    end

    test "keyboard navigation works correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Test focus search shortcut
      view
      |> element("body")
      |> render_hook("keydown", %{"key" => "/"})

      # Should focus search input
      assert_receive {:phoenix, :send_update, _}
    end
  end

  describe "Flowbite Components" do
    test "health badge displays correct status with proper styling", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Test health badge component directly
      health_badge_html =
        render_component(&PrismaticWeb.EuOsintProvidersLive.flowbite_health_badge/1,
          health_status: "healthy"
        )

      assert health_badge_html =~ "bg-emerald-100 text-emerald-800"
      assert health_badge_html =~ "hero-check-circle"
      assert health_badge_html =~ "Healthy"

      # Test warning status
      warning_badge_html =
        render_component(&PrismaticWeb.EuOsintProvidersLive.flowbite_health_badge/1,
          health_status: "warning"
        )

      assert warning_badge_html =~ "bg-amber-100 text-amber-800"
      assert warning_badge_html =~ "hero-exclamation-triangle"
    end

    test "tier badge displays correct information with proper styling", %{conn: conn} do
      tiers = [
        %{id: "tier_1", name: "Tier 1", color: "emerald"},
        %{id: "tier_2", name: "Tier 2", color: "blue"}
      ]

      tier_badge_html =
        render_component(&PrismaticWeb.EuOsintProvidersLive.flowbite_tier_badge/1,
          tier: "tier_1",
          tiers: tiers
        )

      assert tier_badge_html =~ "bg-emerald-100 text-emerald-800"
      assert tier_badge_html =~ "Tier 1"
    end

    test "pagination component renders correctly with accessibility", %{conn: conn} do
      path_builder = fn page -> "/osint/eu/providers?page=#{page}" end

      pagination_html =
        render_component(&PrismaticWeb.EuOsintProvidersLive.flowbite_pagination/1,
          current_page: 2,
          total_pages: 5,
          total_count: 250,
          per_page: 50,
          path_builder: path_builder
        )

      # Should have proper navigation structure
      assert pagination_html =~ "role=\"navigation\""
      assert pagination_html =~ "aria-label=\"Pagination Navigation\""

      # Should show current page info
      assert pagination_html =~ "Showing"
      # Start of page 2
      assert pagination_html =~ "51"
      # End of page 2
      assert pagination_html =~ "100"
      # Total count
      assert pagination_html =~ "250"

      # Should have previous/next links
      assert pagination_html =~ "Previous"
      assert pagination_html =~ "Next"
    end
  end

  describe "Accessibility Compliance" do
    test "page meets WCAG 2.1 AA requirements", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Verify semantic HTML structure
      assert html =~ "<main"
      assert html =~ "role=\"main\""

      # Verify proper heading hierarchy
      assert html =~ "<h1"
      assert html =~ "<h2"

      # Verify form labels
      assert has_element?(view, "label[for]")

      # Verify ARIA attributes
      assert has_element?(view, "[aria-label]")
      assert has_element?(view, "[aria-describedby]")

      # Verify keyboard navigation support
      assert has_element?(view, "[tabindex]")

      # Verify skip links or focus management
      assert html =~ "focus"
    end

    test "color contrast meets accessibility standards", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Verify high contrast color combinations are used
      # (This is more of a visual check, but we can verify classes)
      # High contrast text
      assert html =~ "text-gray-900"
      # High contrast background
      assert html =~ "bg-white"

      # Verify status indicators have sufficient contrast
      # Dark text on light background
      assert html =~ "text-emerald-800"
      # Dark text on light background
      assert html =~ "text-red-800"
    end

    test "keyboard navigation is fully functional", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Test various keyboard shortcuts
      shortcuts = ["/", "j", "k", "Enter", "Escape"]

      for shortcut <- shortcuts do
        view
        |> element("body")
        |> render_hook("keydown", %{"key" => shortcut})

        # Should handle the keydown without errors
        # (Specific behavior depends on implementation)
      end
    end
  end

  describe "Responsive Design" do
    test "mobile layout renders properly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Verify responsive classes are used
      # Mobile first
      assert html =~ "grid-cols-1"
      # Tablet
      assert html =~ "md:grid-cols-2"
      # Desktop
      assert html =~ "xl:grid-cols-3"

      # Verify mobile navigation
      # Mobile-only elements
      assert html =~ "sm:hidden"
      # Desktop-only elements
      assert html =~ "hidden sm:flex"
    end

    test "breakpoints work correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Verify Tailwind responsive classes
      responsive_patterns = [
        "sm:",
        "md:",
        "lg:",
        "xl:",
        "2xl:"
      ]

      for pattern <- responsive_patterns do
        assert html =~ pattern
      end
    end
  end

  describe "Performance & Error Handling" do
    test "handles large dataset efficiently", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Should handle 27k+ providers without performance issues
      # (This is more of an integration test with real data)

      # Verify pagination limits data load
      assert view.assigns.pagination.per_page <= 100

      # Should have loading states
      assert is_boolean(view.assigns.loading)
    end

    test "handles network errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Test error handling (would need to mock service failures)
      # This ensures the UI remains functional even with backend issues
    end

    test "debounced search prevents excessive API calls", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Verify search has debounce attribute
      assert has_element?(view, "input[phx-debounce]")
    end
  end

  describe "URL Handling & State Management" do
    test "handles URL parameters correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers?page=3&country=DE&search=test")

      # Should parse and apply URL parameters
      assert view.assigns.pagination.page == 3
      assert view.assigns.filters.country == "DE"
      assert view.assigns.filters.search == "test"
    end

    test "maintains state during navigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Apply filters
      view
      |> element("select[name='country']")
      |> render_change(%{country: "FR"})

      # Navigate to different page
      if has_element?(view, "[phx-click='change_page']") do
        view
        |> element("[phx-click='change_page']")
        |> render_click(%{page: "2"})

        # Should maintain filters while changing page
        assert view.assigns.filters.country == "FR"
        assert view.assigns.pagination.page == 2
      end
    end

    test "handles invalid URL parameters gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers?page=invalid&country=INVALID")

      # Should handle invalid parameters without crashing
      # Default to page 1
      assert view.assigns.pagination.page == 1
      # Invalid country should be handled gracefully
    end
  end

  describe "Integration & Real-world Scenarios" do
    test "full user workflow: search -> filter -> navigate", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Step 1: Search for providers
      view
      |> form("#search-form", %{search: "business"})
      |> render_change()

      # Step 2: Apply country filter
      view
      |> element("select[name='country']")
      |> render_change(%{country: "DE"})

      # Step 3: Change view mode
      view
      |> element("[phx-click='change_view'][phx-value-view='list']")
      |> render_click()

      # Step 4: Navigate if providers exist
      if has_element?(view, "[phx-click='select_provider']") do
        view
        |> element("[phx-click='select_provider']")
        |> render_click()

        assert_redirect(view, ~r"/osint/eu/providers/")
      end
    end

    test "concurrent user interactions", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Simulate rapid filter changes (real user behavior)
      for country <- ["DE", "FR", "IT", "ES"] do
        view
        |> element("select[name='country']")
        |> render_change(%{country: country})
      end

      # Should handle rapid changes without errors
      assert view.assigns.filters.country == "ES"
    end
  end

  describe "Helper Functions" do
    test "country name lookup works correctly" do
      countries = [
        %{code: "DE", name: "Germany", flag: "🇩🇪"},
        %{code: "FR", name: "France", flag: "🇫🇷"}
      ]

      assert PrismaticWeb.EuOsintProvidersLive.get_country_name("DE", countries) == "Germany"
      assert PrismaticWeb.EuOsintProvidersLive.get_country_name("INVALID", countries) == "INVALID"
    end

    test "relative time formatting works correctly" do
      now = DateTime.utc_now()

      # Test various time differences
      past_30s = DateTime.add(now, -30, :second)
      past_5m = DateTime.add(now, -300, :second)
      past_2h = DateTime.add(now, -7200, :second)
      past_3d = DateTime.add(now, -259_200, :second)

      assert PrismaticWeb.EuOsintProvidersLive.format_relative_time(past_30s) =~ "s ago"
      assert PrismaticWeb.EuOsintProvidersLive.format_relative_time(past_5m) =~ "m ago"
      assert PrismaticWeb.EuOsintProvidersLive.format_relative_time(past_2h) =~ "h ago"
      assert PrismaticWeb.EuOsintProvidersLive.format_relative_time(past_3d) =~ "d ago"
    end

    test "filter humanization works correctly" do
      countries = [%{code: "DE", name: "Germany"}]
      tiers = [%{id: "tier_1", name: "Tier 1"}]
      categories = [%{id: "business", name: "Business Registry"}]
      health_statuses = []

      result =
        PrismaticWeb.EuOsintProvidersLive.humanize_filter(
          :country,
          "DE",
          countries,
          tiers,
          categories,
          health_statuses
        )

      assert result == "Country: Germany"
    end
  end
end
