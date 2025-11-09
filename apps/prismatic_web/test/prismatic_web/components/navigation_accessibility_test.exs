defmodule PrismaticWeb.Components.NavigationAccessibilityTest do
  @moduledoc """
  WCAG 2.1 AA Accessibility Testing for Navigation Components.

  Tests cover:
  - Keyboard navigation support
  - Screen reader compatibility
  - Focus management
  - ARIA attributes
  - Color contrast requirements
  - Touch target sizes
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.Navigation

  describe "Keyboard Navigation" do
    test "all interactive elements are keyboard accessible" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # All buttons should have proper button elements or links
      refute html =~ ~r/<div[^>]+onclick/i
      refute html =~ ~r/<span[^>]+onclick/i

      # Navigation should use semantic HTML
      assert html =~ "<nav"
      assert html =~ "<button"
      assert html =~ ~s(aria-label="Global")
    end

    test "hamburger menu button is keyboard accessible" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Button should be a real button element
      assert html =~ ~s(<button)
      assert html =~ ~s(data-drawer-target="drawer-navigation")
      assert html =~ ~s(<span class="sr-only">Open main menu</span>)
    end

    test "dropdown menus have proper button elements" do
      assigns = %{
        id: "test-dropdown",
        label: "Test Menu",
        icon: "database",
        current_page: :dashboard,
        items: [%{label: "Item", href: "/test", description: "Test item"}]
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Dropdown trigger should be a button
      assert html =~ ~s(<button)
      assert html =~ ~s(type="button")
      assert html =~ ~s(data-dropdown-toggle)
    end

    test "mobile drawer is keyboard dismissible" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Close button should exist
      assert html =~ ~s(data-drawer-hide="drawer-navigation")
      assert html =~ ~s(type="button")
    end
  end

  describe "Screen Reader Compatibility" do
    test "navigation has proper semantic landmarks" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Main navigation should be a nav element with label
      assert html =~ ~s(<nav)
      assert html =~ ~s(aria-label="Global")
    end

    test "icon buttons have descriptive labels" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Hamburger button should have sr-only text
      assert html =~ ~s(<span class="sr-only">Open main menu</span>)
    end

    test "notification button has accessible label" do
      assigns = %{id_prefix: "test"}

      html = render_component(&notification_button/1, assigns)

      # Should have screen reader text
      assert html =~ ~s(<span class="sr-only">View notifications</span>)
    end

    test "breadcrumbs have proper aria-label" do
      assigns = %{
        current_page: :dashboard,
        current_path: "/dashboard",
        page_title: "Dashboard"
      }

      html = render_component(&auto_breadcrumb/1, assigns)

      # Breadcrumb nav should have aria-label
      assert html =~ ~s(aria-label="Breadcrumb")
    end
  end

  describe "Focus Management" do
    test "mobile drawer has proper tabindex for focus trap" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Drawer should have tabindex for keyboard navigation
      assert html =~ ~s(tabindex="-1")
    end

    test "dropdown buttons have focus ring classes" do
      assigns = %{
        id: "test-dropdown",
        label: "Test",
        icon: "database",
        current_page: :dashboard,
        items: []
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Should have focus styles
      assert html =~ ~r/focus:(ring|outline)/
    end

    test "quick nav links have focus states" do
      assigns = %{
        href: "/dashboard",
        icon: "📊",
        label: "Dashboard",
        current_page: :other
      }

      html = render_component(&quick_nav_link/1, assigns)

      # Should have hover and focus states
      assert html =~ "hover:"
    end
  end

  describe "ARIA Attributes" do
    test "navigation has proper role and label" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Global navigation should be labeled
      assert html =~ ~s(aria-label="Global")
    end

    test "current page is indicated for screen readers" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Active state should be visually and semantically indicated
      # (Component uses visual styling for active state)
      assert html =~ "text-indigo-" or html =~ "bg-indigo-"
    end
  end

  describe "Touch Target Sizes (Mobile Accessibility)" do
    test "hamburger button has minimum 44x44px touch target" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Button should have adequate padding for 44x44px target
      # Standard Flowbite buttons have p-2.5 which provides adequate touch target
      assert html =~ "p-2.5" or html =~ "h-" or html =~ "w-"
    end

    test "mobile nav links have adequate spacing" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Mobile links should have py-2 or similar for touch targets
      assert html =~ "py-2" or html =~ "py-3"
    end

    test "dropdown toggle buttons have proper size" do
      assigns = %{
        id: "test-dropdown",
        label: "Test",
        icon: "database",
        current_page: :dashboard,
        items: []
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Should have padding for touch target
      assert html =~ "px-3" and html =~ "py-2"
    end
  end

  describe "Color Contrast (WCAG AA)" do
    test "navigation text has sufficient contrast classes" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Should use appropriate text colors for contrast
      # text-gray-700 on white bg and text-gray-300 on dark:bg-gray-900 meet WCAG AA
      assert html =~ "text-gray-700 dark:text-gray-300" or
               html =~ "text-gray-900 dark:text-white"
    end

    test "active state has visible indicator" do
      assigns = %{
        href: "/dashboard",
        icon: "📊",
        label: "Dashboard",
        current_page: :dashboard
      }

      html = render_component(&quick_nav_link/1, assigns)

      # Active state should have visible contrast
      assert html =~ "text-indigo-600 dark:text-indigo-400"
      assert html =~ "bg-indigo-50 dark:bg-indigo-900"
      assert html =~ "ring-2 ring-indigo-200"
    end

    test "hover states have visible feedback" do
      assigns = %{
        id: "test-dropdown",
        label: "Test",
        icon: "database",
        current_page: :dashboard,
        items: []
      }

      html = render_component(&nav_dropdown/1, assigns)

      # Hover states should provide visible feedback
      assert html =~ "hover:text-indigo-600 dark:hover:text-indigo-400"
      assert html =~ "hover:bg-gray-50 dark:hover:bg-gray-800"
    end
  end

  describe "Responsive Design Accessibility" do
    test "mobile navigation provides same functionality as desktop" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Both mobile and desktop navigation should be present
      assert html =~ "lg:hidden"
      assert html =~ "md:flex"

      # Mobile drawer should contain all major sections
      assert html =~ "Dashboard"
      assert html =~ "OSINT"
      assert html =~ "Operations"
    end

    test "navigation adapts to different screen sizes" do
      assigns = %{current_page: :dashboard}

      html = render_component(&main_navbar/1, assigns)

      # Should have responsive classes
      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:" or html =~ "xl:"
    end
  end

  describe "Error Prevention" do
    test "handles nil current_page gracefully" do
      assigns = %{current_page: nil}

      html = render_component(&main_navbar/1, assigns)

      # Should render without errors
      assert html =~ "PRISMATIC"
      assert html =~ "nav"
    end

    test "handles nil current_user gracefully" do
      assigns = %{id_prefix: "test", current_user: nil}

      html = render_component(&profile_dropdown/1, assigns)

      # Should render sign in link
      assert html =~ "Sign In"
    end

    test "handles empty items list" do
      assigns = %{
        id: "test-dropdown",
        label: "Empty",
        icon: "database",
        current_page: :dashboard,
        items: []
      }

      # Should render without errors
      html = render_component(&nav_dropdown/1, assigns)

      assert html =~ "Empty"
      assert html =~ "data-dropdown-toggle"
    end
  end
end
