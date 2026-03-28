defmodule PrismaticWeb.Components.Layouts.AppNavigationTest do
  @moduledoc """
  Regression tests for app.html.heex navigation structure.

  Validates the navigation template file directly to ensure critical
  navigation sections and links remain present, preventing regressions
  where sections get accidentally removed during refactors.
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

  describe "five-section sidebar structure" do
    test "Investigate section exists", %{html: html} do
      assert html =~ ~s(title="Investigate")
    end

    test "Monitor section exists", %{html: html} do
      assert html =~ ~s(title="Monitor")
    end

    test "Decide section exists", %{html: html} do
      assert html =~ ~s(title="Decide")
    end

    test "Learn section exists", %{html: html} do
      assert html =~ ~s(title="Learn")
    end

    test "System section exists", %{html: html} do
      assert html =~ ~s(title="System")
    end

    test "sections appear in correct order", %{html: html} do
      investigate_pos = find_pos(html, ~s(title="Investigate"))
      monitor_pos = find_pos(html, ~s(title="Monitor"))
      decide_pos = find_pos(html, ~s(title="Decide"))
      learn_pos = find_pos(html, ~s(title="Learn"))
      system_pos = find_pos(html, ~s(title="System"))

      assert investigate_pos < monitor_pos
      assert monitor_pos < decide_pos
      assert decide_pos < learn_pos
      assert learn_pos < system_pos
    end
  end

  describe "Investigate section links" do
    test "Dashboard link exists", %{html: html} do
      assert html =~ ~s(href="/hub/dashboard")
    end

    test "New Investigation link exists", %{html: html} do
      assert html =~ ~s(href="/hub/dd/investigate")
    end

    test "Cases dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-cases-submenu")
      assert html =~ ~s(href="/hub/cases")
      assert html =~ ~s(href="/hub/dd/cases")
      assert html =~ ~s(href="/hub/osint/cases")
      assert html =~ ~s(href="/hub/investigations")
    end

    test "Entities dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-entities-submenu")
      assert html =~ ~s(href="/hub/dd/entities")
      assert html =~ ~s(href="/hub/czech-entities")
    end

    test "Evidence Graph link exists", %{html: html} do
      assert html =~ ~s(href="/hub/dd/graph")
    end

    test "Sources dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-sources-submenu")
      assert html =~ ~s(href="/hub/osint/tools")
      assert html =~ ~s(href="/hub/osint/eu/providers")
      assert html =~ ~s(href="/hub/osint/google-dorks")
    end

    test "Reports link exists", %{html: html} do
      assert html =~ ~s(href="/hub/osint/reports")
    end
  end

  describe "Monitor section links" do
    test "Attack Surface dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-perimeter-submenu")
      assert html =~ ~s(href="/hub/perimeter/assets")
      assert html =~ ~s(href="/hub/perimeter/easm")
      assert html =~ ~s(href="/hub/perimeter/compliance")
    end

    test "Breach Detection link exists", %{html: html} do
      assert html =~ ~s(href="/hub/osint/breach")
    end

    test "Drift Detection link exists", %{html: html} do
      assert html =~ ~s(href="/hub/ai-drift/dashboard")
    end

    test "Activity Feed link exists", %{html: html} do
      assert html =~ ~s(href="/hub/intelligence/live")
    end
  end

  describe "Decide section links" do
    test "Risk Dashboard link exists", %{html: html} do
      assert html =~ ~s(href="/hub/enterprise/risk")
    end

    test "Vendor Assessment link exists", %{html: html} do
      assert html =~ ~s(href="/hub/dd/capital")
    end

    test "Market Intelligence link exists", %{html: html} do
      assert html =~ ~s(href="/hub/enterprise/market")
    end

    test "Analytics link exists", %{html: html} do
      assert html =~ ~s(href="/hub/analytics/dashboard")
    end
  end

  describe "Learn section links" do
    test "Academy link exists", %{html: html} do
      assert html =~ ~s(href="/hub/academy")
    end

    test "Glossary link exists", %{html: html} do
      assert html =~ ~s(href="/hub/glossary")
    end

    test "Simulation Lab link exists", %{html: html} do
      assert html =~ ~s(href="/hub/crisis/simulation-lab")
    end

    test "Prompt Library link exists", %{html: html} do
      assert html =~ ~s(href="/hub/prompts")
    end
  end

  describe "System section links" do
    test "Overview dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-system-health-submenu")
      assert html =~ ~s(href="/hub/health-dashboard")
      assert html =~ ~s(href="/hub/observability/platform")
      assert html =~ ~s(href="/hub/telemetry/dashboard")
      assert html =~ ~s(href="/hub/system/command-center")
    end

    test "Agents dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-agents-submenu")
      assert html =~ ~s(href="/hub/agents")
      assert html =~ ~s(href="/hub/agent-builder")
      assert html =~ ~s(href="/hub/agent-monitoring")
      assert html =~ ~s(href="/hub/societies")
    end

    test "Pipelines dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-pipelines-submenu")
      assert html =~ ~s(href="/hub/mcp")
      assert html =~ ~s(href="/hub/dd/pipeline")
      assert html =~ ~s(href="/hub/dd/bulk")
    end

    test "Knowledge dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-knowledge-submenu")
      assert html =~ ~s(href="/hub/blackboard")
      assert html =~ ~s(href="/hub/power-graph")
      assert html =~ ~s(href="/hub/prolog")
    end

    test "LLM dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-llm-submenu")
      assert html =~ ~s(href="/hub/llm")
      assert html =~ ~s(href="/hub/ide-revamped")
      assert html =~ ~s(href="/hub/prompt-ide")
    end

    test "Operations dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-ops-submenu")
      assert html =~ ~s(href="/hub/ops/center")
      assert html =~ ~s(href="/hub/mycelial/dashboard")
      assert html =~ ~s(href="/hub/autoevolve")
      assert html =~ ~s(href="/hub/autoheal")
    end

    test "Admin dropdown exists", %{html: html} do
      assert html =~ ~s(id="sidebar-admin-submenu")
      assert html =~ ~s(href="/hub/kernel")
      assert html =~ ~s(href="/hub/adapters")
      assert html =~ ~s(href="/hub/database/performance")
      assert html =~ ~s(href="/hub/kernel/routes")
      assert html =~ ~s(href="/hub/kernel/settings")
      assert html =~ ~s(href="/hub/api")
      assert html =~ ~s(href="/hub/quality/reports")
    end

    test "Developer dropdown exists (conditionally)", %{html: html} do
      assert html =~ ~s(id="sidebar-dev-submenu")
      assert html =~ ~s(href="/dev/tools")
      assert html =~ ~s(href="/dev/docs")
      assert html =~ ~s(href="/dev/tests")
      assert html =~ ~s(href="/dev/benchmarks")
      assert html =~ ~s(href="/hub/commits")
    end
  end

  describe "sidebar structure" do
    test "sidebar has proper ARIA label", %{html: html} do
      assert html =~ ~s(aria-label="Sidebar")
    end

    test "sidebar has drawer backdrop for mobile", %{html: html} do
      assert html =~ ~s(id="drawer-backdrop")
    end

    test "main content area has sidebar offset", %{html: html} do
      assert html =~ "sm:ml-64"
    end

    test "all dropdown IDs are unique", %{html: html} do
      ids =
        ~r/id="(sidebar-[^"]+submenu)"/
        |> Regex.scan(html)
        |> Enum.map(fn [_, id] -> id end)

      assert length(ids) == length(Enum.uniq(ids)),
             "Duplicate sidebar dropdown IDs found: #{inspect(ids -- Enum.uniq(ids))}"
    end
  end

  # Helper to find position of a string in binary
  defp find_pos(binary, pattern) do
    case :binary.match(binary, pattern) do
      {pos, _} -> pos
      :nomatch -> raise "Pattern not found: #{pattern}"
    end
  end
end
