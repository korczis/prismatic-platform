defmodule PrismaticWeb.Components.NavigationAccessibilityTest do
  @moduledoc """
  Accessibility tests for the unified navigation.

  Tests screen reader labels, ARIA attributes, keyboard-accessible controls,
  and semantic markup compliance.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "screen reader labels" do
    test "sidebar toggle has sr-only label" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Open sidebar"
      assert html =~ "sr-only"
    end

    test "navbar menu toggle has sr-only label" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Open main menu"
    end

    test "MCP status indicator has sr-only label" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "MCP Status"
      assert html =~ "sr-only"
    end
  end

  describe "ARIA attributes" do
    test "sidebar toggle has aria-controls" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(aria-controls="sidebar-navigation")
    end

    test "SVG icons have aria-hidden" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(aria-hidden="true")
    end

    test "navbar menu toggle has aria-controls and aria-expanded" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(aria-controls="navbar-menu")
      # Alpine.js-bound aria-expanded for mobile menu toggle
      assert html =~ ~s(x-bind:aria-expanded="mobileMenuOpen")
    end

    test "dropdown toggle buttons have aria-expanded" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # All 4 dropdown toggles + language switcher should have aria-expanded
      # Platform, Developers, Learn, Company dropdowns use x-bind:aria-expanded
      assert html =~ ~s(x-bind:aria-expanded="open")
    end

    test "breadcrumb has aria-label" do
      html =
        render_component(&Navigation.auto_breadcrumb/1, %{
          current_page: :dashboard,
          current_path: "/dashboard",
          page_title: "Dashboard"
        })

      assert html =~ ~s(aria-label="Breadcrumb")
    end
  end

  describe "semantic HTML" do
    test "main navbar uses nav element" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "<nav"
      assert html =~ "</nav>"
    end

    test "dropdown menu uses ul/li list structure" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "<ul"
      assert html =~ "<li"
    end

    test "dropdown toggle uses button element" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Alpine.js dropdown toggle buttons
      assert html =~ "<button"
      assert html =~ ~s(@click="open = !open")
    end
  end

  describe "link attributes" do
    test "external GitHub link has noopener noreferrer" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(rel="noopener noreferrer")
    end

    test "GitHub link has descriptive title" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(title="View on GitHub")
    end

    test "GitHub link opens in new tab" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(target="_blank")
    end

    test "MCP link has descriptive title" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ ~s(title="MCP Dashboard")
    end
  end

  describe "interactive controls" do
    test "Alpine.js click-outside handler for dropdown closure" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(@click.outside="open = false")
    end

    test "sign in button is a navigation link" do
      html = render_component(&Navigation.main_navbar/1, %{current_user: nil})

      assert html =~ ~s(href="/login")
      assert html =~ "Sign In"
    end

    test "sign out is a delete link" do
      user = %{email: "test@example.com"}
      html = render_component(&Navigation.main_navbar/1, %{current_user: user})

      assert html =~ ~s(href="/logout")
      assert html =~ "Sign out"
    end
  end
end
