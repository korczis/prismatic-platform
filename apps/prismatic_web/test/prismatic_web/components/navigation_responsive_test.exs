defmodule PrismaticWeb.Components.NavigationResponsiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "Mobile Navigation Drawer" do
    test "hamburger button is present with correct attributes" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Verify hamburger button exists
      assert html =~ ~s(data-drawer-target="drawer-navigation")
      assert html =~ ~s(data-drawer-show="drawer-navigation")
      assert html =~ "Open main menu"
    end

    test "mobile drawer element is present and hidden by default" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Verify drawer exists with correct ID
      assert html =~ ~s(id="drawer-navigation")

      # Verify drawer is hidden by default (has -translate-x-full class)
      assert html =~ "-translate-x-full"

      # Verify drawer has proper positioning classes
      assert html =~ "fixed top-0 left-0"
      assert html =~ "z-40"
    end

    test "close button is present in drawer" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Verify close button with data-drawer-hide attribute
      assert html =~ ~s(data-drawer-hide="drawer-navigation")
    end

    test "mobile navigation links are present" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Verify key navigation sections exist (using plain text - Phoenix escapes & to &amp;)
      assert html =~ "Dashboard" and html =~ "System"
      assert html =~ "Intelligence" and html =~ "OSINT"
      assert html =~ "AI" and html =~ "Agents"
      assert html =~ "Operations" and html =~ "Enterprise"
      assert html =~ "Platform" and html =~ "Admin"
    end

    test "hamburger button is hidden on desktop (lg breakpoint)" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Verify hamburger button container has lg:hidden class
      # The button should be in a container with "flex lg:hidden"
      assert html =~ ~r/class="[^"]*flex[^"]*lg:hidden[^"]*"/
    end

    test "mobile drawer contains theme toggle" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Verify theme toggle is in mobile drawer
      assert html =~ "mobile-nav-theme-toggle"
    end

    test "mobile navigation preserves current page highlighting" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Should have active class for dashboard in mobile menu
      # Active pages get indigo colors
      assert html =~ "text-indigo-600" or html =~ "text-indigo-400"
    end
  end

  describe "Responsive Breakpoints" do
    test "desktop navigation is visible on large screens" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Desktop nav items should have proper visibility classes
      # They use "hidden md:flex" pattern for dropdown menus
      assert html =~ "hidden md:flex"
    end

    test "mobile and desktop navigation coexist" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Both mobile drawer and desktop nav should be present
      assert html =~ ~s(id="drawer-navigation")
      assert html =~ "Dashboard"

      # Verify responsive classes exist
      # Mobile-only elements
      assert html =~ "lg:hidden"
      # Desktop-only elements
      assert html =~ "lg:flex" or html =~ "md:flex"
    end
  end

  describe "Navigation Accessibility" do
    test "hamburger button has screen reader text" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      assert html =~ ~s(<span class="sr-only">Open main menu</span>)
    end

    test "mobile drawer has proper focus management attributes" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Drawer should have tabindex for keyboard navigation
      assert html =~ ~s(tabindex="-1")
    end

    test "all navigation links are keyboard accessible" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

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
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Verify section headers (using plain text - Phoenix escapes & to &amp;)
      assert html =~ "Dashboard" and html =~ "System"
      assert html =~ "Intelligence" and html =~ "OSINT"
      assert html =~ "AI" and html =~ "Agents"
      assert html =~ "Operations" and html =~ "Enterprise"
      assert html =~ "Platform" and html =~ "Admin"
    end

    test "mobile drawer shows key navigation links" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Verify important navigation links (using actual links from component)
      assert html =~ "Dashboard"
      assert html =~ "LLM Hub"
      assert html =~ "OSINT Hub"
      assert html =~ "Storage"
      assert html =~ "Operations"
      assert html =~ "System Health"
    end

    test "mobile drawer shows OSINT provider count badge" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Should show the 27k EU providers badge
      assert html =~ "27k" or html =~ "EU Providers"
    end
  end

  describe "Drawer Structure" do
    test "drawer has proper z-index for overlay" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Drawer should have z-40 to appear above content
      assert html =~ ~r/id="drawer-navigation"[^>]*class="[^"]*z-40/
    end

    test "drawer has overflow scrolling for long content" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Drawer should have overflow-y-auto for scrollable content
      assert html =~ ~r/id="drawer-navigation"[^>]*class="[^"]*overflow-y-auto/
    end

    test "drawer has proper width constraint" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Drawer should have w-64 (256px width)
      assert html =~ ~r/id="drawer-navigation"[^>]*class="[^"]*w-64/
    end

    test "drawer has smooth transition animation" do
      assigns = %{current_page: :dashboard}

      html = render_component(&Navigation.main_navbar/1, assigns)

      # Drawer should have transition-transform class
      assert html =~ ~r/id="drawer-navigation"[^>]*class="[^"]*transition-transform/
    end
  end
end
