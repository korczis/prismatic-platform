defmodule PrismaticWeb.Components.NavigationTest do
  @moduledoc """
  Tests for the unified navigation components.

  Covers:
  - Main navbar rendering (brand, fixed header, 4 dropdown groups, MCP status, auth controls)
  - Breadcrumb components (auto and custom)
  - Helper functions (user initials)
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  doctest PrismaticWeb.Components.Navigation, only: [mcp_activity?: 3]

  describe "main_navbar/1" do
    test "renders brand with Prismatic name" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Prismatic"
    end

    test "renders fixed header with dark theme" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "bg-gray-950"
      assert html =~ "backdrop-blur"
      assert html =~ "fixed top-0"
      assert html =~ "z-50"
      assert html =~ "w-full"
    end

    test "renders brand logo with white box and layered SVG" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "w-8 h-8 bg-white rounded-lg"
      assert html =~ "text-gray-950"
    end

    test "renders home link on brand" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/")
    end

    test "renders 4 dropdown group buttons" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Platform"
      assert html =~ "Developers"
      assert html =~ "Learn"
      assert html =~ "System"
    end

    test "renders Alpine.js x-data for each dropdown" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Each dropdown has x-data="{ open: false }"
      assert html =~ ~s(x-data="{ open: false }")
    end

    test "renders x-cloak on dropdown panels" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "x-cloak"
    end

    test "renders sign in link when no user" do
      html = render_component(&Navigation.main_navbar/1, %{current_user: nil})

      assert html =~ "Sign In"
      assert html =~ ~s(href="/login")
    end

    test "renders user avatar and sign out when user present" do
      user = %{email: "alice@example.com"}
      html = render_component(&Navigation.main_navbar/1, %{current_user: user})

      assert html =~ "AE"
      assert html =~ "Sign out"
      assert html =~ ~s(href="/logout")
    end

    test "accepts optional class attribute" do
      html = render_component(&Navigation.main_navbar/1, %{class: "extra-class"})

      assert html =~ "extra-class"
    end

    test "renders MCP status link" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/hub/mcp")
    end

    # REGRESSION (#2147): the navbar linked to the private source repository, which
    # anonymous visitors see as a 404 or a sign-in wall. No repository link may render.
    test "renders no link to the private source repositories" do
      html = render_component(&Navigation.main_navbar/1, %{})

      refute html =~ "github.com"
      refute html =~ "gitlab.com"

      # Positive control: the right-side controls still render, so the refutes above
      # are not satisfied by an empty or truncated navbar.
      assert html =~ ~s(href="/hub/commits")
    end

    test "renders dynamic version badge" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "text-emerald-400"
      assert html =~ "View changelog"
    end

    test "renders Platform dropdown items" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Due Diligence"
      assert html =~ "OSINT"
      assert html =~ "Interactive Labs"
      assert html =~ "Perimeter (EASM)"
      assert html =~ "MCP Dashboard"
      assert html =~ "Ops Center"
      assert html =~ "Health"
    end

    test "renders Developers dropdown items" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Developer Hub"
      assert html =~ "Agents"
      assert html =~ "API Reference"
      assert html =~ "Prompts"
      assert html =~ "LLM Tools"
      assert html =~ "Analytics"
    end

    test "renders Learn dropdown items" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Academy"
      assert html =~ "Glossary"
      assert html =~ "Investigations"
      assert html =~ "Blackboard"
    end

    test "renders System dropdown items" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Living Intelligence"
      assert html =~ "System CPU"
      assert html =~ "System Memory"
      assert html =~ "System Storage"
      assert html =~ "Operations Analytics"
      assert html =~ "Latency Analytics"
    end
  end

  describe "mcp_status_indicator/1" do
    test "renders MCP link to hub dashboard" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ ~s(href="/hub/mcp")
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
          current_path: "/hub/agents",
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

    test "returns first letters of email local and domain parts" do
      assert Navigation.get_user_initials(%{email: "alice@example.com"}) == "AE"
      assert Navigation.get_user_initials(%{email: "bob@test.org"}) == "BT"
    end

    test "uppercases the initials" do
      assert Navigation.get_user_initials(%{email: "charlie@example.com"}) == "CE"
    end

    test "handles single-character username" do
      assert Navigation.get_user_initials(%{email: "z@test.com"}) == "ZT"
    end
  end

  describe "mcp_status_indicator/1 without an instance table" do
    test "renders and never prints a raw count" do
      # #2110: the instance count is nil when no :mcp_instances table exists
      # (nothing in the umbrella creates it); the badge must not treat it as > 0
      # or print it.
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "MCP Status"
      refute html =~ "undefined"
    end

    test "mcp_activity?/3 ignores counts that were not read" do
      # `nil > 0` is true in Erlang term order; an unread (nil) instance count
      # must not light the activity dot (#2110).
      refute Navigation.mcp_activity?(nil, 0, 0)
      refute Navigation.mcp_activity?(nil, nil, nil)
      assert Navigation.mcp_activity?(nil, 1, 0)
      assert Navigation.mcp_activity?(3, 0, 0)
      assert Navigation.mcp_activity?(0, 0, 2)
    end
  end

  describe "drawer_button/1, tab_panel/1 and locale_switcher/1" do
    test "drawer_button/1 targets its drawer for the chosen action" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Navigation.drawer_button target_id="filters-drawer" action={:show}>
          Open
        </Navigation.drawer_button>
        """)

      assert html =~ ~s(data-drawer-show="filters-drawer")
      assert html =~ ~s(aria-controls="filters-drawer")
      assert html =~ "Open"
    end

    test "tab_panel/1 is visible only for the active tab" do
      assigns = %{}

      active =
        rendered_to_string(~H"""
        <Navigation.tab_panel id="t" tab_key="a" active_tab="a">Body</Navigation.tab_panel>
        """)

      hidden =
        rendered_to_string(~H"""
        <Navigation.tab_panel id="t" tab_key="b" active_tab="a">Body</Navigation.tab_panel>
        """)

      assert active =~ ~s(id="t-panel-a")
      assert active =~ "block"
      assert hidden =~ "hidden"
    end

    test "locale_switcher/1 offers the other locale" do
      html = render_component(&Navigation.locale_switcher/1, %{locale: "cs"})

      assert html =~ "/locale/switch"
      assert html =~ ~s(value="en")
    end
  end

  describe "topbar_link_classes/3" do
    test "answers a class string for an inactive link" do
      classes = Navigation.topbar_link_classes(%{}, "/hub/never-active", [])

      assert is_binary(classes)
      assert classes != ""
    end
  end
end
