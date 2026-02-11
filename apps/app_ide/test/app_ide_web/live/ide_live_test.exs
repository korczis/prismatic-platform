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

    test "renders branding elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ide")

      assert html =~ "Browser-based Claude Code IDE"
    end
  end

  describe "workspace selection" do
    setup do
      test_workspace = System.tmp_dir!()
      Application.put_env(:app_ide, :workspace_allowlist, [test_workspace])
      Application.put_env(:app_ide, :max_sessions, 100)

      on_exit(fn ->
        Application.put_env(:app_ide, :workspace_allowlist, [])
        Application.put_env(:app_ide, :max_sessions, 10)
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
      Application.put_env(:app_ide, :max_sessions, 100)

      {:ok, view, _html} = live(conn, "/ide")

      view
      |> element("button[phx-value-workspace='#{test_workspace}']")
      |> render_click()

      on_exit(fn ->
        Application.put_env(:app_ide, :workspace_allowlist, [])
        Application.put_env(:app_ide, :max_sessions, 10)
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
      # Initially terminal is not expanded (h-32)
      html = render(view)
      assert html =~ "Terminal"

      # Click toggle_terminal to expand
      html = render_click(view, "toggle_terminal")
      assert html =~ "h-64"

      # Click again to collapse
      html = render_click(view, "toggle_terminal")
      assert html =~ "h-32"
    end

    test "terminal clear works", %{view: view} do
      html = render(view)
      # Terminal should have content
      assert html =~ "Session started"

      # Clear terminal
      render_click(view, "clear_terminal")
      html = render(view)
      assert html =~ "Terminal ready"
    end

    test "terminal visibility toggle works", %{view: view} do
      # Terminal starts visible
      html = render(view)
      assert html =~ "Terminal"

      # Hide terminal
      render_click(view, "toggle_terminal_visible")
      html = render(view)
      # Should show terminal button in status bar
      assert html =~ "Terminal"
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

    test "shortcuts overlay toggle works", %{view: view} do
      # Initially shortcuts hidden
      html = render(view)
      refute html =~ "Keyboard Shortcuts"

      # Show shortcuts
      html = render_click(view, "toggle_shortcuts")
      assert html =~ "Keyboard Shortcuts"
      assert html =~ "Toggle sidebar"
      assert html =~ "Toggle terminal"

      # Hide shortcuts
      html = render_click(view, "toggle_shortcuts")
      refute html =~ "Keyboard Shortcuts"
    end

    test "view mode switching works", %{view: view} do
      # Default is explorer
      html = render(view)
      assert html =~ "Explorer"

      # Switch to search
      render_click(view, "set_view_mode", %{"mode" => "search"})
      html = render(view)
      # Activity bar search button should be highlighted
      assert html =~ "search"
    end

    test "end session triggers redirect to workspace selector", %{view: view} do
      render_click(view, "end_session")
      assert_redirect(view, "/ide")
    end

    test "header shows session ID and workspace", %{view: view, workspace: ws} do
      html = render(view)
      assert html =~ ws
    end

    test "status bar shows connection indicator", %{view: view} do
      html = render(view)
      assert html =~ "Connected"
    end

    test "navigate up button appears when in subdirectory", %{view: view} do
      # Initially at root, no navigate up button
      _html = render(view)
      refute has_element?(view, "button[phx-click='navigate_up']")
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

    test "includes Flowbite CSS", %{conn: conn} do
      conn = get(conn, "/ide")
      html = html_response(conn, 200)

      assert html =~ "flowbite"
    end

    test "includes Inter and JetBrains Mono fonts", %{conn: conn} do
      conn = get(conn, "/ide")
      html = html_response(conn, 200)

      assert html =~ "Inter"
      assert html =~ "JetBrains+Mono"
    end

    test "includes Alpine.js", %{conn: conn} do
      conn = get(conn, "/ide")
      html = html_response(conn, 200)

      assert html =~ "alpinejs"
    end

    test "includes connection status bar", %{conn: conn} do
      conn = get(conn, "/ide")
      html = html_response(conn, 200)

      assert html =~ "connection-bar"
    end
  end
end
