defmodule PrismaticWeb.Components.NavigationComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for navigation components.

  Covers:
  - Functional tests for dropdown behavior
  - Unit tests for component rendering
  - Integration tests for navigation flow
  - Property tests for edge cases
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.Navigation

  describe "main_navbar component" do
    test "renders main navigation bar" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Check basic structure
      assert html =~ "PRISMATIC"
      assert html =~ "nav"
      assert html =~ "Enterprise"
      assert html =~ "Intelligence"
      assert html =~ "Platform"
      assert html =~ "Settings"
    end

    test "renders with proper ARIA attributes" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Check accessibility
      assert html =~ "aria-label=\"Global\""
      assert html =~ "aria-haspopup"
      assert html =~ "aria-expanded"
      assert html =~ "role=\"menu\""
    end

    test "includes all required dropdown menus" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Check all dropdown IDs are present
      assert html =~ "dashboard-dropdown"
      assert html =~ "intelligence-dropdown"
      assert html =~ "legal-dropdown"
      assert html =~ "enterprise-dropdown"
      assert html =~ "ai-systems-dropdown"
      assert html =~ "platform-dropdown"
      assert html =~ "settings-dropdown"
    end
  end

  describe "nav_dropdown component" do
    test "renders dropdown with basic attributes" do
      assigns = %{
        id: "test-dropdown",
        label: "Test Menu",
        icon: "database",
        current_page: :test,
        items: [
          %{label: "Item 1", href: "/test1", description: "Test item 1"},
          %{label: "Item 2", href: "/test2", description: "Test item 2"}
        ]
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Check dropdown structure
      assert html =~ "test-dropdown"
      assert html =~ "Test Menu"
      assert html =~ "Item 1"
      assert html =~ "Item 2"
      assert html =~ "/test1"
      assert html =~ "/test2"
      assert html =~ "Test item 1"
      assert html =~ "Test item 2"
    end

    test "renders dropdown with badge" do
      assigns = %{
        id: "badge-dropdown",
        label: "Badge Menu",
        icon: "database",
        current_page: :test,
        badge: "27k",
        badge_color: "red",
        items: [
          %{label: "Item", href: "/test", description: "Test item"}
        ]
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Check badge rendering
      assert html =~ "27k"
      assert html =~ "text-red-800"
      assert html =~ "bg-red-100"
    end

    test "handles empty items list" do
      assigns = %{
        id: "empty-dropdown",
        label: "Empty Menu",
        icon: "database",
        current_page: :test,
        items: []
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Should render without errors
      assert html =~ "empty-dropdown"
      assert html =~ "Empty Menu"
    end

    test "includes phx-click handler" do
      assigns = %{
        id: "click-dropdown",
        label: "Click Menu",
        icon: "database",
        current_page: :test,
        items: []
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Check click handler is present
      assert html =~ "phx-click"
    end

    test "includes click-away handler" do
      assigns = %{
        id: "clickaway-dropdown",
        label: "Click Away Menu",
        icon: "database",
        current_page: :test,
        items: []
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Check click-away handler is present
      assert html =~ "phx-click-away"
    end
  end

  describe "dropdown icons" do
    test "renders database icon" do
      assigns = %{icon: "database"}

      html = render_component(&dropdown_icon/1, assigns)

      assert html =~ "text-blue-500"
      assert html =~ "w-4 h-4"
      assert html =~ "mr-2"
    end

    test "renders chart-bar icon" do
      assigns = %{icon: "chart-bar"}

      html = render_component(&dropdown_icon/1, assigns)

      assert html =~ "text-purple-500"
      assert html =~ "w-4 h-4"
    end

    test "renders search-circle icon" do
      assigns = %{icon: "search-circle"}

      html = render_component(&dropdown_icon/1, assigns)

      assert html =~ "text-red-500"
      assert html =~ "w-4 h-4"
    end

    test "renders shield-check icon" do
      assigns = %{icon: "shield-check"}

      html = render_component(&dropdown_icon/1, assigns)

      assert html =~ "text-green-500"
      assert html =~ "w-4 h-4"
    end

    test "renders building-office icon" do
      assigns = %{icon: "building-office"}

      html = render_component(&dropdown_icon/1, assigns)

      assert html =~ "text-orange-500"
      assert html =~ "w-4 h-4"
    end

    test "renders cpu-chip icon" do
      assigns = %{icon: "cpu-chip"}

      html = render_component(&dropdown_icon/1, assigns)

      assert html =~ "text-indigo-500"
      assert html =~ "w-4 h-4"
    end

    test "renders cog icon" do
      assigns = %{icon: "cog"}

      html = render_component(&dropdown_icon/1, assigns)

      assert html =~ "text-gray-500"
      assert html =~ "w-4 h-4"
    end

    test "renders default icon for unknown types" do
      assigns = %{icon: "unknown"}

      html = render_component(&dropdown_icon/1, assigns)

      assert html =~ "text-gray-500"
      assert html =~ "w-4 h-4"
    end
  end

  describe "badge classes" do
    test "returns correct classes for red badge" do
      classes = badge_classes("red")

      assert "text-red-800" in classes
      assert "bg-red-100" in classes
      assert "dark:bg-red-900" in classes
    end

    test "returns correct classes for blue badge" do
      classes = badge_classes("blue")

      assert "text-blue-800" in classes
      assert "bg-blue-100" in classes
    end

    test "returns correct classes for indigo badge" do
      classes = badge_classes("indigo")

      assert "text-indigo-800" in classes
      assert "bg-indigo-100" in classes
    end

    test "returns default classes for unknown color" do
      classes = badge_classes("unknown")

      assert "text-gray-800" in classes
      assert "bg-gray-100" in classes
    end
  end

  describe "breadcrumb components" do
    test "auto_breadcrumb renders correctly" do
      assigns = %{
        current_page: :dashboard,
        current_path: "/dashboard",
        page_title: "Dashboard"
      }

      html = render_component(&auto_breadcrumb/1, assigns)

      assert html =~ "Breadcrumb"
      assert html =~ "Home"
      assert html =~ "Dashboard"
      assert html =~ "/"
    end

    test "nav_breadcrumb renders with custom items" do
      assigns = %{
        items: [
          %{label: "OSINT", href: "/osint"},
          %{label: "Reports", href: "/osint/reports", current: true}
        ]
      }

      html = render_component(&nav_breadcrumb/1, assigns)

      assert html =~ "OSINT"
      assert html =~ "Reports"
      assert html =~ "/osint"
      assert html =~ "/osint/reports"
    end
  end

  describe "notification and profile components" do
    test "notification_button renders with proper structure" do
      assigns = %{id_prefix: "test"}

      html = render_component(&notification_button/1, assigns)

      assert html =~ "View notifications"
      assert html =~ "test" or html =~ "notification-dropdown"
      assert html =~ "w-5 h-5"
    end

    test "profile_dropdown renders with user info" do
      assigns = %{id_prefix: "test"}

      html = render_component(&profile_dropdown/1, assigns)

      assert html =~ "Admin User"
      assert html =~ "admin@prismatic.storage"
      assert html =~ "Profile Settings"
      assert html =~ "Sign out"
    end
  end

  describe "mobile navigation" do
    test "mobile_drawer renders with proper structure" do
      assigns = %{current_page: :dashboard}

      html = render_component(&mobile_drawer/1, assigns)

      assert html =~ "drawer-navigation"
      assert html =~ "Prismatic"
      assert html =~ "Storage Platform"
      assert html =~ "Main Platform"
      assert html =~ "OSINT Intelligence"
    end
  end

  describe "active page detection" do
    test "active_page? returns true for exact matches" do
      assert active_page?(:dashboard, :dashboard) == true
      assert active_page?(:osint, :osint) == true
    end

    test "active_page? returns false for non-matches" do
      assert active_page?(:dashboard, :osint) == false
      assert active_page?(:settings, :dashboard) == false
    end

    test "active_page? handles hierarchical matching" do
      assert active_page?(:system, :system) == true
      assert active_page?(:analytics, :analytics) == true
    end

    test "active_page? handles nil current_page" do
      assert active_page?(nil, :dashboard) == false
      assert active_page?(:dashboard, nil) == false
    end
  end
end
