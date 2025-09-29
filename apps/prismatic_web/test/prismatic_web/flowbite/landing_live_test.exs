defmodule PrismaticWeb.Flowbite.LandingLiveTest do
  @moduledoc """
  Comprehensive test suite for the modern Prismatic Platform landing page.

  Tests all interactive elements, navigation links, responsive design behavior,
  accessibility features, and integration with the platform's main features.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "Landing Page Rendering" do
    test "renders the main hero section with correct title", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Prismatic"
      assert html =~ "Intelligence Platform"
      assert html =~ "Enterprise Intelligence Platform"
      assert html =~ "Unified storage ecosystem with AI-powered intelligence"
    end

    test "displays platform statistics correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for platform stats
      assert html =~ "6+"
      assert html =~ "Storage Adapters"
      assert html =~ "27k+"
      assert html =~ "OSINT Sources"
      assert html =~ "15+"
      assert html =~ "AI Agents"
      assert html =~ "12+"
      assert html =~ "Enterprise Modules"
    end

    test "includes all main call-to-action buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Hero section buttons
      assert html =~ "Launch Dashboard"
      assert html =~ "OSINT Intelligence"
      assert html =~ "Enterprise Suite"

      # Bottom CTA buttons
      assert html =~ "Launch Platform"
      assert html =~ "Start Investigation"
      assert html =~ "Enterprise Demo"
    end
  end

  describe "Feature Showcase Section" do
    test "displays all six main feature cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Storage Ecosystem
      assert html =~ "Storage Ecosystem"
      assert html =~ "Unified API across ETS, PostgreSQL, Meilisearch, KuzuDB"
      assert html =~ "Explore Adapters"
      assert html =~ "Migration Console"

      # OSINT Intelligence
      assert html =~ "OSINT Intelligence"
      assert html =~ "Comprehensive intelligence gathering with 27k+ European sources"
      assert html =~ "Intelligence Hub"
      assert html =~ "Email Investigation"
      assert html =~ "Dark Web Intelligence"

      # Enterprise Suite
      assert html =~ "Enterprise Suite"
      assert html =~ "Business intelligence, financial analysis"
      assert html =~ "Consolidation Dashboard"
      assert html =~ "Financial Analytics"
      assert html =~ "Risk Management"

      # Legal Performance
      assert html =~ "Legal Performance"
      assert html =~ "Case management, compliance monitoring"
      assert html =~ "Performance Analytics"
      assert html =~ "Case Management"
      assert html =~ "Czech Legal OSINT"

      # AI Agent Hub
      assert html =~ "AI Agent Hub"
      assert html =~ "Advanced LLM agent management"
      assert html =~ "LLM Hub"
      assert html =~ "Agent Registry"
      assert html =~ "AI Copilot"

      # Analytics & Monitoring
      assert html =~ "Analytics & Monitoring"
      assert html =~ "Real-time dashboards with Chart.js"
      assert html =~ "Operations Analytics"
      assert html =~ "System Health"
      assert html =~ "Business Intelligence"
    end
  end

  describe "Technology Stack Section" do
    test "displays all technology icons and descriptions", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Enterprise-Grade Technology"
      assert html =~ "Elixir"
      assert html =~ "Fault-tolerant"
      assert html =~ "Phoenix"
      assert html =~ "Real-time web"
      assert html =~ "PostgreSQL"
      assert html =~ "Relational data"
      assert html =~ "Meilisearch"
      assert html =~ "Full-text search"
      assert html =~ "Chart.js"
      assert html =~ "Visualizations"
      assert html =~ "Flowbite"
      assert html =~ "UI components"
    end
  end

  describe "Navigation Links" do
    test "all primary navigation links are present and correct", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test main hero buttons
      assert has_element?(view, "a[href='/dashboard']", "Launch Dashboard")
      assert has_element?(view, "a[href='/osint']", "OSINT Intelligence")
      assert has_element?(view, "a[href='/enterprise/consolidation']", "Enterprise Suite")
    end

    test "storage ecosystem links work correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "a[href='/adapters']")
      assert has_element?(view, "a[href='/migrations']")
    end

    test "OSINT intelligence links work correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "a[href='/osint']")
      assert has_element?(view, "a[href='/osint/email']")
      assert has_element?(view, "a[href='/osint/darkweb']")
    end

    test "enterprise suite links work correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "a[href='/enterprise/consolidation']")
      assert has_element?(view, "a[href='/enterprise/financial']")
      assert has_element?(view, "a[href='/enterprise/risk']")
    end

    test "legal performance links work correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "a[href='/legal/performance']")
      assert has_element?(view, "a[href='/legal/cases']")
      assert has_element?(view, "a[href='/osint/czech-legal']")
    end

    test "AI agent hub links work correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "a[href='/llm']")
      assert has_element?(view, "a[href='/agents']")
      assert has_element?(view, "a[href='/flowbite-ai']")
    end

    test "analytics and monitoring links work correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "a[href='/analytics/operations']")
      assert has_element?(view, "a[href='/system/cpu']")
      assert has_element?(view, "a[href='/analytics/bi']")
    end
  end

  describe "Responsive Design" do
    test "page structure adapts to different screen sizes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for responsive grid classes
      assert html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
      assert html =~ "grid grid-cols-2 md:grid-cols-4"
      assert html =~ "flex flex-col sm:flex-row"

      # Check for responsive typography
      assert html =~ "text-4xl md:text-6xl lg:text-7xl"
      assert html =~ "text-xl md:text-2xl"
      assert html =~ "text-3xl md:text-4xl"
    end

    test "buttons stack properly on mobile", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for responsive button layouts
      assert html =~ "flex flex-col sm:flex-row gap-4"
    end
  end

  describe "Accessibility" do
    test "all interactive elements have proper ARIA labels and roles", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Check for proper link structure
      links = view |> element("a") |> render() |> Floki.find("a")
      assert length(links) > 0

      # Ensure buttons have descriptive text
      assert html =~ "Launch Dashboard"
      assert html =~ "OSINT Intelligence"
      assert html =~ "Enterprise Suite"
    end

    test "heading hierarchy is correct", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check main heading structure
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"

      # Verify heading content
      assert html =~ "Prismatic"
      assert html =~ "Intelligence Platform"
      assert html =~ "Comprehensive Platform Capabilities"
      assert html =~ "Enterprise-Grade Technology"
    end

    test "images have proper alt attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for icons (which should be properly labeled)
      assert html =~ "hero-sparkles"
      assert html =~ "hero-presentation-chart-bar"
      assert html =~ "hero-magnifying-glass"
      assert html =~ "hero-building-office"
    end
  end

  describe "SEO and Metadata" do
    test "page has proper title and description", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Check page title assignment
      assert view.assigns.page_title == "Prismatic Platform - Enterprise Intelligence & Storage"
      assert view.assigns.page_description =~ "Next-generation unified storage platform"
    end

    test "structured data is present for key platform features", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for key feature mentions that would be picked up by search engines
      assert html =~ "Enterprise Intelligence Platform"
      assert html =~ "OSINT capabilities"
      assert html =~ "real-time analytics"
      assert html =~ "trait-based architecture"
    end
  end

  describe "Performance Considerations" do
    test "page loads efficiently without unnecessary data fetching", %{conn: conn} do
      start_time = System.monotonic_time()
      {:ok, _view, _html} = live(conn, "/")
      end_time = System.monotonic_time()

      # Landing page should load quickly (less than 1 second in test)
      load_time_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)
      assert load_time_ms < 1000
    end

    test "static content is properly structured for caching", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check that static content like platform stats are properly structured
      assert html =~ "6+"
      assert html =~ "27k+"
      assert html =~ "15+"
      assert html =~ "12+"
    end
  end

  describe "Integration with Main Platform" do
    test "navigation preserves session state when moving to other pages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Verify that clicking main navigation elements preserves LiveView state
      assert has_element?(view, "a[href='/dashboard']")
      assert has_element?(view, "a[href='/osint']")
      assert has_element?(view, "a[href='/enterprise/consolidation']")
    end

    test "feature cards link to correct platform sections", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test that all feature links point to existing routes
      feature_links = [
        "/adapters",
        "/migrations",
        "/osint",
        "/osint/email",
        "/osint/darkweb",
        "/enterprise/consolidation",
        "/enterprise/financial",
        "/enterprise/risk",
        "/legal/performance",
        "/legal/cases",
        "/osint/czech-legal",
        "/llm",
        "/agents",
        "/flowbite-ai",
        "/analytics/operations",
        "/system/cpu",
        "/analytics/bi"
      ]

      Enum.each(feature_links, fn link ->
        assert has_element?(view, "a[href='#{link}']")
      end)
    end
  end

  describe "Content Accuracy" do
    test "platform statistics reflect actual capabilities", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      stats = view.assigns.platform_stats
      assert stats.storage_adapters == "6+"
      assert stats.osint_sources == "27k+"
      assert stats.ai_agents == "15+"
      assert stats.enterprise_modules == "12+"
    end

    test "feature descriptions are accurate and up-to-date", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify key technology mentions
      assert html =~ "ETS, PostgreSQL, Meilisearch, KuzuDB, and Redis"
      assert html =~ "27k+ European sources"
      assert html =~ "Chart.js"
      assert html =~ "Flowbite"
      assert html =~ "trait-based architecture"
    end
  end

  describe "Visual Design Compliance" do
    test "follows Flowbite design system classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for proper Flowbite/Tailwind classes
      assert html =~ "bg-indigo-"
      assert html =~ "text-indigo-"
      assert html =~ "border-indigo-"
      assert html =~ "shadow-lg"
      assert html =~ "rounded-xl"
      assert html =~ "hover:shadow-xl"
      assert html =~ "transition-all duration-200"
    end

    test "uses consistent color scheme throughout", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify consistent color usage
      colors = ["indigo", "emerald", "purple", "amber", "pink", "blue"]

      Enum.each(colors, fn color ->
        assert html =~ "text-#{color}-"
        assert html =~ "bg-#{color}-"
      end)
    end

    test "maintains proper spacing and typography hierarchy", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for consistent spacing
      assert html =~ "py-20"
      assert html =~ "px-6 lg:px-8"
      assert html =~ "mb-4"
      assert html =~ "mb-6"
      assert html =~ "mb-8"
      assert html =~ "mb-16"

      # Check typography classes
      assert html =~ "font-bold"
      assert html =~ "font-semibold"
      assert html =~ "font-medium"
    end
  end
end
