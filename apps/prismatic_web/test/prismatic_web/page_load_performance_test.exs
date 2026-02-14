defmodule PrismaticWeb.PageLoadPerformanceTest do
  @moduledoc """
  Page load performance budget enforcement for ALL sidebar routes.

  Enforces the 250ms total page load budget by verifying that server-side
  rendering completes within 100ms for all 33 sidebar routes. Health
  endpoints have a stricter 10ms budget.

  Performance Budgets (P0 - NON-NEGOTIABLE):
    Total page load:        < 250ms
    Server-side render:     < 100ms
    LiveView mount:         < 150ms
    Health check:           <  10ms

  Policy: .aiad/policies/page-load-performance.policy.md
  Related: Mix.Tasks.Performance.Check
  """

  use PrismaticWeb.ConnCase, async: false

  # ===========================================================================
  # Performance Budget Constants
  # ===========================================================================

  @server_render_budget_ms 100
  @health_check_budget_ms 10

  # ===========================================================================
  # Route Inventory (ALL 33 sidebar routes + health endpoint)
  # Source: apps/prismatic_web/test/prismatic_web/sidebar_navigation_test.exs
  # ===========================================================================

  @main_routes [
    {"/dashboard", "Dashboard", :main},
    {"/home", "Home", :main}
  ]

  @osint_routes [
    {"/osint", "OSINT Hub", :osint},
    {"/osint/analyze", "OSINT Analyze", :osint},
    {"/osint/cases", "OSINT Cases", :osint},
    {"/osint/investigations", "OSINT Investigations", :osint},
    {"/osint/email", "OSINT Email", :osint},
    {"/osint/reports", "OSINT Reports", :osint},
    {"/osint/graph", "OSINT Graph", :osint},
    {"/osint/eu/providers", "EU Providers", :osint},
    {"/osint/google-dorks", "Google Dorks", :osint}
  ]

  @dd_routes [
    {"/dd", "DD Overview", :dd},
    {"/dd/investigate", "DD Investigate", :dd},
    {"/dd/cases", "DD Cases", :dd},
    {"/dd/entities", "DD Entities", :dd},
    {"/dd/graph", "DD Graph", :dd}
  ]

  @intelligence_standalone_routes [
    {"/investigations", "Investigations", :intelligence}
  ]

  @learning_routes [
    {"/academy", "Academy Overview", :learning},
    {"/academy/cases", "Academy Cases", :learning},
    {"/labs", "Labs", :learning}
  ]

  @security_routes [
    {"/perimeter", "Perimeter Dashboard", :security},
    {"/perimeter/assets", "Perimeter Assets", :security},
    {"/perimeter/compliance", "Perimeter Compliance", :security},
    {"/perimeter/easm", "EASM Dashboard", :security}
  ]

  @platform_routes [
    {"/agents", "Agents", :platform},
    {"/kernel", "Kernel", :platform},
    {"/mcp", "MCP", :platform},
    {"/blackboard", "Blackboard", :platform},
    {"/analytics/dashboard", "Analytics Dashboard", :platform},
    {"/commits", "Commits", :platform}
  ]

  @tools_routes [
    {"/llm", "LLM Hub", :tools},
    {"/prompts", "Prompts", :tools},
    {"/ide-revamped", "IDE", :tools}
  ]

  @health_routes [
    {"/api/v1/health", "Health Check", :health}
  ]

  @all_sidebar_routes @main_routes ++
                        @osint_routes ++
                        @dd_routes ++
                        @intelligence_standalone_routes ++
                        @learning_routes ++
                        @security_routes ++
                        @platform_routes ++
                        @tools_routes

  @all_routes @all_sidebar_routes ++ @health_routes

  # ===========================================================================
  # Server-Side Render Budget Enforcement - All 33 Sidebar Routes
  # ===========================================================================

  describe "server-side render budget enforcement (#{@server_render_budget_ms}ms)" do
    for {path, label, _category} <- @main_routes ++
                                      @osint_routes ++
                                      @dd_routes ++
                                      @intelligence_standalone_routes ++
                                      @learning_routes ++
                                      @security_routes ++
                                      @platform_routes ++
                                      @tools_routes do
      @tag :performance
      test "#{label} (#{path}) renders within #{@server_render_budget_ms}ms", %{conn: conn} do
        {time_us, response} = :timer.tc(fn -> get(conn, unquote(path)) end)
        time_ms = time_us / 1_000

        assert response.status in [200, 302],
               "#{unquote(label)} at #{unquote(path)} returned unexpected status #{response.status}"

        assert time_ms < unquote(@server_render_budget_ms),
               "BUDGET VIOLATION: #{unquote(label)} (#{unquote(path)}) " <>
                 "took #{Float.round(time_ms, 1)}ms " <>
                 "(budget: #{unquote(@server_render_budget_ms)}ms, " <>
                 "exceeded by #{Float.round(time_ms - unquote(@server_render_budget_ms), 1)}ms)"
      end
    end
  end

  # ===========================================================================
  # Health Endpoint Budget Enforcement (stricter 10ms budget)
  # ===========================================================================

  describe "health endpoint budget enforcement (#{@health_check_budget_ms}ms)" do
    for {path, label, _category} <- @health_routes do
      @tag :performance
      test "#{label} (#{path}) responds within #{@health_check_budget_ms}ms", %{conn: conn} do
        {time_us, response} = :timer.tc(fn -> get(conn, unquote(path)) end)
        time_ms = time_us / 1_000

        assert response.status in [200, 503],
               "#{unquote(label)} at #{unquote(path)} returned unexpected status #{response.status}"

        assert time_ms < unquote(@health_check_budget_ms),
               "BUDGET VIOLATION: #{unquote(label)} (#{unquote(path)}) " <>
                 "took #{Float.round(time_ms, 1)}ms " <>
                 "(budget: #{unquote(@health_check_budget_ms)}ms, " <>
                 "exceeded by #{Float.round(time_ms - unquote(@health_check_budget_ms), 1)}ms)"
      end
    end
  end

  # ===========================================================================
  # Budget Violation Summary (aggregate test)
  # ===========================================================================

  describe "budget violation summary" do
    @tag :performance
    test "no routes exceed their performance budget", %{conn: conn} do
      violations =
        Enum.reduce(@all_routes, [], fn {path, label, category}, acc ->
          budget_ms =
            if category == :health,
              do: @health_check_budget_ms,
              else: @server_render_budget_ms

          {time_us, response} = :timer.tc(fn -> get(conn, path) end)
          time_ms = time_us / 1_000

          if response.status in [200, 302, 503] and time_ms >= budget_ms do
            [
              %{
                path: path,
                label: label,
                category: category,
                time_ms: Float.round(time_ms, 1),
                budget_ms: budget_ms,
                exceeded_by_ms: Float.round(time_ms - budget_ms, 1)
              }
              | acc
            ]
          else
            acc
          end
        end)
        |> Enum.reverse()

      if violations != [] do
        violation_report =
          violations
          |> Enum.map(fn v ->
            "  #{String.pad_trailing(v.path, 30)} " <>
              "#{String.pad_leading(Float.to_string(v.time_ms), 8)}ms " <>
              "(budget: #{v.budget_ms}ms, +#{v.exceeded_by_ms}ms)"
          end)
          |> Enum.join("\n")

        flunk("""
        PERFORMANCE BUDGET VIOLATIONS: #{length(violations)} route(s) exceeded budget

        Route                           Render     Budget
        #{String.duplicate("-", 65)}
        #{violation_report}

        Total routes tested: #{length(@all_routes)}
        Violations: #{length(violations)}
        Pass rate: #{Float.round((length(@all_routes) - length(violations)) / length(@all_routes) * 100, 1)}%
        """)
      end
    end
  end

  # ===========================================================================
  # Per-Category Budget Enforcement
  # ===========================================================================

  describe "category-level budget enforcement" do
    @tag :performance
    test "all categories have acceptable average render times", %{conn: conn} do
      results =
        Enum.map(@all_sidebar_routes, fn {path, label, category} ->
          {time_us, response} = :timer.tc(fn -> get(conn, path) end)
          time_ms = time_us / 1_000

          %{
            path: path,
            label: label,
            category: category,
            time_ms: time_ms,
            status: response.status
          }
        end)

      category_stats =
        results
        |> Enum.group_by(& &1.category)
        |> Enum.map(fn {category, cat_results} ->
          times = Enum.map(cat_results, & &1.time_ms)
          avg = Enum.sum(times) / length(times)
          max = Enum.max(times)
          count = length(times)

          {category, %{avg_ms: Float.round(avg, 1), max_ms: Float.round(max, 1), count: count}}
        end)
        |> Enum.into(%{})

      # Every category average must be under the server render budget
      violations =
        Enum.filter(category_stats, fn {_cat, stats} ->
          stats.avg_ms >= @server_render_budget_ms
        end)

      if violations != [] do
        violation_report =
          violations
          |> Enum.map(fn {cat, stats} ->
            "  #{cat}: avg=#{stats.avg_ms}ms, max=#{stats.max_ms}ms (#{stats.count} routes)"
          end)
          |> Enum.join("\n")

        flunk("""
        CATEGORY BUDGET VIOLATIONS:

        #{violation_report}

        Budget: #{@server_render_budget_ms}ms per route (average)
        """)
      end
    end
  end

  # ===========================================================================
  # Coverage Completeness Meta-Tests
  # ===========================================================================

  describe "performance test coverage completeness" do
    test "covers all 33 sidebar routes" do
      sidebar_count = length(@all_sidebar_routes)

      assert sidebar_count == 33,
             "Expected 33 sidebar routes under performance test, found #{sidebar_count}. " <>
               "Sidebar may have changed - update route inventory to match " <>
               "SidebarNavigationTest.@all_sidebar_links."
    end

    test "covers all 8 sidebar sections" do
      sections = [
        {"Main", @main_routes},
        {"OSINT", @osint_routes},
        {"DD Platform", @dd_routes},
        {"Intelligence Standalone", @intelligence_standalone_routes},
        {"Learning", @learning_routes},
        {"Security", @security_routes},
        {"Platform", @platform_routes},
        {"Tools", @tools_routes}
      ]

      for {section_name, routes} <- sections do
        assert length(routes) > 0,
               "Section #{section_name} has no routes under performance test"
      end

      assert length(sections) == 8,
             "Expected 8 sidebar sections, found #{length(sections)}"
    end

    test "no duplicate paths in route inventory" do
      paths = Enum.map(@all_routes, &elem(&1, 0))
      unique_paths = Enum.uniq(paths)
      duplicates = paths -- unique_paths

      assert duplicates == [],
             "Duplicate route paths in performance test: #{inspect(duplicates)}"
    end

    test "route inventory matches sidebar navigation test" do
      sidebar_paths =
        @all_sidebar_routes
        |> Enum.map(&elem(&1, 0))
        |> Enum.sort()

      # These must match SidebarNavigationTest.@all_sidebar_links exactly
      expected_paths =
        [
          "/dashboard",
          "/home",
          "/osint",
          "/osint/analyze",
          "/osint/cases",
          "/osint/investigations",
          "/osint/email",
          "/osint/reports",
          "/osint/graph",
          "/osint/eu/providers",
          "/osint/google-dorks",
          "/dd",
          "/dd/investigate",
          "/dd/cases",
          "/dd/entities",
          "/dd/graph",
          "/investigations",
          "/academy",
          "/academy/cases",
          "/labs",
          "/perimeter",
          "/perimeter/assets",
          "/perimeter/compliance",
          "/perimeter/easm",
          "/agents",
          "/kernel",
          "/mcp",
          "/blackboard",
          "/analytics/dashboard",
          "/commits",
          "/llm",
          "/prompts",
          "/ide-revamped"
        ]
        |> Enum.sort()

      missing = expected_paths -- sidebar_paths
      extra = sidebar_paths -- expected_paths

      assert missing == [],
             "Routes in sidebar test but missing from performance test: #{inspect(missing)}"

      assert extra == [],
             "Routes in performance test but missing from sidebar test: #{inspect(extra)}"
    end

    test "all routes have a category assigned" do
      for {path, label, category} <- @all_routes do
        assert category in [:main, :osint, :dd, :intelligence, :learning, :security, :platform, :tools, :health],
               "Route #{label} (#{path}) has invalid category: #{inspect(category)}"
      end
    end

    test "health endpoint is included with stricter budget" do
      health = Enum.filter(@all_routes, fn {_p, _l, cat} -> cat == :health end)
      assert length(health) >= 1, "Health endpoint must be included in performance tests"

      assert @health_check_budget_ms < @server_render_budget_ms,
             "Health budget (#{@health_check_budget_ms}ms) must be stricter than " <>
               "server render budget (#{@server_render_budget_ms}ms)"
    end
  end
end
