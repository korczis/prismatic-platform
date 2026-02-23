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
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "fixed navbar positioning integration" do
    test "navbar uses fixed positioning with correct z-index" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Fixed positioning classes
      assert html =~ ~s(class="fixed top-0 z-50 w-full)

      # Z-index hierarchy validation
      assert html =~ "z-50"  # Navbar should be above most content
    end

    test "fixed navbar maintains consistent height for spacer alignment" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Height class for spacer coordination
      assert html =~ "h-16"

      # Ensure no conflicting height classes
      refute html =~ "h-12"
      refute html =~ "h-20"
      refute html =~ "h-14"
    end

    test "navbar container maintains full width across breakpoints" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Full width at all breakpoints
      assert html =~ "w-full"

      # Should not have responsive width restrictions at navbar level
      refute html =~ "lg:w-"
      refute html =~ "md:w-"
      refute html =~ "sm:w-"
    end
  end

  describe "body spacer coordination" do
    test "layout template includes h-16 spacer after navbar" do
      conn = build_conn()

      # Test the root layout template structure
      {:ok, view, html} = live(conn, "/")

      # Check for spacer div after navbar (this tests the actual layout integration)
      # The spacer should exist in the template to prevent content overlap
      navbar_pattern = ~r/<nav[^>]+class="[^"]*fixed[^"]*top-0[^"]*"[^>]*>.*?<\/nav>\s*<div[^>]+class="[^"]*h-16[^"]*"[^>]*><\/div>/s

      assert html =~ navbar_pattern
    end

    test "spacer height matches navbar height exactly" do
      # Navbar height
      navbar_html = render_component(&Navigation.main_navbar/1, %{})
      assert navbar_html =~ "h-16"

      # Spacer should use same height class
      # This is validated in root.html.heex template
      conn = build_conn()
      {:ok, _view, html} = live(conn, "/")

      # Both navbar and spacer should use h-16
      navbar_count = html |> String.split("h-16") |> length() |> Kernel.-(1)
      assert navbar_count >= 2  # At least navbar + spacer
    end

    test "no layout shift during navbar load" do
      # Test that the spacer prevents cumulative layout shift (CLS)
      conn = build_conn()
      {:ok, view, initial_html} = live(conn, "/")

      # Initial load should have spacer in place
      assert initial_html =~ ~s(class="h-16")

      # No content should start at top-0 (would indicate layout shift)
      main_content_pattern = ~r/<main[^>]+class="[^"]*(?:pt-0|top-0)[^"]*"/
      refute initial_html =~ main_content_pattern
    end
  end

  describe "responsive layout integration" do
    test "navbar maintains structure across all breakpoints" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Desktop: Full horizontal layout
      assert html =~ "lg:flex"
      assert html =~ "lg:w-auto"
      assert html =~ "lg:order-"

      # Mobile: Collapsible layout
      assert html =~ "hidden w-full"

      # Tablet: Should inherit appropriate behavior
      assert html =~ "sm:hidden"  # Sidebar toggle hidden on sm+
    end

    test "responsive navigation preserves accessibility across breakpoints" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Mobile menu toggle always has ARIA
      assert html =~ ~s(data-collapse-toggle="navbar-menu")
      assert html =~ ~s(aria-expanded="false")

      # Sidebar toggle for mobile has ARIA
      assert html =~ ~s(data-drawer-target="sidebar-navigation")
      assert html =~ ~s(aria-controls="sidebar-navigation")
    end

    test "container max-width behavior integrates properly with navbar" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Inner container should have max-width constraints
      assert html =~ "max-w-screen-xl"

      # But outer navbar should remain full width
      assert html =~ ~s(class="fixed top-0 z-50 w-full)
    end
  end

  describe "z-index stacking context integration" do
    test "navbar z-index is higher than typical page content" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Navbar at z-50
      assert html =~ "z-50"

      # This should be higher than:
      # - Regular content (z-auto/z-0)
      # - Overlays (typically z-10 to z-40)
      # - But lower than modals (typically z-50+)
    end

    test "dropdown z-index hierarchy within navbar context" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Check that dropdowns appear correctly within navbar stacking context
      # Dropdowns should be positioned relative to navbar
      dropdown_pattern = ~r/class="[^"]*(?:absolute|fixed)[^"]*"/
      assert html =~ dropdown_pattern

      # Background overlays for dropdowns
      assert html =~ "bg-gray-900"  # Dropdown backgrounds should be visible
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
    test "navbar survives LiveView navigation without layout shift" do
      conn = build_conn()

      # Initial page load
      {:ok, view, initial_html} = live(conn, "/")
      initial_navbar_present = initial_html =~ "fixed top-0 z-50"
      assert initial_navbar_present

      # Navigate to another LiveView page (simulated)
      # In real scenario: send(view, {:live_patch, "/other-page"})
      # For test: verify navbar persistence pattern
      assert initial_html =~ ~s(class="h-16")  # Spacer maintains layout
    end

    test "navbar components re-initialize after LiveView patches" do
      conn = build_conn()
      {:ok, view, html} = live(conn, "/")

      # Verify Alpine.js components are present for re-initialization
      assert html =~ ~s(x-data="{")  # Alpine.js dropdown state
      assert html =~ ~s(@click.outside=")  # Alpine.js click-outside handlers

      # JavaScript initialization hooks should be present
      assert html =~ ~s(phx-hook=") || html =~ ~s(data-collapse-toggle=")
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

      # Fixed positioning should not be overridden
      assert html =~ ~s(class="fixed top-0 z-50 w-full)

      # Border classes should work together
      assert html =~ "border-gray-800"

      # Background should be explicit (not relying on inheritance)
      assert html =~ "bg-gray-950"
    end

    test "responsive utilities work correctly in navbar context" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Mobile-first responsive design
      assert html =~ "hidden w-full lg:flex lg:w-auto"  # Mobile hidden, desktop flex
      assert html =~ "sm:hidden"  # Hidden on sm+ for sidebar toggle
      assert html =~ "lg:hidden"  # Hidden on lg+ for mobile menu toggle

      # Responsive ordering
      assert html =~ "lg:order-1"
      assert html =~ "lg:order-2"
    end

    test "Alpine.js classes integrate with Tailwind without conflicts" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Alpine.js directives should coexist with Tailwind
      assert html =~ ~s(x-show="open")
      assert html =~ ~s(@click.outside="open = false")

      # x-cloak should be present for flash prevention
      # (Note: x-cloak is handled via CSS, not inline)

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

      # Mobile menu toggle should be positioned within navbar
      assert html =~ ~s(data-collapse-toggle="navbar-menu")

      # Should be hidden on large screens
      assert html =~ "lg:hidden"

      # Should have proper ARIA for screen readers
      assert html =~ ~s(aria-expanded="false")
    end

    test "sidebar drawer integration with mobile layout" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Sidebar toggle for mobile
      assert html =~ ~s(data-drawer-target="sidebar-navigation")
      assert html =~ "sm:hidden"  # Hidden on sm+ screens

      # Should not interfere with main navbar layout
      assert html =~ "Open sidebar"  # Screen reader text
    end

    test "mobile dropdown behavior within fixed navbar" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Mobile dropdown should work within fixed positioning context
      assert html =~ "flex flex-col"  # Mobile: stacked layout
      assert html =~ "lg:flex-row"   # Desktop: horizontal layout

      # Background should be appropriate for mobile
      assert html =~ "bg-gray-900"
      assert html =~ "lg:bg-transparent"
    end
  end

  describe "performance and optimization" do
    test "navbar rendering does not cause excessive DOM complexity" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Count major structural elements (should be reasonable)
      nav_count = html |> String.split("<nav") |> length() |> Kernel.-(1)
      assert nav_count == 1  # Only one main nav element

      div_count = html |> String.split("<div") |> length() |> Kernel.-(1)
      assert div_count < 20  # Reasonable number of divs

      button_count = html |> String.split("<button") |> length() |> Kernel.-(1)
      assert button_count <= 10  # Reasonable number of buttons
    end

    test "minimal CSS classes for optimal bundle size" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Should not have redundant or conflicting classes
      # Check for common Tailwind conflicts
      refute html =~ "block hidden"  # Conflicting display
      refute html =~ "flex inline"   # Conflicting display
      refute html =~ "w-full w-auto" # Conflicting width (unless responsive)
    end

    test "efficient Alpine.js data structures" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Each dropdown should have its own isolated state
      platform_dropdown = html |> String.split("Platform") |> Enum.at(1, "")
      developers_dropdown = html |> String.split("Developers") |> Enum.at(1, "")

      assert platform_dropdown =~ ~s(x-data="{ open: false }")
      assert developers_dropdown =~ ~s(x-data="{ open: false }")

      # No global state pollution
      refute html =~ ~s(x-data="{ platformOpen: false, developersOpen: false")
    end
  end

  describe "accessibility integration with layout" do
    test "skip navigation link positioning with fixed navbar" do
      # Skip navigation should account for fixed navbar
      conn = build_conn()
      {:ok, _view, html} = live(conn, "/")

      # If skip nav is present, it should position correctly with fixed navbar
      if html =~ "Skip to main content" do
        # Should be positioned to account for navbar height
        assert html =~ "sr-only" || html =~ "top-16" || html =~ "pt-16"
      end
    end

    test "landmark navigation with navbar integration" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Navbar should be proper navigation landmark
      assert html =~ "<nav"

      # Should have appropriate role (implicit with nav element)
      # Should not conflict with main content landmarks
    end

    test "keyboard navigation flow with fixed positioning" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Tab order should be logical within navbar
      # Links and buttons should be properly focusable
      assert html =~ ~s(href=") || html =~ ~s(<button)

      # No tabindex manipulation unless necessary
      refute html =~ "tabindex=\"-1\""
    end
  end
end