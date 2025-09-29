defmodule PrismaticWeb.Flowbite.LandingIntegrationTest do
  @moduledoc """
  Integration tests for the Prismatic Platform landing page.

  Tests navigation flow, feature discovery, and user journey through
  the platform starting from the landing page.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "User Journey from Landing Page" do
    test "user can navigate from landing to dashboard", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Click on the main "Launch Dashboard" button
      assert view
             |> element("a[href='/dashboard']", "Launch Dashboard")
             |> render_click()
    end

    test "user can navigate to OSINT features", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test OSINT Intelligence button
      assert has_element?(view, "a[href='/osint']", "OSINT Intelligence")

      # Test individual OSINT feature links
      assert has_element?(view, "a[href='/osint']", "Intelligence Hub")
      assert has_element?(view, "a[href='/osint/email']", "Email Investigation")
      assert has_element?(view, "a[href='/osint/darkweb']", "Dark Web Intelligence")
    end

    test "user can navigate to enterprise features", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test Enterprise Suite navigation
      assert has_element?(view, "a[href='/enterprise/consolidation']", "Enterprise Suite")
      assert has_element?(view, "a[href='/enterprise/consolidation']", "Consolidation Dashboard")
      assert has_element?(view, "a[href='/enterprise/financial']", "Financial Analytics")
      assert has_element?(view, "a[href='/enterprise/risk']", "Risk Management")
    end

    test "user can access storage management features", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test Storage Ecosystem links
      assert has_element?(view, "a[href='/adapters']", "Explore Adapters")
      assert has_element?(view, "a[href='/migrations']", "Migration Console")
    end

    test "user can access AI and LLM features", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test AI Agent Hub links
      assert has_element?(view, "a[href='/llm']", "LLM Hub")
      assert has_element?(view, "a[href='/agents']", "Agent Registry")
      assert has_element?(view, "a[href='/flowbite-ai']", "AI Copilot")
    end

    test "user can access analytics and monitoring", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test Analytics & Monitoring links
      assert has_element?(view, "a[href='/analytics/operations']", "Operations Analytics")
      assert has_element?(view, "a[href='/system/cpu']", "System Health")
      assert has_element?(view, "a[href='/analytics/bi']", "Business Intelligence")
    end

    test "user can access legal performance features", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test Legal Performance links
      assert has_element?(view, "a[href='/legal/performance']", "Performance Analytics")
      assert has_element?(view, "a[href='/legal/cases']", "Case Management")
      assert has_element?(view, "a[href='/osint/czech-legal']", "Czech Legal OSINT")
    end
  end

  describe "Feature Discovery" do
    test "landing page effectively showcases all major platform areas", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify all major platform areas are represented
      platform_areas = [
        "Storage Ecosystem",
        "OSINT Intelligence",
        "Enterprise Suite",
        "Legal Performance",
        "AI Agent Hub",
        "Analytics & Monitoring"
      ]

      Enum.each(platform_areas, fn area ->
        assert html =~ area
      end)
    end

    test "each feature card provides clear value proposition", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check that each feature has descriptive content
      feature_descriptions = [
        "Unified API across ETS, PostgreSQL, Meilisearch, KuzuDB",
        "27k+ European sources, email investigation, dark web monitoring",
        "Business intelligence, financial analysis, risk management",
        "Case management, compliance monitoring, document analysis",
        "Advanced LLM agent management, conversation systems",
        "Real-time dashboards with Chart.js, system health monitoring"
      ]

      Enum.each(feature_descriptions, fn description ->
        assert html =~ description
      end)
    end

    test "technology stack is clearly presented", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      technologies = [
        {"Elixir", "Fault-tolerant"},
        {"Phoenix", "Real-time web"},
        {"PostgreSQL", "Relational data"},
        {"Meilisearch", "Full-text search"},
        {"Chart.js", "Visualizations"},
        {"Flowbite", "UI components"}
      ]

      Enum.each(technologies, fn {tech, description} ->
        assert html =~ tech
        assert html =~ description
      end)
    end
  end

  describe "Call-to-Action Effectiveness" do
    test "primary CTAs are prominently displayed", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Hero section CTAs
      assert html =~ "Launch Dashboard"
      assert html =~ "OSINT Intelligence"
      assert html =~ "Enterprise Suite"

      # Bottom section CTAs
      assert html =~ "Launch Platform"
      assert html =~ "Start Investigation"
      assert html =~ "Enterprise Demo"

      # Verify buttons are properly styled as primary actions
      assert has_element?(view, "a.bg-indigo-600[href='/dashboard']")
      assert has_element?(view, "a.bg-white[href='/osint']")
    end

    test "secondary actions provide additional entry points", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Count feature-specific action links
      feature_action_links = [
        "Explore Adapters",
        "Migration Console",
        "Intelligence Hub",
        "Email Investigation",
        "Dark Web Intelligence",
        "Consolidation Dashboard",
        "Financial Analytics",
        "Risk Management",
        "Performance Analytics",
        "Case Management",
        "Czech Legal OSINT",
        "LLM Hub",
        "Agent Registry",
        "AI Copilot",
        "Operations Analytics",
        "System Health",
        "Business Intelligence"
      ]

      # Verify each action link is present
      Enum.each(feature_action_links, fn link_text ->
        assert html =~ link_text
      end)
    end
  end

  describe "Mobile Experience" do
    test "navigation remains functional on mobile viewports", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check mobile-responsive classes
      assert html =~ "flex flex-col sm:flex-row"
      assert html =~ "grid grid-cols-2 md:grid-cols-4"
      assert html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
    end

    test "content hierarchy adapts to smaller screens", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check responsive typography
      assert html =~ "text-4xl md:text-6xl lg:text-7xl"
      assert html =~ "text-xl md:text-2xl"
      assert html =~ "text-3xl md:text-4xl"

      # Check responsive spacing
      assert html =~ "py-20 lg:py-28"
      assert html =~ "px-6 lg:px-8"
    end
  end

  describe "Cross-Platform Compatibility" do
    test "landing page works with different browsers", %{conn: conn} do
      # Test basic functionality that should work across browsers
      {:ok, view, _html} = live(conn, "/")

      # Verify no browser-specific code is required
      assert has_element?(view, "section")
      assert has_element?(view, "h1")
      assert has_element?(view, "a")
    end

    test "graceful degradation without JavaScript", %{conn: conn} do
      # Test that basic content is accessible even without LiveView
      conn = get(conn, "/")
      assert html_response(conn, 200) =~ "Prismatic"
    end
  end

  describe "Performance Integration" do
    test "page loads efficiently with minimal resource consumption", %{conn: conn} do
      start_time = System.monotonic_time()
      {:ok, _view, html} = live(conn, "/")
      end_time = System.monotonic_time()

      # Verify fast loading
      load_time = System.convert_time_unit(end_time - start_time, :native, :millisecond)
      # Should load very quickly
      assert load_time < 500

      # Verify content is complete
      # Substantial content loaded
      assert String.length(html) > 10_000
    end

    test "no unnecessary data fetching on initial load", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Verify only essential data is loaded
      assert view.assigns.platform_stats
      assert view.assigns.page_title
      assert view.assigns.page_description

      # Should not load heavy data like full user profiles, complex analytics, etc.
      refute Map.has_key?(view.assigns, :analytics_data)
      refute Map.has_key?(view.assigns, :user_preferences)
    end
  end

  describe "Search Engine Optimization" do
    test "landing page contains proper semantic structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify semantic HTML structure
      assert html =~ "<section"
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"
      assert html =~ "<p"

      # Verify structured content for search engines
      assert html =~ "Enterprise Intelligence Platform"
      assert html =~ "unified storage platform"
      assert html =~ "OSINT capabilities"
      assert html =~ "real-time analytics"
    end

    test "key business terms are prominently featured", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      business_terms = [
        "enterprise",
        "intelligence",
        "storage",
        "analytics",
        "OSINT",
        "business intelligence",
        "risk management",
        "compliance",
        "real-time",
        "scalability",
        "security"
      ]

      Enum.each(business_terms, fn term ->
        assert html =~ ~r/#{term}/i
      end)
    end
  end
end
