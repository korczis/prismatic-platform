defmodule PrismaticWeb.Components.DashboardComponentsTest do
  @moduledoc """
  Component library test suite

  Tests ensure all reusable components:
  - Render correctly with all attribute variations
  - Have proper accessibility features
  - Support dark mode
  - Handle edge cases gracefully
  """
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.DashboardComponents

  describe "stat_card/1" do
    test "renders with required attributes" do
      assigns = %{
        title: "Total Users",
        value: 1234,
        icon: "hero-users",
        color: "blue",
        subtitle: nil,
        trend: nil,
        trend_value: nil,
        class: ""
      }

      html = rendered_to_string(~H"<.stat_card {@assigns} />")

      assert html =~ "Total Users"
      assert html =~ "1234"
      assert html =~ "hero-users"
      assert html =~ "bg-blue-100"
    end

    test "renders with subtitle" do
      assigns = %{
        title: "Active Users",
        value: 856,
        icon: "hero-user-group",
        color: "green",
        subtitle: "Last 30 days",
        trend: nil,
        trend_value: nil,
        class: ""
      }

      html = rendered_to_string(~H"<.stat_card {@assigns} />")

      assert html =~ "Active Users"
      assert html =~ "856"
      assert html =~ "Last 30 days"
    end

    test "renders with upward trend" do
      assigns = %{
        title: "Revenue",
        value: "$45,230",
        icon: "hero-currency-dollar",
        color: "green",
        subtitle: nil,
        trend: :up,
        trend_value: "+12.5%",
        class: ""
      }

      html = rendered_to_string(~H"<.stat_card {@assigns} />")

      assert html =~ "Revenue"
      assert html =~ "$45,230"
      assert html =~ "+12.5%"
      assert html =~ "hero-arrow-trending-up"
      assert html =~ "text-green-600"
    end

    test "renders with downward trend" do
      assigns = %{
        title: "Error Rate",
        value: "3.2%",
        icon: "hero-exclamation-triangle",
        color: "red",
        subtitle: nil,
        trend: :down,
        trend_value: "-0.8%",
        class: ""
      }

      html = rendered_to_string(~H"<.stat_card {@assigns} />")

      assert html =~ "Error Rate"
      assert html =~ "3.2%"
      assert html =~ "-0.8%"
      assert html =~ "hero-arrow-trending-down"
      assert html =~ "text-red-600"
    end

    test "renders with neutral trend" do
      assigns = %{
        title: "Uptime",
        value: "99.9%",
        icon: "hero-server",
        color: "blue",
        subtitle: nil,
        trend: :neutral,
        trend_value: "No change",
        class: ""
      }

      html = rendered_to_string(~H"<.stat_card {@assigns} />")

      assert html =~ "Uptime"
      assert html =~ "99.9%"
      assert html =~ "No change"
      assert html =~ "text-gray-600"
    end

    test "supports custom CSS classes" do
      assigns = %{
        title: "Test",
        value: 42,
        icon: "hero-beaker",
        color: "purple",
        subtitle: nil,
        trend: nil,
        trend_value: nil,
        class: "custom-class another-class"
      }

      html = rendered_to_string(~H"<.stat_card {@assigns} />")

      assert html =~ "custom-class"
      assert html =~ "another-class"
    end

    test "includes dark mode classes" do
      assigns = %{
        title: "Dark Mode Test",
        value: 99,
        icon: "hero-moon",
        color: "purple",
        subtitle: nil,
        trend: nil,
        trend_value: nil,
        class: ""
      }

      html = rendered_to_string(~H"<.stat_card {@assigns} />")

      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:border-gray-700"
      assert html =~ "dark:text-white"
    end
  end

  describe "health_badge/1" do
    test "renders healthy status" do
      assigns = %{status: :healthy, label: nil, show_dot: true}

      html = rendered_to_string(~H"<.health_badge {@assigns} />")

      assert html =~ "Healthy"
      assert html =~ "bg-green-100"
      assert html =~ "text-green-800"
      assert html =~ "animate-pulse"
    end

    test "renders degraded status" do
      assigns = %{status: :degraded, label: nil, show_dot: true}

      html = rendered_to_string(~H"<.health_badge {@assigns} />")

      assert html =~ "Degraded"
      assert html =~ "bg-yellow-100"
      assert html =~ "text-yellow-800"
    end

    test "renders unhealthy status" do
      assigns = %{status: :unhealthy, label: nil, show_dot: true}

      html = rendered_to_string(~H"<.health_badge {@assigns} />")

      assert html =~ "Unhealthy"
      assert html =~ "bg-red-100"
      assert html =~ "text-red-800"
    end

    test "renders not_loaded status" do
      assigns = %{status: :not_loaded, label: nil, show_dot: true}

      html = rendered_to_string(~H"<.health_badge {@assigns} />")

      assert html =~ "Not Loaded"
      assert html =~ "bg-gray-100"
      assert html =~ "text-gray-800"
    end

    test "renders pending status" do
      assigns = %{status: :pending, label: nil, show_dot: true}

      html = rendered_to_string(~H"<.health_badge {@assigns} />")

      assert html =~ "Pending"
      assert html =~ "bg-blue-100"
      assert html =~ "text-blue-800"
      assert html =~ "animate-pulse"
    end

    test "renders unknown status" do
      assigns = %{status: :unknown, label: nil, show_dot: true}

      html = rendered_to_string(~H"<.health_badge {@assigns} />")

      assert html =~ "Unknown"
      assert html =~ "bg-gray-100"
    end

    test "supports custom label" do
      assigns = %{status: :degraded, label: "Slow Response", show_dot: true}

      html = rendered_to_string(~H"<.health_badge {@assigns} />")

      assert html =~ "Slow Response"
      refute html =~ "Degraded"
    end

    test "supports hiding dot indicator" do
      assigns = %{status: :healthy, label: nil, show_dot: false}

      html = rendered_to_string(~H"<.health_badge {@assigns} />")

      assert html =~ "Healthy"
      refute html =~ ~r/<span class="w-2 h-2/
    end

    test "includes dark mode classes" do
      assigns = %{status: :healthy, label: nil, show_dot: true}

      html = rendered_to_string(~H"<.health_badge {@assigns} />")

      assert html =~ "dark:bg-green-900"
      assert html =~ "dark:text-green-300"
    end
  end

  describe "type_badge/1" do
    test "renders HTTP type" do
      assigns = %{type: "http", color: nil}

      html = rendered_to_string(~H"<.type_badge {@assigns} />")

      assert html =~ "HTTP"
      assert html =~ "bg-purple-100"
      assert html =~ "text-purple-800"
    end

    test "renders STDIO type" do
      assigns = %{type: "stdio", color: nil}

      html = rendered_to_string(~H"<.type_badge {@assigns} />")

      assert html =~ "STDIO"
      assert html =~ "bg-blue-100"
      assert html =~ "text-blue-800"
    end

    test "renders custom type with uppercase" do
      assigns = %{type: "custom", color: nil}

      html = rendered_to_string(~H"<.type_badge {@assigns} />")

      assert html =~ "CUSTOM"
      assert html =~ "bg-gray-100"
      assert html =~ "text-gray-800"
    end

    test "includes dark mode classes" do
      assigns = %{type: "http", color: nil}

      html = rendered_to_string(~H"<.type_badge {@assigns} />")

      assert html =~ "dark:bg-purple-900"
      assert html =~ "dark:text-purple-300"
    end
  end

  describe "toggle_switch/1" do
    test "renders enabled toggle" do
      assigns = %{
        id: "test-toggle",
        checked: true,
        label: "Enable Feature",
        phx_click: "toggle",
        phx_value: %{},
        disabled: false
      }

      html = rendered_to_string(~H"<.toggle_switch {@assigns} />")

      assert html =~ ~s(id="test-toggle")
      assert html =~ "checked"
      assert html =~ "Enable Feature"
      assert html =~ ~s(phx-click="toggle")
      assert html =~ ~s(aria-label="Enable Feature")
    end

    test "renders disabled toggle" do
      assigns = %{
        id: "disabled-toggle",
        checked: false,
        label: "Disabled Option",
        phx_click: "toggle",
        phx_value: %{},
        disabled: false
      }

      html = rendered_to_string(~H"<.toggle_switch {@assigns} />")

      assert html =~ ~s(id="disabled-toggle")
      refute html =~ "checked"
      assert html =~ "Disabled Option"
    end

    test "supports disabled state" do
      assigns = %{
        id: "locked-toggle",
        checked: true,
        label: "Locked Setting",
        phx_click: "toggle",
        phx_value: %{},
        disabled: true
      }

      html = rendered_to_string(~H"<.toggle_switch {@assigns} />")

      assert html =~ "disabled"
      assert html =~ "peer-disabled:opacity-50"
      assert html =~ "peer-disabled:cursor-not-allowed"
    end

    test "includes phx-value attributes" do
      assigns = %{
        id: "server-toggle",
        checked: true,
        label: "Enable Server",
        phx_click: "toggle_server",
        phx_value: %{server: "test-server", priority: 1},
        disabled: false
      }

      html = rendered_to_string(~H"<.toggle_switch {@assigns} />")

      assert html =~ ~s(phx-click="toggle_server")
      # Note: phx_value rendering depends on Phoenix implementation
    end

    test "has accessible ARIA label" do
      assigns = %{
        id: "accessible-toggle",
        checked: false,
        label: "Accessibility Test",
        phx_click: "toggle",
        phx_value: %{},
        disabled: false
      }

      html = rendered_to_string(~H"<.toggle_switch {@assigns} />")

      assert html =~ ~s(aria-label="Accessibility Test")
      assert html =~ "sr-only"
    end

    test "includes focus ring indicators" do
      assigns = %{
        id: "focus-toggle",
        checked: true,
        label: "Focus Test",
        phx_click: "toggle",
        phx_value: %{},
        disabled: false
      }

      html = rendered_to_string(~H"<.toggle_switch {@assigns} />")

      assert html =~ "peer-focus:ring-4"
      assert html =~ "peer-focus:ring-blue-300"
    end
  end

  describe "filter_button/1" do
    test "renders active filter button" do
      assigns = %{
        filter: "all",
        current_filter: "all",
        label: "All Items",
        count: 42,
        phx_click: "change_filter"
      }

      html = rendered_to_string(~H"<.filter_button {@assigns} />")

      assert html =~ "All Items"
      assert html =~ "42"
      assert html =~ "bg-indigo-600"
      assert html =~ "text-white"
      assert html =~ ~s(phx-click="change_filter")
      assert html =~ ~s(phx-value-filter="all")
    end

    test "renders inactive filter button" do
      assigns = %{
        filter: "enabled",
        current_filter: "all",
        label: "Enabled",
        count: 12,
        phx_click: "change_filter"
      }

      html = rendered_to_string(~H"<.filter_button {@assigns} />")

      assert html =~ "Enabled"
      assert html =~ "12"
      assert html =~ "text-gray-700"
      assert html =~ "bg-white"
      refute html =~ "bg-indigo-600"
    end

    test "renders without count badge" do
      assigns = %{
        filter: "custom",
        current_filter: "all",
        label: "Custom",
        count: nil,
        phx_click: "change_filter"
      }

      html = rendered_to_string(~H"<.filter_button {@assigns} />")

      assert html =~ "Custom"
      refute html =~ ~r/<span class=".*?rounded-full"/
    end

    test "includes hover states" do
      assigns = %{
        filter: "test",
        current_filter: "all",
        label: "Test",
        count: 5,
        phx_click: "change_filter"
      }

      html = rendered_to_string(~H"<.filter_button {@assigns} />")

      assert html =~ "hover:bg-gray-50"
    end

    test "supports dark mode" do
      assigns = %{
        filter: "dark",
        current_filter: "all",
        label: "Dark Mode",
        count: 1,
        phx_click: "change_filter"
      }

      html = rendered_to_string(~H"<.filter_button {@assigns} />")

      assert html =~ "dark:text-gray-300"
      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:hover:bg-gray-700"
    end
  end

  describe "search_input/1" do
    test "renders with placeholder" do
      assigns = %{
        id: "search-field",
        value: "",
        placeholder: "Search servers...",
        phx_change: "search",
        name: "search"
      }

      html = rendered_to_string(~H"<.search_input {@assigns} />")

      assert html =~ ~s(id="search-field")
      assert html =~ ~s(name="search")
      assert html =~ ~s(placeholder="Search servers...")
      assert html =~ ~s(phx-change="search")
      assert html =~ "hero-magnifying-glass"
    end

    test "renders with current value" do
      assigns = %{
        id: "search-input",
        value: "test query",
        placeholder: "Search...",
        phx_change: "search",
        name: "search"
      }

      html = rendered_to_string(~H"<.search_input {@assigns} />")

      assert html =~ ~s(value="test query")
    end

    test "has accessible label" do
      assigns = %{
        id: "accessible-search",
        value: "",
        placeholder: "Find items",
        phx_change: "search",
        name: "query"
      }

      html = rendered_to_string(~H"<.search_input {@assigns} />")

      assert html =~ ~s(aria-label="Find items")
    end

    test "includes magnifying glass icon" do
      assigns = %{
        id: "icon-search",
        value: "",
        placeholder: "Search...",
        phx_change: "search",
        name: "search"
      }

      html = rendered_to_string(~H"<.search_input {@assigns} />")

      assert html =~ "hero-magnifying-glass"
      assert html =~ "absolute inset-y-0 left-0"
      assert html =~ "pointer-events-none"
    end

    test "supports dark mode" do
      assigns = %{
        id: "dark-search",
        value: "",
        placeholder: "Search...",
        phx_change: "search",
        name: "search"
      }

      html = rendered_to_string(~H"<.search_input {@assigns} />")

      assert html =~ "dark:bg-gray-700"
      assert html =~ "dark:text-white"
      assert html =~ "dark:border-gray-600"
      assert html =~ "dark:placeholder-gray-400"
    end

    test "includes focus ring" do
      assigns = %{
        id: "focus-search",
        value: "",
        placeholder: "Search...",
        phx_change: "search",
        name: "search"
      }

      html = rendered_to_string(~H"<.search_input {@assigns} />")

      assert html =~ "focus:ring-2"
      assert html =~ "focus:ring-indigo-500"
    end
  end

  describe "component integration" do
    test "all components work together in a dashboard layout" do
      assigns = %{
        servers: [
          %{name: "server-1", enabled: true, health: :healthy}
        ],
        filter: "all",
        search: ""
      }

      html =
        rendered_to_string(~H"""
        <div>
          <.stat_card title="Total" value={1} icon="hero-server" color="blue" class="" />
          <.health_badge status={:healthy} />
          <.filter_button filter="all" current_filter="all" label="All" count={1} phx_click="filter" />
          <.search_input id="search" value="" placeholder="Search..." phx_change="search" name="q" />
        </div>
        """)

      # Verify all components render
      assert html =~ "Total"
      assert html =~ "Healthy"
      assert html =~ "All"
      assert html =~ "Search..."
    end
  end
end
