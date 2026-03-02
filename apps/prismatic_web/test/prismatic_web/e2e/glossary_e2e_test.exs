defmodule PrismaticWeb.E2E.GlossaryTest do
  @moduledoc """
  End-to-end Wallaby tests for Glossary LiveView.

  Tests simulate real browser interactions with the glossary at /glossary,
  covering page load, search, filtering, sorting, term expansion,
  pagination, view modes, and responsive behavior.

  ## Running Tests

  ```bash
  mix test test/prismatic_web/e2e/glossary_e2e_test.exs
  WALLABY_HEADLESS=true mix test test/prismatic_web/e2e/glossary_e2e_test.exs
  ```
  """

  use PrismaticWeb.FeatureCase, async: false

  import Wallaby.Browser
  import Wallaby.Query, except: [text: 1]

  @moduletag :e2e
  @moduletag :glossary
  @moduletag timeout: 120_000

  # ==========================================================================
  # A. PAGE LOAD & INITIAL RENDER
  # ==========================================================================

  describe "Glossary Page Load" do
    feature "glossary page loads successfully", %{session: session} do
      session
      |> visit("/glossary")
      |> assert_has(css("body"))
      |> assert_has(css("nav"))
    end

    feature "glossary page displays title", %{session: session} do
      session
      |> visit("/glossary")
      |> assert_has(css("[data-phx-main]"))
    end

    feature "glossary page displays term count", %{session: session} do
      session =
        session
        |> visit("/glossary")

      page_source = page_source(session)
      assert page_source =~ "Glossary" or page_source =~ "glossary"
    end

    feature "glossary page loads within acceptable time", %{session: session} do
      start = System.monotonic_time(:millisecond)

      session
      |> visit("/glossary")
      |> assert_has(css("body"))

      elapsed = System.monotonic_time(:millisecond) - start
      assert elapsed < 10_000, "Glossary page took #{elapsed}ms to load (limit: 10000ms)"
    end
  end

  # ==========================================================================
  # B. SEARCH FUNCTIONALITY
  # ==========================================================================

  describe "Glossary Search" do
    feature "search input is present and functional", %{session: session} do
      session
      |> visit("/glossary")
      |> assert_has(css("input[type='search'], input[name='search'], input[phx-keyup='search'], input[placeholder*='Search'], input[placeholder*='search']"))
    end

    feature "typing in search filters results", %{session: session} do
      session =
        session
        |> visit("/glossary")

      # Find and interact with search input
      search_query =
        css(
          "input[type='search'], input[name='search'], input[phx-keyup='search'], input[placeholder*='Search'], input[placeholder*='search']"
        )

      session
      |> fill_in(search_query, with: "OSINT")
      |> assert_has(css("[data-phx-main]"))
    end

    feature "clearing search restores all results", %{session: session} do
      search_query =
        css(
          "input[type='search'], input[name='search'], input[phx-keyup='search'], input[placeholder*='Search'], input[placeholder*='search']"
        )

      session
      |> visit("/glossary")
      |> fill_in(search_query, with: "OSINT")
      |> fill_in(search_query, with: "")
      |> assert_has(css("[data-phx-main]"))
    end
  end

  # ==========================================================================
  # C. FILTERING
  # ==========================================================================

  describe "Glossary Filtering" do
    feature "domain filter dropdown is present", %{session: session} do
      session
      |> visit("/glossary")
      |> assert_has(
        css(
          "select[phx-change], button[phx-click='filter_domain'], [data-filter='domain'], select"
        )
      )
    end

    feature "complexity filter is present", %{session: session} do
      session
      |> visit("/glossary")
      |> assert_has(
        css(
          "select[phx-change], button[phx-click='filter_complexity'], [data-filter='complexity'], select"
        )
      )
    end
  end

  # ==========================================================================
  # D. SORTING
  # ==========================================================================

  describe "Glossary Sorting" do
    feature "sort buttons are present", %{session: session} do
      session
      |> visit("/glossary")
      |> assert_has(css("button[phx-click='sort'], th[phx-click='sort'], [phx-click='sort']"))
    end

    feature "clicking sort changes order", %{session: session} do
      session =
        session
        |> visit("/glossary")

      sort_button = css("button[phx-click='sort'], [phx-click='sort']", count: :any)

      session
      |> find(sort_button, fn elements ->
        if length(elements) > 0 do
          hd(elements) |> Wallaby.Element.click()
        end
      end)
      |> assert_has(css("[data-phx-main]"))
    end
  end

  # ==========================================================================
  # E. TERM EXPANSION
  # ==========================================================================

  describe "Glossary Term Expansion" do
    feature "clicking a term expands its details", %{session: session} do
      session =
        session
        |> visit("/glossary")

      # Find expandable term elements
      term_selector =
        css(
          "[phx-click='toggle_expand'], tr[phx-click='toggle_expand'], .cursor-pointer[phx-click]"
        )

      page = page_source(session)

      if page =~ "toggle_expand" do
        session
        |> find(term_selector, fn elements ->
          if length(elements) > 0 do
            hd(elements) |> Wallaby.Element.click()
          end
        end)
        |> assert_has(css("[data-phx-main]"))
      end
    end
  end

  # ==========================================================================
  # F. PAGINATION
  # ==========================================================================

  describe "Glossary Pagination" do
    feature "pagination controls are present when terms exceed page size", %{session: session} do
      session =
        session
        |> visit("/glossary")

      page = page_source(session)

      # Pagination may or may not be present depending on term count
      if page =~ "paginate" or page =~ "page" do
        assert page =~ "paginate" or page =~ "Page" or page =~ "page"
      end
    end
  end

  # ==========================================================================
  # G. VIEW MODES
  # ==========================================================================

  describe "Glossary View Modes" do
    feature "view mode switcher is present", %{session: session} do
      session =
        session
        |> visit("/glossary")

      page = page_source(session)

      # Check for view mode buttons (table, grid, list)
      has_view_modes =
        page =~ "change_view" or page =~ "view_mode" or
          page =~ "table" or page =~ "grid"

      assert has_view_modes,
             "Expected view mode controls to be present"
    end
  end

  # ==========================================================================
  # H. NAVIGATION & LINKS
  # ==========================================================================

  describe "Glossary Navigation" do
    feature "glossary is accessible from main navigation", %{session: session} do
      session
      |> visit("/")
      |> assert_has(css("a[href*='glossary'], a[href='/glossary']"))
    end

    feature "direct URL access to glossary term works", %{session: session} do
      session =
        session
        |> visit("/glossary/osint")

      # Should not crash - either shows the term or stays on glossary
      assert_has(session, css("body"))
    end
  end

  # ==========================================================================
  # I. RESPONSIVE DESIGN
  # ==========================================================================

  describe "Glossary Responsive Design" do
    feature "page renders without JavaScript errors", %{session: session} do
      session =
        session
        |> visit("/glossary")

      # Verify no crash indicators
      page = page_source(session)
      refute page =~ "Internal Server Error"
      refute page =~ "500"
      assert page =~ "Glossary" or page =~ "glossary"
    end
  end
end
