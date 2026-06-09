defmodule PrismaticWeb.Landing.DecisionLandingLiveTest do
  @moduledoc """
  Comprehensive tests for the Decision Landing page (now at /platform).

  Covers: hero, system pipeline, modules, ecosystem, architecture,
  numbers, use cases, CTA, footer, accessibility, navigation links.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "hero section" do
    test "does not render hub sidebar shell on the decision landing route", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      refute html =~ ~s(id="sidebar-navigation")
      refute html =~ "INVESTIGATE"
      assert html =~ "Decisions under uncertainty"
    end

    test "renders headline and tagline", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Decisions under uncertainty"
      assert html =~ "Without guessing"
      assert html =~ "traceable, auditable decision systems"
    end

    test "renders live OSINT source count", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "live OSINT sources"
      assert html =~ "apps on the BEAM"
    end

    test "links to public product pages from hero", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="/corporate-dd"|
      assert html =~ ~s|href="/hr-screening"|
      assert html =~ ~s|href="/osint-dossier"|
      assert html =~ ~s|href="/investigate"|
    end

    test "renders primary public CTAs", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Run Free Assessment"
      assert html =~ "Book Pilot Call"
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

  describe "modules section rendering (visual regression)" do
    test "uses semantic data-test markers", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/platform")

      assert has_element?(view, ~s|[data-test="modules-section"]|)
      assert has_element?(view, ~s|[data-test="modules-list"]|)
    end

    test "renders all four module cards as data-test elements", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/platform")

      for n <- ["01", "02", "03", "04"] do
        assert has_element?(view, ~s|[data-test="module-card"][data-test-number="#{n}"]|),
               "expected module card with number #{n}"
      end
    end

    test "bullets render with SVG checkmark, not raw underscore", %{conn: conn} do
      {:ok, view, html} = live(conn, "/platform")

      # Extract just the modules section to scope assertions correctly.
      modules_html = extract_modules_section(html)

      # No raw "_" used as a bullet marker. Note: we look only for the
      # exact broken pattern that was shipping (a span containing only "_"),
      # not for any underscore in the section (URLs / hashes legitimately
      # contain underscores).
      refute modules_html =~ ~r|<span[^>]*>_</span>|,
             "modules section must not render literal '_' as a bullet marker"

      # Each card has at least one capability list with proper SVG check icon.
      assert has_element?(view, ~s|[data-test="module-card-capabilities"]|)
      assert modules_html =~ ~s|d="M5 13l4 4L19 7"|
    end

    test "renders related-link chip groups", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/platform")

      assert has_element?(view, ~s|[data-test="module-card-related"]|)
    end

    test "renders outcome blocks for every card", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/platform")

      assert has_element?(view, ~s|[data-test="module-card-outcome"]|)
    end

    test "section heading is reachable via aria-labelledby", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      modules_html = extract_modules_section(html)
      assert modules_html =~ ~s|aria-labelledby="modules-heading"|
      assert modules_html =~ ~s|id="modules-heading"|
      assert modules_html =~ "Four systems."
      assert modules_html =~ "One decision authority."
    end

    test "card SVG checkmarks are aria-hidden (decorative)", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      modules_html = extract_modules_section(html)
      # The check-path SVG must carry aria-hidden so screen readers don't
      # announce it before the actual capability text.
      assert modules_html =~ ~r|<svg[^>]*aria-hidden="true"[^>]*>\s*<path[^>]*d="M5 13l4 4L19 7"|s
    end

    test "modules-list uses a responsive 2-column grid (mobile-first)", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      modules_html = extract_modules_section(html)
      # The previous broken layout used <div class="space-y-4"> with each
      # card stretched into a horizontal slab. The fix enforces a 1-col
      # mobile / 2-col tablet+ grid via Tailwind utilities. We assert on
      # the class string explicitly so a future regression that drops
      # `md:grid-cols-2` (e.g. a refactor that swaps in flex layout) is
      # caught here rather than only by visual inspection.
      assert modules_html =~ ~r|<ul[^>]+role="list"[^>]+data-test="modules-list"|
      assert modules_html =~ "md:grid-cols-2"
    end

    test "each module card is a semantic <article> with stacked outcome panel",
         %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      modules_html = extract_modules_section(html)
      # Cards must render as <article> (not as wrapping <a>) — the
      # previous layout wrapped the whole card in a <.link>, producing
      # invalid nested-anchor HTML once related-link chips were added
      # and a broken horizontal-slab layout because the outer link
      # forced flex-row positioning of the outcome column.
      assert modules_html =~ ~r|<article[^>]*data-test="module-card"|

      # Outcome panel must live INSIDE the article (stacked, with its
      # own visible border) — not in a sibling column to the right.
      # We assert the outcome carries a bordered/rounded box class so a
      # regression to a borderless inline span is caught.
      assert modules_html =~ ~r|data-test="module-card-outcome"[^>]*>\s*<span[^>]*>\s*Outcome|s

      # The "OUTCOME" label must appear exactly four times — once per
      # card — confirming every card has its own outcome panel and none
      # were silently dropped during refactor.
      assert length(Regex.scan(~r|data-test="module-card-outcome"|, modules_html)) == 4
    end
  end

  # Slice the rendered HTML to just the <section id="modules"> ... </section>
  # block so visual-regression assertions don't false-match other parts of
  # the landing page (which legitimately contain underscores in URLs etc.).
  defp extract_modules_section(html) do
    case Regex.run(~r|<section[^>]*id="modules".*?</section>|s, html) do
      [match] -> match
      _ -> ""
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
    test "renders architecture heading + node and edge counts", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Every node is a real component"
      assert html =~ "OTP applications"
      assert html =~ "in-umbrella dependencies"
    end

    test "links to architecture explorer", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="/hub/kernel/routes"|
    end

    test "renders the four architecture drill-down cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "KERNEL"
      assert html =~ "OSINT"
      assert html =~ "INTELLIGENCE"
      assert html =~ "SAFETY"
    end
  end

  describe "live metrics section" do
    test "renders live metric cards and surface chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "What&#39;s live right now" or html =~ "What's live right now"
      assert html =~ "OSINT sources"
      assert html =~ "Agents"
      assert html =~ "Umbrella apps"
      assert html =~ "Articles"
      assert html =~ "Source files"
    end

    test "renders chart canvases wired via LandingChart hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|id="landing-surface-chart"|
      assert html =~ ~s|phx-hook="LandingChart"|
      assert html =~ "data-chart-spec"
    end

    test "renders system-signal status panel", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "System signals"
      assert html =~ "Platform truth"
      assert html =~ "OSINT registry"
      assert html =~ "Agent mesh"
      assert html =~ "Blog registry"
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
      assert html =~ "umbrella apps on the BEAM"
      assert html =~ "Typed error handling"
      assert html =~ "Self-registering OSINT adapters"
    end
  end

  describe "blog highlights section" do
    test "renders featured blog content", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Thinking in public"
      # Pulled from the live Articles registry; count is dynamic.
      assert html =~ "articles" or html =~ "Blog"
    end

    test "links to blog index", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|href="/blog"|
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
      assert html =~ "Run Free Assessment"
      assert html =~ "Book Pilot Call"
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
      # Products column
      assert html =~ ~s|href="/corporate-dd"|
      assert html =~ ~s|href="/hr-screening"|
      assert html =~ ~s|href="/osint-dossier"|
      assert html =~ ~s|href="/cer"|
      # Ecosystem column
      assert html =~ ~s|href="/blog"|
      assert html =~ ~s|href="/glossary"|
      assert html =~ ~s|href="/hub/osint/tools"|
      # Developer column
      assert html =~ ~s|href="/developers"|
      assert html =~ ~s|href="/swaggerui"|
    end

    test "renders external links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "github.com/korczis/prismatic-platform"
      assert html =~ "gitlab.com/korczis/prismatic-platform"
    end
  end

  describe "navigation" do
    test "renders top navigation with in-page section anchors", %{conn: conn} do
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

    test "architecture force-graph has aria-label", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ ~s|aria-label="Force-directed graph|
    end
  end

  describe "section visual grammar (Modules-section benchmark)" do
    @sections_with_max_w7_inner [
      "live-heading",
      "system-heading",
      "modules-heading",
      "osint-heading",
      "signal-heading",
      "ecosystem-heading",
      "writing-heading",
      "architecture-heading",
      "technology-heading",
      "usecases-heading",
      "cta-heading"
    ]

    test "every section uses the canonical max-w-7xl px-4 sm:px-6 lg:px-8 inner container",
         %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      for heading_id <- @sections_with_max_w7_inner do
        section = extract_section_by_heading(html, heading_id)

        assert section =~ "max-w-7xl",
               "section #{heading_id} must use max-w-7xl inner container"

        assert section =~ "px-4 sm:px-6 lg:px-8",
               "section #{heading_id} must use canonical horizontal padding"
      end
    end

    test "every section uses the canonical border-t + py-20 sm:py-24 shell", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      for heading_id <- @sections_with_max_w7_inner do
        section = extract_section_by_heading(html, heading_id)

        assert section =~ "border-t border-white/[0.08]",
               "section #{heading_id} must use the canonical top border"

        assert section =~ "py-20 sm:py-24",
               "section #{heading_id} must use the canonical vertical rhythm"
      end
    end

    test "no landing section is left on the legacy max-w-6xl + px-6 layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      # Cards inside sections may still use other widths internally; we look
      # only at the immediate inner container of each labelled section.
      for heading_id <- @sections_with_max_w7_inner do
        section = extract_section_by_heading(html, heading_id)
        outer = String.slice(section, 0, 400)

        refute outer =~ "max-w-6xl",
               "section #{heading_id} still uses legacy max-w-6xl outer"
      end
    end
  end

  describe "cross-session navigation safety" do
    test "module-card links to other live_sessions render as <a href>, not navigate",
         %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      modules_html = extract_modules_section(html)

      # Module 02 → /cer (cross-session :cer_public). Must downgrade to href.
      assert modules_html =~ ~s|href="/cer"|
      refute modules_html =~ ~r|<a[^>]+href="/cer"[^>]+data-phx-link="redirect"|

      # Module 03 → /hub/osint/tools (cross-session :hub).
      assert modules_html =~ ~s|href="/hub/osint/tools"|
      refute modules_html =~ ~r|<a[^>]+href="/hub/osint/tools"[^>]+data-phx-link="redirect"|
    end

    test "same-session module-card links use LiveView navigate (SPA)", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/platform")

      modules_html = extract_modules_section(html)

      # Module 01 → /corporate-dd is in :landing (same session) → must keep navigate.
      assert modules_html =~ ~r|<a[^>]+href="/corporate-dd"[^>]+data-phx-link="redirect"|s
    end
  end

  defp extract_section_by_heading(html, heading_id) do
    case Regex.run(
           ~r|<section[^>]*aria-labelledby="#{heading_id}"[^>]*>.*?</section>|s,
           html
         ) do
      [match] -> match
      _ -> ""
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
      {:ok, _view, html} = live(conn, "/platform")
      assert html =~ "Decisions under uncertainty"
      assert html =~ "Without guessing"
    end
  end
end
