defmodule PrismaticWeb.Flowbite.LandingComprehensiveTest do
  @moduledoc """
  Master comprehensive test suite for the complete Prismatic Platform landing page.

  This test validates the entire modern landing page implementation including:
  - Fresh, modern design with Flowbite components
  - All six major platform feature areas
  - Complete navigation integration
  - Performance optimization
  - Accessibility compliance
  - SEO optimization
  - Responsive design
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  @platform_features [
    %{
      name: "Storage Ecosystem",
      description: "Unified API across ETS, PostgreSQL, Meilisearch, KuzuDB, and Redis",
      links: ["/adapters", "/migrations"],
      color: "indigo"
    },
    %{
      name: "OSINT Intelligence",
      description: "27k+ European sources, email investigation, dark web monitoring",
      links: ["/osint", "/osint/email", "/osint/darkweb"],
      color: "emerald"
    },
    %{
      name: "Enterprise Suite",
      description: "Business intelligence, financial analysis, risk management",
      links: ["/enterprise/consolidation", "/enterprise/financial", "/enterprise/risk"],
      color: "purple"
    },
    %{
      name: "Legal Performance",
      description: "Case management, compliance monitoring, document analysis",
      links: ["/legal/performance", "/legal/cases", "/osint/czech-legal"],
      color: "amber"
    },
    %{
      name: "AI Agent Hub",
      description: "Advanced LLM agent management, conversation systems",
      links: ["/llm", "/hub/agents", "/flowbite-ai"],
      color: "pink"
    },
    %{
      name: "Analytics & Monitoring",
      description: "Real-time dashboards with Chart.js, system health monitoring",
      links: ["/analytics/operations", "/system/cpu", "/analytics/bi"],
      color: "blue"
    }
  ]

  describe "Complete Landing Page Implementation" do
    test "renders comprehensive modern landing page", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Validate overall structure
      assert_landing_page_structure(html)

      # Validate hero section
      assert_hero_section(html, view)

      # Validate all platform features
      assert_platform_features(html, view)

      # Validate technology stack
      assert_technology_stack(html)

      # Validate call-to-action
      assert_call_to_action(html, view)

      # Validate design compliance
      assert_design_compliance(html)

      # Validate performance characteristics
      assert_performance_optimized(view, html)

      # Validate accessibility
      assert_accessibility_compliant(html)
    end

    test "complete user journey validation", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Test hero journey
      assert has_element?(view, "a[href='/dashboard']", "Explore Dashboard")
      assert has_element?(view, "a[href='/osint']", "Start Investigation")

      # Test feature discovery journey
      Enum.each(@platform_features, fn feature ->
        assert html =~ feature.name
        assert html =~ feature.description

        Enum.each(feature.links, fn link ->
          assert has_element?(view, "a[href='#{link}']")
        end)
      end)

      # Test final CTA journey
      assert has_element?(view, "a[href='/dashboard']", "Explore Platform")
      assert has_element?(view, "a[href='/flowbite-ai']", "Try AI Assistant")
    end

    test "navigation integration validation", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Test that main navigation is included
      assert html =~ "PRISMATIC"
      assert html =~ "main-navbar" || html =~ "main_navbar" || html =~ "sticky top-0"

      # Test navigation dropdown categories exist
      navigation_categories = [
        "Dashboard",
        "LLM",
        "Storage",
        "OSINT",
        "Enterprise",
        "Legal",
        "Agents",
        "Settings"
      ]

      Enum.each(navigation_categories, fn category ->
        # Navigation labels should be present
        assert html =~ category
      end)
    end

    test "comprehensive link regression test", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Critical navigation links that MUST work
      critical_links = [
        "/dashboard",
        "/osint",
        "/osint/eu/providers",
        "/osint/graph",
        "/osint/analyze",
        "/osint/reports",
        "/osint/email",
        "/osint/darkweb",
        "/osint/czech-legal",
        "/osint/breach",
        "/osint/social",
        "/adapters",
        "/adapters/health",
        "/migrations",
        "/adapters/test",
        "/enterprise/consolidation",
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market",
        "/enterprise/dependencies",
        "/legal/performance",
        "/legal/cases",
        "/legal/compliance",
        "/legal/documents",
        "/llm",
        "/hub/agents",
        "/flowbite-ai",
        "/blackboard",
        "/ide",
        "/analytics/operations",
        "/system/cpu",
        "/analytics/latency",
        "/analytics/bi"
      ]

      # Verify all critical links are present in the landing page
      Enum.each(critical_links, fn link ->
        assert has_element?(view, "a[href='#{link}']") || html =~ "phx-value-path=\"#{link}\"",
               "Missing critical link: #{link}"
      end)
    end

    test "feature showcase completeness", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Test OSINT feature showcase completeness
      osint_features = [
        "Intelligence Hub",
        "EU OSINT Providers",
        "Graph Visualization",
        "Analysis Hub",
        "Reports Center",
        "Email Investigation",
        "Dark Web Monitoring",
        "Czech Legal OSINT",
        "Breach Detection",
        "Social Intelligence"
      ]

      Enum.each(osint_features, fn feature ->
        assert html =~ feature, "Missing OSINT feature: #{feature}"
      end)

      # Test Storage feature showcase
      storage_features = [
        "Unified API",
        "Health Monitoring",
        "Migration Management",
        "Performance Testing"
      ]

      Enum.each(storage_features, fn feature ->
        assert html =~ feature, "Missing Storage feature: #{feature}"
      end)

      # Test Enterprise feature showcase
      enterprise_features = [
        "Business Intelligence",
        "Financial Analytics",
        "Revenue Management",
        "Risk Assessment",
        "Market Analysis",
        "Dependencies"
      ]

      Enum.each(enterprise_features, fn feature ->
        assert html =~ feature, "Missing Enterprise feature: #{feature}"
      end)
    end

    test "platform statistics regression test", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Test critical platform statistics are displayed
      platform_stats = [
        "6+ Storage Backends",
        "27k+ OSINT Sources",
        "15+ AI Agents",
        "Real-time Analytics",
        "99.9%",
        "Uptime",
        "27k+",
        "OSINT Sources"
      ]

      Enum.each(platform_stats, fn stat ->
        assert html =~ stat, "Missing platform statistic: #{stat}"
      end)
    end

    test "interactive navigation regression test", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Test phx-click navigation handlers are present
      navigation_events = [
        "phx-click=\"navigate_to\"",
        "phx-value-path=\"/osint\"",
        "phx-value-path=\"/enterprise/consolidation\"",
        "phx-value-path=\"/dashboard\""
      ]

      Enum.each(navigation_events, fn event ->
        assert html =~ event, "Missing navigation event handler: #{event}"
      end)
    end

    test "component integration regression test", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Test that main navigation component is properly integrated
      navigation_elements = [
        "sticky top-0",
        "z-50",
        "bg-white dark:bg-gray-900",
        "shadow-lg"
      ]

      # At least some navigation styling should be present
      navigation_present =
        Enum.any?(navigation_elements, fn element ->
          html =~ element
        end)

      assert navigation_present, "Main navigation component not properly integrated"

      # Test landing page specific elements are still present
      landing_elements = [
        "Prismatic",
        "Next-generation intelligence platform",
        "Complete Intelligence"
      ]

      Enum.each(landing_elements, fn element ->
        assert html =~ element, "Missing landing page element: #{element}"
      end)
    end

    test "SEO and metadata optimization", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Check page metadata
      assert view.assigns.page_title ==
               "Prismatic Platform - Next-Generation Intelligence & Storage"

      # Check semantic HTML structure
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"
      assert html =~ "<section"

      # Check for business keywords
      business_keywords = [
        "enterprise",
        "intelligence",
        "storage",
        "analytics",
        "OSINT",
        "business intelligence",
        "risk management",
        "real-time",
        "scalability"
      ]

      Enum.each(business_keywords, fn keyword ->
        assert html =~ ~r/#{keyword}/i
      end)
    end

    test "mobile responsiveness validation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify responsive grid systems
      responsive_patterns = [
        "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3",
        "flex flex-col sm:flex-row",
        "text-4xl md:text",
        "px-6",
        "py-"
      ]

      Enum.each(responsive_patterns, fn pattern ->
        assert html =~ pattern
      end)
    end

    test "performance benchmarks", %{conn: conn} do
      # Measure load time
      start_time = System.monotonic_time()
      {:ok, _view, html} = live(conn, "/")
      end_time = System.monotonic_time()
      load_time = System.convert_time_unit(end_time - start_time, :native, :millisecond)

      # Performance assertions
      assert load_time < 300, "Landing page should load in under 300ms, took #{load_time}ms"
      assert byte_size(html) > 15_000, "Should have substantial content"
      assert byte_size(html) < 150_000, "Should not be bloated"

      # Verify no external dependencies
      refute html =~ "cdn."
      refute html =~ "googleapis.com"
      refute html =~ "unpkg.com"
    end
  end

  # Helper assertion functions

  defp assert_landing_page_structure(html) do
    # Must have 4 main sections: Hero, Features, Technology, CTA
    section_count = (html |> String.split("<section") |> length()) - 1
    assert section_count >= 4, "Should have at least 4 main sections"

    # Must have proper heading hierarchy
    assert html =~ "<h1", "Must have main heading"
    assert html =~ "<h2", "Must have section headings"
    assert html =~ "<h3", "Must have subsection headings"
  end

  defp assert_hero_section(html, view) do
    # Hero content
    assert html =~ "Prismatic"
    assert html =~ "Platform"
    assert html =~ "Next-generation intelligence platform"

    # Platform statistics
    assert html =~ "6+ Storage Backends"
    assert html =~ "27k+ OSINT Sources"
    assert html =~ "15+ AI Agents"
    assert html =~ "Real-time Analytics"

    # Hero CTAs
    assert has_element?(view, "a[href='/dashboard']", "Explore Dashboard")
    assert has_element?(view, "a[href='/osint']", "Start Investigation")
  end

  defp assert_platform_features(html, view) do
    Enum.each(@platform_features, fn feature ->
      # Feature name and description
      assert html =~ feature.name
      assert html =~ feature.description

      # Feature color scheme
      assert html =~ "text-#{feature.color}-"
      assert html =~ "bg-#{feature.color}-"

      # Feature navigation links
      Enum.each(feature.links, fn link ->
        assert has_element?(view, "a[href='#{link}']")
      end)
    end)
  end

  defp assert_technology_stack(html) do
    technologies = [
      {"Elixir", "Fault-tolerant"},
      {"Phoenix", "Real-time web"},
      {"PostgreSQL", "Relational data"},
      {"Meilisearch", "Full-text search"},
      {"Chart.js", "Visualizations"},
      {"Flowbite", "UI components"}
    ]

    assert html =~ "Enterprise-Grade Technology"

    Enum.each(technologies, fn {tech, description} ->
      assert html =~ tech
      assert html =~ description
    end)
  end

  defp assert_call_to_action(html, view) do
    assert html =~ "Ready to Transform Your Enterprise Operations?"
    assert html =~ "Experience the power of unified storage"

    # Final CTA buttons
    assert has_element?(view, "a[href='/dashboard']", "Launch Platform")
    assert has_element?(view, "a[href='/osint']", "Start Investigation")
    assert has_element?(view, "a[href='/enterprise/consolidation']", "Enterprise Demo")

    # Platform metrics
    assert html =~ "99.9%"
    assert html =~ "Platform Uptime"
    assert html =~ "27k+"
    assert html =~ "OSINT Sources"
    assert html =~ "Enterprise"
    assert html =~ "Security Grade"
  end

  defp assert_design_compliance(html) do
    # Flowbite color system
    flowbite_colors = ["indigo", "emerald", "purple", "amber", "pink", "blue"]

    Enum.each(flowbite_colors, fn color ->
      assert html =~ "text-#{color}-"
      assert html =~ "bg-#{color}-"
    end)

    # Flowbite components
    flowbite_classes = [
      "rounded-xl",
      "shadow-lg",
      "hover:shadow-xl",
      "transition-all duration-200",
      "border border-gray-200",
      "bg-white dark:bg-gray-800"
    ]

    Enum.each(flowbite_classes, fn class ->
      assert html =~ class
    end)

    # Typography system
    typography_classes = [
      "font-bold",
      "font-semibold",
      "font-medium",
      "text-4xl md:text-6xl lg:text-7xl",
      "text-3xl md:text-4xl",
      "text-xl"
    ]

    Enum.each(typography_classes, fn class ->
      assert html =~ class
    end)
  end

  defp assert_performance_optimized(view, html) do
    # Check for efficient data structures
    stats = view.assigns.platform_stats
    assert is_map(stats)
    assert map_size(stats) == 4

    # Verify pre-computed stats (no database queries)
    assert stats.storage_adapters == "6+"
    assert stats.osint_sources == "27k+"
    assert stats.ai_agents == "15+"
    assert stats.enterprise_modules == "12+"

    # Check for optimized CSS (utility classes)
    assert html =~ "bg-indigo-600"
    assert html =~ "text-gray-900"
    refute html =~ "style=\"", "Should not have inline styles"
  end

  defp assert_accessibility_compliant(html) do
    # Heading hierarchy
    h1_count = (html |> String.split("<h1") |> length()) - 1
    assert h1_count == 1, "Should have exactly one h1"

    # Semantic structure
    assert html =~ "<section"
    assert html =~ "<h2"
    assert html =~ "<h3"
    assert html =~ "<p"

    # No accessibility anti-patterns
    refute html =~ "onclick="
    refute html =~ "javascript:"

    # Proper button/link structure (handled by Phoenix LiveView)
    assert html =~ "<a"

    # Color contrast compliance (using standard Tailwind/Flowbite colors)
    assert html =~ "text-gray-900 dark:text-white"
    assert html =~ "text-gray-600 dark:text-gray-300"
  end
end
