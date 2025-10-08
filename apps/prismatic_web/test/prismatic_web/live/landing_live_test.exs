defmodule PrismaticWeb.LandingLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "Landing Page" do
    test "renders landing page successfully", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Prismatic"
      assert html =~ "Platform"
      assert html =~ "Next-generation intelligence platform"
    end

    test "displays hero section with CTAs", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Explore Dashboard"
      assert html =~ "Start Investigation"
      assert html =~ "100 UI Features"
      assert html =~ "27k+ OSINT Sources"
      assert html =~ "180+ AI Agents"
      assert html =~ "Real-time Analytics"
    end

    test "displays all 5 pricing tiers", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Tier I - Ember
      assert html =~ "I. EMBER"
      assert html =~ "$15"
      assert html =~ "Solo Spark"
      assert html =~ "1-page summary"
      assert html =~ "3 core findings"

      # Tier II - Alloy
      assert html =~ "II. ALLOY"
      assert html =~ "$150"
      assert html =~ "Operational Insight"
      assert html =~ "5-page brief"
      assert html =~ "1000+ OSINT sources"

      # Tier III - Prism (Most Popular)
      assert html =~ "III. PRISM"
      assert html =~ "$1,500"
      assert html =~ "Corporate Deep Scan"
      assert html =~ "⭐ POPULAR"
      assert html =~ "25-page report"
      assert html =~ "Agent-verified"

      # Tier IV - Dominion
      assert html =~ "IV. DOMINION"
      assert html =~ "$15k"
      assert html =~ "Strategic Intelligence Suite"
      assert html =~ "100-page report"
      assert html =~ "Multi-agent orchestration"

      # Tier V - Singularity
      assert html =~ "V. SINGULARITY"
      assert html =~ "$150k"
      assert html =~ "Total Spectrum Intelligence"
      assert html =~ "⚡ SINGULARITY"
      assert html =~ "Dedicated instance"
      assert html =~ "90-day oversight"
    end

    test "pricing tier CTAs have correct navigation links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "/dd?package=ember"
      assert html =~ "/dd?package=alloy"
      assert html =~ "/dd?package=prism"
      assert html =~ "/dd?package=dominion"
      assert html =~ "/dd?package=singularity"
    end

    test "displays pricing tier section header", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Intelligence Packages"
      assert html =~ "For Every Scale"
      assert html =~ "From individuals to Fortune 500 companies"
    end

    test "all pricing tiers have unique features", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Ember - basic automation
      assert html =~ "Automated OSINT"
      assert html =~ "Lightweight risk note"

      # Alloy - network analysis
      assert html =~ "Network graph"
      assert html =~ "Risk radar"

      # Prism - deep corporate analysis
      assert html =~ "Entity graph"
      assert html =~ "Timeline analysis"

      # Dominion - strategic suite
      assert html =~ "Live BI dashboard"
      assert html =~ "Predictive modeling"

      # Singularity - total spectrum
      assert html =~ "Cognitive analysis"
      assert html =~ "Executive workshops"
    end

    test "displays comparison cards section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Compare Intelligence Tiers"
      assert html =~ "Entry Level Comparison"
      assert html =~ "Small to Mid-Market"
      assert html =~ "Corporate to Enterprise"
      assert html =~ "Enterprise to Total Spectrum"
    end

    test "comparison cards show tier differences", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Card 1: Ember vs Alloy
      assert html =~ "1 page"
      assert html =~ "5 pages"
      assert html =~ "Quick checks"
      assert html =~ "Go/no-go decisions"

      # Card 2: Alloy vs Prism
      assert html =~ "1,000+ sources"
      assert html =~ "27,000+ sources"
      assert html =~ "Hypothesis testing"
      assert html =~ "Investment decisions"

      # Card 3: Prism vs Dominion
      assert html =~ "25 pages"
      assert html =~ "100 pages"
      assert html =~ "Single analyst"
      assert html =~ "Multi-agent"

      # Card 4: Dominion vs Singularity
      assert html =~ "Shared infrastructure"
      assert html =~ "Dedicated instance"
      assert html =~ "Total situational dominance"
    end

    test "comparison cards have upgrade indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Upgrade for enhanced capabilities"
    end
  end

  describe "Nine Core Principles Carousel" do
    test "renders carousel section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Nine Core"
      assert html =~ "Principles"
      assert html =~ "Foundation pillars driving the Prismatic Platform"
    end

    test "carousel contains all 9 principles", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check carousel container exists
      assert html =~ "id=\"prismatic-carousel\""
      assert html =~ "role=\"region\""
      assert html =~ "aria-roledescription=\"carousel\""

      # Verify all 9 principles are present
      assert html =~ "Sdílená paměť agentů je zákon"
      assert html =~ "Spolupráce před genialitou jednotlivce"
      assert html =~ "Společnosti agentů, ne chaos procesů"
      assert html =~ "Měř to, co řídíš. Řiď to, co měříš"
      assert html =~ "Jeden API povládne všem backendům"
      assert html =~ "Dokumentace je smlouva, ne omluva"
      assert html =~ "Konverzace je rozhraní, ne dekorace"
      assert html =~ "Viditelnost je síla"
      assert html =~ "Bez čitelnosti není udržitelnost"
    end

    test "carousel has navigation controls", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Previous button
      assert html =~ "data-carousel-prev"
      assert html =~ "aria-label=\"Previous slide\""

      # Next button
      assert html =~ "data-carousel-next"
      assert html =~ "aria-label=\"Next slide\""

      # Pagination dots (9 indicators)
      assert html =~ "data-carousel-slide-to=\"0\""
      assert html =~ "data-carousel-slide-to=\"8\""
      assert html =~ "aria-label=\"Slide 1\""
      assert html =~ "aria-label=\"Slide 9\""
    end

    test "all carousel items have correct navigation links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify all route links are present
      assert html =~ "/blackboard"
      assert html =~ "/agents"
      assert html =~ "/societies"
      assert html =~ "/analytics/operations"
      assert html =~ "/adapters"
      assert html =~ "/swaggerui"
      assert html =~ "/multi-agent-chat"
      assert html =~ "/osint"
    end

    test "carousel items have proper accessibility labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Přejít na Blackboard"
      assert html =~ "Přejít na Agent Registry"
      assert html =~ "Přejít na Agent Societies"
      assert html =~ "Přejít na Analytics"
      assert html =~ "Přejít na Adapters"
      assert html =~ "Přejít na Swagger"
      assert html =~ "Přejít na Multi-Agent Chat"
      assert html =~ "Přejít na OSINT"
    end

    test "carousel has keyboard navigation hint", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Use arrow keys to navigate"
    end
  end
end
