defmodule PrismaticWeb.Mcp.BlackboardLiveTest do
  @moduledoc """
  Comprehensive test suite for MCP Blackboard Coordination Dashboard

  Tests cover:
  - UI rendering and structure (frames, entries, search)
  - Real-time updates via PubSub (6 blackboard topics)
  - User interactions (frame selection, filtering, search, delete)
  - CRUD operations on blackboard entries
  - Accessibility compliance
  - Error handling and edge cases
  - Priority and tag filtering
  """
  use PrismaticWeb.ConnCase

  import Mox
  import Phoenix.LiveViewTest

  # Use mock instead of real implementation
  alias Prismatic.MCP.Tools.BlackboardMock, as: BlackboardTools

  @moduletag :live_view

  # Set up mocks before each test
  setup :verify_on_exit!

  # Authenticate user for protected routes
  setup :register_and_log_in_user

  setup do
    # Mock blackboard frames
    mock_frames = ["agents", "tasks", "coordination", "shared_knowledge", "artifacts", "chat"]

    # Mock blackboard entries for testing
    mock_entries = [
      %{
        "key" => "agent-123",
        "value" => %{"status" => "active", "type" => "coordinator"},
        "priority" => :high,
        "timestamp" => "2025-11-05T12:00:00Z",
        "tags" => ["deployment", "active"],
        "metadata" => %{"created_by" => "system"}
      },
      %{
        "key" => "task-456",
        "value" => %{"action" => "analyze", "target" => "codebase"},
        "priority" => :normal,
        "timestamp" => "2025-11-05T12:05:00Z",
        "tags" => ["analysis"],
        "metadata" => %{"assigned_to" => "agent-123"}
      },
      %{
        "key" => "coordination-789",
        "value" => %{"message" => "phase complete", "status" => "success"},
        "priority" => :critical,
        "timestamp" => "2025-11-05T12:10:00Z",
        "tags" => ["milestone", "critical"],
        "metadata" => %{"phase" => "testing"}
      }
    ]

    {:ok, frames: mock_frames, entries: mock_entries}
  end

  describe "mount/3" do
    test "renders blackboard coordination page with header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "MCP Blackboard"
      assert html =~ "Shared knowledge coordination across agents"
    end

    test "subscribes to PubSub blackboard topics when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard")

      # Verify PubSub subscription by sending message
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "blackboard:agents:all",
        {:message_put, %{frame: "agents", key: "test-agent"}}
      )

      # View should still be alive and processing messages
      assert render(view) =~ "MCP Blackboard"
    end

    test "loads frames and default entries on mount", %{conn: conn, frames: frames} do
      # Mock BlackboardTools responses
      expect(BlackboardTools, :execute_tool, fn "blackboard.list_frames", %{} ->
        {:ok, %{"frames" => frames}}
      end)

      expect(BlackboardTools, :execute_tool, fn "blackboard.query", %{"frame" => "agents", "limit" => 100} ->
        {:ok, %{"results" => []}}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "agents"
      assert html =~ "tasks"
      assert html =~ "coordination"
    end

    test "defaults to agents frame", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard")

      assert view.assigns.selected_frame == "agents"
    end

    test "displays entry count badge", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "#{length(entries)} entries"
    end
  end

  describe "frame selection" do
    test "renders all available frames as tabs", %{conn: conn, frames: frames} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => frames}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      Enum.each(frames, fn frame ->
        assert html =~ String.capitalize(frame)
      end)
    end

    test "highlights selected frame tab", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents", "tasks"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      # Selected frame should have active styling
      assert html =~ ~r/border-indigo-500.*text-indigo-600.*Agents/s
    end

    test "switches frame on tab click", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents", "tasks"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard")

      # Click on tasks frame
      html =
        view
        |> element("button[phx-value-frame='tasks']")
        |> render_click()

      # Should navigate to tasks frame
      assert_patched(view, ~p"/mcp/blackboard?frame=tasks")
    end
  end

  describe "entry display" do
    test "displays entries in grid layout", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      # Check entries are displayed
      assert html =~ "agent-123"
      assert html =~ "task-456"
      assert html =~ "coordination-789"
    end

    test "displays entry values as formatted JSON", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ ~s("status" => "active")
      assert html =~ ~s("action" => "analyze")
    end

    test "displays priority badges with correct colors", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "High"
      assert html =~ "Normal"
      assert html =~ "Critical"
      # Critical priority
      assert html =~ "bg-red-100"
      # High priority
      assert html =~ "bg-orange-100"
      # Normal priority
      assert html =~ "bg-blue-100"
    end

    test "displays tags as badges", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "deployment"
      assert html =~ "analysis"
      assert html =~ "milestone"
      assert html =~ "critical"
    end

    test "displays formatted timestamps", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "2025-11-05 12:00:00"
      assert html =~ "2025-11-05 12:05:00"
    end

    test "shows delete buttons for each entry", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      # Should have delete buttons
      assert html =~ "title=\"Delete entry\""
      assert html =~ "×"
    end
  end

  describe "filtering" do
    test "displays priority filter dropdown", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "Filter by Priority"
      assert html =~ "All Priorities"
      assert html =~ "Critical"
      assert html =~ "High"
      assert html =~ "Normal"
      assert html =~ "Low"
    end

    test "filters entries by priority", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard")

      # Change priority filter
      html =
        view
        |> element("select[name='priority']")
        |> render_change(%{priority: "high"})

      # Should navigate with priority filter
      assert_patched(view, ~p"/mcp/blackboard?priority=high")
    end

    test "displays search input", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "Search Entries"
      assert html =~ "Search by key or value..."
    end

    test "filters entries by search term", %{conn: conn, entries: entries} do
      # Only agent-123
      filtered_entries = [List.first(entries)]

      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard")

      # Enter search term
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "agent"})

      # Should filter to entries containing "agent"
      assert html =~ "agent-123"
      refute html =~ "task-456"
    end
  end

  describe "delete_entry event" do
    test "deletes entry successfully", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 3, fn
        "blackboard.list_frames", %{} ->
          {:ok, %{"frames" => ["agents"]}}

        "blackboard.query", %{"frame" => "agents", "limit" => 100} ->
          {:ok, %{"results" => entries}}

        "blackboard.delete", %{"frame" => "agents", "key" => "agent-123"} ->
          {:ok, %{"deleted" => true, "frame" => "agents", "key" => "agent-123"}}
      end)

      expect(BlackboardTools, :execute_tool, fn
        "blackboard.query", %{"frame" => "agents", "limit" => 100} ->
          # Return entries without the deleted one
          {:ok, %{"results" => Enum.reject(entries, &(&1["key"] == "agent-123"))}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard")

      html =
        view
        |> element("button[phx-value-key='agent-123']")
        |> render_click()

      assert html =~ "Entry deleted: agent-123"
      refute html =~ "agent-123"
    end

    test "shows error on delete failure", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 3, fn
        "blackboard.list_frames", %{} ->
          {:ok, %{"frames" => ["agents"]}}

        "blackboard.query", %{"frame" => "agents", "limit" => 100} ->
          {:ok, %{"results" => entries}}

        "blackboard.delete", %{"frame" => "agents", "key" => "agent-123"} ->
          {:error, %{"code" => "NOT_FOUND", "message" => "Entry not found"}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard")

      html =
        view
        |> element("button[phx-value-key='agent-123']")
        |> render_click()

      assert html =~ "Delete failed"
      assert html =~ "NOT_FOUND"
    end
  end

  describe "real-time updates" do
    test "refreshes entries periodically", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      expect(BlackboardTools, :execute_tool, fn
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/blackboard")

      refute html =~ "agent-123"

      # Trigger refresh
      send(view.pid, :refresh_blackboard)

      html = render(view)
      assert html =~ "agent-123"
    end

    test "handles PubSub message_put events", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      expect(BlackboardTools, :execute_tool, fn
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/blackboard")

      refute html =~ "agent-123"

      # Send PubSub update
      send(view.pid, {:message_put, %{frame: "agents", key: "new-agent"}})

      html = render(view)
      assert html =~ "agent-123"
    end

    test "handles PubSub message_deleted events", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      expect(BlackboardTools, :execute_tool, fn
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "agent-123"

      # Send PubSub delete event
      send(view.pid, {:message_deleted, %{frame: "agents", key: "agent-123"}})

      html = render(view)
      refute html =~ "agent-123"
    end
  end

  describe "empty state" do
    test "displays empty message when no entries found", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "No entries found in this frame"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels for frame tabs", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents", "tasks"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ ~r/aria-label="Frames"/
    end

    test "has proper button labels for delete actions", %{conn: conn, entries: entries} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => entries}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ ~r/title="Delete entry"/
    end

    test "has semantic HTML structure", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      # Check for proper heading structure
      assert html =~ ~r/<h1[^>]*>.*MCP Blackboard.*<\/h1>/s

      # Check for proper navigation structure
      assert html =~ ~r/<nav[^>]*aria-label="Frames"/s
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly grid classes", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      # Check for responsive grid classes
      assert html =~ ~r/grid.*grid-cols-1.*md:grid-cols-2.*lg:grid-cols-3/
      assert html =~ ~r/flex.*flex-col.*sm:flex-row/
    end
  end

  describe "error scenarios" do
    test "handles frames loading failure gracefully", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:error, %{"code" => "SERVICE_UNAVAILABLE"}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "MCP Blackboard"
      # Should still render with empty frames
    end

    test "handles query failure gracefully", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} ->
          {:ok, %{"frames" => ["agents"]}}

        "blackboard.query", %{"frame" => "agents", "limit" => 100} ->
          {:error, %{"code" => "BLACKBOARD_ERROR", "message" => "Connection failed"}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")

      assert html =~ "MCP Blackboard"
      # Should render empty state
      assert html =~ "No entries found"
    end
  end

  describe "URL parameter handling" do
    test "loads frame from URL parameter", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents", "tasks"]}}
        "blackboard.query", %{"frame" => "tasks", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard?frame=tasks")

      assert view.assigns.selected_frame == "tasks"
    end

    test "loads priority filter from URL parameter", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard?priority=high")

      assert view.assigns.filter_priority == "high"
    end

    test "loads search term from URL parameter", %{conn: conn} do
      expect(BlackboardTools, :execute_tool, 2, fn
        "blackboard.list_frames", %{} -> {:ok, %{"frames" => ["agents"]}}
        "blackboard.query", %{"frame" => "agents", "limit" => 100} -> {:ok, %{"results" => []}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/blackboard?search=test")

      assert view.assigns.search == "test"
    end
  end
end
