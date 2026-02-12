defmodule PrismaticWeb.Components.NavigationTest do
  @moduledoc """
  Tests for the simplified navigation components.

  Covers:
  - Main navbar rendering (brand, MCP status, auth controls)
  - Breadcrumb components (auto and custom)
  - Helper functions (user initials)
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "main_navbar/1" do
    test "renders brand with Prismatic name" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Prismatic"
      assert html =~ "Intelligence Platform"
    end

    test "renders sticky header with dark theme" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "bg-gray-950"
      assert html =~ "backdrop-blur"
      assert html =~ "sticky top-0"
      assert html =~ "z-50"
    end

    test "renders brand logo with gradient" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "bg-gradient-to-br from-indigo-600 via-purple-600 to-blue-600"
    end

    test "renders navigation landmark" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(aria-label="Global")
    end

    test "renders home link on brand" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/")
    end

    test "renders sign in link when no user" do
      html = render_component(&Navigation.main_navbar/1, %{current_user: nil})

      assert html =~ "Sign In"
      assert html =~ ~s(href="/login")
    end

    test "renders user avatar and sign out when user present" do
      user = %{email: "alice@example.com"}
      html = render_component(&Navigation.main_navbar/1, %{current_user: user})

      assert html =~ "A"
      assert html =~ "Sign out"
      assert html =~ ~s(href="/logout")
    end

    test "accepts optional class attribute" do
      html = render_component(&Navigation.main_navbar/1, %{class: "extra-class"})

      assert html =~ "extra-class"
    end

    test "renders MCP status link" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/mcp")
      assert html =~ "MCP"
    end
  end

  describe "mcp_status_indicator/1" do
    test "renders MCP link to dashboard" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ ~s(href="/mcp")
      assert html =~ "MCP Status"
    end

    test "renders terminal icon" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "<svg"
      assert html =~ "w-5 h-5"
    end
  end

  describe "auto_breadcrumb/1" do
    test "renders breadcrumb with home and page title" do
      html =
        render_component(&Navigation.auto_breadcrumb/1, %{
          current_page: :dashboard,
          current_path: "/dashboard",
          page_title: "Dashboard"
        })

      assert html =~ "Home"
      assert html =~ "Dashboard"
      assert html =~ ~s(aria-label="Breadcrumb")
    end

    test "home link navigates to root" do
      html =
        render_component(&Navigation.auto_breadcrumb/1, %{
          current_page: :settings,
          current_path: "/settings",
          page_title: "Settings"
        })

      assert html =~ ~s(href="/")
    end

    test "displays custom page title" do
      html =
        render_component(&Navigation.auto_breadcrumb/1, %{
          current_page: :agents,
          current_path: "/agents",
          page_title: "Agent Registry"
        })

      assert html =~ "Agent Registry"
    end
  end

  describe "nav_breadcrumb/1" do
    test "renders breadcrumb with multiple items" do
      items = [
        %{label: "OSINT", href: "/osint"},
        %{label: "EU Providers", href: "/osint/eu/providers", current: true}
      ]

      html = render_component(&Navigation.nav_breadcrumb/1, %{items: items})

      assert html =~ "Home"
      assert html =~ "OSINT"
      assert html =~ "EU Providers"
    end

    test "renders links for non-current items" do
      items = [
        %{label: "OSINT", href: "/osint"},
        %{label: "Detail", href: "/osint/detail", current: true}
      ]

      html = render_component(&Navigation.nav_breadcrumb/1, %{items: items})

      assert html =~ ~s(href="/osint")
    end

    test "renders span (not link) for current item" do
      items = [%{label: "Current Page", href: "/current", current: true}]

      html = render_component(&Navigation.nav_breadcrumb/1, %{items: items})

      # Current item should be in a span, not a link
      assert html =~ "Current Page"
      refute html =~ ~s(href="/current")
    end

    test "renders empty items list" do
      html = render_component(&Navigation.nav_breadcrumb/1, %{items: []})

      assert html =~ "Home"
    end
  end

  describe "get_user_initials/1" do
    test "returns ? for nil user" do
      assert Navigation.get_user_initials(nil) == "?"
    end

    test "returns first letter of email username" do
      assert Navigation.get_user_initials(%{email: "alice@example.com"}) == "A"
      assert Navigation.get_user_initials(%{email: "bob@test.org"}) == "B"
    end

    test "uppercases the initial" do
      assert Navigation.get_user_initials(%{email: "charlie@example.com"}) == "C"
    end

    test "handles single-character username" do
      assert Navigation.get_user_initials(%{email: "z@test.com"}) == "Z"
    end
  end
end
