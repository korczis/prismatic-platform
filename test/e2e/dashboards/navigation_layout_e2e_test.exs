defmodule PrismaticWeb.E2E.NavigationLayoutTest do
  @moduledoc """
  Comprehensive E2E tests for Navigation and Layout.

  Tests cover:
  - Main navigation functionality
  - Dropdown menu interactions
  - Breadcrumb navigation
  - Sidebar collapse/expand
  - User menu and profile
  - Theme switching (if applicable)

  ## Test Categories
  - **Main Navigation**: Top-level menu items, links
  - **Dropdown Menus**: Hover/click interactions
  - **Breadcrumbs**: Navigation trail, clickable links
  - **Sidebar**: Collapse/expand, persistence
  - **User Menu**: Profile, settings, logout
  - **Responsive**: Mobile menu, hamburger
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :navigation
  @moduletag :layout

  describe "Navigation - Main Menu" do
    @tag :authenticated
    test "main navigation is visible", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("nav.main-navigation"))
      |> assert_has(css(".nav-item", count: :any))
    end

    @tag :authenticated
    test "all main menu items are present", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(link("Dashboard"))
      |> assert_has(link("Investigations"))
      |> assert_has(link("Analytics"))
      |> assert_has(link("Agents"))
      |> assert_has(link("Admin"))
    end

    @tag :authenticated
    test "clicking Dashboard navigates to dashboard", %{session: session} do
      session
      |> visit("/investigations")
      |> click(link("Dashboard"))
      |> assert_path("/dashboard")
      |> assert_has(css("h1", text: "Dashboard"))
    end

    @tag :authenticated
    test "clicking Investigations navigates to investigations", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(link("Investigations"))
      |> assert_path("/investigations")
      |> assert_has(css("h1", text: "Investigations"))
    end

    @tag :authenticated
    test "active menu item is highlighted", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".nav-item.active", text: "Dashboard"))

      session
      |> click(link("Investigations"))
      |> assert_has(css(".nav-item.active", text: "Investigations"))
      |> assert_element_not_present(css(".nav-item.active", text: "Dashboard"))
    end
  end

  describe "Navigation - Dropdown Menus" do
    @tag :authenticated
    test "Admin dropdown opens on click", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".nav-item.dropdown[data-nav='admin']"))
      |> assert_has(css(".dropdown-menu.show"))
      |> assert_has(link("Orchestrator"))
      |> assert_has(link("Settings"))
      |> assert_has(link("Users"))
    end

    @tag :authenticated
    test "Admin dropdown closes on outside click", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".nav-item.dropdown[data-nav='admin']"))
      |> assert_has(css(".dropdown-menu.show"))
      |> click(css("body"))
      |> assert_element_not_present(css(".dropdown-menu.show"))
    end

    @tag :authenticated
    test "clicking dropdown item navigates and closes menu", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".nav-item.dropdown[data-nav='admin']"))
      |> assert_has(css(".dropdown-menu.show"))
      |> click(link("Orchestrator"))
      |> assert_path("/admin/orchestrator")
      |> assert_element_not_present(css(".dropdown-menu.show"))
    end

    @tag :authenticated
    test "multiple dropdowns can be opened sequentially", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".nav-item.dropdown[data-nav='admin']"))
      |> assert_has(css(".dropdown-menu.show"))
      |> click(css(".nav-item.dropdown[data-nav='tools']"))
      |> assert_has(css(".dropdown-menu.show"))
      # First dropdown should close
      |> assert_has(css(".dropdown-menu.show", count: 1))
    end
  end

  describe "Navigation - Breadcrumbs" do
    @tag :authenticated
    test "breadcrumbs display on detail pages", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".breadcrumb"))
      |> assert_has(css(".breadcrumb-item", text: "Home"))
      |> assert_has(css(".breadcrumb-item.active", text: "Investigations"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "breadcrumbs show hierarchy on detail page", %{session: session} do
      session
      |> visit("/investigations/123")
      |> assert_has(css(".breadcrumb"))
      |> assert_has(css(".breadcrumb-item", text: "Home"))
      |> assert_has(css(".breadcrumb-item", text: "Investigations"))
      |> assert_has(css(".breadcrumb-item.active", text: "Case #123"))
    end

    @tag :authenticated
    test "clicking breadcrumb navigates to parent", %{session: session} do
      session
      |> visit("/investigations/new")
      |> assert_has(css(".breadcrumb"))
      |> click(css(".breadcrumb-item a", text: "Investigations"))
      |> assert_path("/investigations")
    end

    @tag :authenticated
    test "breadcrumb home link navigates to dashboard", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".breadcrumb-item a", text: "Home"))
      |> assert_path("/dashboard")
    end
  end

  describe "Navigation - Sidebar" do
    @tag :authenticated
    test "sidebar is visible by default on desktop", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> assert_has(css(".sidebar.expanded"))
      |> assert_has(css(".sidebar-content"))
    end

    @tag :authenticated
    test "sidebar collapse button toggles visibility", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> assert_has(css(".sidebar.expanded"))
      |> click(css(".sidebar-toggle"))
      |> assert_has(css(".sidebar.collapsed"))
      |> assert_element_not_present(css(".sidebar-content"))
    end

    @tag :authenticated
    test "sidebar expand button restores visibility", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> click(css(".sidebar-toggle"))
      |> assert_has(css(".sidebar.collapsed"))
      |> click(css(".sidebar-toggle"))
      |> assert_has(css(".sidebar.expanded"))
      |> assert_has(css(".sidebar-content"))
    end

    @tag :authenticated
    test "sidebar state persists across navigation", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> click(css(".sidebar-toggle"))
      |> assert_has(css(".sidebar.collapsed"))
      |> click(link("Investigations"))
      |> assert_has(css(".sidebar.collapsed"))
    end

    @tag :authenticated
    test "sidebar shows quick links", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> assert_has(css(".sidebar .quick-links"))
      |> assert_has(css(".quick-link", count: :any))
    end
  end

  describe "Navigation - User Menu" do
    @tag :authenticated
    test "user menu displays user email", %{session: session, user: user} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".user-menu"))
      |> assert_has(css(".user-email", text: user.email))
    end

    @tag :authenticated
    test "user menu opens on click", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".user-menu"))
      |> assert_has(css(".user-dropdown.show"))
      |> assert_has(link("Profile"))
      |> assert_has(link("Settings"))
      |> assert_has(link("Logout"))
    end

    @tag :authenticated
    test "clicking Profile navigates to profile page", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".user-menu"))
      |> click(link("Profile"))
      |> assert_path("/profile")
    end

    @tag :authenticated
    test "clicking Settings navigates to settings page", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".user-menu"))
      |> click(link("Settings"))
      |> assert_path("/settings")
    end

    @tag :authenticated
    test "clicking Logout logs out user", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".user-menu"))
      |> click(link("Logout"))
      |> assert_path("/")
      |> assert_element_not_present(css(".user-menu"))
      |> assert_has(link("Login"))
    end
  end

  describe "Navigation - Theme Switching" do
    @tag :authenticated
    test "theme toggle button is present", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".theme-toggle"))
    end

    @tag :authenticated
    test "clicking theme toggle switches to dark mode", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("html.light"))
      |> click(css(".theme-toggle"))
      |> assert_has(css("html.dark"))
    end

    @tag :authenticated
    test "clicking theme toggle switches back to light mode", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> assert_has(css("html.dark"))
      |> click(css(".theme-toggle"))
      |> assert_has(css("html.light"))
    end

    @tag :authenticated
    test "theme preference persists across navigation", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> assert_has(css("html.dark"))
      |> click(link("Investigations"))
      |> assert_has(css("html.dark"))
    end
  end

  describe "Navigation - Responsive Mobile Menu" do
    @tag :authenticated
    @tag :responsive
    test "hamburger menu is visible on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> assert_has(css(".mobile-menu-toggle"))
      |> assert_element_not_present(css(".desktop-navigation"))
    end

    @tag :authenticated
    @tag :responsive
    test "clicking hamburger opens mobile menu", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> click(css(".mobile-menu-toggle"))
      |> assert_has(css(".mobile-menu.open"))
      |> assert_has(link("Dashboard"))
      |> assert_has(link("Investigations"))
    end

    @tag :authenticated
    @tag :responsive
    test "clicking menu item closes mobile menu", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> click(css(".mobile-menu-toggle"))
      |> assert_has(css(".mobile-menu.open"))
      |> click(link("Investigations"))
      |> assert_element_not_present(css(".mobile-menu.open"))
      |> assert_path("/investigations")
    end

    @tag :authenticated
    @tag :responsive
    test "mobile menu shows user menu items", %{session: session, user: user} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> click(css(".mobile-menu-toggle"))
      |> assert_has(css(".mobile-menu.open"))
      |> assert_has(css(".user-email", text: user.email))
      |> assert_has(link("Profile"))
      |> assert_has(link("Logout"))
    end
  end

  describe "Layout - Responsive Behavior" do
    @tag :authenticated
    @tag :responsive
    test "mobile layout (375x667)", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> assert_has(css(".layout.mobile"))
      |> assert_has(css(".mobile-menu-toggle"))
      |> assert_element_not_present(css(".desktop-sidebar"))
    end

    @tag :authenticated
    @tag :responsive
    test "tablet layout (768x1024)", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/dashboard")
      |> assert_has(css(".layout.tablet"))
      |> assert_has(css("nav.main-navigation"))
    end

    @tag :authenticated
    @tag :responsive
    test "desktop layout (1920x1080)", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> assert_has(css(".layout.desktop"))
      |> assert_has(css(".desktop-sidebar"))
      |> assert_has(css("nav.main-navigation"))
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  # Helper functions would go here if needed
end
