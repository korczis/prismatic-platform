defmodule PrismaticWebWeb.Components.Layouts.AppNavigationTest do
  @moduledoc """
  Regression tests for app.html.heex navigation structure.

  Ensures critical navigation sections and links remain accessible,
  preventing regressions where developer tools become inaccessible.

  Created to catch the regression where comprehensive ExDocs, unit testing,
  and Benchee integration was built but navigation links were missing.
  """

  use PrismaticWebWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @regression_tag :developer_tools_navigation_regression

  describe "Developer Tools navigation section" do
    @tag @regression_tag
    test "Developer Tools section exists in navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify Developer Tools section header exists
      assert html =~ "Developer Tools"

      # Verify it's properly structured as a navigation section
      assert html =~ ~r/<span[^>]*>Developer Tools<\/span>/
    end

    @tag @regression_tag
    test "Development collapsible submenu exists", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify collapsible development submenu button
      assert html =~ "Development"
      assert html =~ "sidebar-dev-submenu"
      assert html =~ "data-collapse-toggle=\"sidebar-dev-submenu\""

      # Verify proper ARIA controls
      assert html =~ "aria-controls=\"sidebar-dev-submenu\""
    end

    @tag @regression_tag
    test "ExDocs navigation link exists", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify ExDocs link with proper route and styling
      assert html =~ "navigate=\"/dev/docs\""
      assert html =~ "ExDocs"
      assert html =~ "hero-book-open"
    end

    @tag @regression_tag
    test "Test Dashboard navigation link exists", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify Test Dashboard link
      assert html =~ "navigate=\"/dev/tests\""
      assert html =~ "Test Dashboard"
      assert html =~ "hero-beaker"
    end

    @tag @regression_tag
    test "Performance/Benchee navigation link exists", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify Performance/Benchee link
      assert html =~ "navigate=\"/dev/benchmarks\""
      assert html =~ "Performance"
      assert html =~ "hero-chart-bar"
    end

    @tag @regression_tag
    test "SDK Playground navigation link exists", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify SDK Playground link
      assert html =~ "navigate=\"/sdk/playground\""
      assert html =~ "SDK Playground"
      assert html =~ "hero-play"
    end

    @tag @regression_tag
    test "all four developer tools are accessible in navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Comprehensive check - all four tools must be present
      required_links = [
        "/dev/docs",
        "/dev/tests",
        "/dev/benchmarks",
        "/sdk/playground"
      ]

      for link <- required_links do
        assert html =~ "navigate=\"#{link}\"",
               "Missing navigation link: #{link}"
      end

      required_labels = [
        "ExDocs",
        "Test Dashboard",
        "Performance",
        "SDK Playground"
      ]

      for label <- required_labels do
        assert html =~ label,
               "Missing navigation label: #{label}"
      end
    end
  end

  describe "navigation structure integrity" do
    @tag @regression_tag
    test "Developer Tools section is properly positioned", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify Developer Tools comes after Tools and before Monitoring
      tools_index = :binary.match(html, "Tools") |> elem(0)
      dev_tools_index = :binary.match(html, "Developer Tools") |> elem(0)
      monitoring_index = :binary.match(html, "Monitoring") |> elem(0)

      assert tools_index < dev_tools_index,
             "Developer Tools section should come after Tools section"
      assert dev_tools_index < monitoring_index,
             "Developer Tools section should come before Monitoring section"
    end

    @tag @regression_tag
    test "Developer Tools uses consistent sidebar styling patterns", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify consistent styling with other sections
      assert html =~ "sidebar_collapse_button_classes"
      assert html =~ "sidebar_submenu_classes"
      assert html =~ "sidebar_sublink_classes"

      # Verify proper CSS classes are applied
      assert html =~ "mb-4" # Section spacing
      assert html =~ "px-3 text-xs font-semibold uppercase tracking-wider text-gray-500" # Header styling
    end
  end

  describe "accessibility compliance" do
    @tag @regression_tag
    test "Developer Tools navigation has proper ARIA attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify ARIA controls for collapsible menu
      assert html =~ "aria-controls=\"sidebar-dev-submenu\""

      # Verify proper button type for collapsible trigger
      assert html =~ "type=\"button\""
    end

    @tag @regression_tag
    test "Developer Tools icons are properly structured", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Verify all icons have proper Heroicons classes and sizing
      required_icons = [
        "hero-wrench-screwdriver", # Main development icon
        "hero-book-open",          # ExDocs
        "hero-beaker",             # Test Dashboard
        "hero-chart-bar",          # Performance
        "hero-play"                # SDK Playground
      ]

      for icon <- required_icons do
        assert html =~ icon, "Missing required icon: #{icon}"
      end

      # Verify consistent icon sizing
      assert html =~ "w-5 h-5" # Main button icon
      assert html =~ "w-4 h-4 me-2" # Submenu icons
    end
  end
end