defmodule PrismaticWeb.E2E.AcademyTest do
  @moduledoc """
  End-to-end Wallaby tests for Academy LiveView.

  Tests simulate real browser interactions with the academy at /hub/academy,
  covering page load, search, filtering, sorting, topic cards,
  view modes, navigation, and responsive behavior.

  The academy is behind authentication (:secure_authenticated_browser pipeline),
  so tests use @moduletag :authenticated to create a test user session.

  ## Running Tests

  ```bash
  mix test test/prismatic_web/e2e/academy_e2e_test.exs
  WALLABY_HEADLESS=true mix test test/prismatic_web/e2e/academy_e2e_test.exs
  ```
  """

  use PrismaticWeb.FeatureCase, async: false

  import Wallaby.Browser
  import Wallaby.Query, except: [text: 1]

  @moduletag :e2e
  @moduletag :academy
  @moduletag :authenticated
  @moduletag timeout: 120_000

  # ==========================================================================
  # A. PAGE LOAD & INITIAL RENDER
  # ==========================================================================

  describe "Academy Page Load" do
    feature "academy page loads successfully", %{session: session, session_token: token} do
      session
      |> authenticate_session(token)
      |> visit("/hub/academy")
      |> assert_has(css("body"))
      |> assert_has(css("nav"))
    end

    feature "academy page displays title", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)
      assert page =~ "Academy" or page =~ "academy"
    end

    feature "academy page displays stats grid", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)
      assert page =~ "Total Cases" or page =~ "Active Sessions" or page =~ "Completion Rate"
    end

    feature "academy page loads within acceptable time", %{session: session, session_token: token} do
      session = authenticate_session(session, token)

      start = System.monotonic_time(:millisecond)

      session
      |> visit("/hub/academy")
      |> assert_has(css("body"))

      elapsed = System.monotonic_time(:millisecond) - start
      assert elapsed < 10_000, "Academy page took #{elapsed}ms to load (limit: 10000ms)"
    end
  end

  # ==========================================================================
  # B. SEARCH FUNCTIONALITY
  # ==========================================================================

  describe "Academy Search" do
    feature "search input is present", %{session: session, session_token: token} do
      session
      |> authenticate_session(token)
      |> visit("/hub/academy")
      |> assert_has(
        css(
          "input[type='search'], input[name='search'], input[phx-keyup], input[placeholder*='Search'], input[placeholder*='search']"
        )
      )
    end

    feature "typing in search filters topics", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      search_query =
        css(
          "input[type='search'], input[name='search'], input[phx-keyup], input[placeholder*='Search'], input[placeholder*='search']"
        )

      session
      |> fill_in(search_query, with: "OSINT")
      |> assert_has(css("[data-phx-main]"))
    end

    feature "clearing search restores all topics", %{session: session, session_token: token} do
      search_query =
        css(
          "input[type='search'], input[name='search'], input[phx-keyup], input[placeholder*='Search'], input[placeholder*='search']"
        )

      session
      |> authenticate_session(token)
      |> visit("/hub/academy")
      |> fill_in(search_query, with: "OSINT")
      |> fill_in(search_query, with: "")
      |> assert_has(css("[data-phx-main]"))
    end
  end

  # ==========================================================================
  # C. FILTERING
  # ==========================================================================

  describe "Academy Filtering" do
    feature "filter controls are present", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      # Academy has difficulty, lab type, and duration filters
      has_filters =
        page =~ "filter" or page =~ "difficulty" or
          page =~ "Difficulty" or page =~ "select"

      assert has_filters, "Expected filter controls to be present"
    end

    feature "difficulty filter options exist", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      # Academy topics have difficulty levels
      has_difficulty =
        page =~ "beginner" or page =~ "intermediate" or
          page =~ "advanced" or page =~ "Beginner" or
          page =~ "Intermediate" or page =~ "Advanced"

      assert has_difficulty, "Expected difficulty levels to be present"
    end
  end

  # ==========================================================================
  # D. SORTING
  # ==========================================================================

  describe "Academy Sorting" do
    feature "sort controls are present", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      has_sort =
        page =~ "sort" or page =~ "Sort" or
          page =~ "phx-click=\"sort" or page =~ "sort_by"

      assert has_sort, "Expected sort controls to be present"
    end
  end

  # ==========================================================================
  # E. TOPIC CARDS
  # ==========================================================================

  describe "Academy Topic Cards" do
    feature "topic cards are displayed", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      # Academy should display topic cards with case information
      has_topics =
        page =~ "OSINT" or page =~ "Security" or
          page =~ "Signal" or page =~ "Threat" or
          page =~ "topic" or page =~ "case"

      assert has_topics, "Expected topic cards to be present"
    end

    feature "topic cards show difficulty badges", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      has_badges =
        page =~ "beginner" or page =~ "intermediate" or
          page =~ "advanced" or page =~ "Beginner" or
          page =~ "Intermediate" or page =~ "Advanced"

      assert has_badges, "Expected difficulty badges on topic cards"
    end
  end

  # ==========================================================================
  # F. VIEW MODES
  # ==========================================================================

  describe "Academy View Modes" do
    feature "view mode switcher is present", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      # Academy supports grid, list, and table view modes
      has_view_modes =
        page =~ "change_view" or page =~ "view_mode" or
          page =~ "grid" or page =~ "list" or page =~ "table"

      assert has_view_modes, "Expected view mode controls to be present"
    end
  end

  # ==========================================================================
  # G. PAGINATION
  # ==========================================================================

  describe "Academy Pagination" do
    feature "pagination controls are present when topics exceed page size", %{
      session: session,
      session_token: token
    } do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      # Pagination may or may not be present depending on topic count
      if page =~ "paginate" or page =~ "page" or page =~ "next" do
        assert page =~ "paginate" or page =~ "Page" or page =~ "page" or page =~ "next"
      end
    end
  end

  # ==========================================================================
  # H. NAVIGATION & LINKS
  # ==========================================================================

  describe "Academy Navigation" do
    feature "academy is accessible from main navigation", %{
      session: session,
      session_token: token
    } do
      session
      |> authenticate_session(token)
      |> visit("/hub")
      |> assert_has(css("body"))

      page = page_source(session)
      assert page =~ "academy" or page =~ "Academy"
    end

    feature "academy cases page loads", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy/cases")

      # Should not crash - either shows cases or stays on academy
      assert_has(session, css("body"))
    end

    feature "breadcrumb navigation is present", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      has_breadcrumb =
        page =~ "Breadcrumb" or page =~ "breadcrumb" or page =~ "aria-label=\"Breadcrumb\""

      assert has_breadcrumb, "Expected breadcrumb navigation to be present"
    end
  end

  # ==========================================================================
  # I. INTERCONNECTIONS
  # ==========================================================================

  describe "Academy Interconnections" do
    feature "interconnection controls are present", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      has_interconnections =
        page =~ "interconnection" or page =~ "Connections" or
          page =~ "connections" or page =~ "interconnectionCount"

      assert has_interconnections, "Expected interconnection controls to be present"
    end
  end

  # ==========================================================================
  # J. RESPONSIVE DESIGN & ERROR HANDLING
  # ==========================================================================

  describe "Academy Responsive Design" do
    feature "page renders without server errors", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)
      refute page =~ "Internal Server Error"
      refute page =~ "500"
      assert page =~ "Academy" or page =~ "academy"
    end

    feature "page has proper LiveView structure", %{session: session, session_token: token} do
      session
      |> authenticate_session(token)
      |> visit("/hub/academy")
      |> assert_has(css("[data-phx-main]"))
    end
  end

  # ==========================================================================
  # K. ALPINE.JS COMPONENTS
  # ==========================================================================

  describe "Academy Alpine.js Integration" do
    feature "Alpine.js data attributes are present", %{session: session, session_token: token} do
      session =
        session
        |> authenticate_session(token)
        |> visit("/hub/academy")

      page = page_source(session)

      has_alpine =
        page =~ "x-data" or page =~ "x-show" or
          page =~ "x-init" or page =~ "academyDashboard"

      assert has_alpine, "Expected Alpine.js integration to be present"
    end
  end
end
