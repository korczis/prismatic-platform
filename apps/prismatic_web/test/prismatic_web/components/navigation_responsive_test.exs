defmodule PrismaticWeb.Components.NavigationResponsiveTest do
  @moduledoc """
  Responsive navigation tests for the unified navbar.

  Tests mobile hamburger menu, sidebar drawer toggle, responsive visibility
  classes, and breakpoint-specific behavior.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "mobile navbar menu toggle" do
    test "renders menu toggle button for mobile" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(data-collapse-toggle="navbar-menu")
      assert html =~ "Open main menu"
    end

    test "toggle button is hidden on phones and large screens, visible sm→lg" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Must be hidden on phones (< sm) where sidebar hamburger exists
      # and hidden on lg+ where full nav is shown
      assert html =~ "hidden sm:inline-flex"
      assert html =~ "lg:hidden"
    end

    test "toggle button has hamburger icon SVG" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Three-line hamburger menu path
      assert html =~ "M1 1h15M1 7h15M1 13h15"
    end
  end

  describe "sidebar drawer toggle" do
    test "renders sidebar hamburger button" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(data-drawer-target="sidebar-navigation")
      assert html =~ ~s(data-drawer-toggle="sidebar-navigation")
      assert html =~ ~s(aria-controls="sidebar-navigation")
    end

    test "sidebar toggle is hidden on sm+ screens" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "sm:hidden"
      assert html =~ "Open sidebar"
    end
  end

  describe "navbar menu responsive visibility" do
    test "navigation menu hidden on mobile, visible on lg+" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(id="navbar-menu")
      assert html =~ "hidden w-full lg:flex lg:w-auto"
    end

    test "navbar menu has proper ordering on large screens" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "lg:order-1"
      assert html =~ "lg:order-2"
    end
  end

  describe "GitHub link responsive visibility" do
    test "GitHub link is hidden on xs, visible on sm+" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "hidden sm:inline-flex"
      assert html =~ "GitHub"
    end
  end

  describe "version badge responsive visibility" do
    test "version badge is hidden on xs/sm, visible on md+" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "hidden md:inline-flex"
      assert html =~ "v8.0.0"
    end
  end

  describe "fixed positioning" do
    test "navbar uses fixed positioning" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "fixed top-0 z-50 w-full"
    end

    test "navbar has h-16 height for spacer alignment" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "h-16"
    end
  end

  describe "regression: no duplicate hamburger on mobile" do
    test "navbar menu toggle is hidden on phones where sidebar hamburger shows" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Sidebar hamburger: visible below sm (has sm:hidden)
      assert html =~ ~s(data-drawer-toggle="sidebar-navigation")
      assert html =~ "sm:hidden"

      # Navbar menu toggle: must be hidden below sm (hidden sm:inline-flex)
      # to prevent two hamburger icons on phones
      navbar_toggle_regex = ~r/data-collapse-toggle="navbar-menu"[^>]*class="hidden sm:inline-flex/s
      assert html =~ navbar_toggle_regex
    end
  end

  describe "dropdown responsive layout" do
    test "dropdown list uses flex-col on mobile and flex-row on lg+" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "flex flex-col"
      assert html =~ "lg:flex-row"
    end

    test "dropdown list has mobile bg and no border on desktop" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "bg-gray-900"
      assert html =~ "lg:bg-transparent"
      assert html =~ "lg:border-0"
    end
  end
end
