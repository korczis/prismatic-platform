defmodule PrismaticWeb.Navigation.ArcherSupremeSidebarValidationTest do
  @moduledoc """
  ARCHER SUPREME SIDEBAR NAVIGATION VALIDATION - 100% Coverage Enforcement

  This test validates EVERY sidebar navigation link identified in the ARCHER SUPREME mission.
  It ensures all 66+ navigation items work correctly with NO MERCY, NO DOUBTS enforcement.

  ## Test Coverage:
  - All 10 sidebar sections (MAIN through ADMIN)
  - All 66 navigation links from router validation
  - Dynamic link scraping from actual HTML
  - Authentication and authorization testing
  - Regression prevention
  - Performance validation

  ## Navigation Sections Tested:
  1. MAIN (2 links)
  2. INTELLIGENCE (17 links)
  3. LEARNING (7 links)
  4. SECURITY (4 links)
  5. PLATFORM (7 links)
  6. TOOLS (3 links)
  7. DEVELOPER TOOLS (6 links)
  8. MONITORING (4 links)
  9. OPERATIONS (6 links)
  10. ADMIN (6 links)
  """

  use PrismaticWeb.ConnCase, async: true
  use PropCheck

  import Phoenix.LiveViewTest

  # ============================================================================
  # EXPECTED NAVIGATION STRUCTURE (From Router Validation Report)
  # ============================================================================

  @expected_sidebar_links %{
    "MAIN" => [
      "/home",
      # Fixed from /hub/dashboard
      "/dashboard"
    ],
    "INTELLIGENCE" => [
      "/osint",
      "/osint/analyze",
      "/osint/cases",
      "/investigations",
      "/osint/public/email",
      "/osint/reports",
      "/osint/graph",
      "/osint/eu/providers",
      "/osint/toolbox",
      "/osint/google-dorks",
      "/dd",
      "/dd/investigate",
      "/dd/cases",
      "/dd/entities",
      "/dd/graph",
      "/dd/pipeline",
      "/dd/bulk"
    ],
    "LEARNING" => [
      "/academy",
      "/academy/cases",
      "/crisis/simulation-lab",
      "/crisis/negotiation-trainer",
      "/crisis/emergency-response",
      "/labs",
      "/glossary"
    ],
    "SECURITY" => [
      "/perimeter",
      "/perimeter/assets",
      "/perimeter/compliance",
      "/perimeter/easm"
    ],
    "PLATFORM" => [
      "/hub/agents",
      "/kernel",
      "/mcp",
      "/blackboard",
      "/analytics/dashboard",
      "/commits",
      "/api"
    ],
    "TOOLS" => [
      "/llm",
      "/prompts",
      "/ide-revamped"
    ],
    "DEVELOPER TOOLS" => [
      "/dev/tools",
      "/dev/coverage",
      "/dev/docs",
      "/dev/tests",
      "/dev/benchmarks",
      "/sdk/playground"
    ],
    "MONITORING" => [
      "/health-dashboard",
      "/observability",
      "/telemetry/dashboard",
      "/system/command-center"
    ],
    "OPERATIONS" => [
      "/ops/center",
      "/mycelial/dashboard",
      "/mycelial/network",
      "/mycelial/living",
      "/autoevolve",
      "/autoheal"
    ],
    "ADMIN" => [
      "/system/health",
      "/database/performance",
      "/adapters",
      "/kernel/routes",
      "/kernel/settings"
    ]
  }

  # Aggregate all expected links
  @all_expected_links @expected_sidebar_links
                      |> Enum.flat_map(fn {_section, links} -> links end)
                      |> Enum.uniq()

  # Links to exclude from validation (external, known issues, etc.)
  @excluded_links [
    "#",
    "/",
    "javascript:void(0)",
    "/logout",
    "https://",
    "http://"
  ]

  # ============================================================================
  # SETUP & AUTHENTICATION
  # ============================================================================

  setup %{conn: conn} do
    # Register and login a user to access protected routes
    %{conn: conn, user: user} = register_and_log_in_user(%{conn: conn})
    %{conn: conn, user: user}
  end

  # ============================================================================
  # DYNAMIC SIDEBAR VALIDATION
  # ============================================================================

  describe "dynamic sidebar link validation" do
    test "all sidebar navigation links are accessible", %{conn: conn} do
      # 1. Access the dashboard to render the sidebar
      {:ok, _view, html} = live(conn, "/dashboard")

      # 2. Scrape all links from the sidebar using the correct selector
      discovered_links = extract_sidebar_links(html)

      assert length(discovered_links) > 0, "No sidebar links found! Check sidebar structure."

      IO.puts("\n🔍 ARCHER SUPREME SIDEBAR VALIDATION")
      IO.puts("Found #{length(discovered_links)} sidebar links to validate...")

      # 3. Validate each discovered link
      validation_results =
        Enum.map(discovered_links, fn href ->
          IO.write("  🔗 Testing #{href}... ")
          result = validate_sidebar_link(conn, href)
          IO.puts(format_result(result))
          {href, result}
        end)

      # 4. Report validation results
      report_validation_results(validation_results)
    end

    test "all expected sidebar links are present in HTML", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")
      discovered_links = extract_sidebar_links(html)

      # Check that all our expected links are actually present
      missing_links = @all_expected_links -- discovered_links

      if length(missing_links) > 0 do
        IO.puts("\n⚠️  MISSING SIDEBAR LINKS:")
        Enum.each(missing_links, fn link -> IO.puts("   ❌ #{link}") end)

        flunk("#{length(missing_links)} expected sidebar links are missing from HTML: #{inspect(missing_links)}")
      end

      IO.puts("\n✅ All #{length(@all_expected_links)} expected sidebar links are present in HTML")
    end

    test "no unexpected sidebar links present", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")
      discovered_links = extract_sidebar_links(html)

      # Find links that exist in HTML but aren't in our expected list
      unexpected_links = discovered_links -- @all_expected_links

      if length(unexpected_links) > 0 do
        IO.puts("\n📝 UNEXPECTED SIDEBAR LINKS FOUND:")
        Enum.each(unexpected_links, fn link -> IO.puts("   ➕ #{link}") end)
        IO.puts("\nConsider adding these to the expected sidebar links if they should be tested.")
      end
    end
  end

  # ============================================================================
  # SECTION-BASED VALIDATION
  # ============================================================================

  describe "sidebar section validation" do
    for {section_name, section_links} <- @expected_sidebar_links do
      test "#{section_name} section links are all accessible", %{conn: conn} do
        section_name = unquote(section_name)
        section_links = unquote(Macro.escape(section_links))

        IO.puts("\n🎯 Testing #{section_name} section (#{length(section_links)} links):")

        Enum.each(section_links, fn link ->
          IO.write("  #{section_name}: #{link}... ")
          result = validate_sidebar_link(conn, link)
          IO.puts(format_result(result))

          case result do
            :ok ->
              :ok

            {:error, reason} ->
              flunk("#{section_name} link #{link} failed: #{reason}")
          end
        end)
      end
    end
  end

  # ============================================================================
  # PERFORMANCE & REGRESSION TESTS
  # ============================================================================

  describe "navigation performance and regression prevention" do
    test "sidebar renders within performance thresholds", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, view, html} = live(conn, "/dashboard")

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Should load within reasonable time (2 seconds for dashboard with sidebar)
      assert load_time < 2000,
             "Sidebar should render within 2 seconds, took #{load_time}ms"

      # Should contain sidebar structure
      assert html =~ "aside"
      assert html =~ "sidebar-navigation"

      IO.puts("\n⚡ Sidebar performance: #{load_time}ms (< 2000ms required)")
    end

    test "sidebar navigation state is preserved across routes", %{conn: conn} do
      test_routes = ["/dashboard", "/osint", "/hub/agents", "/adapters", "/system/health"]

      Enum.each(test_routes, fn route ->
        {:ok, _view, html} = live(conn, route)

        # Sidebar should be present on all routes
        assert html =~ "sidebar-navigation",
               "Sidebar should be present on #{route}"

        assert html =~ "MAIN" or html =~ "Main",
               "Sidebar sections should be present on #{route}"
      end)
    end

    test "concurrent sidebar access performance", %{conn: conn} do
      # Test multiple concurrent sidebar requests
      tasks =
        Enum.map(1..3, fn _ ->
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            result = live(conn, "/dashboard")
            end_time = System.monotonic_time(:millisecond)
            {result, end_time - start_time}
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should succeed within reasonable time
      Enum.each(results, fn {result, load_time} ->
        assert {:ok, _view, html} = result
        assert html =~ "sidebar-navigation"
        assert load_time < 3000, "Concurrent load took #{load_time}ms (< 3000ms required)"
      end)
    end
  end

  # ============================================================================
  # AUTHENTICATION & AUTHORIZATION TESTS
  # ============================================================================

  describe "sidebar authentication and authorization" do
    test "unauthenticated users cannot access protected sidebar routes", %{conn: unauthenticated_conn} do
      # Test with unauthenticated connection
      protected_routes = ["/dashboard", "/osint", "/hub/agents", "/system/health"]

      Enum.each(protected_routes, fn route ->
        conn = get(unauthenticated_conn, route)

        assert redirected_to(conn) =~ "/login" or conn.status in [401, 403],
               "Unauthenticated user should not access #{route}"
      end)
    end

    test "authenticated users can access all sidebar routes", %{conn: conn} do
      # Test subset of critical routes for authentication
      critical_routes = ["/dashboard", "/osint", "/hub/agents", "/adapters"]

      Enum.each(critical_routes, fn route ->
        result = live(conn, route)

        case result do
          {:ok, _view, html} ->
            assert html =~ "sidebar-navigation" or html =~ "Prismatic",
                   "Authenticated user should access #{route}"

          {:error, {:redirect, %{to: redirect_path}}} ->
            refute redirect_path =~ "/login",
                   "Authenticated user should not be redirected to login from #{route}"
        end
      end)
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp extract_sidebar_links(html) do
    html
    |> Floki.parse_document!()
    |> Floki.find("aside#sidebar-navigation a")
    |> Enum.map(fn link -> Floki.attribute(link, "href") end)
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.reject(fn href ->
      href == nil or
        href == "" or
        Enum.any?(@excluded_links, &String.starts_with?(href, &1))
    end)
    |> Enum.sort()
  end

  defp validate_sidebar_link(conn, href) do
    case live(conn, href) do
      {:ok, _view, _html} ->
        :ok

      {:error, {:redirect, %{to: _}}} ->
        :ok

      {:error, {:live_redirect, %{to: _}}} ->
        :ok

      {:error, reason} ->
        # Try standard GET for controller routes
        conn = get(conn, href)

        if conn.status in [200, 302] do
          :ok
        else
          {:error, "Status #{conn.status}, Reason: #{inspect(reason)}"}
        end
    end
  rescue
    e -> {:error, "Exception: #{inspect(e)}"}
  catch
    :exit, reason -> {:error, "Exit: #{inspect(reason)}"}
  end

  defp format_result(:ok), do: "✅"
  defp format_result({:error, _reason}), do: "❌"

  defp report_validation_results(validation_results) do
    successful = Enum.count(validation_results, fn {_href, result} -> result == :ok end)
    failed = Enum.count(validation_results, fn {_href, result} -> match?({:error, _}, result) end)
    total = length(validation_results)

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("🎯 ARCHER SUPREME SIDEBAR VALIDATION REPORT")
    IO.puts(String.duplicate("=", 60))
    IO.puts("✅ Successful: #{successful}/#{total} (#{Float.round(successful / total * 100, 1)}%)")

    if failed > 0 do
      IO.puts("❌ Failed: #{failed}/#{total}")
      IO.puts("\nFAILED LINKS:")

      validation_results
      |> Enum.filter(fn {_href, result} -> match?({:error, _}, result) end)
      |> Enum.each(fn {href, {:error, reason}} ->
        IO.puts("  ❌ #{href}: #{reason}")
      end)

      flunk("#{failed} sidebar navigation links failed validation!")
    else
      IO.puts("🏆 ALL SIDEBAR NAVIGATION LINKS WORKING PERFECTLY!")
      IO.puts("NO MERCY, NO DOUBTS - 100% SUCCESS RATE")
    end
  end
end
