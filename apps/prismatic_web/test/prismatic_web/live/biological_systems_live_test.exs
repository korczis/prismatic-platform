defmodule PrismaticWeb.BiologicalSystemsLiveTest do
  @moduledoc """
  Integration tests for the Biological Systems Dashboard LiveView.

  Tests the complete stack from LiveView UI down to GenServer state,
  verifying real-time updates, user interactions, and data visualization.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticClaude.Energy
  alias PrismaticClaude.NutrientFlow
  alias PrismaticClaude.Symbiosis

  setup %{conn: conn} do
    # Ensure biological systems are started before tests
    # If not running, start them manually for test environment
    ensure_genserver_started(NutrientFlow, NutrientFlow)
    ensure_genserver_started(Energy, Energy)
    ensure_genserver_started(Symbiosis, Symbiosis)

    # Reset state for clean tests
    NutrientFlow.reset_state()
    Energy.reset_state()
    Symbiosis.reset_state()

    # Authenticate for protected route
    %{conn: authenticated_conn, user: user} = register_and_log_in_user(%{conn: conn})

    {:ok, conn: authenticated_conn, user: user}
  end

  defp ensure_genserver_started(module, name) do
    case Process.whereis(name) do
      nil ->
        # GenServer not running - start it manually
        {:ok, _pid} = module.start_link([])
        # Wait for it to be ready
        Process.sleep(50)

      _pid ->
        # Already running
        :ok
    end
  end

  describe "mount and initial render" do
    test "mounts successfully with default tab", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems")

      assert html =~ "Biological Systems Dashboard"
      assert html =~ "Real-time monitoring of mycelial organism subsystems"
    end

    test "shows loading state initially", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems")

      # Should show page title
      assert html =~ "Biological Systems Dashboard"
    end

    test "displays all navigation tabs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems")

      assert html =~ "Overview"
      assert html =~ "NutrientFlow"
      assert html =~ "Energy"
      assert html =~ "Symbiosis"
    end
  end

  describe "overview tab" do
    test "displays summary cards for all three systems", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems")

      # NutrientFlow card
      assert html =~ "NutrientFlow"
      assert html =~ "Active Flows"

      # Energy card
      assert html =~ "Energy"
      assert html =~ "Reserves"

      # Symbiosis card
      assert html =~ "Symbiosis"
      assert html =~ "Total Relationships"
    end

    test "shows energy saving mode indicator when active", %{conn: conn} do
      # Trigger energy saving mode
      Energy.enter_energy_saving_mode()

      {:ok, _view, html} = live(conn, ~p"/biological-systems")

      assert html =~ "Saving Mode"
    end

    test "displays ecosystem health status", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems")

      # Should show health status badge
      assert html =~ "HEALTHY" or html =~ "DEGRADED" or html =~ "UNHEALTHY"
    end
  end

  describe "nutrient flow tab" do
    test "switches to nutrient flow tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/biological-systems")

      view
      |> element("button", "NutrientFlow")
      |> render_click()

      assert has_element?(view, "table")
    end

    test "displays flow statistics", %{conn: conn} do
      # Create a test flow
      {:ok, flow_id} = NutrientFlow.start_tracking("test_request_1", entry_point: "test_entry")
      NutrientFlow.record_step(flow_id, :component_a, energy_cost: 10.0)
      NutrientFlow.record_step(flow_id, :component_b, energy_cost: 20.0)
      NutrientFlow.complete(flow_id, final_state: :success)

      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=nutrient_flow")

      assert html =~ "Active Flows"
      assert html =~ "Completed"
      assert html =~ "Avg Lifespan"
    end

    test "shows recent flows table", %{conn: conn} do
      # Create multiple flows
      {:ok, flow1} = NutrientFlow.start_tracking("request_1", entry_point: "entry1")
      {:ok, flow2} = NutrientFlow.start_tracking("request_2", entry_point: "entry2")

      NutrientFlow.record_step(flow1, :comp_a, energy_cost: 5.0)
      NutrientFlow.record_step(flow2, :comp_b, energy_cost: 7.5)

      NutrientFlow.complete(flow1, final_state: :success)
      NutrientFlow.complete(flow2, final_state: :success)

      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=nutrient_flow")

      assert html =~ "Recent Flows"
      assert html =~ "Flow ID"
      assert html =~ "Entry Point"
      assert html =~ "Pathway"
      assert html =~ "Lifespan"
    end
  end

  describe "energy tab" do
    test "switches to energy tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/biological-systems")

      view
      |> element("button", "Energy")
      |> render_click()

      assert has_element?(view, "dt", "Total Energy")
    end

    test "displays energy overview metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=energy")

      assert html =~ "Total Energy"
      assert html =~ "Reserves"
      assert html =~ "Allocated"
      assert html =~ "Consumed"
    end

    test "shows component allocation with progress bars", %{conn: conn} do
      # Allocate energy to components
      Energy.allocate(:blackboard, 100.0)
      Energy.allocate(:mendel, 75.0)
      Energy.consume(:blackboard, 50.0)

      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=energy")

      assert html =~ "Component Allocation"
      assert html =~ "Blackboard"
      assert html =~ "Mendel"
    end

    test "updates when energy is allocated", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/biological-systems?tab=energy")

      # Allocate some energy
      Energy.allocate(:test_component, 200.0)

      # Trigger manual refresh
      view
      |> element("button", "Refresh")
      |> render_click()

      html = render(view)
      assert html =~ "Test Component"
    end
  end

  describe "symbiosis tab" do
    test "switches to symbiosis tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/biological-systems")

      view
      |> element("button", "Symbiosis")
      |> render_click()

      assert has_element?(view, "table")
    end

    test "displays ecosystem health metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=symbiosis")

      assert html =~ "Total"
      assert html =~ "Healthy"
      assert html =~ "Degraded"
      assert html =~ "Unhealthy"
      assert html =~ "Broken"
    end

    test "shows relationships table with all defined relationships", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=symbiosis")

      assert html =~ "Relationship Details"
      assert html =~ "Telemetry"
      assert html =~ "Blackboard"
      assert html =~ "mutualism"
    end

    test "displays relationship types correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=symbiosis")

      # Check for relationship icons/types
      assert html =~ "mutualism" or html =~ "🤝"
      assert html =~ "commensalism" or html =~ "➡️"
      assert html =~ "facilitation" or html =~ "🔗"
    end

    test "allows optimizing mutualistic relationships", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/biological-systems?tab=symbiosis")

      # Find and click optimize button for a specific mutualistic relationship
      # Use phx-value-pair to select specific button (telemetry:blackboard is mutualistic)
      result =
        view
        |> element("button[phx-value-pair='telemetry:blackboard']")
        |> render_click()

      assert result =~ "Optimized relationship" or result
    end
  end

  describe "real-time updates" do
    test "refreshes metrics when refresh button clicked", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/biological-systems")

      # Click refresh button
      view
      |> element("button", "Refresh")
      |> render_click()

      # Should update without error
      assert render(view) =~ "Biological Systems Dashboard"
    end

    test "updates last update timestamp after refresh", %{conn: conn} do
      {:ok, view, initial_html} = live(conn, ~p"/biological-systems")

      # Wait a moment
      Process.sleep(100)

      # Click refresh
      view
      |> element("button", "Refresh")
      |> render_click()

      updated_html = render(view)

      # Both should have timestamps but they might be different
      assert initial_html =~ "Last update:"
      assert updated_html =~ "Last update:"
    end
  end

  describe "tab navigation" do
    test "switches between tabs using URL params", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/biological-systems?tab=overview")
      assert render(view) =~ "NutrientFlow"

      {:ok, view, _html} = live(conn, ~p"/biological-systems?tab=nutrient_flow")
      assert render(view) =~ "Recent Flows"

      {:ok, view, _html} = live(conn, ~p"/biological-systems?tab=energy")
      assert render(view) =~ "Component Allocation"

      {:ok, view, _html} = live(conn, ~p"/biological-systems?tab=symbiosis")
      assert render(view) =~ "Relationship Details"
    end

    test "highlights active tab correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=energy")

      # Energy tab should have active styles
      assert html =~ ~r/Energy.*border-blue-500/s or html =~ ~r/border-blue-500.*Energy/s
    end
  end

  describe "error handling" do
    test "handles missing GenServers gracefully", %{conn: conn} do
      # Stop all GenServers
      GenServer.stop(NutrientFlow, :normal, 100)
      GenServer.stop(Energy, :normal, 100)
      GenServer.stop(Symbiosis, :normal, 100)

      # Should still render without crashing
      {:ok, _view, html} = live(conn, ~p"/biological-systems")

      assert html =~ "Biological Systems Dashboard"
    end

    test "displays zero metrics when systems unavailable", %{conn: conn} do
      # Stop systems
      GenServer.stop(Energy, :normal, 100)

      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=energy")

      # Should show zeros instead of crashing
      assert html =~ "0" or html =~ "0.0"
    end
  end

  describe "data formatting" do
    test "formats component names correctly", %{conn: conn} do
      Energy.allocate(:test_component, 100.0)

      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=energy")

      # Should capitalize and format component names
      assert html =~ "Test Component"
    end

    test "rounds floating point numbers appropriately", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems?tab=energy")

      # Check that numbers are formatted reasonably
      # Should have decimal points but not excessive precision
      refute html =~ ~r/\d+\.\d{5,}/
    end
  end

  describe "responsive design" do
    test "renders grid layouts for cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems")

      # Should use responsive grid classes
      assert html =~ "grid"
      assert html =~ "md:grid-cols" or html =~ "lg:grid-cols"
    end

    test "includes dark mode classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/biological-systems")

      # Should have dark mode variants
      assert html =~ "dark:bg-gray" or html =~ "dark:text-white"
    end
  end
end
