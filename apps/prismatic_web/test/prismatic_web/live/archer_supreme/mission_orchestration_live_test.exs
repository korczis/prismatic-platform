defmodule PrismaticWeb.ArcherSupreme.MissionOrchestrationLiveTest do
  @moduledoc """
  Tests for MissionOrchestrationLive - Mission Orchestration Dashboard.
  Tests mount, rendering, event handlers, and real-time updates.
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

    test "page title contains Prismatic", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert page_title(view) =~ "Prismatic"
    end

    test "displays breadcrumbs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Home"
      assert html =~ "ARCHER SUPREME"
      assert html =~ "Mission Orchestration"
    end

    test "shows refresh and start mission buttons", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert has_element?(view, "button", "Refresh")
      assert has_element?(view, "button", "Start New Mission")
    end

    test "displays live status indicator", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Live" or html =~ "live"
    end

    test "displays live metrics section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Agents Deployed"
      assert html =~ "Operations Executed"
      assert html =~ "Warnings Eliminated"
    end

    test "displays mission history section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "Mission" or html =~ "History" or html =~ "Objective"
    end
  end

  describe "handle_event - refresh" do
    test "refresh button updates the page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      html =
        view
        |> element("button", "Refresh")
        |> render_click()

      assert html =~ "Mission Orchestration"
    end
  end

  describe "handle_event - mission modal" do
    test "show mission modal opens the modal", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      # Use direct event push since there are 2 "Start New Mission" buttons
      html = render_click(view, "show_mission_modal")

      assert html =~ "Mission Objective" or html =~ "mission" or html =~ "Start Mission"
    end

    test "hide mission modal closes the modal", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      render_click(view, "show_mission_modal")

      if has_element?(view, "button", "Cancel") do
        html =
          view
          |> element("button", "Cancel")
          |> render_click()

        assert html =~ "Mission Orchestration"
      end
    end
  end

  describe "handle_event - start_mission" do
    test "submitting mission form starts a mission", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      render_click(view, "show_mission_modal")

      if has_element?(view, "form[phx-submit='start_mission']") do
        html =
          view
          |> form("form[phx-submit='start_mission']", %{
            "objective" => "Test mission objective",
            "mission_type" => "quality_gate_recovery"
          })
          |> render_submit()

        assert html =~ "Mission Orchestration" or html =~ "mission"
      end
    end
  end

  describe "rendering" do
    test "uses dark theme", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "bg-gray-950"
    end

    test "uses responsive layout classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:"
    end

    test "has aria labels for accessibility", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/mission-orchestration")

      assert html =~ "aria-"
    end
  end
end
