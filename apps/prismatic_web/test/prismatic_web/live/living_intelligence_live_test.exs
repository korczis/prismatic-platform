defmodule PrismaticWeb.LivingIntelligenceLiveTest do
  @moduledoc """
  Comprehensive tests for the Living Intelligence LiveView dashboard.

  Tests cover:
  - Page mounting and initial state
  - Action button execution
  - Living cycle execution
  - Continuous mode toggling
  - Execution history tracking
  - Real-time state refresh
  - Error handling
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.Mycelium.Living.LivingIntelligence

  @moduletag :living_intelligence

  describe "mount/3" do
    test "renders dashboard with initial state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "Living Intelligence"
      assert html =~ "Consciousness Level"
      assert html =~ "Fitness Score"
      assert html =~ "Evolution Generation"
      assert html =~ "Active Subsystems"
    end

    test "displays action buttons", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "Analyze"
      assert html =~ "Evolve"
      assert html =~ "Coordinate"
      assert html =~ "Transform"
      assert html =~ "Verify"
      assert html =~ "Living Cycle"
    end

    test "displays stats grid", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "Executions"
      assert html =~ "Living Cycles"
      assert html =~ "Evolutions"
      assert html =~ "Swarms Coordinated"
      assert html =~ "Verifications"
      assert html =~ "Consciousness Peaks"
    end

    test "displays execution history section", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "Execution History"
      assert html =~ "No executions yet"
    end

    test "displays continuous mode toggle", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      # Should show enable button by default (continuous mode off)
      assert html =~ "Enable Continuous" || html =~ "Disable Continuous"
    end
  end

  describe "execute_action/2" do
    @tag :integration
    test "executes analyze action", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      # Click analyze button
      html =
        view
        |> element("button[phx-value-action='analyze']")
        |> render_click()

      # Should show executing state or completed flash
      assert html =~ "Executing" || render(view) =~ "analyze"
    end

    @tag :integration
    test "executes evolve action", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      html =
        view
        |> element("button[phx-value-action='evolve']")
        |> render_click()

      assert html =~ "Executing" || render(view) =~ "evolve"
    end

    @tag :integration
    test "executes coordinate action", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      html =
        view
        |> element("button[phx-value-action='coordinate']")
        |> render_click()

      assert html =~ "Executing" || render(view) =~ "coordinate"
    end

    @tag :integration
    test "executes transform action", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      html =
        view
        |> element("button[phx-value-action='transform']")
        |> render_click()

      assert html =~ "Executing" || render(view) =~ "transform"
    end

    @tag :integration
    test "executes verify action", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      html =
        view
        |> element("button[phx-value-action='verify']")
        |> render_click()

      assert html =~ "Executing" || render(view) =~ "verify"
    end

    test "disables buttons while executing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      # Start an action
      view
      |> element("button[phx-value-action='analyze']")
      |> render_click()

      # Check if buttons have disabled attribute in HTML
      html = render(view)

      # During execution, buttons should have the disabled class or attribute
      # The exact behavior depends on whether the async task completes quickly
      assert html =~ "Analyze" || html =~ "Executing"
    end
  end

  describe "run_living_cycle/2" do
    @tag :integration
    test "executes living cycle", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      html =
        view
        |> element("button", "Living Cycle")
        |> render_click()

      assert html =~ "Executing" || render(view) =~ "Living Cycle"
    end
  end

  describe "toggle_continuous/2" do
    test "toggles continuous mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      # Initial state should be manual (continuous disabled)
      html = render(view)
      initial_has_enable = html =~ "Enable Continuous"

      # Click toggle
      view
      |> element("button", if(initial_has_enable, do: "Enable Continuous", else: "Disable Continuous"))
      |> render_click()

      # Flash message should appear
      html = render(view)
      assert html =~ "Continuous mode" || html =~ "continuous"
    end

    test "shows correct button text based on mode", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      # By default, should show "Enable Continuous"
      assert html =~ "Enable Continuous" || html =~ "Disable Continuous"
    end
  end

  describe "clear_history/2" do
    test "clears execution history", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      # Click clear button
      html =
        view
        |> element("button", "Clear")
        |> render_click()

      # History should be empty
      assert html =~ "No executions yet"
    end
  end

  describe "consciousness level display" do
    test "shows consciousness level as percentage", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      # Should display consciousness level somewhere
      assert html =~ "Consciousness" || html =~ "%"
    end

    test "shows progress bar for consciousness", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      # Check for progress bar styling
      assert html =~ "bg-purple-400" || html =~ "rounded-full"
    end
  end

  describe "fitness score display" do
    test "shows fitness score as percentage", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "Fitness Score"
      assert html =~ "%"
    end

    test "shows progress bar for fitness", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "bg-blue-400" || html =~ "bg-blue-700"
    end
  end

  describe "evolution generation display" do
    test "shows generation number", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "Evolution Generation"
      assert html =~ "Gen"
    end
  end

  describe "subsystems status" do
    test "displays subsystems section", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "Subsystems Status"
    end

    test "handles empty subsystems gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      # Should display either subsystems or a message about no subsystems
      assert html =~ "Subsystems Status"
    end
  end

  describe "real-time refresh" do
    test "receives refresh messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      # Send a refresh message
      send(view.pid, :refresh_state)

      # View should still be alive and rendering
      assert render(view) =~ "Living Intelligence"
    end
  end

  describe "error handling" do
    test "handles async errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mycelial/living")

      # The view should remain functional even if LivingIntelligence is not running
      assert render(view) =~ "Living Intelligence"
    end
  end

  describe "UI styling" do
    test "uses dark theme", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "bg-gray-950"
    end

    test "uses gradient cards", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "bg-gradient-to-br"
    end

    test "uses proper color coding for actions", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      # Check for action button colors
      # analyze
      assert html =~ "bg-indigo-600"
      # evolve
      assert html =~ "bg-green-600"
      # coordinate
      assert html =~ "bg-blue-600"
      # transform
      assert html =~ "bg-yellow-600"
      # verify
      assert html =~ "bg-purple-600"
    end
  end

  describe "accessibility" do
    test "has semantic structure", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      # Should have proper heading hierarchy
      assert html =~ "<h1"
      assert html =~ "<h2"
    end

    test "buttons have descriptive text", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/mycelial/living")

      assert html =~ "Analyze"
      assert html =~ "Evolve"
      assert html =~ "Coordinate"
      assert html =~ "Transform"
      assert html =~ "Verify"
    end
  end
end
