defmodule PrismaticWeb.Components.NavigationResponsiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "Mobile Navigation Drawer" do
    test "hamburger button is present with correct attributes" do
      {:ok, view, html} = live(build_conn(), "/")

      # Verify hamburger button exists
      assert html =~ ~s(data-drawer-target="drawer-navigation")
      assert html =~ ~s(data-drawer-show="drawer-navigation")
      assert html =~ "Open main menu"
    end

    test "mobile drawer element is present and hidden by default" do
      {:ok, view, html} = live(build_conn(), "/")

      # Verify drawer exists with correct ID
      assert html =~ ~s(id="drawer-navigation")

      # Verify drawer is hidden by default (has -translate-x-full class)
      assert html =~ "-translate-x-full"

      # Verify drawer has proper positioning classes
      assert html =~ "fixed top-0 left-0"
      assert html =~ "z-40"
    end

    test "close button is present in drawer" do
      {:ok, view, html} = live(build_conn(), "/")

      # Verify close button with data-drawer-hide attribute
      assert html =~ ~s(data-drawer-hide="drawer-navigation")
    end

    test "mobile navigation links are present" do
      {:ok, view, html} = live(build_conn(), "/")

      # Verify key navigation sections exist
      assert html =~ "Main Platform"
      assert html =~ "OSINT Intelligence"
      assert html =~ "Storage &amp; Enterprise"
      assert html =~ "Operations Suite"
      assert html =~ "Analytics &amp; System"
    end

    test "hamburger button is hidden on desktop (lg breakpoint)" do
      {:ok, view, html} = live(build_conn(), "/")

      # Verify hamburger button container has lg:hidden class
      # The button should be in a container with "flex lg:hidden"
      assert html =~ ~r/class="[^"]*flex[^"]*lg:hidden[^"]*"/
    end

    test "mobile drawer contains theme toggle" do
      {:ok, view, html} = live(build_conn(), "/")

      # Verify theme toggle is in mobile drawer
      assert html =~ "mobile-nav-theme-toggle"
    end

    test "mobile navigation preserves current page highlighting" do
      {:ok, view, html} = live(build_conn(), "/dashboard")

      # Should have active class for dashboard in mobile menu
      # Active pages get indigo colors
      assert html =~ "text-indigo-600" or html =~ "text-indigo-400"
    end
  end

  describe "Responsive Breakpoints" do
    test "desktop navigation is visible on large screens" do
      {:ok, view, html} = live(build_conn(), "/")

      # Desktop nav items should have proper visibility classes
      # They use "hidden lg:flex" pattern
      assert html =~ ~r/hidden[^"]*lg:flex/
    end

    test "mobile and desktop navigation coexist" do
      {:ok, view, html} = live(build_conn(), "/")

      # Both mobile drawer and desktop nav should be present
      assert html =~ ~s(id="drawer-navigation")
      assert html =~ "Dashboard"

      # Verify responsive classes exist
      # Mobile-only elements
      assert html =~ "lg:hidden"
      # Desktop-only elements
      assert html =~ "lg:flex"
    end
  end

  describe "Navigation Accessibility" do
    test "hamburger button has screen reader text" do
      {:ok, view, html} = live(build_conn(), "/")

      assert html =~ ~s(<span class="sr-only">Open main menu</span>)
    end

    test "mobile drawer has proper focus management attributes" do
      {:ok, view, html} = live(build_conn(), "/")

      # Drawer should have tabindex for keyboard navigation
      assert html =~ ~s(tabindex="-1")
    end

    test "all navigation links are keyboard accessible" do
      {:ok, view, html} = live(build_conn(), "/")

      # Links should be standard <a> or LiveView links (keyboard accessible)
      # Count navigation links in mobile drawer
      link_count =
        html
        |> String.split(~s(class="flex items-center))
        |> length()

      # Should have multiple navigation links
      assert link_count > 10
    end
  end

  describe "Mobile Navigation Content" do
    test "mobile drawer shows all major platform sections" do
      {:ok, view, html} = live(build_conn(), "/")

      # Verify section headers
      assert html =~ "Main Platform"
      assert html =~ "OSINT Intelligence"
      assert html =~ "Storage &amp; Enterprise"
      assert html =~ "Operations Suite"
      assert html =~ "Analytics &amp; System"
    end

    test "mobile drawer shows key navigation links" do
      {:ok, view, html} = live(build_conn(), "/")

      # Verify important navigation links
      assert html =~ "Dashboard"
      assert html =~ "LLM Hub"
      assert html =~ "Intelligence Hub"
      assert html =~ "Storage Adapters"
      assert html =~ "Operations Dashboard"
      assert html =~ "System Health"
    end

    test "mobile drawer shows OSINT provider count badge" do
      {:ok, view, html} = live(build_conn(), "/")

      # Should show the 27k EU providers badge
      assert html =~ "27k" or html =~ "EU Providers"
    end
  end

  describe "Drawer Structure" do
    test "drawer has proper z-index for overlay" do
      {:ok, view, html} = live(build_conn(), "/")

      # Drawer should have z-40 to appear above content
      assert html =~ ~r/id="drawer-navigation"[^>]*class="[^"]*z-40/
    end

    test "drawer has overflow scrolling for long content" do
      {:ok, view, html} = live(build_conn(), "/")

      # Drawer should have overflow-y-auto for scrollable content
      assert html =~ ~r/id="drawer-navigation"[^>]*class="[^"]*overflow-y-auto/
    end

    test "drawer has proper width constraint" do
      {:ok, view, html} = live(build_conn(), "/")

      # Drawer should have w-64 (256px width)
      assert html =~ ~r/id="drawer-navigation"[^>]*class="[^"]*w-64/
    end

    test "drawer has smooth transition animation" do
      {:ok, view, html} = live(build_conn(), "/")

      # Drawer should have transition-transform class
      assert html =~ ~r/id="drawer-navigation"[^>]*class="[^"]*transition-transform/
    end
  end
end
