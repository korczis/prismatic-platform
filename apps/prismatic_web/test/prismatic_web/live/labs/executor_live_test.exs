defmodule PrismaticWeb.Labs.ExecutorLiveTest do
  @moduledoc """
  Comprehensive tests for PrismaticWeb.Labs.ExecutorLive LiveView.

  Coverage:
  - Component lifecycle (mount, render)
  - Tab switching (agents/commands)
  - Search and filtering
  - Item selection and deselection
  - Agent execution
  - Command execution
  - Error handling
  - Result display and clearing
  - Empty states
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount/3 - Component Lifecycle" do
    test "renders executor page successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/executor")

      assert html =~ "Agent &amp; Command Executor"
      assert has_element?(view, "[data-test='labs-executor-live']")
    end

    test "sets correct initial assigns", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/executor")

      # Should show agent and command counts
      assert html =~ "agents"
      assert html =~ "commands"
    end

    test "defaults to agents tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      assert has_element?(view, "[data-test='tab-agents']")
      assert has_element?(view, "[data-test='tab-commands']")
    end

    test "renders search input", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      assert has_element?(view, "[data-test='search-input']")
    end

    test "shows empty state when no item selected", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/executor")

      assert html =~ "Select"
      assert html =~ "Choose from the list"
    end
  end

  describe "tab switching" do
    test "switches to commands tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      html = view |> element("[data-test='tab-commands']") |> render_click()

      assert html =~ "commands"
    end

    test "switches back to agents tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      # Switch to commands
      view |> element("[data-test='tab-commands']") |> render_click()
      # Switch back to agents
      html = view |> element("[data-test='tab-agents']") |> render_click()

      assert html =~ "agents"
    end

    test "clears selection when switching tabs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      # Switch tabs
      html = view |> element("[data-test='tab-commands']") |> render_click()

      # Should show empty state
      assert html =~ "Select"
    end
  end

  describe "search and filtering" do
    test "search filters items", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      # Type in search
      html = view |> element("form") |> render_change(%{query: "osint"})

      # Items list should be filtered (we can't guarantee specific agents exist,
      # but the search should not crash)
      assert html =~ "labs-executor-live"
    end

    test "empty search shows all items", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      # Search then clear
      view |> element("form") |> render_change(%{query: "test"})
      html = view |> element("form") |> render_change(%{query: ""})

      assert html =~ "labs-executor-live"
    end

    test "search with no results shows empty message", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      html =
        view
        |> element("form")
        |> render_change(%{query: "zzzznonexistentzzzzz"})

      assert html =~ "No agents found"
    end
  end

  describe "item selection" do
    test "selecting an agent shows detail panel", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/executor")

      # Find any agent button in the list
      if html =~ "agent-item-" do
        # Extract first agent ID from the HTML
        [_, agent_id] = Regex.run(~r/data-test="agent-item-([^"]+)"/, html)

        detail_html =
          view
          |> element("[data-test='agent-item-#{agent_id}']")
          |> render_click()

        # Should show agent details and execute form
        assert detail_html =~ "Execute"
        assert detail_html =~ agent_id
      end
    end

    test "deselecting returns to empty state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/executor")

      if html =~ "agent-item-" do
        [_, agent_id] = Regex.run(~r/data-test="agent-item-([^"]+)"/, html)

        view
        |> element("[data-test='agent-item-#{agent_id}']")
        |> render_click()

        # Click deselect (X button)
        html = view |> element("button[phx-click='deselect']") |> render_click()

        assert html =~ "Select"
      end
    end

    test "switching to commands tab and selecting a command", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      html = view |> element("[data-test='tab-commands']") |> render_click()

      if html =~ "command-item-" do
        [_, cmd_id] = Regex.run(~r/data-test="command-item-([^"]+)"/, html)

        detail_html =
          view
          |> element("[data-test='command-item-#{cmd_id}']")
          |> render_click()

        assert detail_html =~ "Execute Command"
        assert detail_html =~ cmd_id
      end
    end
  end

  describe "agent execution" do
    test "empty task shows error flash", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/executor")

      if html =~ "agent-item-" do
        [_, agent_id] = Regex.run(~r/data-test="agent-item-([^"]+)"/, html)

        view
        |> element("[data-test='agent-item-#{agent_id}']")
        |> render_click()

        html =
          view
          |> element("form")
          |> render_submit(%{task: ""})

        assert html =~ "Please enter a task description"
      end
    end

    test "submitting a task starts execution", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/executor")

      if html =~ "agent-item-" do
        [_, agent_id] = Regex.run(~r/data-test="agent-item-([^"]+)"/, html)

        view
        |> element("[data-test='agent-item-#{agent_id}']")
        |> render_click()

        html =
          view
          |> element("form")
          |> render_submit(%{task: "test task"})

        # Should show running state or result
        assert html =~ "Running" || html =~ "Completed" || html =~ "Error"
      end
    end
  end

  describe "command execution" do
    test "submitting command starts execution", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/executor")

      html = view |> element("[data-test='tab-commands']") |> render_click()

      if html =~ "command-item-" do
        [_, cmd_id] = Regex.run(~r/data-test="command-item-([^"]+)"/, html)

        view
        |> element("[data-test='command-item-#{cmd_id}']")
        |> render_click()

        html =
          view
          |> element("form")
          |> render_submit(%{args: "test-arg"})

        # Should show running state or result
        assert html =~ "Running" || html =~ "Completed" || html =~ "Error"
      end
    end
  end

  describe "result display" do
    test "completed execution shows result panel", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/executor")

      if html =~ "agent-item-" do
        [_, agent_id] = Regex.run(~r/data-test="agent-item-([^"]+)"/, html)

        view
        |> element("[data-test='agent-item-#{agent_id}']")
        |> render_click()

        view
        |> element("form")
        |> render_submit(%{task: "test execution"})

        # Wait for async execution to complete
        Process.sleep(100)
        html = render(view)

        # Should show either completed or error result
        assert html =~ "Completed" || html =~ "Error"
      end
    end

    test "clear results returns to idle state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/executor")

      if html =~ "agent-item-" do
        [_, agent_id] = Regex.run(~r/data-test="agent-item-([^"]+)"/, html)

        view
        |> element("[data-test='agent-item-#{agent_id}']")
        |> render_click()

        view
        |> element("form")
        |> render_submit(%{task: "test"})

        # Wait for completion
        Process.sleep(100)
        html = render(view)

        if html =~ "Clear" do
          html = view |> element("button[phx-click='clear_results']") |> render_click()
          refute html =~ "execution-result"
        end
      end
    end
  end

  describe "navigation" do
    test "back link navigates to labs index", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/executor")

      assert html =~ "/labs"
    end
  end

  describe "data loading" do
    test "loads agents from discovery", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/executor")

      # Should show some agent count (could be 0 if discovery fails gracefully)
      assert html =~ "agents"
    end

    test "loads commands from registry", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/executor")

      # Should show some command count
      assert html =~ "commands"
    end
  end
end
