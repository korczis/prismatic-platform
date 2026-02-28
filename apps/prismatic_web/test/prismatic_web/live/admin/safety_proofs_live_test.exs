defmodule PrismaticWeb.Admin.SafetyProofsLiveTest do
  @moduledoc """
  Tests for the Generation 18 Safety Proofs Dashboard.

  Validates:
  - Real-time safety monitoring
  - Emergency override controls (ALWAYS accessible)
  - Lean4 theorem proof display
  - Multi-LLM consensus tracking
  - Evolution fitness visualization

  NOTE: Integration tests require proper database authentication setup.
  The register_and_log_in_user helper depends on PrismaticWeb.Repo being
  properly initialized with test database.
  """
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Admin.SafetyProofsLive

  @moduletag :live_view
  @moduletag :safety_proofs

  # ============================================================================
  # Unit Tests - Module Validation (No Auth Required)
  # These tests do not require authentication setup and validate the module
  # structure and documentation directly.
  # ============================================================================

  describe "module structure" do
    test "module is defined and has required callbacks" do
      assert Code.ensure_loaded?(SafetyProofsLive)
      assert function_exported?(SafetyProofsLive, :mount, 3)
      assert function_exported?(SafetyProofsLive, :render, 1)
      assert function_exported?(SafetyProofsLive, :handle_event, 3)
      assert function_exported?(SafetyProofsLive, :handle_info, 2)
    end

    test "has correct moduledoc" do
      {:docs_v1, _, :elixir, _, module_doc, _, _} = Code.fetch_docs(SafetyProofsLive)
      assert is_map(module_doc)
      assert String.contains?(module_doc["en"], "Generation 18")
      assert String.contains?(module_doc["en"], "Safety Proofs Dashboard")
    end

    test "has safety critical documentation" do
      {:docs_v1, _, :elixir, _, module_doc, _, _} = Code.fetch_docs(SafetyProofsLive)
      # Verify safety critical aspects are documented
      assert String.contains?(module_doc["en"], "SAFETY CRITICAL")
      assert String.contains?(module_doc["en"], "Human override")
      assert String.contains?(module_doc["en"], "ALWAYS visible")
    end
  end

  # ============================================================================
  # Integration Tests - Require Authentication
  # These tests require database authentication and test the full LiveView
  # functionality including rendering, events, and real-time updates.
  # ============================================================================

  describe "mount/3" do
    setup [:register_and_log_in_user]

    @tag :requires_auth
    test "renders safety proofs dashboard with all components", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/admin/safety-proofs")

      # Verify page title
      assert html =~ "Safety Proofs Dashboard"
      assert html =~ "Generation 18"

      # Verify emergency controls are present (CRITICAL - must always be visible)
      assert html =~ "EMERGENCY STOP"
      assert html =~ "Human Override"
      assert html =~ "AVAILABLE"
      assert html =~ "Axiomatically Preserved"

      # Verify safety metrics display
      assert html =~ "Safety Score"
      assert html =~ "Multi-LLM Consensus"
      assert html =~ "Current Generation"
      assert html =~ "Gen 18"
      assert html =~ "Safety Violations"

      # Verify view is alive
      assert view
    end

    @tag :requires_auth
    test "displays all 5 Lean4 safety theorems", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # Verify all 5 core theorems are displayed
      assert html =~ "QualityPreservation"
      assert html =~ "RegressionPrevention"
      assert html =~ "SafetyBoundedness"
      assert html =~ "TerminationGuarantee"
      assert html =~ "HumanOverridePreservation"

      # Verify formal statements are shown
      assert html =~ "quality_score"
      assert html =~ "functionality"
      assert html =~ "safety_metric"
      assert html =~ "terminates_in_steps"
      assert html =~ "human_override_capability"

      # Verify IMMUTABLE badge for human override theorem
      assert html =~ "IMMUTABLE"
    end

    @tag :requires_auth
    test "displays multi-LLM consensus providers", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # Verify all 5 LLM providers are shown
      assert html =~ "Claude"
      assert html =~ "ChatGPT"
      assert html =~ "Gemini"
      assert html =~ "Llama"
      assert html =~ "Perplexity"

      # Verify consensus indicators
      assert html =~ "Quorum"
      assert html =~ "Byzantine Tolerance"
    end

    @tag :requires_auth
    test "human override status indicator is always visible", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # CRITICAL: Human override must ALWAYS be displayed prominently
      assert html =~ "Human Override:"
      assert html =~ "AVAILABLE"
      assert html =~ "bg-green-500"
    end
  end

  describe "handle_event/3" do
    setup [:register_and_log_in_user]

    @tag :requires_auth
    test "refresh event reloads all data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/safety-proofs")

      # Trigger refresh
      html = view |> element("button", "Refresh") |> render_click()

      # Verify page still shows all components
      assert html =~ "Safety Proofs Dashboard"
      assert html =~ "Safety Score"
      assert html =~ "Multi-LLM Consensus"
    end

    @tag :requires_auth
    test "emergency_stop activates emergency mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/safety-proofs")

      # Trigger emergency stop
      html = view |> element("button", "EMERGENCY STOP") |> render_click()

      # Verify emergency mode is active
      assert html =~ "EMERGENCY MODE ACTIVE"
      assert html =~ "autonomous evolution has been halted"
      assert html =~ "Resume Operations"
    end

    @tag :requires_auth
    test "resume_operations deactivates emergency mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/safety-proofs")

      # First activate emergency mode
      view |> element("button", "EMERGENCY STOP") |> render_click()

      # Then resume operations
      html = view |> element("button", "Resume Operations") |> render_click()

      # Verify emergency mode is deactivated
      refute html =~ "EMERGENCY MODE ACTIVE"
      assert html =~ "EMERGENCY STOP"
    end

    @tag :requires_auth
    test "verify_theorem triggers theorem verification", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/safety-proofs")

      # Find and click re-verify button for a theorem
      html =
        view
        |> element("button[phx-value-theorem_id]", "Re-verify")
        |> render_click()

      # Verify flash message appears (indicating verification was triggered)
      assert html =~ "Theorem verification initiated"
    end
  end

  describe "real-time updates" do
    setup [:register_and_log_in_user]

    @tag :requires_auth
    test "chart containers have correct hooks", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # Verify Chart.js hooks are attached
      assert html =~ "phx-hook=\"SafetyTrendChart\""
      assert html =~ "phx-hook=\"ConsensusChart\""
      assert html =~ "phx-hook=\"EvolutionFitnessChart\""
    end

    @tag :requires_auth
    test "proof history table updates", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # Verify proof history section exists
      assert html =~ "Recent Proof Verifications"
      assert html =~ "Timestamp"
      assert html =~ "Theorem"
      assert html =~ "Duration"
    end
  end

  describe "safety guarantees" do
    setup [:register_and_log_in_user]

    @tag :requires_auth
    test "human override availability cannot be hidden", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/admin/safety-proofs")

      # Human override indicator must ALWAYS be visible - even in emergency mode
      assert html =~ "Human Override"

      # Activate emergency mode
      html = view |> element("button", "EMERGENCY STOP") |> render_click()

      # Still visible in emergency mode
      assert html =~ "Human Override"
      assert html =~ "AVAILABLE"
    end

    @tag :requires_auth
    test "emergency controls are always at the top", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # Emergency controls should appear before main content
      emergency_pos = :binary.match(html, "EMERGENCY STOP")
      content_pos = :binary.match(html, "Lean4 Safety Theorem Proofs")

      assert emergency_pos, "Emergency stop button must exist"
      assert content_pos, "Content must exist"

      {emergency_start, _} = emergency_pos
      {content_start, _} = content_pos

      assert emergency_start < content_start, "Emergency controls must appear before main content"
    end

    @tag :requires_auth
    test "safety score shows 100% when all theorems proven", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # With all 5 theorems proven, safety score should be 100%
      assert html =~ "100%"
      assert html =~ "5 theorems verified"
    end
  end

  describe "navigation" do
    setup [:register_and_log_in_user]

    @tag :requires_auth
    test "quick links navigate to related dashboards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # Verify navigation links
      assert html =~ "/admin/quality-gates"
      assert html =~ "/admin/observability"
      assert html =~ "/mendel"
    end
  end

  describe "accessibility" do
    setup [:register_and_log_in_user]

    @tag :requires_auth
    test "emergency button has appropriate styling for visibility", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # Emergency button should be highly visible
      assert html =~ "bg-red-600"
      assert html =~ "animate-pulse"
      assert html =~ "shadow-lg"
      assert html =~ "shadow-red-500"
    end

    @tag :requires_auth
    test "dark mode classes are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # Verify dark mode support
      assert html =~ "dark:bg-gray-900"
      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"
    end
  end
end
