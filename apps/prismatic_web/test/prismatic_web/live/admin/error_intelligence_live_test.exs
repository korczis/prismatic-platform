defmodule PrismaticWeb.Admin.ErrorIntelligenceLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "ErrorIntelligenceLive" do
    test "renders the dashboard page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/error-intelligence")
      assert html =~ "Error Intelligence"
      assert html =~ "Real-time frontend"
    end

    test "displays summary stats", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/error-intelligence")
      assert html =~ "Open"
      assert html =~ "Acknowledged"
      assert html =~ "Resolved (24h)"
      assert html =~ "Events (24h)"
    end

    test "displays filter controls", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/error-intelligence")
      assert html =~ "Status"
      assert html =~ "Severity"
      assert html =~ "Source"
      assert html =~ "Search"
    end

    test "handles refresh event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-intelligence")

      html = render_click(view, "refresh")
      assert html =~ "Error Intelligence"
    end

    test "handles filter_status event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-intelligence")

      html = render_change(view, "filter_status", %{"status" => "resolved"})
      assert html =~ "Error Intelligence"
    end

    test "handles filter_severity event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-intelligence")

      html = render_change(view, "filter_severity", %{"severity" => "critical"})
      assert html =~ "Error Intelligence"
    end

    test "handles filter_source event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-intelligence")

      html = render_change(view, "filter_source", %{"source" => "frontend_js"})
      assert html =~ "Error Intelligence"
    end

    test "handles search event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-intelligence")

      html = render_change(view, "search", %{"query" => "TypeError"})
      assert html =~ "Error Intelligence"
    end

    test "handles select_incident with non-existent ID", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-intelligence")

      html = render_click(view, "select_incident", %{"id" => Ecto.UUID.generate()})
      assert html =~ "Incident not found"
    end

    test "handles error_intelligence_batch event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-intelligence")

      events = [
        %{"message" => "test error 1", "source" => "frontend_js"},
        %{"message" => "test error 2", "source" => "network"}
      ]

      # Should not crash
      render_hook(view, "error_intelligence_batch", %{"events" => events})
    end
  end
end
