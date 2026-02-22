defmodule PrismaticWeb.Components.Layouts.AppNavigationTest do
  @moduledoc """
  Regression tests for app.html.heex navigation structure.

  Validates the navigation template file directly to ensure critical
  developer tools navigation links remain present, preventing regressions
  where the Developer Tools section gets accidentally removed.
  """

  use ExUnit.Case, async: true

  @app_layout_path Path.expand(
                     "../../../../lib/prismatic_web/components/layouts/app.html.heex",
                     __DIR__
                   )

  setup_all do
    content = File.read!(@app_layout_path)
    %{html: content}
  end

  describe "Developer Tools navigation section" do
    test "Developer Tools section header exists", %{html: html} do
      assert html =~ "Developer Tools"
      assert html =~ ~r/DEVELOPER TOOLS/
    end

    test "Development collapsible submenu exists", %{html: html} do
      assert html =~ "sidebar-dev-submenu"
      assert html =~ ~s(data-collapse-toggle="sidebar-dev-submenu")
      assert html =~ ~s(aria-controls="sidebar-dev-submenu")
      assert html =~ "Development"
    end

    test "ExDocs navigation link exists", %{html: html} do
      assert html =~ ~s(navigate="/dev/docs")
      assert html =~ "ExDocs"
    end

    test "Test Dashboard navigation link exists", %{html: html} do
      assert html =~ ~s(navigate="/dev/tests")
      assert html =~ "Test Dashboard"
    end

    test "Performance/Benchee navigation link exists", %{html: html} do
      assert html =~ ~s(navigate="/dev/benchmarks")
      assert html =~ "Performance"
    end

    test "SDK Playground navigation link exists", %{html: html} do
      assert html =~ ~s(navigate="/sdk/playground")
      assert html =~ "SDK Playground"
    end

    test "all four developer tools are accessible in navigation", %{html: html} do
      required_links = [
        {"/dev/docs", "ExDocs"},
        {"/dev/tests", "Test Dashboard"},
        {"/dev/benchmarks", "Performance"},
        {"/sdk/playground", "SDK Playground"}
      ]

      for {link, label} <- required_links do
        assert html =~ ~s(navigate="#{link}"),
               "Missing navigation link: #{link}"

        assert html =~ label,
               "Missing navigation label: #{label}"
      end
    end
  end

  describe "navigation structure integrity" do
    test "Developer Tools section is positioned after Tools and before Monitoring", %{html: html} do
      {tools_pos, _} = :binary.match(html, "<%!-- TOOLS --%>")
      {dev_tools_pos, _} = :binary.match(html, "<%!-- DEVELOPER TOOLS --%>")
      {monitoring_pos, _} = :binary.match(html, "<%!-- MONITORING --%>")

      assert tools_pos < dev_tools_pos,
             "Developer Tools section should come after Tools section"

      assert dev_tools_pos < monitoring_pos,
             "Developer Tools section should come before Monitoring section"
    end

    test "Developer Tools uses consistent sidebar helper functions", %{html: html} do
      # Extract the Developer Tools section
      {start, _} = :binary.match(html, "<%!-- DEVELOPER TOOLS --%>")
      {stop, _} = :binary.match(html, "<%!-- MONITORING --%>")
      dev_section = binary_part(html, start, stop - start)

      assert dev_section =~ "sidebar_collapse_button_classes"
      assert dev_section =~ "sidebar_submenu_classes"
      assert dev_section =~ "sidebar_sublink_classes"
    end

    test "Developer Tools section uses proper CSS classes", %{html: html} do
      {start, _} = :binary.match(html, "<%!-- DEVELOPER TOOLS --%>")
      {stop, _} = :binary.match(html, "<%!-- MONITORING --%>")
      dev_section = binary_part(html, start, stop - start)

      # Section container spacing
      assert dev_section =~ "mb-4"
      # Header styling
      assert dev_section =~ "px-3 text-xs font-semibold uppercase tracking-wider text-gray-500"
    end
  end

  describe "Developer Tools icons" do
    test "all required icons are present", %{html: html} do
      {start, _} = :binary.match(html, "<%!-- DEVELOPER TOOLS --%>")
      {stop, _} = :binary.match(html, "<%!-- MONITORING --%>")
      dev_section = binary_part(html, start, stop - start)

      required_icons = [
        "hero-wrench-screwdriver",
        "hero-book-open",
        "hero-beaker",
        "hero-chart-bar",
        "hero-play"
      ]

      for icon <- required_icons do
        assert dev_section =~ icon, "Missing required icon: #{icon}"
      end
    end
  end

  describe "accessibility compliance" do
    test "Developer Tools has proper ARIA attributes", %{html: html} do
      {start, _} = :binary.match(html, "<%!-- DEVELOPER TOOLS --%>")
      {stop, _} = :binary.match(html, "<%!-- MONITORING --%>")
      dev_section = binary_part(html, start, stop - start)

      assert dev_section =~ ~s(aria-controls="sidebar-dev-submenu")
      assert dev_section =~ ~s(type="button")
    end

    test "collapsible submenu has chevron icon", %{html: html} do
      {start, _} = :binary.match(html, "<%!-- DEVELOPER TOOLS --%>")
      {stop, _} = :binary.match(html, "<%!-- MONITORING --%>")
      dev_section = binary_part(html, start, stop - start)

      # Chevron SVG for collapsible menu
      assert dev_section =~ "m1 1 4 4 4-4"
    end
  end
end
