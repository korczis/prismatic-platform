[38;2;248;248;242mdefmodule PrismaticWeb.ArcherSupreme.MissionOrchestrationLiveTest do[0m
[38;2;248;248;242m  @moduledoc """[0m
[38;2;248;248;242m  Tests for MissionOrchestrationLive - Mission Orchestration Dashboard.[0m

[38;2;248;248;242m  Tests mount, rendering, event handlers, and real-time updates.[0m
[38;2;248;248;242m  Verified against actual source code: handle_event/3 implementations,[0m
[38;2;248;248;242m  render/1 template, and mount/3 assigns.[0m
[38;2;248;248;242m  """[0m

[38;2;248;248;242m  use PrismaticWeb.ConnCase, async: false[0m

[38;2;248;248;242m  setup :register_and_log_in_user[0m

[38;2;248;248;242m  import Phoenix.LiveViewTest[0m

[38;2;248;248;242m  describe "mount/3" do[0m
[38;2;248;248;242m    test "renders mission orchestration dashboard", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "Mission Orchestration"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "also accessible at /hub/archer-supreme", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme")[0m

[38;2;248;248;242m      assert html =~ "Mission Orchestration"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "sets page title", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert page_title(view) =~ "ARCHER SUPREME Mission Orchestration"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays breadcrumbs with Home, ARCHER SUPREME, and Mission Orchestration", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "Home"[0m
[38;2;248;248;242m      assert html =~ "ARCHER SUPREME"[0m
[38;2;248;248;242m      assert html =~ "Mission Orchestration"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows Refresh and Start New Mission buttons", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert has_element?(view, "button", "Refresh")[0m
[38;2;248;248;242m      assert has_element?(view, "button", "Start New Mission")[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays live status indicator with 2-second interval", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "Live updates every 2 seconds"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays live metrics cards", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "Agents Deployed"[0m
[38;2;248;248;242m      assert html =~ "Operations Executed"[0m
[38;2;248;248;242m      assert html =~ "Warnings Eliminated"[0m
[38;2;248;248;242m      assert html =~ "Avg. Confidence"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays mission history table headers", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "Mission History"[0m
[38;2;248;248;242m      assert html =~ "Mission ID"[0m
[38;2;248;248;242m      assert html =~ "Objective"[0m
[38;2;248;248;242m      assert html =~ "Type"[0m
[38;2;248;248;242m      assert html =~ "Status"[0m
[38;2;248;248;242m      assert html =~ "Duration"[0m
[38;2;248;248;242m      assert html =~ "Result"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows no active mission message when none is running", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "No Active Mission"[0m
[38;2;248;248;242m      assert html =~ "Start a new mission to see real-time orchestration progress"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "handle_event - refresh" do[0m
[38;2;248;248;242m    test "refresh button updates metrics and shows flash", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> element("button", "Refresh")[0m
[38;2;248;248;242m        |> render_click()[0m

[38;2;248;248;242m      assert html =~ "Mission data refreshed"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "handle_event - mission modal" do[0m
[38;2;248;248;242m    test "show_mission_modal opens the modal with form", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> element("button", "Start New Mission")[0m
[38;2;248;248;242m        |> render_click()[0m

[38;2;248;248;242m      # Modal should now be visible with form elements[0m
[38;2;248;248;242m      assert html =~ "Mission Objective"[0m
[38;2;248;248;242m      assert html =~ "Mission Type"[0m
[38;2;248;248;242m      assert html =~ "Quality Gate Recovery"[0m
[38;2;248;248;242m      assert html =~ "Technical Debt Elimination"[0m
[38;2;248;248;242m      assert html =~ "Crisis Recovery"[0m
[38;2;248;248;242m      assert html =~ "Ecosystem Evolution"[0m
[38;2;248;248;242m      assert html =~ "Impossible Debugging"[0m
[38;2;248;248;242m      assert has_element?(view, "form[phx-submit='start_mission']")[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "hide_mission_modal via Cancel button closes the modal", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      # Open modal first[0m
[38;2;248;248;242m      view[0m
[38;2;248;248;242m      |> element("button", "Start New Mission")[0m
[38;2;248;248;242m      |> render_click()[0m

[38;2;248;248;242m      # Close modal via Cancel button[0m
[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> element("button", "Cancel")[0m
[38;2;248;248;242m        |> render_click()[0m

[38;2;248;248;242m      # Modal should be closed - form should no longer be visible[0m
[38;2;248;248;242m      refute html =~ "Mission Objective"[0m
[38;2;248;248;242m      assert html =~ "Mission Orchestration"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "handle_event - start_mission" do[0m
[38;2;248;248;242m    test "submitting mission form starts a mission and closes modal", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      # Open modal[0m
[38;2;248;248;242m      view[0m
[38;2;248;248;242m      |> element("button", "Start New Mission")[0m
[38;2;248;248;242m      |> render_click()[0m

[38;2;248;248;242m      # Submit the form[0m
[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> form("form[phx-submit='start_mission']", %{[0m
[38;2;248;248;242m          "objective" => "Eliminate all compilation warnings",[0m
[38;2;248;248;242m          "mission_type" => "quality_gate_recovery"[0m
[38;2;248;248;242m        })[0m
[38;2;248;248;242m        |> render_submit()[0m

[38;2;248;248;242m      # Modal should close and mission should start[0m
[38;2;248;248;242m      assert html =~ "Starting ARCHER SUPREME mission"[0m
[38;2;248;248;242m      assert html =~ "Active Mission"[0m
[38;2;248;248;242m      assert html =~ "Eliminate all compilation warnings"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "mission form with different types", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      view[0m
[38;2;248;248;242m      |> element("button", "Start New Mission")[0m
[38;2;248;248;242m      |> render_click()[0m

[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> form("form[phx-submit='start_mission']", %{[0m
[38;2;248;248;242m          "objective" => "Fix critical debt",[0m
[38;2;248;248;242m          "mission_type" => "technical_debt_elimination"[0m
[38;2;248;248;242m        })[0m
[38;2;248;248;242m        |> render_submit()[0m

[38;2;248;248;242m      assert html =~ "Starting ARCHER SUPREME mission"[0m
[38;2;248;248;242m      assert html =~ "Fix critical debt"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "active mission display" do[0m
[38;2;248;248;242m    test "active mission shows progress and cancel button", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      # Start a mission[0m
[38;2;248;248;242m      view[0m
[38;2;248;248;242m      |> element("button", "Start New Mission")[0m
[38;2;248;248;242m      |> render_click()[0m

[38;2;248;248;242m      view[0m
[38;2;248;248;242m      |> form("form[phx-submit='start_mission']", %{[0m
[38;2;248;248;242m        "objective" => "Test mission",[0m
[38;2;248;248;242m        "mission_type" => "quality_gate_recovery"[0m
[38;2;248;248;242m      })[0m
[38;2;248;248;242m      |> render_submit()[0m

[38;2;248;248;242m      html = render(view)[0m

[38;2;248;248;242m      assert html =~ "Active Mission"[0m
[38;2;248;248;242m      assert html =~ "Test mission"[0m
[38;2;248;248;242m      assert html =~ "Cancel Mission"[0m
[38;2;248;248;242m      assert html =~ "Phase"[0m
[38;2;248;248;242m      assert html =~ "Overall Progress"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "rendering - dark theme and responsiveness" do[0m
[38;2;248;248;242m    test "uses dark theme with bg-gray-950", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "bg-gray-950"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "uses responsive layout classes", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "sm:"[0m
[38;2;248;248;242m      assert html =~ "md:"[0m
[38;2;248;248;242m      assert html =~ "lg:"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "has aria-label for breadcrumb navigation", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "aria-label=\"Breadcrumb\""[0m
[38;2;248;248;242m      assert html =~ "aria-current=\"page\""[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "uses max-w-7xl container width", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "max-w-7xl"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "metrics use grid layout", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "grid-cols-1"[0m
[38;2;248;248;242m      assert html =~ "lg:grid-cols-4"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "description text is present", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m

[38;2;248;248;242m      assert html =~ "Real-time monitoring and control for impossible mission execution"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "performance" do[0m
[38;2;248;248;242m    test "page loads within 500ms", %{conn: conn} do[0m
[38;2;248;248;242m      start_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m      {:ok, _view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")[0m
[38;2;248;248;242m      load_time = System.monotonic_time(:millisecond) - start_time[0m

[38;2;248;248;242m      assert load_time < 500,[0m
[38;2;248;248;242m             "Mission Orchestration took #{load_time}ms, expected < 500ms"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m
[38;2;248;248;242mend[0m
