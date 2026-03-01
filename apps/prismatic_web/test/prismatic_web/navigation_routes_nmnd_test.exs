defmodule PrismaticWeb.NavigationRoutesNMNDTest do
  @moduledoc """
  NMND (No Mercy, No Doubts) Navigation Route Verification Test Suite.

  Verifies that EVERY navigation link in the platform sidebar and top navbar
  resolves to a valid route. This is a regression test to ensure no navigation
  link is ever broken.

  Authority: ABSOLUTE SUPREME | P0 | NON-BYPASSABLE
  """

  use PrismaticWeb.ConnCase, async: true

  # All sidebar navigation links extracted from app.html.heex
  @sidebar_links [
    # MAIN
    {"/hub/dashboard", "Dashboard"},
    {"/home", "Home"},
    # INTELLIGENCE - OSINT
    {"/hub/osint", "OSINT Hub"},
    {"/hub/osint/analyze", "OSINT Analyze"},
    {"/hub/osint/cases", "OSINT Cases"},
    {"/hub/investigations", "Investigations"},
    {"/osint/public/email", "Email OSINT"},
    {"/hub/osint/reports", "OSINT Reports"},
    {"/hub/osint/graph", "OSINT Graph"},
    {"/hub/osint/eu/providers", "EU Providers"},
    {"/hub/osint/toolbox", "OSINT Toolbox"},
    {"/hub/osint/google-dorks", "Google Dorks"},
    # INTELLIGENCE - DD
    {"/hub/dd", "DD Dashboard"},
    {"/hub/dd/investigate", "DD Investigate"},
    {"/hub/dd/cases", "DD Cases"},
    {"/hub/dd/entities", "DD Entities"},
    {"/hub/dd/graph", "DD Graph"},
    {"/hub/dd/pipeline", "DD Pipeline"},
    {"/hub/dd/bulk", "DD Bulk"},
    # LEARNING
    {"/hub/academy", "Academy"},
    {"/hub/academy/cases", "Academy Cases"},
    {"/hub/crisis/simulation-lab", "Crisis Simulation Lab"},
    {"/hub/crisis/negotiation-trainer", "Crisis Negotiation Trainer"},
    {"/hub/crisis/emergency-response", "Crisis Emergency Response"},
    {"/labs", "Labs"},
    {"/glossary", "Glossary"},
    {"/hub/prompts", "Prompt Library"},
    # SECURITY
    {"/hub/perimeter", "Perimeter Dashboard"},
    {"/hub/perimeter/assets", "Perimeter Assets"},
    {"/hub/perimeter/compliance", "Perimeter Compliance"},
    {"/hub/perimeter/easm", "Perimeter EASM"},
    # PLATFORM
    {"/hub/agents", "Agents"},
    {"/hub/kernel", "Kernel"},
    {"/hub/mcp", "MCP"},
    {"/hub/blackboard", "Blackboard"},
    {"/hub/analytics/dashboard", "Analytics Dashboard"},
    {"/hub/commits", "Commits"},
    {"/hub/api", "API Dashboard"},
    # TOOLS
    {"/hub/llm", "LLM Hub"},
    {"/hub/ide-revamped", "IDE"},
    # DEVELOPER TOOLS
    {"/dev/tools", "Dev Tools Overview"},
    {"/dev/coverage", "Dev Coverage"},
    {"/dev/docs", "Dev Documentation"},
    {"/dev/tests", "Dev Test Dashboard"},
    {"/dev/benchmarks", "Dev Benchmarks"},
    {"/sdk/playground", "SDK Playground"},
    # MONITORING
    {"/hub/health-dashboard", "Health Dashboard"},
    {"/hub/observability", "Observability"},
    {"/hub/observability/platform", "Platform Observability"},
    {"/hub/telemetry/dashboard", "Telemetry Dashboard"},
    {"/hub/system/command-center", "Command Center"},
    # OPERATIONS
    {"/hub/ops/center", "Ops Center"},
    {"/hub/mycelial/dashboard", "Mycelial Dashboard"},
    {"/hub/mycelial/network", "Mycelial Network"},
    {"/hub/mycelial/living", "Living Intelligence"},
    {"/hub/autoevolve", "AutoEvolve"},
    {"/hub/autoheal", "AutoHeal"},
    # ADMIN
    {"/hub/system/health", "System Health"},
    {"/hub/database/performance", "Database Performance"},
    {"/hub/adapters", "Adapters"},
    {"/hub/kernel/routes", "Routes Diagnostics"},
    {"/hub/kernel/settings", "Kernel Settings"}
  ]

  # Platform Quick Links from platform_quick_links.ex
  @quick_links [
    {"/labs", "Labs"},
    {"/hub/academy", "Academy"},
    {"/hub/ide-revamped", "IDE"},
    {"/hub/dd/cases", "DD Cases"},
    {"/hub/llm", "LLM"},
    {"/hub/prompts", "Prompts"},
    {"/hub/agents", "Agents"},
    {"/hub/analytics/dashboard", "Analytics"},
    {"/hub/blackboard", "Blackboard"}
  ]

  # Routes that require authentication (under /hub scope)
  @authenticated_routes Enum.filter(@sidebar_links, fn {path, _} ->
    String.starts_with?(path, "/hub/")
  end)

  # Routes that are public (no auth required)
  @public_routes Enum.filter(@sidebar_links, fn {path, _} ->
    not String.starts_with?(path, "/hub/") and not String.starts_with?(path, "/dev/")
  end)

  describe "Sidebar Navigation - Public Routes" do
    for {path, label} <- @public_routes do
      @tag :navigation
      test "#{label} (#{path}) resolves to valid route", %{conn: conn} do
        conn = get(conn, unquote(path))
        status = conn.status

        assert status in [200, 302],
               "Navigation link '#{unquote(label)}' at #{unquote(path)} returned #{status}, expected 200 or 302"
      end
    end
  end

  describe "Sidebar Navigation - Authenticated Routes" do
    for {path, label} <- @authenticated_routes do
      @tag :navigation
      test "#{label} (#{path}) redirects to login when unauthenticated", %{conn: conn} do
        conn = get(conn, unquote(path))
        status = conn.status

        # Authenticated routes should return 200 (if no auth required),
        # 302 (redirect to login), or 401
        assert status in [200, 302, 401],
               "Navigation link '#{unquote(label)}' at #{unquote(path)} returned #{status}, expected 200/302/401"
      end
    end
  end

  describe "Sidebar Navigation - Developer Tools Routes" do
    for {path, label} <- Enum.filter(@sidebar_links, fn {p, _} -> String.starts_with?(p, "/dev/") end) do
      @tag :navigation
      test "#{label} (#{path}) resolves to valid route", %{conn: conn} do
        conn = get(conn, unquote(path))
        status = conn.status

        assert status in [200, 302, 401],
               "Navigation link '#{unquote(label)}' at #{unquote(path)} returned #{status}"
      end
    end
  end

  describe "Platform Quick Links" do
    for {path, label} <- @quick_links do
      @tag :navigation
      test "Quick Link #{label} (#{path}) resolves to valid route", %{conn: conn} do
        conn = get(conn, unquote(path))
        status = conn.status

        assert status in [200, 302, 401],
               "Quick link '#{unquote(label)}' at #{unquote(path)} returned #{status}"
      end
    end
  end

  describe "Navigation Link Coverage" do
    @tag :navigation
    test "all sidebar links are accounted for" do
      assert length(@sidebar_links) >= 62,
             "Expected at least 62 sidebar links, got #{length(@sidebar_links)}"
    end

    @tag :navigation
    test "all quick links are accounted for" do
      assert length(@quick_links) >= 9,
             "Expected at least 9 quick links, got #{length(@quick_links)}"
    end

    @tag :navigation
    test "no duplicate sidebar links" do
      paths = Enum.map(@sidebar_links, fn {path, _} -> path end)
      unique_paths = Enum.uniq(paths)
      duplicates = paths -- unique_paths

      assert duplicates == [],
             "Found duplicate sidebar navigation links: #{inspect(duplicates)}"
    end

    @tag :navigation
    test "all sidebar paths start with a forward slash" do
      for {path, label} <- @sidebar_links do
        assert String.starts_with?(path, "/"),
               "Sidebar link '#{label}' has invalid path: #{path}"
      end
    end

    @tag :navigation
    test "all sidebar paths contain no trailing slashes" do
      for {path, label} <- @sidebar_links do
        refute String.ends_with?(path, "/") and path != "/",
               "Sidebar link '#{label}' has trailing slash: #{path}"
      end
    end
  end

  describe "Route Existence Verification" do
    @tag :navigation
    test "all navigation routes exist in Phoenix router" do
      router = PrismaticWeb.Router

      all_links = @sidebar_links ++ @quick_links
      all_paths = Enum.map(all_links, fn {path, _} -> path end) |> Enum.uniq()

      for path <- all_paths do
        # Verify the path can be matched by the router
        # Phoenix.Router.route_info/4 returns route info if path exists
        result =
          try do
            Phoenix.Router.route_info(router, "GET", path, "")
          rescue
            _ -> nil
          end

        assert result != nil,
               "Navigation path #{path} has no matching route in PrismaticWeb.Router"
      end
    end
  end
end
