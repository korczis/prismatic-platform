defmodule PrismaticWeb.EnterpriseMarketLiveTest do
  @moduledoc """
  Comprehensive tests for Enterprise Market Intelligence Dashboard
  Testing all clickable navigation, SEO-friendly routes, and detail views
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "Enterprise Market Live - Main Dashboard" do
    test "displays market intelligence dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market")

      assert html =~ "Enterprise Market Intelligence"
      assert html =~ "Total Market Size"
      assert html =~ "Market Share"
      assert html =~ "Addressable Market"
      assert html =~ "Growth Rate"
    end

    test "shows market overview by default", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market")

      assert html =~ "Market Size by Region"
      assert html =~ "Market Growth Trends"
      assert html =~ "Market Opportunity Assessment"
    end

    test "displays all main navigation tabs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market")

      assert html =~ "Market Overview"
      assert html =~ "Market Segments"
      assert html =~ "Competitive Analysis"
      assert html =~ "Market Trends"
      assert html =~ "Strategic Positioning"
    end

    test "switches between tabs correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/market")

      # Switch to segments tab
      html =
        view |> element("[phx-click='switch_tab'][phx-value-tab='segments']") |> render_click()

      assert html =~ "Market Segmentation Analysis"
      assert html =~ "Enterprise"
      assert html =~ "Mid-Market"
      assert html =~ "SMB"
      assert html =~ "Emerging"

      # Switch to competitive tab
      html =
        view |> element("[phx-click='switch_tab'][phx-value-tab='competitive']") |> render_click()

      assert html =~ "Competitive Landscape"
      assert html =~ "Market Leader A"
      assert html =~ "Competitor B"
      assert html =~ "Emerging Player C"

      # Switch to trends tab
      html = view |> element("[phx-click='switch_tab'][phx-value-tab='trends']") |> render_click()
      assert html =~ "Market Trends Analysis"
      assert html =~ "AI Integration"
      assert html =~ "Cloud Migration"
      assert html =~ "Sustainability Focus"
      assert html =~ "Remote Work Solutions"

      # Switch to positioning tab
      html =
        view |> element("[phx-click='switch_tab'][phx-value-tab='positioning']") |> render_click()

      assert html =~ "SWOT Analysis"
      assert html =~ "Strategic Recommendations"
      assert html =~ "Market Position Evolution"
    end

    test "refreshes market data when requested", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/market")

      html = view |> element("[phx-click='refresh_market_data']") |> render_click()
      assert html =~ "Enterprise Market Intelligence"
    end
  end

  describe "Enterprise Market Live - Segment Detail Routes" do
    test "navigates to enterprise segment detail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/enterprise")

      assert html =~ "Enterprise Segment"
      assert html =~ "Large organizations with 1000+ employees"
      assert html =~ "Back to Market Overview"
      assert html =~ "Market Size"
      assert html =~ "Growth Rate"
      assert html =~ "Market Share"
      assert html =~ "Investment Level"
    end

    test "shows enterprise segment key players", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/enterprise")

      assert html =~ "Key Players"
      assert html =~ "Salesforce"
      assert html =~ "Microsoft"
      assert html =~ "Oracle"
      assert html =~ "SAP"
      assert html =~ "IBM"
    end

    test "displays enterprise segment opportunities and challenges", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/enterprise")

      # Opportunities
      assert html =~ "Growth Opportunities"
      assert html =~ "Digital transformation"
      assert html =~ "Cloud migration"
      assert html =~ "AI integration"
      assert html =~ "Security modernization"

      # Challenges
      assert html =~ "Market Challenges"
      assert html =~ "Legacy system integration"
      assert html =~ "Regulatory compliance"
      assert html =~ "Change management"
      assert html =~ "Budget constraints"
    end

    test "shows market forecast for enterprise segment", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/enterprise")

      assert html =~ "Market Forecast"
      assert html =~ "Projected Growth Rate"
      assert html =~ "Market Size 2025"
      assert html =~ "Investment Priority"
      assert html =~ "Key Trends"
    end

    test "navigates to mid-market segment detail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/mid-market")

      assert html =~ "Mid Market Segment"
      assert html =~ "Medium-sized organizations with 100-999 employees"
    end

    test "navigates to SMB segment detail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/smb")

      assert html =~ "Smb Segment"
      assert html =~ "Small and medium businesses with <100 employees"
    end

    test "navigates to emerging segment detail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/emerging")

      assert html =~ "Emerging Segment"
      assert html =~ "Fast-growing startups and digital-native companies"
    end

    test "handles invalid segment routes gracefully", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/invalid-segment")

      assert html =~ "Invalid Segment Segment"
      assert html =~ "Specialized market segment with unique requirements"
    end
  end

  describe "Enterprise Market Live - Competitor Detail Routes" do
    test "navigates to market leader A detail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/market-leader-a")

      assert html =~ "Market Leader A"
      assert html =~ "HIGH THREAT"
      assert html =~ "Market Share"
      assert html =~ "Revenue"
      assert html =~ "Growth Rate"
      assert html =~ "Innovation Index"
    end

    test "shows competitor strengths and weaknesses", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/market-leader-a")

      assert html =~ "Strengths & Weaknesses"
      assert html =~ "Market dominance"
      assert html =~ "Extensive ecosystem"
      assert html =~ "Strong financials"
      assert html =~ "Global presence"
    end

    test "displays financial metrics for competitors", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/market-leader-a")

      assert html =~ "Financial Metrics"
      assert html =~ "Revenue Growth"
      assert html =~ "Profit Margin"
      assert html =~ "R&D Spending"
      assert html =~ "Cash Reserves"
    end

    test "shows strategic initiatives", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/market-leader-a")

      assert html =~ "Strategic Initiatives"
      assert html =~ "Acquisition strategy"
      assert html =~ "Cloud transformation"
      assert html =~ "AI integration"
      assert html =~ "Market consolidation"
    end

    test "displays market position analysis", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/market-leader-a")

      assert html =~ "Market Position"
      assert html =~ "Market Leadership"
      assert html =~ "Brand Strength"
      assert html =~ "Customer Loyalty"
      assert html =~ "Innovation Index"
    end

    test "navigates to competitor B detail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/competitor-b")

      assert html =~ "Competitor B"
      assert html =~ "MEDIUM THREAT"
    end

    test "navigates to emerging player C detail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/emerging-player-c")

      assert html =~ "Emerging Player C"
      assert html =~ "EMERGING THREAT"
    end
  end

  describe "Enterprise Market Live - Trend Detail Routes" do
    test "navigates to AI integration trend detail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/ai-integration")

      assert html =~ "Ai Integration"
      assert html =~ "Artificial Intelligence and Machine Learning technologies"
      assert html =~ "Impact Level"
      assert html =~ "Timeline"
      assert html =~ "Adoption Rate"
      assert html =~ "Investment Priority"
    end

    test "shows market drivers for trends", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/ai-integration")

      assert html =~ "Market Drivers"
      assert html =~ "Data availability"
      assert html =~ "Computing power"
      assert html =~ "Competitive pressure"
      assert html =~ "Efficiency demands"
    end

    test "displays implementation strategies", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/ai-integration")

      assert html =~ "Implementation Strategies"
      assert html =~ "Pilot programs"
      assert html =~ "Data preparation"
      assert html =~ "Skills development"
      assert html =~ "Technology partnerships"
    end

    test "shows risk factors for trends", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/ai-integration")

      assert html =~ "Risk Factors"
      assert html =~ "Data privacy concerns"
      assert html =~ "Implementation complexity"
      assert html =~ "Skills shortage"
      assert html =~ "Ethical considerations"
    end

    test "displays investment requirements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/ai-integration")

      assert html =~ "Investment Requirements"
      assert html =~ "Initial Investment"
      assert html =~ "Ongoing Costs"
      assert html =~ "ROI Timeline"
      assert html =~ "Priority Level"
    end

    test "navigates to cloud migration trend", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/cloud-migration")

      assert html =~ "Cloud Migration"
      assert html =~ "Organizations are accelerating their transition"
    end

    test "navigates to sustainability focus trend", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/sustainability-focus")

      assert html =~ "Sustainability Focus"
      assert html =~ "Environmental consciousness"
    end

    test "navigates to remote work solutions trend", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/remote-work-solutions")

      assert html =~ "Remote Work Solutions"
      assert html =~ "hybrid and remote work models"
    end
  end

  describe "Enterprise Market Live - Region Detail Routes" do
    test "navigates to North America region detail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/north-america")

      assert html =~ "North America Market"
      assert html =~ "Regional market analysis and investment climate"
      assert html =~ "Market Size"
      assert html =~ "Market Share"
      assert html =~ "Growth Rate"
      assert html =~ "Investment Climate"
    end

    test "shows economic indicators for regions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/north-america")

      assert html =~ "Economic Indicators"
      assert html =~ "GDP Growth"
      assert html =~ "Inflation Rate"
      assert html =~ "Unemployment"
      assert html =~ "Consumer Confidence"
    end

    test "displays investment climate assessment", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/north-america")

      assert html =~ "Investment Climate Assessment"
      assert html =~ "Investment Attractiveness"
      assert html =~ "Risk Level"
      assert html =~ "Capital Availability"
      assert html =~ "Regulatory Stability"
    end

    test "shows regulatory environment", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/north-america")

      assert html =~ "Regulatory Environment"
      assert html =~ "GDPR compliance"
      assert html =~ "SOX requirements"
      assert html =~ "CCPA regulations"
    end

    test "displays market dynamics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/north-america")

      assert html =~ "Market Dynamics"
      assert html =~ "Mature market"
      assert html =~ "Innovation focus"
      assert html =~ "High competition"
      assert html =~ "Premium pricing"
    end

    test "shows competitive landscape metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/north-america")

      assert html =~ "Competitive Landscape"
      assert html =~ "Competition Intensity"
      assert html =~ "Key Players"
      assert html =~ "Market Concentration"
      assert html =~ "Entry Barriers"
    end

    test "navigates to Europe region", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/europe")

      assert html =~ "Europe Market"
    end

    test "navigates to Asia Pacific region", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/asia-pacific")

      assert html =~ "Asia Pacific Market"
    end

    test "navigates to Other regions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/other")

      assert html =~ "Other Market"
    end
  end

  describe "Enterprise Market Live - Navigation and UX" do
    test "back to overview navigation works from segment detail", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/market/segments/enterprise")

      {:ok, _view, html} =
        view |> element("a", "Back to Market Overview") |> render_click() |> follow_redirect(conn)

      assert html =~ "Enterprise Market Intelligence"
      assert html =~ "Market Overview"
    end

    test "handles URL parameters correctly for segments", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/enterprise")

      # Verify the segment data is loaded correctly
      assert html =~ "Enterprise Segment"
      assert html =~ "Large organizations with 1000+ employees"
    end

    test "handles URL parameters correctly for competitors", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/market-leader-a")

      # Verify the competitor data is loaded correctly
      assert html =~ "Market Leader A"
      assert html =~ "HIGH THREAT"
    end

    test "handles URL parameters correctly for trends", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/ai-integration")

      # Verify the trend data is loaded correctly
      assert html =~ "Ai Integration"
      assert html =~ "HIGH"
    end

    test "handles URL parameters correctly for regions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/north-america")

      # Verify the region data is loaded correctly
      assert html =~ "North America Market"
      assert html =~ "Very High"
    end

    test "page titles are set correctly for SEO", %{conn: conn} do
      # Test main page
      {:ok, view, _html} = live(conn, ~p"/enterprise/market")
      assert extract_page_title(view) =~ "Enterprise Market Intelligence"

      # Test segment detail
      {:ok, view, _html} = live(conn, ~p"/enterprise/market/segments/enterprise")
      assert extract_page_title(view) =~ "Market Segment: Enterprise"

      # Test competitor detail
      {:ok, view, _html} = live(conn, ~p"/enterprise/market/competitors/market-leader-a")
      assert extract_page_title(view) =~ "Competitor Analysis: Market Leader A"

      # Test trend detail
      {:ok, view, _html} = live(conn, ~p"/enterprise/market/trends/ai-integration")
      assert extract_page_title(view) =~ "Market Trend: Ai Integration"

      # Test region detail
      {:ok, view, _html} = live(conn, ~p"/enterprise/market/regions/north-america")
      assert extract_page_title(view) =~ "Regional Analysis: North America"
    end

    test "breadcrumb navigation is present", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/enterprise")

      assert html =~ "Back to Market Overview"
    end

    test "responsive design elements are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market")

      # Check for responsive grid classes
      assert html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4"
      assert html =~ "grid grid-cols-1 md:grid-cols-4"
    end
  end

  describe "Enterprise Market Live - Error Handling" do
    test "handles malformed segment URLs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/non-existent-segment")

      # Should gracefully handle and show default content
      assert html =~ "Non Existent Segment Segment"
    end

    test "handles malformed competitor URLs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/non-existent-competitor")

      # Should gracefully handle and show default content
      assert html =~ "Non Existent Competitor"
    end

    test "handles malformed trend URLs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/non-existent-trend")

      # Should gracefully handle and show default content
      assert html =~ "Non Existent Trend"
    end

    test "handles malformed region URLs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/non-existent-region")

      # Should gracefully handle and show default content
      assert html =~ "Non Existent Region Market"
    end
  end

  describe "Enterprise Market Live - Real Data Integration" do
    test "market data contains real financial figures", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market")

      # Verify real market data is displayed
      # Total market size
      assert html =~ "$45.6B"
      # Market share
      assert html =~ "12.3%"
      # Addressable market
      assert html =~ "$15.2B"
      # Growth rate
      assert html =~ "8.7%"
    end

    test "segment data shows accurate market sizing", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/segments/enterprise")

      # Verify enterprise segment has realistic data
      # Enterprise segment size
      assert html =~ "$18.2B"
      # Enterprise growth rate
      assert html =~ "12.5%"
      # Enterprise market share
      assert html =~ "40%"
    end

    test "competitor data includes realistic financial metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/competitors/market-leader-a")

      # Verify realistic competitor data
      # Market share
      assert html =~ "28.5%"
      # Revenue
      assert html =~ "$13.0B"
      # Growth rate
      assert html =~ "6.8%"
    end

    test "trend data includes adoption rates and timelines", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/trends/ai-integration")

      # Verify trend has realistic adoption data
      # Adoption rate
      assert html =~ "67%"
      # Timeline
      assert html =~ "18-24 months"
      # Impact level
      assert html =~ "HIGH"
    end

    test "region data includes economic indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market/regions/north-america")

      # Verify region has economic data
      # GDP growth
      assert html =~ "2.8%"
      # Inflation
      assert html =~ "3.2%"
      # Unemployment
      assert html =~ "3.7%"
      # Consumer confidence
      assert html =~ "78.5"
    end
  end

  describe "Enterprise Market Live - Performance and Accessibility" do
    test "page loads within reasonable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/enterprise/market")
      end_time = System.monotonic_time(:millisecond)

      # Page should load within 1 second
      assert end_time - start_time < 1000
    end

    test "contains proper semantic HTML elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market")

      # Check for semantic HTML structure
      assert html =~ "<h1"
      assert html =~ "<h4"
      assert html =~ "class="
    end

    test "includes hover states for interactive elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market")

      # Check for hover state classes
      assert html =~ "hover:"
      assert html =~ "transition"
    end

    test "uses appropriate color contrast classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/market")

      # Check for dark mode support
      assert html =~ "dark:"
      assert html =~ "text-gray-900 dark:text-white"
    end
  end

  defp extract_page_title(view) do
    view
    |> render()
    |> Floki.parse_document!()
    |> Floki.find("title")
    |> Floki.text()
  end
end
