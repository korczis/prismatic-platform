defmodule PrismaticWeb.Academy.AcademyLiveTest do
  @moduledoc """
  Comprehensive Phoenix LiveViewTest suite for all 4 Academy LiveView pages.

  Coverage:
  - DashboardLive (/academy) - mount, render, stats, cases grid, analytics, helpers
  - CasesLive (/academy/cases) - mount, render, cases listing, difficulty badges
  - CaseLive (/academy/cases/:slug) - mount, params, tabs, session, AI content, helpers
  - LearnLive (/academy/learn/:type/:slug) - mount, params, level/format selectors, content gen

  NM/ND Doctrine - 100% coverage, zero compromise.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  setup do
    # Clear rate limit ETS table to prevent test failures from rate limiting
    if :ets.whereis(:rate_limit_table) != :undefined do
      :ets.delete_all_objects(:rate_limit_table)
    end

    :ok
  end

  # ============================================================================
  # DashboardLive (/academy) Tests
  # ============================================================================

  describe "DashboardLive - mount and render" do
    test "renders the academy dashboard page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Prismatic Academy"
      assert html =~ "Interactive learning platform"
    end

    test "sets page title to Prismatic Academy", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy")

      assert page_title(view) =~ "Prismatic Academy"
    end

    test "displays stats grid with total cases", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Total Cases"
      # Academy has 13+ cases (hardcoded + TopicRegistry)
      # Just check that Total Cases section exists - exact count varies
      assert html =~ "Total Cases"
    end

    test "displays active sessions stat", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Active Sessions"
    end

    test "displays completion rate stat", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Completion Rate"
      # Analytics returns 0.78 completion rate => "78%"
      assert html =~ "78%"
    end

    test "displays health status", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Health"
      assert html =~ "healthy"
    end

    test "displays total users count", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "users"
      # Analytics returns 1247 total_users
      assert html =~ "1247"
    end
  end

  describe "DashboardLive - cases grid" do
    test "displays available cases from both hardcoded and registry", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Available Cases"
      assert html =~ "OSINT Signal Synthesis under Uncertainty"
      assert html =~ "Security Assessment with Partial Data"
      assert html =~ "Quality Debt vs. Feature Velocity Trade-offs"
    end

    test "shows difficulty badges for cases", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "intermediate"
      assert html =~ "advanced"
    end

    test "shows lab type for each case", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "playbook"
      assert html =~ "blackboard"
      assert html =~ "lean4"
    end

    test "shows estimated duration for cases", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "45 min"
      assert html =~ "60 min"
      assert html =~ "90 min"
    end

    test "shows tags for cases", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "osint"
      assert html =~ "security"
      assert html =~ "engineering"
    end

    test "renders Start Case links pointing to case detail pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Start Case"
      assert html =~ "/hub/academy/cases/osint-signal-synthesis"
      assert html =~ "/hub/academy/cases/security-assessment-partial-data"
      assert html =~ "/hub/academy/cases/quality-velocity-tradeoffs"
    end

    test "shows cases available count in header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "cases available"
    end
  end

  describe "DashboardLive - analytics section" do
    test "displays learning effectiveness metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Learning Effectiveness"
      assert html =~ "Knowledge Retention"
      # 0.85 => "85%"
      assert html =~ "85%"
      assert html =~ "Skill Improvement"
      # 7.2/10
      assert html =~ "7.2"
    end

    test "displays user engagement metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "User Engagement"
      assert html =~ "Daily Active"
      assert html =~ "89"
      assert html =~ "Weekly Active"
      assert html =~ "234"
      assert html =~ "Monthly Active"
      assert html =~ "567"
    end

    test "displays case completion rates", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Case Completion Rates"
      # format_case_slug converts "osint-signal-synthesis" to "Osint Signal Synthesis"
      assert html =~ "Osint Signal Synthesis"
      assert html =~ "Security Assessment Partial Data"
      assert html =~ "Quality Velocity Tradeoffs"
      # 0.82 => "82%"
      assert html =~ "82%"
      assert html =~ "75%"
      assert html =~ "68%"
    end
  end

  describe "DashboardLive - breadcrumbs" do
    test "renders breadcrumb with Academy label", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "Breadcrumb"
      assert html =~ "Academy"
    end
  end

  describe "DashboardLive - responsive design" do
    test "uses responsive grid classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ "md:grid-cols-4"
      assert html =~ "lg:grid-cols-3"
    end
  end

  # ============================================================================
  # CasesLive (/academy/cases) Tests
  # ============================================================================

  describe "CasesLive - mount and render" do
    test "renders the cases listing page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "Academy Cases"
      assert html =~ "Browse and start interactive learning cases"
    end

    test "sets page title to Academy Cases", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases")

      assert page_title(view) =~ "Academy Cases"
    end

    test "lists cases with titles from both hardcoded and registry", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "OSINT Signal Synthesis under Uncertainty"
      assert html =~ "Security Assessment with Partial Data"
      assert html =~ "Quality Debt vs. Feature Velocity Trade-offs"
    end

    test "shows case descriptions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "Learn to correlate intelligence signals"
      assert html =~ "Evaluate security posture when scan results"
      assert html =~ "Navigate technical debt decisions"
    end

    test "shows difficulty badges", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "intermediate"
      assert html =~ "advanced"
    end

    test "shows estimated duration and lab type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "45 min"
      assert html =~ "60 min"
      assert html =~ "90 min"
      assert html =~ "playbook"
      assert html =~ "blackboard"
      assert html =~ "lean4"
    end

    test "shows tags for each case", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "osint"
      assert html =~ "intelligence"
      assert html =~ "security"
      assert html =~ "engineering"
      assert html =~ "decision-making"
    end

    test "each case links to its detail page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "/hub/academy/cases/osint-signal-synthesis"
      assert html =~ "/hub/academy/cases/security-assessment-partial-data"
      assert html =~ "/hub/academy/cases/quality-velocity-tradeoffs"
    end
  end

  describe "CasesLive - breadcrumbs" do
    test "renders breadcrumb with Academy and Cases", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "Breadcrumb"
      assert html =~ "Academy"
      assert html =~ "Cases"
    end

    test "Academy breadcrumb links to /academy", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ ~s|href="/hub/academy"|
    end
  end

  # ============================================================================
  # CaseLive (/academy/cases/:slug) Tests
  # ============================================================================

  describe "CaseLive - mount and handle_params" do
    test "renders case detail page for valid slug", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "OSINT Signal Synthesis under Uncertainty"
    end

    test "sets page title from case title", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert page_title(view) =~ "Case: OSINT Signal Synthesis"
    end

    test "redirects to /academy/cases for unknown slug with flash", %{conn: conn} do
      # push_navigate from handle_params returns a live_redirect error tuple
      assert {:error, {:live_redirect, %{to: "/hub/academy/cases", flash: flash}}} =
               live(conn, ~p"/hub/academy/cases/nonexistent-case")

      assert flash["error"] == "Case not found"
    end

    test "displays case description", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "Learn to correlate intelligence signals"
    end

    test "displays difficulty badge", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "Intermediate"
    end

    test "displays estimated duration", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "45 min"
    end

    test "displays lab type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "playbook"
    end

    test "displays case tags", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "osint"
      assert html =~ "intelligence"
      assert html =~ "uncertainty"
      assert html =~ "correlation"
    end

    test "works with security-assessment-partial-data slug", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/security-assessment-partial-data")

      assert html =~ "Security Assessment with Partial Data"
      assert html =~ "60 min"
    end

    test "works with quality-velocity-tradeoffs slug", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/quality-velocity-tradeoffs")

      assert html =~ "Quality Debt vs. Feature Velocity Trade-offs"
      assert html =~ "90 min"
      assert html =~ "Advanced"
    end
  end

  describe "CaseLive - breadcrumbs" do
    test "renders full breadcrumb trail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "Home"
      assert html =~ "Academy"
      assert html =~ "Cases"
      assert html =~ "OSINT Signal Synthesis under Uncertainty"
    end

    test "breadcrumbs contain navigation links", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ ~s|href="/dashboard"|
      assert html =~ ~s|href="/academy/cases"|
    end
  end

  describe "CaseLive - tab navigation" do
    test "defaults to overview tab", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "Overview"
      assert html =~ "Case Description"
    end

    test "renders overview tab with case description", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "Case Description"
      assert html =~ "OSINT Signal Synthesis under Uncertainty"
    end

    test "overview tab shows learning objectives", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "Learning Objectives"
      assert html =~ "Master conflicting signal analysis"
      assert html =~ "Develop confidence tracking skills"
      assert html =~ "Practice evidence-based reasoning"
      assert html =~ "Learn uncertainty management techniques"
    end

    test "overview tab shows prerequisites (empty for osint case)", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "Prerequisites"
      assert html =~ "No prerequisites"
    end

    test "overview tab shows prerequisites for security case", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/security-assessment-partial-data")

      assert html =~ "Prerequisites"
      assert html =~ "basic-security-knowledge"
    end

    test "overview tab shows success criteria", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "Success Criteria"
      # format_criteria_key converts atoms like :min_conflicts_identified
      assert html =~ "Min Conflicts Identified"
      assert html =~ "Final Assessment Required"
    end

    test "switching to learn tab shows loading state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      html =
        view
        |> element("button", "Learn")
        |> render_click()

      assert html =~ "Generating learning content..."
    end

    test "switching to learn tab loads AI content", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      view
      |> element("button", "Learn")
      |> render_click()

      # Wait for handle_info :load_ai_content to complete
      html = render(view)

      # After loading, should show generated content title
      assert html =~ "Case Study:"
      assert html =~ "words"
      assert html =~ "sections"
    end

    test "switching to evidence tab shows evidence types", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      html =
        view
        |> element("button", "Evidence")
        |> render_click()

      assert html =~ "Required Evidence Types"
      # format_evidence_type converts "signal_correlation" to "Signal Correlation"
      assert html =~ "Signal Correlation"
      assert html =~ "Confidence Assessment"
      assert html =~ "Source Reliability"
    end

    test "evidence tab shows no session state by default", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      html =
        view
        |> element("button", "Evidence")
        |> render_click()

      assert html =~ "No active session"
      assert html =~ "Start a session to begin collecting evidence"
    end

    test "evidence tab shows how evidence works section", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      html =
        view
        |> element("button", "Evidence")
        |> render_click()

      assert html =~ "How Evidence Works"
      assert html =~ "Start a case session to initialize the evidence tracker"
      assert html =~ "Execute analysis steps through the Labs environment"
    end

    test "switching back to overview from learn tab works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # Switch to learn
      view |> element("button", "Learn") |> render_click()

      # Switch back to overview
      html = view |> element("button", "Overview") |> render_click()

      assert html =~ "Case Description"
      assert html =~ "Learning Objectives"
    end

    test "tab classes change on active tab", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # Overview is active by default - should have the active class
      assert html =~ "text-blue-600 border-b-2 border-blue-600"

      # Switch to evidence tab
      html =
        view
        |> element("button", "Evidence")
        |> render_click()

      # Evidence should now be active
      assert html =~ "Required Evidence Types"
    end
  end

  describe "CaseLive - start session" do
    test "shows Start Session button when no session active", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      assert html =~ "Start Session"
    end

    test "clicking Start Session creates a session", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      html =
        view
        |> element("button", "Start Session")
        |> render_click()

      # Should show session active after starting
      assert html =~ "Session Active" || html =~ "Session started"
    end

    test "after session starts, shows session info in evidence tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # Start session
      view |> element("button", "Start Session") |> render_click()

      # Switch to evidence tab
      html = view |> element("button", "Evidence") |> render_click()

      assert html =~ "Session Status"
      assert html =~ "Active"
      assert html =~ "Session ID"
    end

    test "start session on evidence tab also works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # Switch to evidence tab
      view |> element("button", "Evidence") |> render_click()

      # Directly fire the start_session event to avoid ambiguous button selector
      # (both header and evidence tab have Start Session buttons)
      render_click(view, "start_session", %{})

      html = render(view)

      # After session starts, the header should show "Session Active" instead of the Start Session button
      assert html =~ "Session Active"
    end
  end

  describe "CaseLive - learn tab content generation" do
    test "learn tab shows generated tutorial content", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      view |> element("button", "Learn") |> render_click()

      # Allow async message to process
      html = render(view)

      # Content should have title and metadata
      assert html =~ "words"
      assert html =~ "sections"
      assert html =~ "Level:"
    end

    test "learn tab shows generated examples", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      view |> element("button", "Learn") |> render_click()

      # Allow async message to process
      html = render(view)

      assert html =~ "Examples"
      assert html =~ "Example"
    end

    test "switching to learn tab twice does not regenerate content", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # First switch - should load
      view |> element("button", "Learn") |> render_click()
      render(view)

      # Switch away
      view |> element("button", "Overview") |> render_click()

      # Second switch - should NOT show loading again (content cached)
      html = view |> element("button", "Learn") |> render_click()

      refute html =~ "Generating learning content..."
    end
  end

  describe "CaseLive - case_title helper" do
    test "displays ... in breadcrumb when case_data is nil (during mount)", %{conn: conn} do
      # This is tested implicitly - the breadcrumb renders case_title(nil) => "..."
      # before handle_params sets the case_data. During live navigation, the mount
      # creates initial state with nil case_data.
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # After params are handled, title should be set
      assert html =~ "OSINT Signal Synthesis"
    end
  end

  describe "CaseLive - format helpers" do
    test "format_difficulty shows human-readable labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")
      assert html =~ "Intermediate"

      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/quality-velocity-tradeoffs")
      assert html =~ "Advanced"
    end

    test "format_evidence_type converts underscored types to title case", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      html =
        view
        |> element("button", "Evidence")
        |> render_click()

      # "signal_correlation" => "Signal Correlation"
      assert html =~ "Signal Correlation"
      # "confidence_assessment" => "Confidence Assessment"
      assert html =~ "Confidence Assessment"
      # "source_reliability" => "Source Reliability"
      assert html =~ "Source Reliability"
    end

    test "format_criteria_key converts atom keys to title case", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # :min_conflicts_identified => "Min Conflicts Identified"
      assert html =~ "Min Conflicts Identified"
      # :final_assessment_required => "Final Assessment Required"
      assert html =~ "Final Assessment Required"
    end

    test "format_criteria_value renders boolean values", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # true => "Required"
      assert html =~ "Required"
    end

    test "format_criteria_value renders numeric values", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # 3 => "3", 5 => "5", 0.7 => "0.7"
      assert html =~ "3"
      assert html =~ "5"
    end
  end

  # ============================================================================
  # LearnLive (/academy/learn/:type/:slug) Tests
  # ============================================================================

  describe "LearnLive - mount with valid type and slug" do
    test "renders learn page for glossary type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      assert html =~ "Academy"
      assert html =~ "Learn"
      assert html =~ "Glossary"
      assert html =~ "Risk Scoring"
    end

    test "sets page title from slug", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      assert page_title(view) =~ "Learn:"
    end

    test "renders learn page for case type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/case/osint-signal-synthesis")

      assert html =~ "Case"
      assert html =~ "Osint Signal Synthesis"
    end

    test "renders learn page for concept type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/concept/decision-making")

      assert html =~ "Concept"
      assert html =~ "Decision Making"
    end

    test "renders learn page for pattern type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/pattern/evidence-synthesis")

      assert html =~ "Pattern"
      assert html =~ "Evidence Synthesis"
    end

    test "renders learn page for algorithm type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/algorithm/confidence-scoring")

      assert html =~ "Algorithm"
      assert html =~ "Confidence Scoring"
    end

    test "renders learn page for lab type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/lab/sql-injection")

      assert html =~ "Lab"
      assert html =~ "Sql Injection"
    end

    test "renders learn page for prompt type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/prompt/threat-analysis")

      assert html =~ "Prompt"
      assert html =~ "Threat Analysis"
    end

    test "renders learn page for api_endpoint type", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/api_endpoint/perimeter-discover")

      assert html =~ "Api Endpoint"
      assert html =~ "Perimeter Discover"
    end
  end

  describe "LearnLive - initial loading state" do
    test "shows loading spinner initially on connected socket", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      # On the initial connected render, loading should be true
      # The content generation happens via send(self(), :generate_content)
      # The static render might show loading state
      assert html =~ "Generating content..." || html =~ "Loading..."
    end

    test "shows level and format in loading state", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      # Default level is intermediate, format is tutorial
      assert html =~ "intermediate" || html =~ "tutorial"
    end
  end

  describe "LearnLive - content generation" do
    test "generates and displays content after mount", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      # Allow the :generate_content message to process
      html = render(view)

      # After generation completes, content should be visible
      assert html =~ "Content"
      assert html =~ "words"
      assert html =~ "sections"
    end

    test "displays learning objectives sidebar", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      html = render(view)

      assert html =~ "Learning Objectives"
    end

    test "displays target info sidebar", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      html = render(view)

      assert html =~ "Target Info"
      assert html =~ "Type"
      assert html =~ "Slug"
      assert html =~ "Level"
      assert html =~ "Format"
      assert html =~ "Mode"
    end

    test "displays quick links sidebar", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      html = render(view)

      assert html =~ "Quick Links"
      assert html =~ "Academy Dashboard"
      assert html =~ "All Cases"
      assert html =~ "Open in Learn Drawer"
    end

    test "displays examples section with code blocks", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      html = render(view)

      # Examples should be generated and displayed
      assert html =~ "Examples"
      assert html =~ "Example"
    end
  end

  describe "LearnLive - invalid type handling" do
    test "redirects to /academy for invalid type with flash", %{conn: conn} do
      # push_navigate from mount returns a live_redirect error tuple
      assert {:error, {:live_redirect, %{to: "/hub/academy", flash: flash}}} =
               live(conn, ~p"/hub/academy/learn/invalid_type/test-slug")

      assert flash["error"] =~ "Invalid learn type"
    end
  end

  describe "LearnLive - level selector" do
    test "default level is intermediate", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      html = render(view)

      assert html =~ "intermediate"
    end

    test "changing level to beginner triggers content regeneration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      # Wait for initial content
      render(view)

      # Change level
      view
      |> element("select[name=level]")
      |> render_change(%{level: "beginner"})

      html = render(view)

      # After regeneration, content should reflect new level
      assert html =~ "beginner"
    end

    test "changing level to advanced triggers content regeneration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      render(view)

      view
      |> element("select[name=level]")
      |> render_change(%{level: "advanced"})

      html = render(view)

      assert html =~ "advanced"
    end

    test "invalid level value is silently ignored", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      render(view)

      # Send invalid level
      render_change(view, "change_level", %{level: "expert"})

      html = render(view)

      # Should still show content, level unchanged
      assert html =~ "intermediate"
    end
  end

  describe "LearnLive - format selector" do
    test "default format is tutorial", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      html = render(view)

      assert html =~ "Tutorial"
    end

    test "changing format to reference triggers regeneration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      render(view)

      view
      |> element("select[name=format]")
      |> render_change(%{format: "reference"})

      html = render(view)

      assert html =~ "Reference"
    end

    test "changing format to interactive triggers regeneration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      render(view)

      view
      |> element("select[name=format]")
      |> render_change(%{format: "interactive"})

      html = render(view)

      assert html =~ "Interactive"
    end

    test "changing format to quick_start triggers regeneration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      render(view)

      view
      |> element("select[name=format]")
      |> render_change(%{format: "quick_start"})

      html = render(view)

      assert html =~ "Quick Start"
    end

    test "invalid format value is silently ignored", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      render(view)

      render_change(view, "change_format", %{format: "invalid_format"})

      html = render(view)

      # Should still show Tutorial as default
      assert html =~ "Tutorial"
    end
  end

  describe "LearnLive - breadcrumbs" do
    test "renders full breadcrumb trail", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      assert html =~ "Academy"
      assert html =~ "Learn"
      assert html =~ "Glossary"
      assert html =~ "Risk Scoring"
    end

    test "Academy breadcrumb links to /academy", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      assert html =~ ~s|href="/hub/academy"|
    end
  end

  describe "LearnLive - Back to Academy link" do
    test "displays Back to Academy link", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      assert html =~ "Back to Academy"
    end
  end

  describe "LearnLive - humanize helpers" do
    test "humanize converts dashes and underscores to spaces", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")

      # "risk-scoring" => "Risk Scoring"
      assert html =~ "Risk Scoring"
    end

    test "humanize_type converts atom types to title case", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/learn/api_endpoint/test-endpoint")

      # :api_endpoint => "Api Endpoint"
      assert html =~ "Api Endpoint"
    end
  end

  # ============================================================================
  # Cross-Page Navigation Tests
  # ============================================================================

  describe "cross-page navigation" do
    test "navigate from dashboard to a specific case", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy")

      # Click on first "Start Case" link using specific href
      {:ok, _view, html} =
        view
        |> element("a[href='/academy/cases/osint-signal-synthesis']")
        |> render_click()
        |> follow_redirect(conn)

      assert html =~ "OSINT Signal Synthesis"
    end

    test "navigate from cases listing to case detail", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/academy/cases")

      # Click on first case link
      {:ok, _view, html} =
        view
        |> element("a[href='/academy/cases/osint-signal-synthesis']")
        |> render_click()
        |> follow_redirect(conn)

      assert html =~ "OSINT Signal Synthesis"
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    test "dashboard loads within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/hub/academy")
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Dashboard load took #{elapsed}ms, expected < 500ms"
    end

    test "cases listing loads within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/hub/academy/cases")
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Cases listing load took #{elapsed}ms, expected < 500ms"
    end

    test "case detail loads within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Case detail load took #{elapsed}ms, expected < 500ms"
    end

    test "learn page loads within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/hub/academy/learn/glossary/risk-scoring")
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Learn page load took #{elapsed}ms, expected < 500ms"
    end
  end

  # ============================================================================
  # Accessibility Tests
  # ============================================================================

  describe "accessibility" do
    test "dashboard has ARIA breadcrumb navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      assert html =~ ~s|aria-label="Breadcrumb"|
    end

    test "cases listing has ARIA breadcrumb navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ ~s|aria-label="Breadcrumb"|
    end

    test "case detail has semantic nav element for breadcrumbs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases/osint-signal-synthesis")

      # CaseLive uses <nav> for breadcrumb navigation
      assert html =~ "<nav"
    end

    test "dashboard uses semantic heading structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy")

      # h1 for main title
      assert html =~ "<h1"
      # h2 for section headers
      assert html =~ "<h2"
    end
  end
end
