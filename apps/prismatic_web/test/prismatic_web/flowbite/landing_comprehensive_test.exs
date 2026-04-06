defmodule PrismaticWeb.Flowbite.LandingComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for the Prismatic Platform root landing page.

  Validates the Decision Landing page (Controlled Dark theme) at `/`:
  - Structure and section completeness
  - Navigation and cross-links
  - Accessibility compliance
  - Mobile responsiveness patterns
  - SEO and metadata
  - Performance characteristics
  - Content accuracy (no stale stats)
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "Complete Landing Page Implementation" do
    test "renders comprehensive modern landing page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Structure: must have multiple sections
      section_count = (html |> String.split("<section") |> length()) - 1
      assert section_count >= 6, "Should have at least 6 main sections, got #{section_count}"

      # Heading hierarchy
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"

      # Core branding
      assert html =~ "PRISMATIC"
      assert html =~ "Decisions under uncertainty"
      assert html =~ "Without guessing"
    end

    test "complete user journey validation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Hero CTA
      assert html =~ "Enter the System"
      assert html =~ "See How It Works"

      # System pipeline
      assert html =~ "Evidence Collection"
      assert html =~ "Hypothesis Competition"
      assert html =~ "Deterministic Scoring"
      assert html =~ "Outcome Tracking"

      # Final CTA
      assert html =~ "Ready to stop guessing"
      assert html =~ "Request Assessment"
    end

    test "comprehensive link regression test", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      critical_links = [
        "/hub/dd/cases",
        "/hub/dd/decisions",
        "/hub/osint/reports",
        "/hub/osint/tools",
        "/blog",
        "/glossary",
        "/hub/academy",
        "/labs",
        "/hub/api",
        "/hub/kernel",
        "/hub/agents",
        "/hub/health-dashboard",
        "/hub/analytics/dashboard",
        "/developers",
        "/corporate-dd",
        "/hr-screening",
        "/osint-dossier",
        "/hub/kernel/routes"
      ]

      Enum.each(critical_links, fn link ->
        assert html =~ "href=\"#{link}\"",
               "Missing critical link: #{link}"
      end)
    end

    test "navigation integration validation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Top nav anchors
      assert html =~ ~s|href="#system"|
      assert html =~ ~s|href="#modules"|
      assert html =~ ~s|href="#ecosystem"|
      assert html =~ ~s|href="#architecture"|

      # PRISMATIC branding in nav
      assert html =~ "PRISMATIC"
    end

    test "feature showcase completeness", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Four modules
      assert html =~ "Due Diligence Engine"
      assert html =~ "Risk Intelligence System"
      assert html =~ "OSINT Investigation Platform"
      assert html =~ "Strategic Decision Layer"

      # Ecosystem items
      assert html =~ "Blog"
      assert html =~ "Glossary"
      assert html =~ "Academy"
      assert html =~ "Labs"
      assert html =~ "REST API"
      assert html =~ "OSINT Toolbox"

      # Use cases
      assert html =~ "HR Screening"
      assert html =~ "OSINT Dossier"
    end

    test "platform statistics regression test", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Accurate numbers
      assert html =~ "157+"
      assert html =~ "Intelligence Sources"
      assert html =~ "Scoring Dimensions"
      assert html =~ "Audit Trail"

      # No stale stats
      refute html =~ "180+", "Stale agent count 180+ detected"
      refute html =~ "127+", "Stale OSINT count 127+ detected"
      refute html =~ "v7.5.0", "Stale version v7.5.0 detected"
    end

    test "interactive navigation regression test", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Mobile menu toggle
      assert html =~ "mobile-menu"
      assert html =~ "Toggle navigation menu"

      # Section IDs for anchor navigation
      assert html =~ ~s|id="system"|
      assert html =~ ~s|id="modules"|
      assert html =~ ~s|id="ecosystem"|
      assert html =~ ~s|id="architecture"|
    end

    test "component integration regression test", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Controlled Dark theme elements
      assert html =~ "bg-black"
      assert html =~ "text-white"
      assert html =~ "border-white/[0.08]"

      # Key brand elements
      assert html =~ "SIG NIHL"
      assert html =~ "epistemic pressure"
      assert html =~ "Decision Infrastructure"
    end

    test "SEO and metadata optimization", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Page title
      assert html =~ "Decision Infrastructure"

      # Semantic HTML
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"
      assert html =~ "<section"
      assert html =~ "<main"
      assert html =~ "<nav"
      assert html =~ "<footer"

      # Business keywords
      keywords = ["intelligence", "due diligence", "OSINT", "decision", "evidence"]

      Enum.each(keywords, fn keyword ->
        assert html =~ ~r/#{keyword}/i
      end)
    end

    test "mobile responsiveness validation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Responsive patterns
      assert html =~ "sm:"
      assert html =~ "lg:"
      assert html =~ "grid"
      assert html =~ "flex"

      # Mobile-specific elements
      assert html =~ "sm:hidden"
      assert html =~ "hidden sm:flex"
    end

    test "performance benchmarks", %{conn: conn} do
      start_time = System.monotonic_time()
      {:ok, _view, html} = live(conn, "/")
      end_time = System.monotonic_time()
      load_time = System.convert_time_unit(end_time - start_time, :native, :millisecond)

      assert load_time < 500, "Landing page should load in under 500ms, took #{load_time}ms"
      assert byte_size(html) > 10_000, "Should have substantial content"
      assert byte_size(html) < 200_000, "Should not be bloated"

      # No external CDN dependencies
      refute html =~ "cdn."
      refute html =~ "googleapis.com"
      refute html =~ "unpkg.com"
    end

    test "accessibility compliance", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Skip navigation
      assert html =~ "Skip to main content"
      assert html =~ ~s|href="#main-content"|

      # Main landmark
      assert html =~ ~s|id="main-content"|

      # ARIA labels
      assert html =~ ~s|aria-label="Main navigation"|
      assert html =~ ~s|aria-label="Site footer"|

      # Section heading IDs for aria-labelledby
      assert html =~ ~s|id="hero-heading"|
      assert html =~ ~s|id="system-heading"|
      assert html =~ ~s|id="modules-heading"|

      # No accessibility anti-patterns
      refute html =~ "onclick="
      refute html =~ "javascript:"

      # Exactly one h1
      h1_count = (html |> String.split("<h1") |> length()) - 1
      assert h1_count == 1, "Should have exactly one h1, got #{h1_count}"
    end
  end
end
