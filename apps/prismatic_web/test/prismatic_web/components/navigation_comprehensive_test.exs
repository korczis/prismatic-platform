defmodule PrismaticWeb.Components.NavigationComprehensiveTest do
  @moduledoc """
  Comprehensive navigation tests for the unified navbar with 4 dropdown groups.

  Tests Alpine.js dropdown rendering, all navigation items, group active states,
  brand rendering, and structural integrity of the unified navbar.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  # -------------------------------------------------------------------------
  # Platform dropdown group
  # -------------------------------------------------------------------------

  describe "Platform dropdown group" do
    test "renders Platform button with indigo styling" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Platform"
      assert html =~ "text-indigo-300"
    end

    test "renders Intelligence section header" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Intelligence"
    end

    test "renders Ecosystem section header" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Ecosystem"
    end

    test "renders Operations section header" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Operations"
    end

    test "links to Due Diligence at /dd" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/dd")
      assert html =~ "Due Diligence"
    end

    test "links to OSINT at /osint" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/osint")
      assert html =~ "OSINT"
    end

    test "links to Labs at /labs" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/labs")
      assert html =~ "Interactive Labs"
    end

    test "links to Apps at /dashboard" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/dashboard")
    end

    test "links to Perimeter at /perimeter" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/perimeter")
      assert html =~ "Perimeter (EASM)"
    end

    test "links to MCP Dashboard at /mcp" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/mcp")
      assert html =~ "MCP Dashboard"
    end

    test "links to Ops Center at /ops/center" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/ops/center")
      assert html =~ "Ops Center"
    end

    test "links to Health at /health-dashboard" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/health-dashboard")
      assert html =~ "Health"
    end

    test "highlights Platform when on /dd page" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :dd})

      assert html =~ "bg-indigo-500/20"
      assert html =~ "ring-indigo-500/30"
    end

    test "highlights Platform when on /osint page" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :osint})

      assert html =~ "bg-indigo-500/20"
    end

    test "highlights Platform when on /perimeter page" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :perimeter})

      assert html =~ "bg-indigo-500/20"
    end
  end

  # -------------------------------------------------------------------------
  # Developers dropdown group
  # -------------------------------------------------------------------------

  describe "Developers dropdown group" do
    test "renders Developers button with blue styling" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Developers"
      assert html =~ "text-blue-300"
    end

    test "links to Developer Hub at /hub" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/hub")
      assert html =~ "Developer Hub"
    end

    test "links to Agents at /hub/agents" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/hub/agents")
    end

    test "links to API Reference at /swaggerui" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/swaggerui")
      assert html =~ "API Reference"
    end

    test "links to Prompts at /hub/prompts" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/hub/prompts")
      assert html =~ "Prompts"
    end

    test "links to LLM Tools at /hub/llm" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/hub/llm")
      assert html =~ "LLM Tools"
    end

    test "links to Analytics at /hub/analytics" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/hub/analytics")
    end

    test "highlights Developers when on /hub page" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :hub})

      assert html =~ "bg-blue-500/20"
      assert html =~ "ring-blue-500/30"
    end
  end

  # -------------------------------------------------------------------------
  # Learn dropdown group
  # -------------------------------------------------------------------------

  describe "Learn dropdown group" do
    test "renders Learn button with emerald styling" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "Learn"
      assert html =~ "text-emerald-300"
    end

    test "links to Academy at /academy" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/academy")
      assert html =~ "Academy"
    end

    test "links to Glossary at /hub/glossary" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/hub/glossary")
      assert html =~ "Glossary"
    end

    test "links to Investigations at /investigations" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/investigations")
      assert html =~ "Investigations"
    end

    test "links to Blackboard at /hub/blackboard" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/hub/blackboard")
      assert html =~ "Blackboard"
    end

    test "links to Knowledge Hub at /hub/academy" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/hub/academy")
      assert html =~ "Knowledge Hub"
    end

    test "highlights Learn when on /academy page" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :academy})

      assert html =~ "bg-emerald-500/20"
      assert html =~ "ring-emerald-500/30"
    end
  end

  # -------------------------------------------------------------------------
  # System dropdown group
  # -------------------------------------------------------------------------

  describe "System dropdown group" do
    test "renders System button with violet styling" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "System"
      assert html =~ "text-violet-300"
    end

    test "links to Living Intelligence at /mycelial/living" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/mycelial/living")
      assert html =~ "Living Intelligence"
    end

    test "links to System CPU at /system/cpu" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/system/cpu")
      assert html =~ "System CPU"
    end

    test "links to System Memory at /system/memory" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/system/memory")
      assert html =~ "System Memory"
    end

    test "links to System Storage at /system/storage" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/system/storage")
      assert html =~ "System Storage"
    end

    test "links to Operations Analytics at /analytics/operations" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/analytics/operations")
      assert html =~ "Operations Analytics"
    end

    test "links to Latency Analytics at /analytics/latency" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/analytics/latency")
      assert html =~ "Latency Analytics"
    end

    test "highlights System when on /system/cpu page" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :system_cpu})

      assert html =~ "bg-violet-500/20"
      assert html =~ "ring-violet-500/30"
    end

    test "highlights System when on /mycelial page" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :mycelial})

      assert html =~ "bg-violet-500/20"
    end
  end

  # -------------------------------------------------------------------------
  # Alpine.js dropdown structure
  # -------------------------------------------------------------------------

  describe "Alpine.js dropdown structure" do
    test "each dropdown has x-show for visibility toggling" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(x-show="open")
    end

    test "each dropdown has enter/leave transitions" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "x-transition:enter="
      assert html =~ "x-transition:leave="
      assert html =~ "ease-out duration-100"
      assert html =~ "ease-in duration-75"
    end

    test "dropdown panels have rounded-xl styling" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "rounded-xl shadow-2xl"
      assert html =~ "border border-white/10"
    end

    test "dropdown buttons have chevron icon for open/close" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Chevron SVG path for dropdown indicator
      assert html =~ "M19 9l-7 7-7-7"
    end

    test "dropdown items have consistent styling" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "flex items-center gap-2.5 px-3 py-2 text-sm text-gray-300 hover:text-white hover:bg-white/5"
    end

    test "dropdown sections have divider borders" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "border-t border-white/5"
    end
  end

  # -------------------------------------------------------------------------
  # Brand rendering
  # -------------------------------------------------------------------------

  describe "brand rendering" do
    test "brand has white background logo box" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "w-8 h-8 bg-white rounded-lg"
    end

    test "brand has layered-lines SVG icon" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # The layered-lines SVG path
      assert html =~ "M12 2L2 7l10 5 10-5-10-5"
    end

    test "brand shows Prismatic text" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ "text-lg font-bold"
      assert html =~ "Prismatic"
    end

    test "brand links to home page" do
      html = render_component(&Navigation.main_navbar/1, %{})

      assert html =~ ~s(href="/")
    end
  end

  # -------------------------------------------------------------------------
  # No active state when page doesn't match any group
  # -------------------------------------------------------------------------

  describe "no active state for unmatched pages" do
    test "no dropdown is highlighted when current_page is nil" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: nil})

      # None of the active ring styles should appear
      refute html =~ "ring-indigo-500/30"
      refute html =~ "ring-blue-500/30"
      refute html =~ "ring-emerald-500/30"
      refute html =~ "ring-violet-500/30"
    end
  end
end
