
defmodule PrismaticWeb.Components.NavigationTest do
  @moduledoc """
  Comprehensive tests for navigation components to prevent regressions.

  Tests cover:
  - Main navbar rendering and functionality
  - Dropdown navigation components
  - Cross-link navigation system
  - Mobile navigation drawer
  - Responsive behavior
  - Active state management
  """

  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.Navigation

  describe "main_navbar/1" do
    test "renders main navigation bar with logo and brand" do
      assigns = %{current_page: :dashboard, class: ""}

      html = render_component(&main_navbar/1, assigns)

      # Test logo and brand presence
      assert html =~ "PRISMATIC"
      assert html =~ "Prismatic crystal icon"
      assert html =~ "bg-gradient-to-br from-indigo-600 via-purple-600 to-blue-600"

      # Test navigation structure
      assert html =~ "nav"
      assert html =~ "aria-label=\"Global\""
      assert html =~ "sticky top-0 z-50"
    end

    test "renders all dropdown navigation items" do
      assigns = %{current_page: :dashboard, class: ""}

      html = render_component(&main_navbar/1, assigns)

      # Test all main dropdown categories
      assert html =~ "Dashboard"
      assert html =~ "Intelligence"
      assert html =~ "Enterprise"
      assert html =~ "AI"
      assert html =~ "Platform"
      assert html =~ "Settings"

      # Test badges
      assert html =~ "27k"
      assert html =~ "27k+"
    end

    test "renders mobile menu button" do
      assigns = %{current_page: :dashboard, class: ""}

      html = render_component(&main_navbar/1, assigns)

      assert html =~ "data-drawer-target=\"drawer-navigation\""
      assert html =~ "data-drawer-show=\"drawer-navigation\""
      assert html =~ "Open main menu"
      assert html =~ "lg:hidden"
    end

    test "applies custom CSS classes" do
      assigns = %{current_page: :dashboard, class: "custom-class"}

      html = render_component(&main_navbar/1, assigns)

      assert html =~ "custom-class"
    end
  end

  describe "nav_dropdown/1" do
    test "renders dropdown button with proper attributes" do
      assigns = %{
        id: "test-dropdown",
        label: "Test Menu",
        icon: "chart-bar",
        current_page: :dashboard,
        items: [
          %{label: "Item 1", href: "/item1", description: "First item"},
          %{label: "Item 2", href: "/item2", description: "Second item"}
        ]
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Test dropdown button
      assert html =~ "data-dropdown-toggle=\"test-dropdown-dropdown\""
      assert html =~ "Test Menu"
      assert html =~ "<!-- Dropdown arrow -->"

      # Test dropdown menu
      assert html =~ "id=\"test-dropdown-dropdown\""
      assert html =~ "Test Menu Navigation"
      assert html =~ "Quick access to test menu features"
    end

    test "renders dropdown items with descriptions" do
      assigns = %{
        id: "test-dropdown",
        label: "Test Menu",
        icon: "chart-bar",
        current_page: :dashboard,
        items: [
          %{label: "Dashboard Overview", href: "/dashboard", description: "Main dashboard"},
          %{label: "Analytics", href: "/analytics", description: "Data analytics"}
        ]
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Test dropdown items
      assert html =~ "Dashboard Overview"
      assert html =~ "Main dashboard"
      assert html =~ "Analytics"
      assert html =~ "Data analytics"
      assert html =~ "href=\"/dashboard\""
      assert html =~ "href=\"/analytics\""
    end

    test "renders badge when provided" do
      assigns = %{
        id: "test-dropdown",
        label: "Intelligence",
        icon: "search-circle",
        current_page: :osint,
        badge: "27k",
        badge_color: "red",
        items: []
      }

      html = render_component(&nav_dropdown/1, assigns)

      assert html =~ "27k"
      assert html =~ "text-red-800 bg-red-100"
    end

    test "handles different badge colors" do
      colors = ["red", "blue", "indigo", "green", "yellow", "purple"]

      Enum.each(colors, fn color ->
        assigns = %{
          id: "test-dropdown",
          label: "Test",
          icon: "chart-bar",
          current_page: :dashboard,
          badge: "test",
          badge_color: color,
          items: []
        }

        html = render_component(&nav_dropdown/1, assigns)
        assert html =~ "text-#{color}-800 bg-#{color}-100"
      end)
    end
  end

  describe "cross_link_navigation/1" do
    test "renders quick navigation grid" do
      assigns = %{current_page: :dashboard, class: ""}

      html = render_component(&cross_link_navigation/1, assigns)

      # Test header
      assert html =~ "Quick Navigation"

      # Test grid structure
      assert html =~ "grid grid-cols-3 sm:grid-cols-4 md:grid-cols-6 lg:grid-cols-6 xl:grid-cols-8"

      # Test core navigation links
      assert html =~ "Dashboard"
      assert html =~ "System"
      assert html =~ "Analytics"
      assert html =~ "Due Diligence"
      assert html =~ "Investigations"
      assert html =~ "OSINT Hub"
      assert html =~ "AI Hub"
      assert html =~ "Prompt IDE"
      assert html =~ "Agents"
      assert html =~ "Financial"
      assert html =~ "Risk"
      assert html =~ "Legal"
      assert html =~ "Storage"
      assert html =~ "Knowledge"
      assert html =~ "Settings"
    end

    test "applies custom CSS classes" do
      assigns = %{current_page: :dashboard, class: "custom-nav-class"}

      html = render_component(&cross_link_navigation/1, assigns)

      assert html =~ "custom-nav-class"
    end

    test "renders responsive grid correctly" do
      assigns = %{current_page: :dashboard, class: ""}

      html = render_component(&cross_link_navigation/1, assigns)

      # Test responsive classes
      assert html =~ "grid-cols-3"      # mobile
      assert html =~ "sm:grid-cols-4"   # small
      assert html =~ "md:grid-cols-6"   # medium
      assert html =~ "lg:grid-cols-6"   # large
      assert html =~ "xl:grid-cols-8"   # extra large
    end
  end

  describe "quick_nav_link/1" do
    test "renders basic navigation link" do
      assigns = %{
        href: "/dashboard",
        icon: "📊",
        label: "Dashboard",
        current_page: :other
      }

      html = render_component(&quick_nav_link/1, assigns)

      assert html =~ "href=\"/dashboard\""
      assert html =~ "📊"
      assert html =~ "Dashboard"
      assert html =~ "text-gray-600 dark:text-gray-400"
    end

    test "highlights active navigation link" do
      assigns = %{
        href: "/dashboard",
        icon: "📊",
        label: "Dashboard",
        current_page: :dashboard
      }

      html = render_component(&quick_nav_link/1, assigns)

      # Test active state styling
      assert html =~ "text-indigo-600 dark:text-indigo-400"
      assert html =~ "bg-indigo-50 dark:bg-indigo-900/50"
      assert html =~ "ring-2 ring-indigo-200"
      assert html =~ "scale-110"
      assert html =~ "bg-indigo-500 rounded-full"
    end

    test "applies hover effects for inactive links" do
      assigns = %{
        href: "/analytics",
        icon: "📈",
        label: "Analytics",
        current_page: :dashboard
      }

      html = render_component(&quick_nav_link/1, assigns)

      assert html =~ "hover:text-indigo-600 dark:hover:text-indigo-400"
      assert html =~ "hover:bg-gray-50 dark:hover:bg-gray-700"
      assert html =~ "group-hover:scale-110"
    end

    test "renders responsive text sizes" do
      assigns = %{
        href: "/test",
        icon: "🔧",
        label: "Test",
        current_page: :other
      }

      html = render_component(&quick_nav_link/1, assigns)

      assert html =~ "text-base sm:text-lg"
      assert html =~ "text-[10px] sm:text-xs"
    end
  end

  describe "active page detection" do
    test "correctly identifies active pages" do
      # Test various page combinations
      assert PrismaticWeb.Components.Navigation.is_current_nav_page?(:dashboard, "/dashboard") == true
      assert PrismaticWeb.Components.Navigation.is_current_nav_page?(:due_diligence, "/dd") == true
      assert PrismaticWeb.Components.Navigation.is_current_nav_page?(:osint, "/osint") == true
      assert PrismaticWeb.Components.Navigation.is_current_nav_page?(:llm, "/llm") == true

      # Test non-matching pages
      assert PrismaticWeb.Components.Navigation.is_current_nav_page?(:dashboard, "/osint") == false
      assert PrismaticWeb.Components.Navigation.is_current_nav_page?(:osint, "/dashboard") == false
    end
  end

  describe "responsive behavior" do
    test "navigation shows on medium screens and up" do
      assigns = %{current_page: :dashboard, class: ""}

      html = render_component(&main_navbar/1, assigns)

      # Should show on medium screens and up
      assert html =~ "hidden md:flex md:items-center"
    end

    test "mobile drawer is available for small screens" do
      assigns = %{current_page: :dashboard, class: ""}

      html = render_component(&main_navbar/1, assigns)

      # Mobile menu button should be visible on small screens
      assert html =~ "flex lg:hidden"
      assert html =~ "data-drawer-target=\"drawer-navigation\""
    end
  end
end
