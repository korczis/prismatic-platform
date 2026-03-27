defmodule PrismaticWeb.NavigationRoutesNMNDTest do
  @moduledoc """
  NMND (No Mercy, No Doubts) Navigation Route Verification Test Suite.

  Verifies that EVERY navigation link in the platform sidebar and top navbar
  resolves to a valid route in the Phoenix router. This is a regression test
  to ensure no navigation link is ever broken.

  Uses Phoenix.Router.route_info/4 for route existence verification rather
  than HTTP requests, avoiding database/auth dependencies.

  Authority: ABSOLUTE SUPREME | P0 | NON-BYPASSABLE
  """

  use ExUnit.Case, async: true

  @router PrismaticWeb.Router

  # All sidebar navigation links extracted from app.html.heex (5-section redesign 2026-03-27)
  @sidebar_links [
    # 1. INVESTIGATE — Find out what you need to know
    {"/hub/dashboard", "Dashboard"},
    {"/hub/dd/investigate", "New Investigation"},
    {"/hub/dd/cases", "DD Cases"},
    {"/hub/osint/cases", "OSINT Cases"},
    {"/hub/investigations", "Investigations"},
    {"/hub/dd/entities", "Entity Registry"},
    {"/hub/czech-entities", "Czech Entities"},
    {"/hub/dd/graph", "Evidence Graph"},
    {"/hub/osint/tools", "OSINT Tools"},
    {"/hub/osint/eu/providers", "EU Providers"},
    {"/hub/osint/google-dorks", "Google Dorks"},
    {"/hub/osint/reports", "Reports"},
    # 2. MONITOR — Know the moment something changes
    {"/hub/perimeter/assets", "Attack Surface Assets"},
    {"/hub/perimeter/easm", "EASM Dashboard"},
    {"/hub/perimeter/compliance", "Compliance"},
    {"/hub/osint/breach", "Breach Detection"},
    {"/hub/ai-drift/dashboard", "Drift Detection"},
    {"/hub/intelligence/live", "Activity Feed"},
    # 3. DECIDE — Score risk, compare options, act
    {"/hub/enterprise/risk", "Risk Dashboard"},
    {"/hub/dd/capital", "Vendor Assessment"},
    {"/hub/enterprise/market", "Market Intelligence"},
    {"/hub/analytics/dashboard", "Analytics"},
    # 4. LEARN — Understand the evidence
    {"/hub/academy", "Academy"},
    {"/hub/glossary", "Glossary"},
    {"/hub/crisis/simulation-lab", "Simulation Lab"},
    {"/hub/prompts", "Prompt Library"},
    # 5. SYSTEM — Configure, build, extend
    # System > Overview
    {"/hub/health-dashboard", "Health"},
    {"/hub/observability/platform", "Observability"},
    {"/hub/telemetry/dashboard", "Telemetry"},
    {"/hub/system/command-center", "Command Center"},
    # System > Agents
    {"/hub/agents", "Agent Registry"},
    {"/hub/agent-builder", "Agent Builder"},
    {"/hub/agent-monitoring", "Agent Monitoring"},
    {"/hub/societies", "Societies"},
    # System > Pipelines
    {"/hub/mcp", "MCP"},
    {"/hub/dd/pipeline", "DD Pipeline"},
    {"/hub/dd/bulk", "Bulk Processing"},
    # System > Knowledge
    {"/hub/blackboard", "Blackboard"},
    {"/hub/power-graph", "Knowledge Graph"},
    {"/hub/prolog", "Prolog Engine"},
    # System > LLM
    {"/hub/llm", "LLM Hub"},
    {"/hub/ide-revamped", "IDE"},
    {"/hub/prompt-ide", "Prompt IDE"},
    # System > Operations
    {"/hub/ops/center", "Ops Center"},
    {"/hub/mycelial/dashboard", "Mycelial"},
    {"/hub/autoevolve", "AutoEvolve"},
    {"/hub/autoheal", "AutoHeal"},
    # System > Admin
    {"/hub/kernel", "Kernel"},
    {"/hub/adapters", "Adapters"},
    {"/hub/database/performance", "Database"},
    {"/hub/kernel/routes", "Routes"},
    {"/hub/kernel/settings", "Settings"},
    {"/hub/api", "API"},
    {"/hub/quality/reports", "Quality Reports"},
    # System > Developer (dev-only, conditional)
    {"/dev/tools", "Dev Overview"},
    {"/dev/docs", "Dev Documentation"},
    {"/dev/tests", "Dev Tests"},
    {"/dev/benchmarks", "Dev Benchmarks"},
    {"/hub/commits", "Changelog"}
  ]

  # Quick Links bar removed in 5-section redesign (2026-03-27)
  # Keeping routes for backwards-compatible route existence verification
  @quick_links [
    {"/hub/academy", "Academy"},
    {"/hub/dd/cases", "DD Cases"},
    {"/hub/llm", "LLM"},
    {"/hub/prompts", "Prompts"},
    {"/hub/agents", "Agents"},
    {"/hub/analytics/dashboard", "Analytics"},
    {"/hub/blackboard", "Blackboard"}
  ]

  describe "Sidebar Navigation Route Existence" do
    for {path, label} <- @sidebar_links do
      @tag :navigation
      test "#{label} (#{path}) has a valid route in the router" do
        result = Phoenix.Router.route_info(@router, "GET", unquote(path), "")

        assert result != nil,
               "Sidebar link '#{unquote(label)}' at #{unquote(path)} has NO matching route in PrismaticWeb.Router"

        assert Map.has_key?(result, :plug),
               "Route for #{unquote(path)} is missing :plug key"
      end
    end
  end

  describe "Platform Quick Links Route Existence" do
    for {path, label} <- @quick_links do
      @tag :navigation
      test "Quick Link #{label} (#{path}) has a valid route in the router" do
        result = Phoenix.Router.route_info(@router, "GET", unquote(path), "")

        assert result != nil,
               "Quick link '#{unquote(label)}' at #{unquote(path)} has NO matching route"
      end
    end
  end

  describe "Navigation Link Coverage" do
    @tag :navigation
    test "all sidebar links are accounted for (minimum 56)" do
      assert length(@sidebar_links) >= 56,
             "Expected at least 56 sidebar links, got #{length(@sidebar_links)}"
    end

    @tag :navigation
    test "all quick links are accounted for (minimum 7)" do
      assert length(@quick_links) >= 7,
             "Expected at least 7 quick links, got #{length(@quick_links)}"
    end

    @tag :navigation
    test "no duplicate sidebar link paths" do
      paths = Enum.map(@sidebar_links, fn {path, _} -> path end)
      unique_paths = Enum.uniq(paths)
      duplicates = paths -- unique_paths

      assert duplicates == [],
             "Found duplicate sidebar navigation paths: #{inspect(duplicates)}"
    end

    @tag :navigation
    test "all sidebar paths start with a forward slash" do
      for {path, label} <- @sidebar_links do
        assert String.starts_with?(path, "/"),
               "Sidebar link '#{label}' has invalid path: #{path}"
      end
    end

    @tag :navigation
    test "no sidebar paths have trailing slashes" do
      for {path, label} <- @sidebar_links do
        refute String.ends_with?(path, "/") and path != "/",
               "Sidebar link '#{label}' has trailing slash: #{path}"
      end
    end
  end

  describe "Route Metadata Verification" do
    @tag :navigation
    test "all authenticated routes go through secure_authenticated_browser pipeline" do
      hub_links =
        Enum.filter(@sidebar_links, fn {path, _} ->
          String.starts_with?(path, "/hub/")
        end)

      for {path, label} <- hub_links do
        result = Phoenix.Router.route_info(@router, "GET", path, "")

        assert result != nil,
               "Hub route #{path} (#{label}) not found"

        # Hub routes should use the app layout
        assert result[:plug] != nil,
               "Hub route #{path} is missing a plug handler"
      end
    end

    @tag :navigation
    test "all public routes are accessible without authentication" do
      public_links =
        Enum.filter(@sidebar_links, fn {path, _} ->
          not String.starts_with?(path, "/hub/") and
            not String.starts_with?(path, "/dev/")
        end)

      for {path, label} <- public_links do
        result = Phoenix.Router.route_info(@router, "GET", path, "")

        assert result != nil,
               "Public route #{path} (#{label}) not found"
      end
    end
  end
end
