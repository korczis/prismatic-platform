defmodule PrismaticWeb.Mcp.RunsLiveTest do
  @moduledoc """
  Comprehensive test suite for MCP Execution History Dashboard

  Tests cover:
  - UI rendering and structure (history table, filters, search)
  - Real-time updates via PubSub (mcp:executions)
  - User interactions (status filtering, tool filtering, search, re-run)
  - Execution history display with results
  - Accessibility compliance
  - Error handling and edge cases
  - Re-run capability
  """
  use PrismaticWeb.ConnCase

  import Mox
  import Phoenix.LiveViewTest

  # Use mock instead of real implementation
  alias Prismatic.MCP.ExecutionHistoryMock, as: ExecutionHistory
  alias Prismatic.MCP.Server

  @moduletag :live_view

  # Set up mocks before each test
  setup :verify_on_exit!

  setup do
    # Mock execution runs for testing
    mock_runs = [
      %{
        "id" => "run-123",
        "tool" => "blackboard.get",
        "status" => "success",
        "started_at" => "2025-11-05T12:00:00Z",
        "completed_at" => "2025-11-05T12:00:02Z",
        "duration_ms" => 2000,
        "input" => %{"frame" => "agents", "key" => "agent-123"},
        "output" => %{"value" => %{"status" => "active", "type" => "coordinator"}},
        "server" => "prismatic-mcp"
      },
      %{
        "id" => "run-456",
        "tool" => "claude.compile_check",
        "status" => "error",
        "started_at" => "2025-11-05T12:05:00Z",
        "completed_at" => "2025-11-05T12:05:10Z",
        "duration_ms" => 10_000,
        "input" => %{"env" => "test"},
        "output" => %{"error" => %{"code" => "COMPILE_ERROR", "message" => "Syntax error"}},
        "server" => "prismatic-mcp"
      },
      %{
        "id" => "run-789",
        "tool" => "context7.search",
        "status" => "pending",
        "started_at" => "2025-11-05T12:10:00Z",
        "completed_at" => nil,
        "duration_ms" => nil,
        "input" => %{"query" => "Phoenix LiveView", "library" => "phoenix"},
        "output" => nil,
        "server" => "context7"
      },
      %{
        "id" => "run-012",
        "tool" => "github.create_issue",
        "status" => "success",
        "started_at" => "2025-11-05T12:15:00Z",
        "completed_at" => "2025-11-05T12:15:05Z",
        "duration_ms" => 5000,
        "input" => %{"title" => "Test Issue", "body" => "Test description"},
        "output" => %{"issue" => %{"id" => 123, "number" => 456}},
        "server" => "github"
      }
    ]

    {:ok, runs: mock_runs}
  end

  describe "mount/3" do
    test "renders execution history page with header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "MCP Execution History"
      assert html =~ "Tool execution history and results"
    end

    test "subscribes to PubSub topics when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Verify PubSub subscription by sending message
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:executions",
        {:execution_completed, %{id: "test-run", status: "success"}}
      )

      # View should still be alive and processing messages
      assert render(view) =~ "MCP Execution History"
    end

    test "loads execution runs on mount", %{conn: conn, runs: runs} do
      # Mock ExecutionHistory response
      expect(ExecutionHistory, :list_runs, fn %{limit: 100} ->
        {:ok, runs}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "blackboard.get"
      assert html =~ "claude.compile_check"
      assert html =~ "context7.search"
      assert html =~ "github.create_issue"
      assert length(view.assigns.runs) == 4
    end

    test "displays run count badge", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "#{length(runs)} runs"
    end

    test "defaults to show all statuses and tools", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      assert view.assigns.filter_status == "all"
      assert view.assigns.filter_tool == "all"
    end
  end

  describe "status filtering" do
    test "displays status filter dropdown", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "Filter by Status"
      assert html =~ "All Statuses"
      assert html =~ "Success"
      assert html =~ "Error"
      assert html =~ "Pending"
    end

    test "filters runs by selected status", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Filter by success status
      html =
        view
        |> element("select[name='status']")
        |> render_change(%{status: "success"})

      # Should only show success runs
      assert html =~ "blackboard.get"
      assert html =~ "github.create_issue"
      # error status
      refute html =~ "claude.compile_check"
      # pending status
      refute html =~ "context7.search"
    end

    test "updates URL when status filter changes", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Change status filter
      view
      |> element("select[name='status']")
      |> render_change(%{status: "error"})

      # Should update URL
      assert_patched(view, ~p"/mcp/runs?status=error")
    end

    test "shows all runs when 'all' is selected", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Change to specific status first
      view
      |> element("select[name='status']")
      |> render_change(%{status: "success"})

      # Then back to all
      html =
        view
        |> element("select[name='status']")
        |> render_change(%{status: "all"})

      # Should show all runs
      assert html =~ "blackboard.get"
      assert html =~ "claude.compile_check"
      assert html =~ "context7.search"
      assert html =~ "github.create_issue"
    end
  end

  describe "tool filtering" do
    test "displays tool filter dropdown", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "Filter by Tool"
      assert html =~ "All Tools"
      assert html =~ "blackboard.get"
      assert html =~ "claude.compile_check"
      assert html =~ "context7.search"
      assert html =~ "github.create_issue"
    end

    test "filters runs by selected tool", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Filter by blackboard.get tool
      html =
        view
        |> element("select[name='tool']")
        |> render_change(%{tool: "blackboard.get"})

      # Should only show blackboard.get runs
      assert html =~ "blackboard.get"
      refute html =~ "claude.compile_check"
      refute html =~ "context7.search"
      refute html =~ "github.create_issue"
    end

    test "combines status and tool filters", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Set status filter first
      view
      |> element("select[name='status']")
      |> render_change(%{status: "success"})

      # Then tool filter
      html =
        view
        |> element("select[name='tool']")
        |> render_change(%{tool: "blackboard.get"})

      # Should show only success + blackboard.get runs
      assert html =~ "blackboard.get"
      # success but wrong tool
      refute html =~ "github.create_issue"
      # wrong status
      refute html =~ "claude.compile_check"
    end
  end

  describe "search functionality" do
    test "displays search input", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "Search Runs"
      assert html =~ "Search by tool name or input..."
    end

    test "filters runs by search term", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Search for "blackboard"
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "blackboard"})

      # Should only show blackboard runs
      assert html =~ "blackboard.get"
      refute html =~ "claude.compile_check"
      refute html =~ "github.create_issue"
    end

    test "searches in both tool name and input", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Search for "Phoenix" (in input for context7.search)
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "Phoenix"})

      # Should show context7.search run
      assert html =~ "context7.search"
      refute html =~ "blackboard.get"
    end

    test "search is case insensitive", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Search with different case
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "GITHUB"})

      # Should find github runs
      assert html =~ "github.create_issue"
    end
  end

  describe "run display" do
    test "displays runs in table layout", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      # Check run table is displayed
      assert html =~ "blackboard.get"
      assert html =~ "claude.compile_check"
      assert html =~ "2025-11-05 12:00:00"
      assert html =~ "2000ms"
    end

    test "displays status badges with correct colors", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "Success"
      assert html =~ "Error"
      assert html =~ "Pending"
      # Success status
      assert html =~ "bg-green-100"
      # Error status
      assert html =~ "bg-red-100"
      # Pending status
      assert html =~ "bg-yellow-100"
    end

    test "displays server badges", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "prismatic-mcp"
      assert html =~ "context7"
      assert html =~ "github"
    end

    test "displays duration for completed runs", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      # blackboard.get
      assert html =~ "2000ms"
      # claude.compile_check
      assert html =~ "10000ms"
      # github.create_issue
      assert html =~ "5000ms"
      # pending run should not show duration
      refute html =~ "nilms"
    end

    test "shows re-run buttons for completed runs", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      # Should have re-run buttons for completed runs
      assert html =~ "Re-run Tool"
      # Check count - should have re-run for success/error but not pending
      assert ~r/Re-run Tool/ |> Regex.scan(html) |> length() == 3
    end

    test "displays input/output data as formatted JSON", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ ~s(\\"frame\\" => \\"agents\\")
      assert html =~ ~s(\\"status\\" => \\"active\\")
      assert html =~ ~s(\\"error\\" => %{\\"code\\" => \\"COMPILE_ERROR\\")
    end
  end

  describe "rerun_tool event" do
    test "shows success message on successful re-run", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      expect(Server, :handle_request, fn %{
                                           "method" => "tools/call",
                                           "params" => %{
                                             "name" => "blackboard.get",
                                             "arguments" => %{"frame" => "agents", "key" => "agent-123"}
                                           }
                                         } ->
        %{"result" => %{"status" => "success", "data" => %{"value" => "new-value"}}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      html =
        view
        |> element("button[phx-value-run='run-123']")
        |> render_click()

      assert html =~ "Tool re-run started"
      assert html =~ "blackboard.get"
    end

    test "shows error message on re-run failure", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      expect(Server, :handle_request, fn %{
                                           "method" => "tools/call",
                                           "params" => %{"name" => "blackboard.get"}
                                         } ->
        %{"error" => %{"code" => "INVALID_PARAMS", "message" => "Missing required parameter"}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      html =
        view
        |> element("button[phx-value-run='run-123']")
        |> render_click()

      assert html =~ "Tool re-run failed"
      assert html =~ "INVALID_PARAMS"
    end

    test "handles server communication errors", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      expect(Server, :handle_request, fn _ ->
        # Simulate network error
        nil
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      html =
        view
        |> element("button[phx-value-run='run-123']")
        |> render_click()

      assert html =~ "Tool re-run failed"
      assert html =~ "Server communication error"
    end
  end

  describe "real-time updates" do
    test "refreshes runs periodically", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/runs")

      refute html =~ "blackboard.get"

      # Trigger refresh
      send(view.pid, :refresh_runs)

      html = render(view)
      assert html =~ "blackboard.get"
    end

    test "handles PubSub execution_started events", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/runs")

      refute html =~ "blackboard.get"

      # Send PubSub update
      send(view.pid, {:execution_started, %{id: "new-run", tool: "test.tool"}})

      html = render(view)
      assert html =~ "blackboard.get"
    end

    test "handles PubSub execution_completed events", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/runs")

      refute html =~ "blackboard.get"

      # Send PubSub completion event
      send(view.pid, {:execution_completed, %{id: "run-123", status: "success"}})

      html = render(view)
      assert html =~ "blackboard.get"
    end
  end

  describe "empty state" do
    test "displays empty message when no runs found", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "No execution runs found"
    end

    test "displays empty message when search has no results", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs")

      # Search for non-existent tool
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "nonexistent"})

      assert html =~ "No execution runs found"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels for filter controls", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ ~r/aria-label=\"Filter runs by status\"/
      assert html =~ ~r/aria-label=\"Filter runs by tool\"/
      assert html =~ ~r/aria-label=\"Search runs\"/
    end

    test "has proper button labels for re-run actions", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ ~r/aria-label=\"Re-run.*tool\"/
    end

    test "has semantic HTML structure", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      # Check for proper heading structure
      assert html =~ ~r/<h1[^>]*>.*MCP Execution History.*<\/h1>/s

      # Check for proper table structure
      assert html =~ ~r/<table[^>]*>/
      assert html =~ ~r/<thead[^>]*>/
      assert html =~ ~r/<tbody[^>]*>/
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly table classes", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      # Check for responsive table classes
      assert html =~ ~r/overflow-x-auto/
      assert html =~ ~r/flex.*flex-col.*sm:flex-row/
    end
  end

  describe "error scenarios" do
    test "handles execution history loading failure gracefully", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:error, %{code: "SERVICE_UNAVAILABLE", message: "History service down"}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "MCP Execution History"
      # Should render empty state
      assert html =~ "No execution runs found"
    end

    test "handles malformed execution data gracefully", %{conn: conn} do
      malformed_runs = [
        %{
          "id" => "bad-run",
          # Invalid tool
          "tool" => nil,
          # Unknown status
          "status" => "unknown",
          "started_at" => "invalid-date"
        }
      ]

      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, malformed_runs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/runs")

      assert html =~ "MCP Execution History"
      # Should handle gracefully and display what it can
      assert html =~ "bad-run"
    end
  end

  describe "URL parameter handling" do
    test "loads status filter from URL parameter", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs?status=error")

      assert view.assigns.filter_status == "error"
    end

    test "loads tool filter from URL parameter", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs?tool=blackboard.get")

      assert view.assigns.filter_tool == "blackboard.get"
    end

    test "loads search term from URL parameter", %{conn: conn} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, []}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/runs?search=blackboard")

      assert view.assigns.search == "blackboard"
    end

    test "applies all filters from URL parameters", %{conn: conn, runs: runs} do
      expect(ExecutionHistory, :list_runs, fn _ ->
        {:ok, runs}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/runs?status=success&tool=blackboard.get&search=agent")

      assert view.assigns.filter_status == "success"
      assert view.assigns.filter_tool == "blackboard.get"
      assert view.assigns.search == "agent"
      # Should show filtered results
      assert html =~ "blackboard.get"
      # different tool
      refute html =~ "github.create_issue"
    end
  end
end
