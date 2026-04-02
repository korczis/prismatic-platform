defmodule PrismaticWeb.Landing.DecisionLandingLiveTest do
  @moduledoc """
  Comprehensive tests for the Decision Landing page (root /).

  Covers: hero, system pipeline, modules, ecosystem, architecture,
  numbers, use cases, CTA, footer, accessibility, navigation links.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "hero section" do
    test "renders headline and tagline", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Decisions under uncertainty"
      assert html =~ "Without guessing"
      assert html =~ "epistemic pressure"
    end

    test "renders OSINT source count accurately", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "157+ OSINT sources"
    end

    test "links to key platform features from hero", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="/hub/dd/cases"|
      assert html =~ ~s|href="/hub/dd/decisions"|
      assert html =~ ~s|href="/hub/osint/reports"|
    end

    test "renders primary CTA to enter system", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Enter the System"
    end
  end

  describe "system section" do
    test "renders four-stage pipeline", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Evidence Collection"
      assert html =~ "Hypothesis Competition"
      assert html =~ "Deterministic Scoring"
      assert html =~ "Outcome Tracking"
    end

    test "renders section heading", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Decision infrastructure"
      assert html =~ "not another AI tool"
    end
  end

  describe "modules section" do
    test "renders all four modules", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Due Diligence Engine"
      assert html =~ "Risk Intelligence System"
      assert html =~ "OSINT Investigation Platform"
      assert html =~ "Strategic Decision Layer"
    end

    test "renders module numbering", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "01"
      assert html =~ "02"
      assert html =~ "03"
      assert html =~ "04"
    end

    test "renders outcomes for each module", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Proceed / Caution / Halt"
      assert html =~ "traceable to source evidence"
      assert html =~ "Comprehensive intelligence dossier"
      assert html =~ "System accuracy measurable"
    end

    test "modules link to relevant platform sections", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="/hub/dd/cases"|
      assert html =~ ~s|href="/hub/osint/tools"|
    end
  end

  describe "ecosystem section" do
    test "renders all six ecosystem items", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Blog"
      assert html =~ "Glossary"
      assert html =~ "Academy"
      assert html =~ "Labs"
      assert html =~ "REST API"
      assert html =~ "OSINT Toolbox"
    end

    test "links to ecosystem destinations", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="/blog"|
      assert html =~ ~s|href="/glossary"|
      assert html =~ ~s|href="/hub/academy"|
      assert html =~ ~s|href="/labs"|
      assert html =~ ~s|href="/hub/api"|
      assert html =~ ~s|href="/hub/osint/tools"|
    end

    test "renders ecosystem section heading", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Experiment. Learn. Integrate."
    end
  end

  describe "architecture section" do
    test "renders architecture diagram", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Every node is a real component"
      assert html =~ "ScoringEngine"
      assert html =~ "RecommendationEngine"
    end

    test "renders function references", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "DecisionEngine.create_case/1"
      assert html =~ "DecisionEngine.add_evidence/2"
      assert html =~ "PrismaticOsintSources"
    end

    test "links to architecture explorer", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="/hub/kernel/routes"|
    end
  end

  describe "numbers section" do
    test "renders key platform metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "157+"
      assert html =~ "Intelligence Sources"
      assert html =~ "Scoring Dimensions"
      assert html =~ "Audit Trail"
      assert html =~ "&lt;48h"
    end
  end

  describe "technology section" do
    test "renders technology stack", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Built on battle-tested foundations"
      assert html =~ "Elixir"
      assert html =~ "OTP"
      assert html =~ "Phoenix"
      assert html =~ "PostgreSQL"
      assert html =~ "Meilisearch"
      assert html =~ "Tailwind"
    end

    test "renders runtime/quality/intelligence details", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "110 umbrella apps"
      assert html =~ "18-pillar doctrine"
      assert html =~ "550+ AIAD agents"
    end
  end

  describe "blog highlights section" do
    test "renders featured blog content", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Thinking in public"
      assert html =~ "101 articles"
    end

    test "links to blog index and articles", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="/blog"|
      assert html =~ ~s|href="/blog/understanding-epistemic-confidence"|
      assert html =~ ~s|href="/blog/osint-methodology-for-corporate-investigations"|
      assert html =~ ~s|href="/blog/building-decision-systems-with-elixir"|
    end
  end

  describe "use cases section" do
    test "renders three use case verticals", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "M&amp;A Due Diligence"
      assert html =~ "HR Screening"
      assert html =~ "OSINT Dossier"
    end

    test "links to use case landing pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="/corporate-dd"|
      assert html =~ ~s|href="/hr-screening"|
      assert html =~ ~s|href="/osint-dossier"|
    end
  end

  describe "CTA section" do
    test "renders call to action", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Ready to stop guessing"
      assert html =~ "Request Assessment"
    end

    test "renders email contact link", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "mailto:korczis@gmail.com"
    end

    test "renders secondary navigation links in CTA", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      # CTA section includes links to blog, glossary, academy
      assert html =~ ~s|href="/blog"|
      assert html =~ ~s|href="/glossary"|
      assert html =~ ~s|href="/hub/academy"|
    end
  end

  describe "footer" do
    test "renders SIG NIHL branding", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "SIG NIHL"
    end

    test "renders footer link grid with all sections", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      # Platform column
      assert html =~ ~s|href="/hub/dd/cases"|
      assert html =~ ~s|href="/hub/analytics/dashboard"|
      # Ecosystem column
      assert html =~ ~s|href="/blog"|
      assert html =~ ~s|href="/glossary"|
      # System column
      assert html =~ ~s|href="/hub/kernel"|
      assert html =~ ~s|href="/hub/agents"|
      assert html =~ ~s|href="/hub/health-dashboard"|
      assert html =~ ~s|href="/developers"|
    end

    test "renders external links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "github.com/korczis/prismatic-platform"
      assert html =~ "gitlab.com/korczis/prismatic-platform"
    end
  end

  describe "navigation" do
    test "renders top navigation with section links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="#system"|
      assert html =~ ~s|href="#modules"|
      assert html =~ ~s|href="#ecosystem"|
      assert html =~ ~s|href="#architecture"|
    end

    test "renders PRISMATIC brand in nav", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "PRISMATIC"
    end

    test "renders mobile menu toggle", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "mobile-menu"
      assert html =~ "Toggle navigation menu"
    end
  end

  describe "accessibility" do
    test "renders skip navigation link", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Skip to main content"
      assert html =~ ~s|href="#main-content"|
    end

    test "renders main content landmark", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|id="main-content"|
    end

    test "renders aria labels on navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|aria-label="Main navigation"|
      assert html =~ ~s|aria-label="Site footer"|
    end

    test "renders section headings with ids for aria-labelledby", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|id="hero-heading"|
      assert html =~ ~s|id="system-heading"|
      assert html =~ ~s|id="modules-heading"|
      assert html =~ ~s|id="ecosystem-heading"|
      assert html =~ ~s|id="architecture-heading"|
    end

    test "renders aria-hidden on decorative elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|aria-hidden="true"|
    end

    test "architecture diagram has aria-label", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|aria-label="System architecture pipeline|
    end
  end

  describe "page metadata" do
    test "sets page title", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Decision Infrastructure"
    end
  end

  describe "root path" do
    test "root / renders the same landing page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      assert html =~ "Decisions under uncertainty"
      assert html =~ "Without guessing"
    end
  end
end
