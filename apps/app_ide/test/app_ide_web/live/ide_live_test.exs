defmodule AppIdeWeb.IdeLiveTest do
  @moduledoc """
  Tests for the AppIde IDE LiveView.

  Verifies LiveView mount, rendering, workspace selection,
  session management, and UI interaction events.
  """

  use AppIdeWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "GET /ide (workspace selector)" do
    test "mounts successfully and renders workspace selector", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ide")

      assert html =~ "Select Workspace"
      assert html =~ "AppIde"
      assert has_element?(view, "h2", "Select Workspace")
    end

    test "renders configured workspaces as buttons", %{conn: conn} do
      test_workspace = System.tmp_dir!()
      Application.put_env(:app_ide, :workspace_allowlist, [test_workspace])

      {:ok, view, html} = live(conn, "/ide")

      assert html =~ test_workspace
      assert has_element?(view, "button[phx-click='select_workspace']")

      Application.put_env(:app_ide, :workspace_allowlist, [])
    end

    test "renders empty state when no workspaces configured", %{conn: conn} do
      Application.put_env(:app_ide, :workspace_allowlist, [])

      {:ok, _view, html} = live(conn, "/ide")

      assert html =~ "No workspaces configured"
    end

    test "renders page title", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ide")

      assert html =~ "AppIde"
    end
  end

  describe "workspace selection" do
    setup do
      test_workspace = System.tmp_dir!()
      Application.put_env(:app_ide, :workspace_allowlist, [test_workspace])

      on_exit(fn ->
        Application.put_env(:app_ide, :workspace_allowlist, [])
      end)

      %{workspace: test_workspace}
    end

    test "selecting a workspace creates a session and navigates", %{conn: conn, workspace: ws} do
      {:ok, view, _html} = live(conn, "/ide")

      view
      |> element("button[phx-value-workspace='#{ws}']")
      |> render_click()

      # After workspace selection, the view should show IDE layout elements
      html = render(view)
      assert html =~ "Explorer"
      assert html =~ "Terminal"
      assert html =~ "End Session"
    end

    test "selecting workspace not in allowlist shows error", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ide")

      # Send event directly with an unlisted workspace
      result = render_click(view, "select_workspace", %{"workspace" => "/not/allowed"})

      assert result =~ "Workspace not in allowlist"
    end
  end

  describe "IDE session interface" do
    setup %{conn: conn} do
      test_workspace = System.tmp_dir!()
      Application.put_env(:app_ide, :workspace_allowlist, [test_workspace])

      {:ok, view, _html} = live(conn, "/ide")

      view
      |> element("button[phx-value-workspace='#{test_workspace}']")
      |> render_click()

      on_exit(fn ->
        Application.put_env(:app_ide, :workspace_allowlist, [])
      end)

      %{view: view, workspace: test_workspace}
    end

    test "sidebar toggle works", %{view: view} do
      # Click toggle_sidebar
      html = render_click(view, "toggle_sidebar")
      # The sidebar should have collapsed (w-0 class)
      assert html =~ "w-0"

      # Click again to expand
      html = render_click(view, "toggle_sidebar")
      assert html =~ "w-60"
    end

    test "terminal toggle works", %{view: view} do
      # Initially terminal is collapsed (h-32)
      html = render(view)
      assert html =~ "Expand"

      # Click toggle_terminal
      html = render_click(view, "toggle_terminal")
      assert html =~ "Collapse"
      assert html =~ "h-64"

      # Click again to collapse
      html = render_click(view, "toggle_terminal")
      assert html =~ "Expand"
    end

    test "claude panel toggle works", %{view: view} do
      # Initially panel is closed
      html = render(view)
      refute html =~ "Claude Code"

      # Open Claude panel
      html = render_click(view, "toggle_claude_panel")
      assert html =~ "Claude Code"

      # Close it
      html = render_click(view, "toggle_claude_panel")
      refute html =~ "Claude Code"
    end

    test "end session triggers redirect to workspace selector", %{view: view} do
      # push_navigate causes a live_redirect which LiveViewTest captures
      render_click(view, "end_session")
      assert_redirect(view, "/ide")
    end

    test "header shows session ID and workspace", %{view: view, workspace: ws} do
      html = render(view)
      assert html =~ "Session:"
      assert html =~ ws
    end
  end

  describe "root layout renders LiveView prerequisites" do
    test "includes csrf-token meta tag", %{conn: conn} do
      conn = get(conn, "/ide")
      html = html_response(conn, 200)

      assert html =~ "csrf-token"
    end

    test "includes Phoenix CDN script", %{conn: conn} do
      conn = get(conn, "/ide")
      html = html_response(conn, 200)

      assert html =~ "phoenix.min.js"
    end

    test "includes LiveView CDN script", %{conn: conn} do
      conn = get(conn, "/ide")
      html = html_response(conn, 200)

      assert html =~ "phoenix_live_view.min.js"
    end

    test "includes app.js with phx-track-static", %{conn: conn} do
      conn = get(conn, "/ide")
      html = html_response(conn, 200)

      assert html =~ "phx-track-static"
      assert html =~ "/assets/app.js"
    end

    test "includes connection state CSS", %{conn: conn} do
      conn = get(conn, "/ide")
      html = html_response(conn, 200)

      assert html =~ "phx-disconnected"
      assert html =~ "phx-loading"
    end
  end
end
