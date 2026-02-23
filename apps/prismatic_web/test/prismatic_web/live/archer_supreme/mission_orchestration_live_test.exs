defmodule PrismaticWeb.ArcherSupreme.MissionOrchestrationLiveTest do
  @moduledoc """
  Tests for MissionOrchestrationLive - Mission Orchestration Dashboard.

  Tests mount, rendering, event handlers, and real-time updates.
  Verified against actual source code: handle_event/3 implementations,
  render/1 template, and mount/3 assigns.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders mission orchestration dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Mission Orchestration"
    end

    test "also accessible at /hub/archer-supreme", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme")

      assert html =~ "Mission Orchestration"
    end

    test "sets page title", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert page_title(view) =~ "ARCHER SUPREME Mission Orchestration"
    end

    test "displays breadcrumbs with Home, ARCHER SUPREME, and Mission Orchestration", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Home"
      assert html =~ "ARCHER SUPREME"
      assert html =~ "Mission Orchestration"
    end

    test "shows Refresh and Start New Mission buttons", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert has_element?(view, "button", "Refresh")
      assert has_element?(view, "button", "Start New Mission")
    end

    test "displays live status indicator with 2-second interval", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Live updates every 2 seconds"
    end

    test "displays live metrics cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Agents Deployed"
      assert html =~ "Operations Executed"
      assert html =~ "Warnings Eliminated"
      assert html =~ "Avg. Confidence"
    end

    test "displays mission history table headers", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Mission History"
      assert html =~ "Mission ID"
      assert html =~ "Objective"
      assert html =~ "Type"
      assert html =~ "Status"
      assert html =~ "Duration"
      assert html =~ "Result"
    end

    test "shows no active mission message when none is running", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "No Active Mission"
      assert html =~ "Start a new mission to see real-time orchestration progress"
    end
  end

  describe "handle_event - refresh" do
    test "refresh button updates metrics and shows flash", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      html =
        view
        |> element("button", "Refresh")
        |> render_click()

      assert html =~ "Mission data refreshed"
    end
  end

  describe "handle_event - mission modal" do
    test "show_mission_modal opens the modal with form", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      html =
        view
        |> element("button", "Start New Mission")
        |> render_click()

      # Modal should now be visible with form elements
      assert html =~ "Mission Objective"
      assert html =~ "Mission Type"
      assert html =~ "Quality Gate Recovery"
      assert html =~ "Technical Debt Elimination"
      assert html =~ "Crisis Recovery"
      assert html =~ "Ecosystem Evolution"
      assert html =~ "Impossible Debugging"
      assert has_element?(view, "form[phx-submit='start_mission']")
    end

    test "hide_mission_modal via Cancel button closes the modal", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      # Open modal first
      view
      |> element("button", "Start New Mission")
      |> render_click()

      # Close modal via Cancel button
      html =
        view
        |> element("button", "Cancel")
        |> render_click()

      # Modal should be closed - form should no longer be visible
      refute html =~ "Mission Objective"
      assert html =~ "Mission Orchestration"
    end
  end

  describe "handle_event - start_mission" do
    test "submitting mission form starts a mission and closes modal", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      # Open modal
      view
      |> element("button", "Start New Mission")
      |> render_click()

      # Submit the form
      html =
        view
        |> form("form[phx-submit='start_mission']", %{
          "objective" => "Eliminate all compilation warnings",
          "mission_type" => "quality_gate_recovery"
        })
        |> render_submit()

      # Modal should close and mission should start
      assert html =~ "Starting ARCHER SUPREME mission"
      assert html =~ "Active Mission"
      assert html =~ "Eliminate all compilation warnings"
    end

    test "mission form with different types", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      view
      |> element("button", "Start New Mission")
      |> render_click()

      html =
        view
        |> form("form[phx-submit='start_mission']", %{
          "objective" => "Fix critical debt",
          "mission_type" => "technical_debt_elimination"
        })
        |> render_submit()

      assert html =~ "Starting ARCHER SUPREME mission"
      assert html =~ "Fix critical debt"
    end
  end

  describe "active mission display" do
    test "active mission shows progress and cancel button", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      # Start a mission
      view
      |> element("button", "Start New Mission")
      |> render_click()

      view
      |> form("form[phx-submit='start_mission']", %{
        "objective" => "Test mission",
        "mission_type" => "quality_gate_recovery"
      })
      |> render_submit()

      html = render(view)

      assert html =~ "Active Mission"
      assert html =~ "Test mission"
      assert html =~ "Cancel Mission"
      assert html =~ "Phase"
      assert html =~ "Overall Progress"
    end
  end

  describe "rendering - dark theme and responsiveness" do
    test "uses dark theme with bg-gray-950", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "bg-gray-950"
    end

    test "uses responsive layout classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "sm:"
      assert html =~ "md:"
      assert html =~ "lg:"
    end

    test "has aria-label for breadcrumb navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "aria-label=\"Breadcrumb\""
      assert html =~ "aria-current=\"page\""
    end

    test "uses max-w-7xl container width", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "max-w-7xl"
    end

    test "metrics use grid layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "grid-cols-1"
      assert html =~ "lg:grid-cols-4"
    end

    test "description text is present", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Real-time monitoring and control for impossible mission execution"
    end
  end

  describe "performance" do
    test "page loads within 500ms", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")
      load_time = System.monotonic_time(:millisecond) - start_time

      assert load_time < 500,
             "Mission Orchestration took #{load_time}ms, expected < 500ms"
    end
  end
end
