[38;2;248;248;242mdefmodule PrismaticWeb.ArcherSupreme.MultiAgentCoordinationLiveTest do[0m
[38;2;248;248;242m  @moduledoc """[0m
[38;2;248;248;242m  Tests for MultiAgentCoordinationLive - Multi-Agent Coordination Dashboard.[0m

[38;2;248;248;242m  Tests mount, rendering, agent selection, phase filtering, and coordination.[0m
[38;2;248;248;242m  Verified against actual source code: handle_event/3 implementations,[0m
[38;2;248;248;242m  render/1 template with phase filter buttons, agent network canvas,[0m
[38;2;248;248;242m  coordination metrics, and communication flows table.[0m
[38;2;248;248;242m  """[0m

[38;2;248;248;242m  use PrismaticWeb.ConnCase, async: false[0m

[38;2;248;248;242m  setup :register_and_log_in_user[0m

[38;2;248;248;242m  import Phoenix.LiveViewTest[0m

[38;2;248;248;242m  describe "mount/3" do[0m
[38;2;248;248;242m    test "renders multi-agent coordination dashboard", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "Multi-Agent Coordination"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "sets page title", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert page_title(view) =~ "Multi-Agent Coordination"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays breadcrumbs with Home, ARCHER SUPREME, and Multi-Agent Coordination", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "Home"[0m
[38;2;248;248;242m      assert html =~ "ARCHER SUPREME"[0m
[38;2;248;248;242m      assert html =~ "Multi-Agent Coordination"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows Refresh button", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert has_element?(view, "button", "Refresh")[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays live status indicator with 1.5-second interval", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "Live network updates every 1.5 seconds"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays phase filter buttons", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "All Phases"[0m
[38;2;248;248;242m      assert html =~ "Reconnaissance"[0m
[38;2;248;248;242m      assert html =~ "Tactical"[0m
[38;2;248;248;242m      assert html =~ "Specialist"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays coordination metrics cards", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "Total Agents"[0m
[38;2;248;248;242m      assert html =~ "Active Agents"[0m
[38;2;248;248;242m      assert html =~ "Tasks Completed"[0m
[38;2;248;248;242m      assert html =~ "Communication Efficiency"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays communication flows table with correct headers", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "Recent Communication Flows"[0m
[38;2;248;248;242m      assert html =~ "From"[0m
[38;2;248;248;242m      assert html =~ "To"[0m
[38;2;248;248;242m      assert html =~ "Message Type"[0m
[38;2;248;248;242m      assert html =~ "Size"[0m
[38;2;248;248;242m      assert html =~ "Timestamp"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "has agent network visualization canvas with phx-hook", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "agent-network-canvas"[0m
[38;2;248;248;242m      assert html =~ "AgentNetworkVisualization"[0m
[38;2;248;248;242m      assert html =~ "Agent Network Topology"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows default agent selection prompt", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "Click on an agent in the network to view details"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays network legend with phase colors", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "bg-blue-500"[0m
[38;2;248;248;242m      assert html =~ "bg-purple-500"[0m
[38;2;248;248;242m      assert html =~ "bg-green-500"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "handle_event - refresh" do[0m
[38;2;248;248;242m    test "refresh button updates the page and shows flash", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> element("button", "Refresh")[0m
[38;2;248;248;242m        |> render_click()[0m

[38;2;248;248;242m      assert html =~ "Agent network refreshed"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "handle_event - phase filter" do[0m
[38;2;248;248;242m    test "filtering by All Phases", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> element("button", "All Phases")[0m
[38;2;248;248;242m        |> render_click()[0m

[38;2;248;248;242m      assert html =~ "Multi-Agent Coordination"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "filtering by Reconnaissance phase", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> element("button", "Reconnaissance")[0m
[38;2;248;248;242m        |> render_click()[0m

[38;2;248;248;242m      assert html =~ "Multi-Agent Coordination"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "filtering by Tactical phase", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> element("button", "Tactical")[0m
[38;2;248;248;242m        |> render_click()[0m

[38;2;248;248;242m      assert html =~ "Multi-Agent Coordination"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "filtering by Specialist phase", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      html =[0m
[38;2;248;248;242m        view[0m
[38;2;248;248;242m        |> element("button", "Specialist")[0m
[38;2;248;248;242m        |> render_click()[0m

[38;2;248;248;242m      assert html =~ "Multi-Agent Coordination"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "active filter gets highlighted with bg-blue-600", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      html = render(view)[0m

[38;2;248;248;242m      # Default filter is :all, so All Phases button should have bg-blue-600[0m
[38;2;248;248;242m      assert html =~ "bg-blue-600"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "rendering - dark theme and responsiveness" do[0m
[38;2;248;248;242m    test "uses dark theme with bg-gray-950", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "bg-gray-950"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "uses responsive layout classes", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "sm:"[0m
[38;2;248;248;242m      assert html =~ "md:"[0m
[38;2;248;248;242m      assert html =~ "lg:"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "has aria-label for breadcrumb navigation", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "aria-label=\"Breadcrumb\""[0m
[38;2;248;248;242m      assert html =~ "aria-current=\"page\""[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "uses max-w-7xl container width", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "max-w-7xl"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "uses 3-column grid layout", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "lg:grid-cols-3"[0m
[38;2;248;248;242m      assert html =~ "lg:col-span-2"[0m
[38;2;248;248;242m      assert html =~ "lg:col-span-1"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "description text is present", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "Real-time visualization of agent network topology"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "metrics use 4-column grid on large screens", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m

[38;2;248;248;242m      assert html =~ "lg:grid-cols-4"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "performance" do[0m
[38;2;248;248;242m    test "page loads within 500ms", %{conn: conn} do[0m
[38;2;248;248;242m      start_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m      {:ok, _view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")[0m
[38;2;248;248;242m      load_time = System.monotonic_time(:millisecond) - start_time[0m

[38;2;248;248;242m      assert load_time < 500,[0m
[38;2;248;248;242m             "Multi-Agent Coordination took #{load_time}ms, expected < 500ms"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m
[38;2;248;248;242mend[0m
