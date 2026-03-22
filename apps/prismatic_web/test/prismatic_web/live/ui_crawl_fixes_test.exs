defmodule PrismaticWeb.UiCrawlFixesTest do
  @moduledoc """
  Tests verifying the ARCHER SUPREME UI crawl fixes:
  - Placeholder href="#" links eliminated
  - Hardcoded pixel heights replaced with responsive Tailwind classes
  - Mobile-first responsive design enforcement
  - Interactive elements use proper event handlers
  - Accessibility attributes present (role, aria-*)

  TACH Compliance: Unit + Regression
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  # ──────────────────────────────────────────────
  # SECTION 1: Landing Page Footer Link Fixes
  # ──────────────────────────────────────────────

  describe "Landing page footer links - no placeholder href" do
    @tag :skip_db
    test "corporate DD landing has no href='#' links", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/corporate-dd")

      # Footer links should point to /contact, not #
      refute html =~ ~s(href="#")
      assert html =~ ~s(href="/contact")
      assert html =~ "Privacy"
      assert html =~ "Terms"
    end

    @tag :skip_db
    test "HR screening landing has no href='#' links", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hr-screening")

      refute html =~ ~s(href="#")
      assert html =~ ~s(href="/contact")
      assert html =~ "Privacy"
      assert html =~ "Terms"
    end

    @tag :skip_db
    test "OSINT dossier landing has no href='#' links", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint-dossier")

      refute html =~ ~s(href="#")
      assert html =~ ~s(href="/contact")
      assert html =~ "Privacy"
      assert html =~ "Terms"
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 2: MFA Verify Support Link Fix
  # ──────────────────────────────────────────────

  describe "MFA verify page - support link fix" do
    @tag :skip_db
    test "contact support link points to /contact (source verification)" do
      # MFA page requires auth, so verify source directly
      source =
        File.read!(
          "lib/prismatic_web/live/auth/mfa_verify_live.ex"
        )

      # Should have real contact link, not placeholder
      refute source =~ ~s(href="#")
      assert source =~ ~s(href="/contact")
      assert source =~ "Contact support"
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 3: EU OSINT Provider Support Links
  # ──────────────────────────────────────────────

  describe "EU OSINT provider support links" do
    @tag :skip_db
    test "support section has real links, not placeholders" do
      # Verify module compiles with the fixed links
      assert Code.ensure_loaded?(PrismaticWeb.EuOsintProviderShowLive)

      # The module should have render/1 that produces real links
      source =
        File.read!(
          "lib/prismatic_web/live/eu_osint_provider_show_live.ex"
        )

      refute source =~ ~s(href="#")
      assert source =~ ~s(href="/hub/osint")
      assert source =~ ~s(href="/contact")
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 4: Data Tables Action Buttons
  # ──────────────────────────────────────────────

  describe "data tables action menu" do
    @tag :skip_db
    test "action menu uses phx-click buttons instead of href='#' links" do
      source =
        File.read!(
          "lib/prismatic_web/components/data_tables.ex"
        )

      # Should not have href="#" placeholder links
      refute source =~ ~s(href="#")

      # Should use phx-click event handlers
      assert source =~ ~s(phx-click="view_details")
      assert source =~ ~s(phx-click="edit_row")
      assert source =~ ~s(phx-click="delete_row")

      # Should use button elements, not anchor tags
      assert source =~ "<button"
      assert source =~ ~s(type="button")
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 5: Email Investigation Tabs
  # ──────────────────────────────────────────────

  describe "email investigation tab navigation" do
    @tag :skip_db
    test "tabs use phx-click events with proper ARIA attributes" do
      source =
        File.read!(
          "lib/prismatic_web/live/email_investigation_live.html.heex"
        )

      # Should not have href="#" tabs
      refute source =~ ~s(href="#")

      # Should use phx-click for tab switching
      assert source =~ ~s(phx-click="switch_tab")
      assert source =~ ~s(phx-value-tab="social")
      assert source =~ ~s(phx-value-tab="business")
      assert source =~ ~s(phx-value-tab="security")
      assert source =~ ~s(phx-value-tab="geospatial")

      # Should have ARIA attributes for accessibility
      assert source =~ ~s(role="tablist")
      assert source =~ ~s(role="tab")
      assert source =~ "aria-selected"
    end

    @tag :skip_db
    test "email investigation mount assigns active_tab" do
      assert Code.ensure_loaded?(PrismaticWeb.EmailInvestigationLive)

      source =
        File.read!(
          "lib/prismatic_web/live/email_investigation_live.ex"
        )

      assert source =~ ~s|assign(:active_tab, "social")|
    end

    @tag :skip_db
    test "switch_tab event handler exists" do
      source =
        File.read!(
          "lib/prismatic_web/live/email_investigation_live.ex"
        )

      assert source =~ ~s|def handle_event("switch_tab"|
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 6: Responsive Height Fixes
  # ──────────────────────────────────────────────

  describe "DD dashboard responsive chart heights" do
    @tag :skip_db
    test "chart containers use responsive Tailwind classes instead of inline styles" do
      source =
        File.read!(
          "lib/prismatic_web/live/dd/dashboard_live.ex"
        )

      # Should not have hardcoded 200px heights for chart containers
      refute source =~ ~s(style="height: 200px;")

      # Should use responsive height classes
      assert source =~ "h-40"
      assert source =~ "sm:h-48"
      assert source =~ "md:h-52"
    end
  end

  describe "DD graph responsive heights" do
    @tag :skip_db
    test "graph container uses responsive classes" do
      source =
        File.read!(
          "lib/prismatic_web/live/dd/graph_live.ex"
        )

      # Should not have hardcoded 500px height
      refute source =~ ~s(style="height: 500px;")

      # Should use mobile-first responsive classes
      assert source =~ "h-64"
      assert source =~ "sm:h-80"
      assert source =~ "md:h-96"
      assert source =~ ~s(lg:h-[500px])
    end
  end

  describe "DD entities graph responsive heights" do
    @tag :skip_db
    test "graph container uses responsive classes" do
      source =
        File.read!(
          "lib/prismatic_web/live/dd/entities_live.ex"
        )

      # Should not have hardcoded 500px inline style
      refute source =~ ~s(style="height: 500px;")

      # Should use responsive Tailwind classes
      assert source =~ "h-64"
      assert source =~ "sm:h-80"
    end
  end

  describe "OSINT intelligence graph responsive heights" do
    @tag :skip_db
    test "graph container uses responsive classes" do
      source =
        File.read!(
          "lib/prismatic_web/live/osint/graph_live.ex"
        )

      # Should not have hardcoded 600px inline style
      refute source =~ ~s(style="height: 600px;")

      # Should use mobile-first responsive classes
      assert source =~ "h-64"
      assert source =~ "sm:h-80"
      assert source =~ ~s(xl:h-[600px])
    end
  end

  describe "Czech crawler chart responsive heights" do
    @tag :skip_db
    test "all chart canvases use responsive classes instead of inline 300px" do
      source =
        File.read!(
          "lib/prismatic_web/live/czech_crawler_live.html.heex"
        )

      # Should not have any hardcoded 300px chart heights
      refute source =~ ~s(style="height: 300px;")

      # Should use responsive height classes on all 4 charts
      assert source =~ "h-48"
      assert source =~ "sm:h-56"
      assert source =~ "md:h-64"
      assert source =~ "lg:h-72"
    end
  end

  describe "Knowledge graph responsive heights" do
    @tag :skip_db
    test "graph canvas uses responsive classes" do
      source =
        File.read!(
          "lib/prismatic_web/live/power_graph/knowledge_graph_live.ex"
        )

      # Should not have inline 600px heights
      refute source =~ ~s(style="height: 600px;")
      refute source =~ ~s(style="height: 600px; width: 100%;")

      # Should use responsive classes
      assert source =~ "h-64"
      assert source =~ ~s(xl:h-[600px])
    end
  end

  describe "Multi-agent coordination responsive heights" do
    @tag :skip_db
    test "network canvas uses responsive classes" do
      source =
        File.read!(
          "lib/prismatic_web/live/archer_supreme/multi_agent_coordination_live.ex"
        )

      # Should not have inline 500px height
      refute source =~ ~s(style="height: 500px;")

      # Should use responsive classes
      assert source =~ "h-64"
      assert source =~ ~s(lg:h-[500px])
    end
  end

  describe "DD cases graph responsive heights" do
    @tag :skip_db
    test "graph container uses responsive classes without embedded CSS" do
      source =
        File.read!(
          "lib/prismatic_web/live/dd/cases_live_new.ex"
        )

      # Should not have inline styles or embedded CSS media queries
      refute source =~ ~s(style="height: 350px; min-height: 300px;")
      refute source =~ "@media (min-width: 640px)"
      refute source =~ "!important"

      # Should use Tailwind responsive classes
      assert source =~ "h-64"
      assert source =~ "sm:h-80"
      assert source =~ ~s(lg:h-[500px])
    end
  end

  describe "Voice/Audio waveform responsive heights" do
    @tag :skip_db
    test "voice test waveform uses responsive classes" do
      source =
        File.read!(
          "lib/prismatic_web/live/voice_test_live.ex"
        )

      # Should not have inline 120px height
      refute source =~ ~s(style="height: 120px;")

      # Should use responsive classes
      assert source =~ "h-24"
      assert source =~ "sm:h-28"
      assert source =~ "md:h-32"
    end

    @tag :skip_db
    test "audio transcription waveform uses responsive classes" do
      source =
        File.read!(
          "lib/prismatic_web/live/audio_transcription_live.ex"
        )

      # Should not have inline 100px height
      refute source =~ ~s(style="height: 100px;")

      # Should use responsive classes
      assert source =~ "h-20"
      assert source =~ "sm:h-24"
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 7: Mobile-First Tab Navigation
  # ──────────────────────────────────────────────

  describe "email investigation mobile-first tab layout" do
    @tag :skip_db
    test "tabs use flex-wrap for mobile with sm:flex-nowrap for desktop" do
      source =
        File.read!(
          "lib/prismatic_web/live/email_investigation_live.html.heex"
        )

      # Mobile-first: flex-wrap for small screens
      assert source =~ "flex-wrap"
      # Desktop: no-wrap for larger screens
      assert source =~ "sm:flex-nowrap"
    end
  end

  # ══════════════════════════════════════════════
  # PHASE 2: Auth, Mobile-First, Accessibility
  # ══════════════════════════════════════════════

  # ──────────────────────────────────────────────
  # SECTION 8: Auth Page Placeholder Links
  # ──────────────────────────────────────────────

  describe "auth login page - forgot password link" do
    @tag :skip_db
    test "forgot password links to /contact, not href=#" do
      source =
        File.read!(
          "lib/prismatic_web/controllers/auth_html/login.html.heex"
        )

      refute source =~ ~s(href="#")
      assert source =~ ~s(href="/contact")
      assert source =~ "Forgot password?"
    end
  end

  describe "auth register page - terms and privacy links" do
    @tag :skip_db
    test "terms and privacy link to /contact, not href=#" do
      source =
        File.read!(
          "lib/prismatic_web/controllers/auth_html/register.html.heex"
        )

      refute source =~ ~s(href="#")
      assert source =~ ~s(href="/contact")
      assert source =~ "Terms of Service"
      assert source =~ "Privacy Policy"
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 9: Landing Page Mobile-First Grids
  # ──────────────────────────────────────────────

  describe "landing pages use mobile-first grid patterns" do
    @tag :skip_db
    test "corporate DD has grid-cols-1 base on all grids" do
      source =
        File.read!(
          "lib/prismatic_web/live/landing/corporate_dd_live.ex"
        )

      # Should not have desktop-first grids (grid lg:grid-cols-X without base)
      refute source =~ ~r/grid lg:grid-cols-\d(?! )/
      # Should have mobile-first grid-cols-1
      assert source =~ "grid-cols-1"
    end

    @tag :skip_db
    test "HR screening has grid-cols-1 base on all grids" do
      source =
        File.read!(
          "lib/prismatic_web/live/landing/hr_screening_live.ex"
        )

      refute source =~ ~r/grid lg:grid-cols-\d(?! )/
      assert source =~ "grid-cols-1"
    end

    @tag :skip_db
    test "OSINT dossier has grid-cols-1 base on all grids" do
      source =
        File.read!(
          "lib/prismatic_web/live/landing/osint_dossier_live.ex"
        )

      refute source =~ ~r/grid lg:grid-cols-\d(?! )/
      assert source =~ "grid-cols-1"
    end

    @tag :skip_db
    test "landing page grids include md: breakpoints for tablets" do
      source =
        File.read!(
          "lib/prismatic_web/live/landing/corporate_dd_live.ex"
        )

      assert source =~ "md:grid-cols-2"
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 10: Home Page Responsive Text
  # ──────────────────────────────────────────────

  describe "home page responsive text sizing" do
    @tag :skip_db
    test "hero headline starts at mobile-friendly size" do
      source =
        File.read!(
          "lib/prismatic_web/live/home_live.ex"
        )

      # Should start at text-3xl for mobile, not text-5xl
      assert source =~ "text-3xl"
      assert source =~ "sm:text-4xl"
    end

    @tag :skip_db
    test "stats numbers use progressive text sizing" do
      source =
        File.read!(
          "lib/prismatic_web/live/home_live.ex"
        )

      # Should start smaller on mobile (text-2xl) and scale up
      assert source =~ "text-2xl sm:text-3xl md:text-4xl"
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 11: Accessibility Improvements
  # ──────────────────────────────────────────────

  describe "landing page enhanced accessibility" do
    @tag :skip_db
    test "anchor navigation has aria-label" do
      source =
        File.read!(
          "lib/prismatic_web/live/landing_live_enhanced.html.heex"
        )

      assert source =~ ~s(aria-label="Section navigation")
    end

    @tag :skip_db
    test "hero section grid is mobile-first" do
      source =
        File.read!(
          "lib/prismatic_web/live/landing_live_enhanced.html.heex"
        )

      assert source =~ "grid grid-cols-1 lg:grid-cols-12"
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 12: Admin Textarea Inline Styles
  # ──────────────────────────────────────────────

  describe "admin LLM PVM REPL textarea styles" do
    @tag :skip_db
    test "textareas use Tailwind classes instead of inline styles" do
      source =
        File.read!(
          "lib/prismatic_web/live/admin/llm_pvm_repl_live.html.heex"
        )

      # Should not have inline resize/min-height
      refute source =~ ~s(style="resize: vertical; min-height: 300px;")

      # Should use Tailwind equivalents
      assert source =~ "resize-y"
      assert source =~ "min-h-[300px]"
    end
  end

  # ──────────────────────────────────────────────
  # SECTION 13: System Command Center Responsive
  # ──────────────────────────────────────────────

  describe "system command center responsive grid" do
    @tag :skip_db
    test "stat cards use sm: breakpoint for tablets" do
      source =
        File.read!(
          "lib/prismatic_web/live/system_command_center_live.ex"
        )

      assert source =~ "sm:grid-cols-2"
    end
  end
end
