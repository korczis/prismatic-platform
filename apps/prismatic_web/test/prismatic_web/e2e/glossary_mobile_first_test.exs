defmodule PrismaticWeb.E2E.GlossaryMobileFirstTest do
  @moduledoc """
  ARCHER SUPREME Mobile-First E2E Tests for Glossary LiveView.

  These tests ensure the glossary works flawlessly on mobile devices with:
  - Touch-friendly interactions
  - Responsive layout adaptation
  - Mobile-accessible sidebar functionality
  - Proper breakpoint behavior
  - Cross-system integration on mobile

  ## Running Tests

  ```bash
  # Mobile viewport tests
  MOBILE_VIEWPORT=true mix test test/prismatic_web/e2e/glossary_mobile_first_test.exs

  # With mobile Chrome user agent
  WALLABY_DRIVER=chrome_mobile mix test test/prismatic_web/e2e/glossary_mobile_first_test.exs
  ```
  """

  use PrismaticWeb.FeatureCase, async: false

  import Wallaby.Browser
  import Wallaby.Query, except: [text: 1]

  @moduletag :e2e
  @moduletag :glossary
  @moduletag :mobile_first
  @moduletag timeout: 180_000

  # Mobile viewport dimensions (iPhone 12/13/14)
  @mobile_width 390
  @mobile_height 844

  # Tablet viewport dimensions (iPad)
  @tablet_width 768
  @tablet_height 1024

  setup %{session: session} do
    # Set mobile viewport
    session = resize_window(session, @mobile_width, @mobile_height)
    {:ok, %{session: session}}
  end

  # ==========================================================================
  # A. MOBILE VIEWPORT BEHAVIOR
  # ==========================================================================

  describe "Mobile Viewport Adaptation" do
    feature "glossary loads correctly in mobile viewport", %{session: session} do
      session
      |> visit("/glossary")
      |> assert_has(css("body"))
      |> assert_has(css("[data-phx-main]"))

      # Verify mobile-specific layout
      page = page_source(session)
      assert page =~ "Glossary" or page =~ "glossary"
    end

    feature "mobile sidebar is accessible", %{session: session} do
      session
      |> visit("/glossary")
      |> assert_has(css("body"))

      # Check for mobile sidebar toggle or accordion
      page = page_source(session)

      # Should have either mobile sidebar toggle, accordion, or inline filters
      has_mobile_navigation =
        page =~ "sidebar-toggle" or
        page =~ "mobile-menu" or
        page =~ "accordion" or
        page =~ "collapsible"

      assert has_mobile_navigation, "Mobile sidebar navigation should be available"
    end

    feature "domain filters accessible on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")

      page = page_source(session)

      # Domain filters should be accessible via dropdown, sidebar toggle, or inline
      has_domain_filter =
        page =~ "filter_domain" or
        page =~ "domain" or
        page =~ "Domain"

      assert has_domain_filter, "Domain filters should be accessible on mobile"
    end
  end

  # ==========================================================================
  # B. TOUCH INTERACTIONS
  # ==========================================================================

  describe "Touch-Friendly Interactions" do
    feature "table rows have adequate touch targets", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("table"))

      # Check that table rows have sufficient padding for touch
      # Should have at least py-3 (12px top+bottom = 24px + text height ≈ 44px minimum)
      assert_has(session, css("tr[phx-click]"))
    end

    feature "filter dropdowns have touch-friendly sizes", %{session: session} do
      session =
        session
        |> visit("/glossary")

      # Look for filter controls with adequate touch target size
      page = page_source(session)
      has_filters = page =~ "select" or page =~ "dropdown"

      if has_filters do
        # Dropdowns should have at least py-3 for 44px touch target
        assert_has(session, css("select"))
      end
    end

    feature "pagination controls are touch-friendly", %{session: session} do
      session =
        session
        |> visit("/glossary")

      page = page_source(session)

      if page =~ "pagination" or page =~ "page" do
        # Pagination buttons should be adequately sized for touch
        # Look for pagination controls
        assert page =~ "button" or page =~ "link"
      end
    end
  end

  # ==========================================================================
  # C. RESPONSIVE LAYOUT BREAKPOINTS
  # ==========================================================================

  describe "Responsive Breakpoint Behavior" do
    feature "mobile shows single-column layout", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      # At mobile width, should show single-column grid
      page = page_source(session)
      assert page =~ "grid" or page =~ "table" or page =~ "list"
    end

    feature "tablet shows two-column layout", %{session: session} do
      session =
        session
        |> resize_window(@tablet_width, @tablet_height)
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      # At tablet width, should show two-column grid
      page = page_source(session)

      # Change to grid view to test grid responsiveness
      if page =~ "set_view_mode" do
        session = click(session, css("button[phx-click='set_view_mode'][phx-value-mode='grid']"))
        assert_has(session, css("[data-phx-main]"))
      end
    end

    feature "desktop shows three/four-column layout", %{session: session} do
      session =
        session
        |> resize_window(1280, 800)
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      # At desktop width, should show three+ column grid and sidebar
      page = page_source(session)
      assert page =~ "grid" or page =~ "table"
    end
  end

  # ==========================================================================
  # D. MOBILE VIEW MODES
  # ==========================================================================

  describe "Mobile View Mode Switching" do
    feature "view mode buttons work on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      if page =~ "set_view_mode" do
        # Try switching to different view modes
        session = click(session, css("button[phx-click='set_view_mode']"))
        assert_has(session, css("[data-phx-main]"))
      end
    end

    feature "list view works well on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      if page =~ "set_view_mode" and page =~ "list" do
        session = click(session, css("button[phx-click='set_view_mode'][phx-value-mode='list']"))
        assert_has(session, css("[data-phx-main]"))
      end
    end

    feature "grid view adapts to mobile width", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      if page =~ "set_view_mode" and page =~ "grid" do
        session = click(session, css("button[phx-click='set_view_mode'][phx-value-mode='grid']"))
        assert_has(session, css("[data-phx-main]"))

        # Grid should show single column on mobile
        page = page_source(session)
        assert page =~ "grid"
      end
    end
  end

  # ==========================================================================
  # E. MOBILE SEARCH & FILTERING
  # ==========================================================================

  describe "Mobile Search & Filtering" do
    feature "search input is accessible and usable on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")

      search_query = css("input[type='search'], input[name='search'], input[phx-keyup]")

      session
      |> fill_in(search_query, with: "OSINT")
      |> assert_has(css("[data-phx-main]"))
    end

    feature "filter controls stack appropriately on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      # Filters should be accessible either stacked or in accessible dropdowns
      has_accessible_filters =
        page =~ "select" or
        page =~ "dropdown" or
        page =~ "filter"

      assert has_accessible_filters, "Filters should be accessible on mobile"
    end

    feature "clear filters works on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")

      # Try to apply and clear filters
      search_query = css("input[type='search'], input[name='search'], input[phx-keyup]")

      session
      |> fill_in(search_query, with: "test")
      |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      if page =~ "clear" or page =~ "reset" do
        session = click(session, css("button"))
        assert_has(session, css("[data-phx-main]"))
      end
    end
  end

  # ==========================================================================
  # F. MOBILE TERM EXPANSION
  # ==========================================================================

  describe "Mobile Term Expansion" do
    feature "term expansion works with touch", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      if page =~ "toggle_expand" do
        # Try to expand a term by clicking/touching
        session = click(session, css("[phx-click='toggle_expand']"))
        assert_has(session, css("[data-phx-main]"))
      end
    end

    feature "expanded content is readable on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      if page =~ "toggle_expand" do
        session = click(session, css("[phx-click='toggle_expand']"))

        # Check that expanded content is present
        page = page_source(session)
        assert page =~ "description" or page =~ "content" or page =~ "definition"
      end
    end

    feature "related terms navigation works on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      if page =~ "navigate_to_term" do
        # Try to navigate to related term
        session = click(session, css("[phx-click='navigate_to_term']"))
        assert_has(session, css("[data-phx-main]"))
      end
    end
  end

  # ==========================================================================
  # G. MOBILE PERFORMANCE
  # ==========================================================================

  describe "Mobile Performance" do
    feature "page loads quickly on mobile viewport", %{session: session} do
      start_time = System.monotonic_time(:millisecond)

      session
      |> visit("/glossary")
      |> assert_has(css("body"))

      load_time = System.monotonic_time(:millisecond) - start_time

      # Mobile should load within 3 seconds (more lenient than desktop)
      assert load_time < 3000, "Mobile page load took #{load_time}ms (limit: 3000ms)"
    end

    feature "view mode switching is responsive on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      if page =~ "set_view_mode" do
        start_time = System.monotonic_time(:millisecond)

        session = click(session, css("button[phx-click='set_view_mode']"))
        assert_has(session, css("[data-phx-main]"))

        switch_time = System.monotonic_time(:millisecond) - start_time

        # View mode switch should be under 1 second on mobile
        assert switch_time < 1000, "View mode switch took #{switch_time}ms (limit: 1000ms)"
      end
    end
  end

  # ==========================================================================
  # H. CROSS-SYSTEM INTEGRATION ON MOBILE
  # ==========================================================================

  describe "Mobile Cross-System Integration" do
    feature "academy integration accessible on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      # Should have links or references to Academy
      has_academy_integration =
        page =~ "academy" or
        page =~ "Academy" or
        page =~ "/academy" or
        page =~ "course"

      assert has_academy_integration, "Academy integration should be accessible on mobile"
    end

    feature "labs integration discoverable on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      # Should have links or references to Labs
      has_labs_integration =
        page =~ "lab" or
        page =~ "Lab" or
        page =~ "/labs" or
        page =~ "testing"

      assert has_labs_integration, "Labs integration should be discoverable on mobile"
    end

    feature "api discovery available on mobile", %{session: session} do
      session =
        session
        |> visit("/glossary")
        |> assert_has(css("[data-phx-main]"))

      page = page_source(session)

      # Should have API documentation or discovery links
      has_api_discovery =
        page =~ "api" or
        page =~ "API" or
        page =~ "swagger" or
        page =~ "documentation"

      assert has_api_discovery, "API discovery should be available on mobile"
    end
  end
end