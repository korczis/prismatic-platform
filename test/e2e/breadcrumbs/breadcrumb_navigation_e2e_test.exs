defmodule PrismaticWeb.E2E.BreadcrumbNavigationTest do
  @moduledoc """
  Comprehensive E2E tests for Breadcrumb Navigation.

  Tests cover:
  - Breadcrumb rendering
  - Navigation hierarchy
  - Clickable links
  - Dynamic breadcrumbs
  - Accessibility
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :breadcrumbs
  @moduletag :navigation

  describe "Breadcrumb Navigation - Rendering" do
    @tag :authenticated
    test "breadcrumbs visible on all pages", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".breadcrumb"))
      |> visit("/investigations")
      |> assert_has(css(".breadcrumb"))
    end

    @tag :authenticated
    test "home link always present", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".breadcrumb-item", text: "Home"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "hierarchy shown for nested pages", %{session: session} do
      session
      |> visit("/investigations/123")
      |> assert_has(css(".breadcrumb-item", text: "Home"))
      |> assert_has(css(".breadcrumb-item", text: "Investigations"))
      |> assert_has(css(".breadcrumb-item.current"))
    end

    @tag :authenticated
    test "current page not a link", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".breadcrumb-item.current:not(a)"))
    end
  end

  describe "Breadcrumb Navigation - Links" do
    @tag :authenticated
    test "home link navigates to dashboard", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".breadcrumb-item a", text: "Home"))
      |> assert_path("/dashboard")
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "parent link navigates correctly", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".breadcrumb-item a", text: "Investigations"))
      |> assert_path("/investigations")
    end

    @tag :authenticated
    test "breadcrumb links maintain filters", %{session: session} do
      session
      |> visit("/investigations?status=completed")
      |> click(css(".investigation-row:first-child a"))
      |> click(css(".breadcrumb-item a", text: "Investigations"))
      |> execute_script("return window.location.search.includes('status=completed')")
    end
  end

  describe "Breadcrumb Navigation - Dynamic" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "shows entity name in breadcrumb", %{session: session} do
      session
      |> visit("/investigations/123")
      |> assert_has(css(".breadcrumb-item", text: "Case #123"))
    end

    @tag :authenticated
    test "truncates long names", %{session: session} do
      session
      |> visit("/investigations/very-long-investigation-name-that-should-be-truncated")
      |> assert_has(css(".breadcrumb-item.truncated"))
    end

    @tag :authenticated
    test "full name shown on hover", %{session: session} do
      session
      |> visit("/investigations/very-long-name")
      |> hover(css(".breadcrumb-item.truncated"))
      |> assert_has(css(".breadcrumb-tooltip"))
    end
  end

  describe "Breadcrumb Navigation - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "breadcrumbs have nav landmark", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css("nav.breadcrumb[aria-label]"))
    end

    @tag :authenticated
    @tag :a11y
    test "current page indicated with aria", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".breadcrumb-item[aria-current='page']"))
    end

    @tag :authenticated
    @tag :a11y
    test "separator not read by screen reader", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".breadcrumb-separator[aria-hidden='true']"))
    end

    @tag :authenticated
    @tag :a11y
    test "keyboard navigable", %{session: session} do
      session
      |> visit("/investigations")
      |> send_keys([:tab, :tab])
      |> assert_has(css(".breadcrumb-item a:focus"))
    end
  end

  describe "Breadcrumb Navigation - Responsive" do
    @tag :authenticated
    @tag :responsive
    test "breadcrumbs collapse on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations/123/results")
      |> assert_has(css(".breadcrumb-collapsed"))
    end

    @tag :authenticated
    @tag :responsive
    test "can expand collapsed breadcrumbs", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations/123/results")
      |> click(css(".breadcrumb-expand"))
      |> assert_has(css(".breadcrumb-item", count: :any))
    end

    @tag :authenticated
    @tag :responsive
    test "full breadcrumbs on desktop", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/investigations/123/results")
      |> assert_element_not_present(css(".breadcrumb-collapsed"))
    end
  end
end
