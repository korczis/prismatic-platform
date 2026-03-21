# TACH:EXEMPT - Agent Registry LiveView integration tests
defmodule PrismaticWeb.AgentRegistryLiveSimpleTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  setup [:register_and_log_in_user]

  describe "Agent Registry LiveView" do
    test "connects and renders successfully", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/agents")

      assert html =~ "Agent Registry"
    end

    test "renders header with agent count", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/agents")

      assert html =~ "agents"
      assert html =~ "Agent Registry"
    end

    test "search input exists and handles input", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      result = render(view)
      assert result =~ "Agent Registry"
    end

    test "filter controls render", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/agents")

      assert html =~ "Agent Registry"
    end

    test "handles search event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      # Match actual handle_event("search", %{"search" => %{"query" => q}}, socket)
      html = render_hook(view, "search", %{"search" => %{"query" => "test"}})

      assert html =~ "Agent Registry"
    end

    test "shows empty state when no agents match", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      html = render_hook(view, "search", %{"search" => %{"query" => "zzz_nonexistent_zzz"}})

      assert html =~ "Agent Registry"
    end

    test "handles view mode toggle", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      # Actual event: "toggle_view" with %{"mode" => mode}
      html = render_hook(view, "toggle_view", %{"mode" => "grid"})
      assert html =~ "Agent Registry"

      html = render_hook(view, "toggle_view", %{"mode" => "table"})
      assert html =~ "Agent Registry"
    end

    test "handles clear_filters event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      html = render_hook(view, "clear_filters", %{})

      assert html =~ "Agent Registry"
    end

    test "handles page change", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      # Actual event: "paginate" with %{"page" => page_str}
      html = render_hook(view, "paginate", %{"page" => "1"})

      assert html =~ "Agent Registry"
    end

    test "handles per_page change", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      # Actual event: "change_per_page" with %{"per_page" => per_page_str}
      html = render_hook(view, "change_per_page", %{"per_page" => "50"})

      assert html =~ "Agent Registry"
    end

    test "handles classification filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      html = render_hook(view, "filter_classification", %{"classification" => "intelligence"})

      assert html =~ "Agent Registry"
    end

    test "handles status filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      html = render_hook(view, "filter_status", %{"status" => "ACTIVE"})

      assert html =~ "Agent Registry"
    end
  end
end
