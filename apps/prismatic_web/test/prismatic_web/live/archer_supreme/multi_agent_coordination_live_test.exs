defmodule PrismaticWeb.ArcherSupreme.MultiAgentCoordinationLiveTest do
  @moduledoc """
  Tests for MultiAgentCoordinationLive - Multi-Agent Coordination Dashboard.

  Tests mount, rendering, agent selection, phase filtering, and coordination.
  Verified against actual source code: handle_event/3 implementations,
  render/1 template with phase filter buttons, agent network canvas,
  coordination metrics, and communication flows table.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders multi-agent coordination dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Multi-Agent Coordination"
    end

    test "sets page title", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert page_title(view) =~ "Multi-Agent Coordination"
    end

    test "displays breadcrumbs with Home, ARCHER SUPREME, and Multi-Agent Coordination", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Home"
      assert html =~ "ARCHER SUPREME"
      assert html =~ "Multi-Agent Coordination"
    end

    test "shows Refresh button", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert has_element?(view, "button", "Refresh")
    end

    test "displays live status indicator with 1.5-second interval", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Live network updates every 1.5 seconds"
    end

    test "displays phase filter buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "All Phases"
      assert html =~ "Reconnaissance"
      assert html =~ "Tactical"
      assert html =~ "Specialist"
    end

    test "displays coordination metrics cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Total Agents"
      assert html =~ "Active Agents"
      assert html =~ "Tasks Completed"
      assert html =~ "Communication Efficiency"
    end

    test "displays communication flows table with correct headers", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Recent Communication Flows"
      assert html =~ "From"
      assert html =~ "To"
      assert html =~ "Message Type"
      assert html =~ "Size"
      assert html =~ "Timestamp"
    end

    test "has agent network visualization canvas with phx-hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "agent-network-canvas"
      assert html =~ "AgentNetworkVisualization"
      assert html =~ "Agent Network Topology"
    end

    test "shows default agent selection prompt", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Click on an agent in the network to view details"
    end

    test "displays network legend with phase colors", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "bg-blue-500"
      assert html =~ "bg-purple-500"
      assert html =~ "bg-green-500"
    end
  end

  describe "handle_event - refresh" do
    test "refresh button updates the page and shows flash", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      html =
        view
        |> element("button", "Refresh")
        |> render_click()

      assert html =~ "Agent network refreshed"
    end
  end

  describe "handle_event - phase filter" do
    test "filtering by All Phases", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      html =
        view
        |> element("button", "All Phases")
        |> render_click()

      assert html =~ "Multi-Agent Coordination"
    end

    test "filtering by Reconnaissance phase", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      html =
        view
        |> element("button", "Reconnaissance")
        |> render_click()

      assert html =~ "Multi-Agent Coordination"
    end

    test "filtering by Tactical phase", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      html =
        view
        |> element("button", "Tactical")
        |> render_click()

      assert html =~ "Multi-Agent Coordination"
    end

    test "filtering by Specialist phase", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      html =
        view
        |> element("button", "Specialist")
        |> render_click()

      assert html =~ "Multi-Agent Coordination"
    end

    test "active filter gets highlighted with bg-blue-600", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      html = render(view)

      # Default filter is :all, so All Phases button should have bg-blue-600
      assert html =~ "bg-blue-600"
    end
  end

  describe "rendering - dark theme and responsiveness" do
    test "uses dark theme with bg-gray-950", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "bg-gray-950"
    end

    test "uses responsive layout classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "sm:"
      assert html =~ "md:"
      assert html =~ "lg:"
    end

    test "has aria-label for breadcrumb navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "aria-label=\"Breadcrumb\""
      assert html =~ "aria-current=\"page\""
    end

    test "uses max-w-7xl container width", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "max-w-7xl"
    end

    test "uses 3-column grid layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "lg:grid-cols-3"
      assert html =~ "lg:col-span-2"
      assert html =~ "lg:col-span-1"
    end

    test "description text is present", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Real-time visualization of agent network topology"
    end

    test "metrics use 4-column grid on large screens", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "lg:grid-cols-4"
    end
  end

  describe "performance" do
    test "page loads within 500ms", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")
      load_time = System.monotonic_time(:millisecond) - start_time

      assert load_time < 500,
             "Multi-Agent Coordination took #{load_time}ms, expected < 500ms"
    end
  end
end
