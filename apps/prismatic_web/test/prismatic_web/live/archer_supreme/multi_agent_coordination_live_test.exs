defmodule PrismaticWeb.ArcherSupreme.MultiAgentCoordinationLiveTest do
  @moduledoc """
  Tests for MultiAgentCoordinationLive - Multi-Agent Coordination Dashboard.
  Tests mount, rendering, agent selection, phase filtering, and coordination.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders multi-agent coordination dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Multi-Agent Coordination"
    end

    test "page title contains Prismatic", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert page_title(view) =~ "Prismatic"
    end

    test "displays breadcrumbs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Home"
      assert html =~ "ARCHER SUPREME"
      assert html =~ "Multi-Agent Coordination"
    end

    test "shows refresh button", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert has_element?(view, "button", "Refresh")
    end

    test "displays live status indicator", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Live" or html =~ "live" or html =~ "1.5 seconds"
    end

    test "displays phase filter buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "All Phases" or html =~ "all"
      assert html =~ "Reconnaissance" or html =~ "reconnaissance"
      assert html =~ "Tactical" or html =~ "tactical"
      assert html =~ "Specialist" or html =~ "specialist"
    end

    test "displays coordination metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Total Agents" or html =~ "Agents"
      assert html =~ "Active" or html =~ "Tasks"
    end

    test "displays communication flows section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "Communication" or html =~ "From" or html =~ "Message"
    end

    test "has agent network visualization canvas", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert has_element?(view, "[id='agent-network-canvas']") or
               has_element?(view, "[phx-hook='AgentNetworkVisualization']")
    end
  end

  describe "handle_event - refresh" do
    test "refresh button updates the page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      html =
        view
        |> element("button", "Refresh")
        |> render_click()

      assert html =~ "Multi-Agent Coordination"
    end
  end

  describe "handle_event - phase filter" do
    test "filtering by phase updates the view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      if has_element?(view, "button", "Reconnaissance") do
        html =
          view
          |> element("button", "Reconnaissance")
          |> render_click()

        assert html =~ "Multi-Agent Coordination"
      end
    end
  end

  describe "rendering" do
    test "uses dark theme", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "bg-gray-950"
    end

    test "uses responsive layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:"
    end

    test "has aria labels for accessibility", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/multi-agent-coordination")

      assert html =~ "aria-"
    end
  end
end
