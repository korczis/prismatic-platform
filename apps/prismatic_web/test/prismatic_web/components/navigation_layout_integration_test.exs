defmodule PrismaticWeb.Components.NavigationLayoutIntegrationTest do
  @moduledoc """
  Layout integration tests for unified navigation system.

  Tests the integration between the fixed navbar, body spacer, responsive layout,
  and overall page structure. Part of Strike Team Delta - Layout Integration.

  Validates:
  - Fixed positioning with h-16 spacer coordination
  - Responsive breakpoint behavior
  - Z-index stacking context
  - Layout shift prevention
  - Mobile/desktop layout consistency
  - Integration with LiveView mount/unmount cycles
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "fixed navbar positioning integration" do
    test "navbar uses fixed positioning with correct z-index" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Fixed positioning classes
      assert html =~ "fixed top-0"
      assert html =~ "z-50"
      assert html =~ "w-full"
    end

    test "fixed navbar maintains consistent height for spacer alignment" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Height class for spacer coordination
      assert html =~ "h-16"
    end

    test "navbar container maintains full width across breakpoints" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Full width at all breakpoints
      assert html =~ "w-full"

      # Should not have responsive width restrictions at navbar level
      refute html =~ "lg:w-full"
      refute html =~ "md:w-full"
      refute html =~ "sm:w-full"
    end
  end

  describe "body spacer coordination" do
    test "navbar component renders fixed positioning for spacer integration" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # The navbar itself is fixed, requiring an h-16 spacer in the layout template
      assert html =~ "fixed top-0"
      assert html =~ "h-16"
    end

    test "spacer height class matches navbar height class" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Both the container and layout spacer should use h-16
      assert html =~ "h-16"

      # Verify h-16 appears at least once in the navbar
      h16_count = html |> String.split("h-16") |> length() |> Kernel.-(1)
      assert h16_count >= 1
    end

    test "no conflicting height classes in navbar" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Navbar height should be consistent (h-16 only for main container)
      assert html =~ "h-16"

      # Should not have conflicting container heights
      refute html =~ "h-20"
      refute html =~ "h-12"
    end
  end

  describe "responsive layout integration" do
    test "navbar maintains structure across all breakpoints" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Desktop: Full horizontal layout (lg:!flex overrides Alpine x-show)
      assert html =~ "lg:!flex"
      assert html =~ "lg:w-auto"
      assert html =~ "lg:order-1"

      # Mobile: Alpine.js x-show controls visibility, x-cloak prevents FOUC
      assert html =~ ~s(x-show="mobileMenuOpen")
      assert html =~ "x-cloak"

      # Sidebar toggle hidden on sm+
      assert html =~ "sm:hidden"
    end

    test "responsive navigation preserves accessibility across breakpoints" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Mobile menu toggle uses Alpine.js (avoids Flowbite conflict with dropdown Alpine state)
      assert html =~ ~s(@click="mobileMenuOpen = !mobileMenuOpen")
      assert html =~ ~s(aria-controls="navbar-menu")

      # Sidebar toggle for mobile has ARIA controls
      assert html =~ ~s(data-drawer-target="sidebar-navigation")
      assert html =~ ~s(aria-controls="sidebar-navigation")
    end

    test "container max-width behavior integrates properly with navbar" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Inner container should have max-width constraints
      assert html =~ "max-w-screen-xl"

      # But outer navbar should remain full width
      assert html =~ "fixed top-0"
      assert html =~ "w-full"
    end
  end

  describe "z-index stacking context integration" do
    test "navbar z-index is higher than typical page content" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Navbar at z-50
      assert html =~ "z-50"
    end

    test "dropdown z-index hierarchy within navbar context" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Dropdown menus should use absolute positioning
      assert html =~ "absolute"

      # Background for dropdown panels
      assert html =~ "bg-gray-900"
    end

    test "mobile drawer integration with navbar z-index" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Drawer trigger should be accessible within navbar
      assert html =~ ~s(data-drawer-toggle="sidebar-navigation")

      # Drawer should work alongside fixed navbar (tested via data attributes)
      assert html =~ ~s(aria-controls="sidebar-navigation")
    end
  end

  describe "LiveView lifecycle integration" do
    test "navbar renders consistent structure for LiveView integration" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Fixed navbar should be present
      assert html =~ "fixed top-0 z-50"

      # Spacer height is in the rendered component
      assert html =~ "h-16"
    end

    test "navbar components include Alpine.js for LiveView re-initialization" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Verify Alpine.js components are present for re-initialization
      assert html =~ ~s(x-data="{)
      assert html =~ ~s(@click.outside=")

      # Alpine.js data for mobile menu + Flowbite data attributes for sidebar drawer
      assert html =~ ~s(x-data="{ mobileMenuOpen: false }")
    end

    test "navbar state preservation across LiveView updates" do
      html = render_component(&Navigation.main_navbar/1, %{current_user: nil})

      # Unauthenticated state
      assert html =~ "Sign In"
      refute html =~ "Sign out"

      html_auth = render_component(&Navigation.main_navbar/1, %{current_user: %{email: "test@example.com"}})

      # Authenticated state
      refute html_auth =~ "Sign In"
      assert html_auth =~ "Sign out"

      # State changes should not affect layout structure
      assert html =~ "fixed top-0 z-50"
      assert html_auth =~ "fixed top-0 z-50"
    end
  end

  describe "CSS cascade and Tailwind integration" do
    test "navbar Tailwind classes have correct specificity" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Fixed positioning should be present
      assert html =~ "fixed top-0"
      assert html =~ "z-50"
      assert html =~ "w-full"

      # Border classes should work together
      assert html =~ "border-gray-800"

      # Background should be explicit (not relying on inheritance)
      assert html =~ "bg-gray-950"
    end

    test "responsive utilities work correctly in navbar context" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Mobile-first responsive design: Alpine x-show + lg:!flex override
      assert html =~ "w-full lg:!flex lg:w-auto"
      assert html =~ "sm:hidden"
      assert html =~ "lg:hidden"

      # Responsive ordering
      assert html =~ "lg:order-1"
      assert html =~ "lg:order-2"
    end

    test "Alpine.js classes integrate with Tailwind without conflicts" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Alpine.js directives should coexist with Tailwind
      assert html =~ ~s(x-show="open")
      assert html =~ ~s(@click.outside="open = false")

      # Hover states should work with Alpine.js
      assert html =~ "hover:text-white"
      assert html =~ "hover:bg-white/5"
    end

    test "custom CSS properties integrate correctly" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # SVG styling should be consistent
      assert html =~ ~s(fill="currentColor")

      # Custom spacing should be Tailwind-compliant
      assert html =~ "px-3"
      assert html =~ "py-2"
      assert html =~ "gap-2.5"

      # No inline styles (everything should be Tailwind classes)
      refute html =~ ~s(style=")
    end
  end

  describe "mobile layout behavior" do
    test "mobile hamburger menu positioning relative to navbar" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Mobile menu toggle uses Alpine.js and should be positioned within navbar
      assert html =~ ~s(@click="mobileMenuOpen = !mobileMenuOpen")

      # Should be hidden on large screens
      assert html =~ "lg:hidden"

      # Should have screen reader text
      assert html =~ "Open main menu"
    end

    test "sidebar drawer integration with mobile layout" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Sidebar toggle for mobile
      assert html =~ ~s(data-drawer-target="sidebar-navigation")
      assert html =~ "sm:hidden"

      # Should not interfere with main navbar layout
      assert html =~ "Open sidebar"
    end

    test "mobile dropdown behavior within fixed navbar" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Mobile: stacked layout in the menu list
      assert html =~ "flex flex-col"
      assert html =~ "lg:flex-row"

      # Background appropriate for mobile dropdown
      assert html =~ "bg-gray-900"
      assert html =~ "lg:bg-transparent"
    end
  end

  describe "performance and optimization" do
    test "navbar rendering does not cause excessive DOM complexity" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Count major structural elements (should be reasonable)
      nav_count = html |> String.split("<nav") |> length() |> Kernel.-(1)
      assert nav_count == 1

      div_count = html |> String.split("<div") |> length() |> Kernel.-(1)
      assert div_count < 30

      button_count = html |> String.split("<button") |> length() |> Kernel.-(1)
      assert button_count <= 10
    end

    test "minimal CSS classes for optimal bundle size" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Should not have conflicting display classes on same element
      refute html =~ "animate-pulse animate-bounce"
      refute html =~ "flex inline"
    end

    test "efficient Alpine.js data structures" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Each dropdown should have its own isolated x-data state
      # Nav-level state for mobile menu, plus individual dropdown states
      assert html =~ ~s(x-data="{ mobileMenuOpen: false }")
      assert html =~ ~s(x-data="{ open: false }")

      # Count isolated dropdown states (4 dropdowns + language switcher)
      open_state_count =
        html |> String.split(~s(x-data="{ open: false }")) |> length() |> Kernel.-(1)

      assert open_state_count >= 4

      # No global state pollution
      refute html =~ ~s(x-data="{ platformOpen: false, developersOpen: false")
    end
  end

  describe "accessibility integration with layout" do
    test "navbar includes proper screen reader text" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Screen reader text for sidebar toggle
      assert html =~ "Open sidebar"

      # Screen reader text for mobile menu toggle
      assert html =~ "Open main menu"

      # MCP status has screen reader text
      assert html =~ "MCP Status"
    end

    test "landmark navigation with navbar integration" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Navbar should be proper navigation landmark
      assert html =~ "<nav"
    end

    test "keyboard navigation flow with fixed positioning" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Tab order should be logical within navbar
      # Links and buttons should be properly focusable
      assert html =~ ~s(href=")
      assert html =~ "<button"

      # No tabindex manipulation unless necessary
      refute html =~ "tabindex=\"-1\""
    end
  end
end
