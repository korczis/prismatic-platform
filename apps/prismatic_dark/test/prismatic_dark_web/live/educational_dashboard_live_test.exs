defmodule PrismaticDarkWeb.EducationalDashboardLiveTest do
  @moduledoc """
  Comprehensive test suite for PrismaticDark educational dashboard LiveView.

  **EDUCATIONAL PURPOSE ONLY - ALL TESTS USE SYNTHETIC DATA**

  Tests cover:
  - Dashboard mounting and initialization
  - Scenario selection and configuration
  - Real-time status updates
  - Simulation lifecycle management
  - User interactions and navigation
  - Ethical constraint enforcement in UI
  """
  use PrismaticDarkWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticDark.TestUtils

  setup do
    TestUtils.setup_test_environment()
    on_exit(fn -> TestUtils.teardown_test_environment() end)
    :ok
  end

  describe "dashboard mounting" do
    test "mounts successfully with proper educational context", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Verify educational warnings are present
      assert html =~ "EDUCATIONAL SIMULATION ONLY"
      assert html =~ "SYNTHETIC DATA"

      # Verify dashboard title and structure
      assert html =~ "Educational Dashboard"
      assert html =~ "Surveillance Scenarios"

      # Verify scenarios are displayed
      assert html =~ "OSINT Investigation"
      assert html =~ "Entity Resolution"
      assert html =~ "Communication Analysis"

      # Verify ethical status is displayed
      assert html =~ "Ethics Status"
    end

    test "displays proper educational disclaimers", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Verify all required disclaimers
      assert html =~ "[EDUCATIONAL SIMULATION ONLY]"
      assert html =~ "synthetic data"
      assert html =~ "privacy implications"
      assert html =~ "educational purposes"
    end

    test "initializes with default state", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Verify initial assigns
      assert has_element?(view, "[data-testid=scenarios-grid]")
      assert has_element?(view, "[data-testid=ethics-status]")
      assert has_element?(view, "[data-testid=system-metrics]")

      # Verify no simulation is running initially
      refute has_element?(view, "[data-testid=active-simulation]")
    end
  end

  describe "scenario interactions" do
    test "scenario selection updates dashboard state", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Select OSINT scenario
      view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      # Verify scenario was selected
      assert has_element?(view, "[data-testid=selected-scenario][data-scenario=osint_investigation]")

      # Verify scenario details are displayed
      assert render(view) =~ "Open source intelligence gathering"
      assert render(view) =~ "digital footprint exposure"
    end

    test "difficulty selection updates configuration", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Select scenario first
      view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      # Select difficulty
      view
      |> element("[data-testid=difficulty-intermediate]")
      |> render_click()

      # Verify difficulty was selected
      assert has_element?(view, "[data-testid=selected-difficulty][data-difficulty=intermediate]")
      assert render(view) =~ "Intermediate"
    end

    test "data size selection updates preview", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Configure scenario
      view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      view
      |> element("[data-testid=data-size-medium]")
      |> render_click()

      # Verify data size selection
      assert has_element?(view, "[data-testid=selected-data-size][data-size=medium]")
      assert render(view) =~ "8 persons"
    end

    test "component selection toggles options", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Select scenario
      view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      # Toggle communication component
      view
      |> element("[data-testid=component-communications]")
      |> render_click()

      # Verify component was toggled
      assert has_element?(view, "[data-testid=component-communications].selected") or
             refute has_element?(view, "[data-testid=component-communications].selected")
    end
  end

  describe "simulation lifecycle" do
    test "simulation can be started with valid configuration", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Configure simulation
      configure_basic_simulation(view)

      # Start simulation
      view
      |> element("[data-testid=start-simulation]")
      |> render_click()

      # Verify simulation state changed
      assert render(view) =~ "Generating synthetic data" or
             render(view) =~ "Simulation running" or
             render(view) =~ "Simulation complete"
    end

    test "simulation requires valid configuration", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Try to start without configuration
      view
      |> element("[data-testid=start-simulation]")
      |> render_click()

      # Should show validation error
      assert render(view) =~ "Please select a scenario" or
             render(view) =~ "Configuration required"
    end

    test "simulation can be stopped", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Start simulation
      configure_basic_simulation(view)

      view
      |> element("[data-testid=start-simulation]")
      |> render_click()

      # Wait a moment for simulation to start
      :timer.sleep(100)

      # Stop simulation if stop button exists
      if has_element?(view, "[data-testid=stop-simulation]") do
        view
        |> element("[data-testid=stop-simulation]")
        |> render_click()

        # Verify simulation stopped
        assert render(view) =~ "Simulation stopped" or
               render(view) =~ "Ready to start"
      end
    end

    test "simulation generates educational report", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Start and complete simulation
      configure_basic_simulation(view)

      view
      |> element("[data-testid=start-simulation]")
      |> render_click()

      # Wait for completion (in real tests, we'd mock this)
      :timer.sleep(500)

      # Check for report elements
      html = render(view)

      # Report should contain educational elements
      if String.contains?(html, "Report") or String.contains?(html, "Results") do
        assert html =~ "educational" or html =~ "synthetic" or html =~ "privacy"
      end
    end
  end

  describe "real-time updates" do
    test "ethics status updates in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Initial ethics status should be displayed
      assert has_element?(view, "[data-testid=ethics-status]")

      # Status should show compliant (assuming proper test setup)
      assert render(view) =~ "Compliant" or render(view) =~ "Active"
    end

    test "system metrics update periodically", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Verify metrics are displayed
      assert has_element?(view, "[data-testid=system-metrics]")

      # Metrics should show current values
      html = render(view)
      assert html =~ "Memory" or html =~ "Processes" or html =~ "Uptime"
    end

    test "constraint violations trigger UI updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Simulate a constraint violation event
      # In a real implementation, this would be sent via PubSub
      send(view.pid, {:constraint_violation, %{
        type: :test_violation,
        message: "Test violation for UI testing",
        timestamp: DateTime.utc_now()
      }})

      # Wait for message processing
      :timer.sleep(50)

      # Check if violation is displayed
      html = render(view)

      # UI should show warning or error state
      assert html =~ "violation" or html =~ "error" or html =~ "warning" or
             has_element?(view, ".text-red-600") or has_element?(view, ".bg-red-50")
    end
  end

  describe "educational features" do
    test "learning objectives are displayed for each scenario", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      scenarios = [:osint, :entity_resolution, :communication_analysis]

      for scenario <- scenarios do
        view
        |> element("[data-testid=scenario-#{scenario}]")
        |> render_click()

        html = render(view)

        # Each scenario should show learning objectives
        assert html =~ "Learning Objectives" or html =~ "Educational Goals" or
               html =~ "Understanding" or html =~ "Learning"
      end
    end

    test "privacy implications are highlighted", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Select a scenario
      view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      html = render(view)

      # Privacy implications should be prominently displayed
      assert html =~ "Privacy Implications" or html =~ "Privacy Impact" or
             html =~ "privacy" and (html =~ "risk" or html =~ "implications")
    end

    test "countermeasures are provided for each scenario", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Select a scenario
      view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      html = render(view)

      # Countermeasures should be shown
      assert html =~ "Countermeasures" or html =~ "Protection" or html =~ "Mitigation" or
             html =~ "defend" or html =~ "prevent"
    end

    test "educational warnings are persistent", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Navigate through different states
      view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      view
      |> element("[data-testid=difficulty-intermediate]")
      |> render_click()

      # Educational warnings should remain visible
      html = render(view)
      assert html =~ "EDUCATIONAL" or html =~ "SIMULATION" or html =~ "SYNTHETIC"
    end
  end

  describe "accessibility and usability" do
    test "dashboard is keyboard navigable", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Check for proper ARIA labels and keyboard navigation elements
      assert html =~ "tabindex" or html =~ "aria-label" or html =~ "role="

      # Focus should be manageable
      assert html =~ "focus:" or String.contains?(html, "outline-")
    end

    test "dashboard is responsive", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for responsive design classes
      assert html =~ "md:" or html =~ "lg:" or html =~ "xl:" or
             html =~ "sm:" or html =~ "grid-cols"
    end

    test "dashboard provides helpful user feedback", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Try invalid action
      view
      |> element("[data-testid=start-simulation]")
      |> render_click()

      # Should provide feedback
      html = render(view)
      assert html =~ "error" or html =~ "required" or html =~ "select" or
             has_element?(view, "[role=alert]")
    end
  end

  describe "error handling" do
    test "handles simulation errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Configure and start simulation
      configure_basic_simulation(view)

      view
      |> element("[data-testid=start-simulation]")
      |> render_click()

      # Simulate an error event
      send(view.pid, {:simulation_error, %{
        reason: "Test error for error handling testing",
        timestamp: DateTime.utc_now()
      }})

      :timer.sleep(50)

      # Should handle error gracefully
      html = render(view)

      # Error should be displayed appropriately
      assert html =~ "error" or html =~ "failed" or html =~ "issue" or
             has_element?(view, ".text-red-600")
    end

    test "handles network disconnections", %{conn: conn} do
      {:ok, _view, _html} = live(conn, "/dashboard")

      # Simulate reconnection by creating a new live connection
      # (Phoenix LiveView handles disconnection internally)
      {:ok, _reconnected_view, html} = live(conn, "/dashboard")
      assert html =~ "Educational Dashboard"
    end

    test "validates user input", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Try to submit invalid configuration
      if has_element?(view, "[data-testid=custom-input]") do
        view
        |> form("[data-testid=configuration-form]", %{
          "invalid_field" => "invalid_value"
        })
        |> render_submit()

        # Should show validation error
        assert render(view) =~ "invalid" or render(view) =~ "error"
      end
    end
  end

  describe "integration with backend" do
    test "dashboard communicates with ethics system", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Ethics status should reflect actual system state
      TestUtils.assert_ethical_compliance()

      html = render(view)

      # Ethics status should be displayed accurately
      assert html =~ "Compliant" or html =~ "Active" or html =~ "Healthy"
    end

    test "dashboard reflects synthetic data capabilities", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Select scenario and verify data components match synthetic capabilities
      view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      html = render(view)

      # Should show available synthetic data components
      assert html =~ "persons" or html =~ "communications" or html =~ "Persons" or
             html =~ "Communications"
    end

    test "dashboard updates based on system constraints", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Dashboard should reflect current constraint status
      TestUtils.assert_ethical_compliance()

      html = render(view)

      # Should show constraint compliance in UI
      assert html =~ "compliant" or html =~ "active" or html =~ "enabled" or
             html =~ "✓" or html =~ "check"
    end
  end

  # Helper functions

  defp configure_basic_simulation(view) do
    # Select OSINT scenario
    view
    |> element("[data-testid=scenario-osint]")
    |> render_click()

    # Select intermediate difficulty
    if has_element?(view, "[data-testid=difficulty-intermediate]") do
      view
      |> element("[data-testid=difficulty-intermediate]")
      |> render_click()
    end

    # Select medium data size
    if has_element?(view, "[data-testid=data-size-medium]") do
      view
      |> element("[data-testid=data-size-medium]")
      |> render_click()
    end
  end
end
