defmodule PrismaticWeb.Mcp.EventsLiveTest do
  @moduledoc """
  Comprehensive test suite for MCP Real-Time Event Stream Dashboard

  Tests cover:
  - UI rendering and structure (event stream, filters, search)
  - Real-time updates via PubSub (5 MCP topics)
  - User interactions (type filtering, priority filtering, search, pause/resume)
  - Event stream display with real-time updates
  - Accessibility compliance
  - Error handling and edge cases
  - Pause/resume functionality
  """
  use PrismaticWeb.ConnCase

  import Mox
  import Phoenix.LiveViewTest

  @moduletag :live_view

  # Set up mocks before each test
  setup :verify_on_exit!

  setup do
    # Mock events for testing
    mock_events = [
      %{
        "id" => "event-123",
        "type" => "system",
        "priority" => "critical",
        "timestamp" => "2025-11-05T12:00:00Z",
        "message" => "MCP server started",
        "metadata" => %{"server" => "prismatic-mcp", "version" => "1.0.0"},
        "topic" => "mcp:system"
      },
      %{
        "id" => "event-456",
        "type" => "agent",
        "priority" => "high",
        "timestamp" => "2025-11-05T12:01:00Z",
        "message" => "Agent registered",
        "metadata" => %{"agent_id" => "agent-123", "capabilities" => ["coordination"]},
        "topic" => "mcp:agents"
      },
      %{
        "id" => "event-789",
        "type" => "execution",
        "priority" => "normal",
        "timestamp" => "2025-11-05T12:02:00Z",
        "message" => "Tool executed successfully",
        "metadata" => %{"tool" => "blackboard.get", "duration_ms" => 250},
        "topic" => "mcp:executions"
      },
      %{
        "id" => "event-012",
        "type" => "coordination",
        "priority" => "low",
        "timestamp" => "2025-11-05T12:03:00Z",
        "message" => "Coordination message sent",
        "metadata" => %{"from" => "agent-123", "to" => "agent-456"},
        "topic" => "mcp:coordination"
      },
      %{
        "id" => "event-345",
        "type" => "tools",
        "priority" => "normal",
        "timestamp" => "2025-11-05T12:04:00Z",
        "message" => "Tool registry updated",
        "metadata" => %{"server" => "context7", "tools_count" => 25},
        "topic" => "mcp:tools"
      }
    ]

    {:ok, events: mock_events}
  end

  describe "mount/3" do
    test "renders event stream page with header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ "MCP Events"
      assert html =~ "Real-time event stream monitoring"
    end

    test "subscribes to all PubSub MCP topics when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Verify PubSub subscription by sending messages to different topics
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:system",
        {:system_event, %{type: "server_started", message: "Test event"}}
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:agents",
        {:agent_event, %{type: "agent_registered", agent_id: "test-agent"}}
      )

      # View should still be alive and processing messages
      assert render(view) =~ "MCP Events"
    end

    test "initializes empty event stream on mount", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      assert view.assigns.events == []
      assert view.assigns.filtered_events == []
      assert view.assigns.paused == false
    end

    test "defaults to show all types and priorities", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      assert view.assigns.filter_type == "all"
      assert view.assigns.filter_priority == "all"
      assert view.assigns.search == ""
    end

    test "displays event count badge", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ "0 events"
    end
  end

  describe "type filtering" do
    test "displays type filter dropdown", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ "Filter by Type"
      assert html =~ "All Types"
      assert html =~ "System"
      assert html =~ "Agent"
      assert html =~ "Execution"
      assert html =~ "Coordination"
      assert html =~ "Tools"
    end

    test "filters events by selected type", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      # Filter by system type
      html =
        view
        |> element("select[name='type']")
        |> render_change(%{type: "system"})

      # Should only show system events
      assert html =~ "MCP server started"
      refute html =~ "Agent registered"
      refute html =~ "Tool executed successfully"
    end

    test "updates URL when type filter changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Change type filter
      view
      |> element("select[name='type']")
      |> render_change(%{type: "agent"})

      # Should update URL
      assert_patched(view, ~p"/mcp/events?type=agent")
    end

    test "shows all events when 'all' is selected", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events and set specific filter first
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      view
      |> element("select[name='type']")
      |> render_change(%{type: "system"})

      # Then back to all
      html =
        view
        |> element("select[name='type']")
        |> render_change(%{type: "all"})

      # Should show all events
      assert html =~ "MCP server started"
      assert html =~ "Agent registered"
      assert html =~ "Tool executed successfully"
    end
  end

  describe "priority filtering" do
    test "displays priority filter dropdown", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ "Filter by Priority"
      assert html =~ "All Priorities"
      assert html =~ "Critical"
      assert html =~ "High"
      assert html =~ "Normal"
      assert html =~ "Low"
    end

    test "filters events by selected priority", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      # Filter by critical priority
      html =
        view
        |> element("select[name='priority']")
        |> render_change(%{priority: "critical"})

      # Should only show critical events
      # critical priority
      assert html =~ "MCP server started"
      # high priority
      refute html =~ "Agent registered"
      # low priority
      refute html =~ "Coordination message sent"
    end

    test "combines type and priority filters", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      # Set type filter first
      view
      |> element("select[name='type']")
      |> render_change(%{type: "execution"})

      # Then priority filter
      html =
        view
        |> element("select[name='priority']")
        |> render_change(%{priority: "normal"})

      # Should show only execution + normal priority events
      assert html =~ "Tool executed successfully"
      # different type
      refute html =~ "Agent registered"
      # different priority
      refute html =~ "MCP server started"
    end
  end

  describe "search functionality" do
    test "displays search input", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ "Search Events"
      assert html =~ "Search by message or metadata..."
    end

    test "filters events by search term", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      # Search for "server"
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "server"})

      # Should show events containing "server"
      assert html =~ "MCP server started"
      refute html =~ "Agent registered"
      refute html =~ "Coordination message sent"
    end

    test "searches in both message and metadata", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      # Search for "blackboard" (in metadata)
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "blackboard"})

      # Should show events with blackboard in metadata
      assert html =~ "Tool executed successfully"
      refute html =~ "MCP server started"
    end

    test "search is case insensitive", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      # Search with different case
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "AGENT"})

      # Should find agent events
      assert html =~ "Agent registered"
    end
  end

  describe "pause/resume functionality" do
    test "displays pause/resume toggle button", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ "Pause Stream"
    end

    test "toggles stream from running to paused", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      html =
        view
        |> element("button[phx-click='toggle_pause']")
        |> render_click()

      assert html =~ "Resume Stream"
      assert html =~ "Stream paused"
      assert view.assigns.paused == true
    end

    test "toggles stream from paused to running", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Pause first
      view
      |> element("button[phx-click='toggle_pause']")
      |> render_click()

      # Then resume
      html =
        view
        |> element("button[phx-click='toggle_pause']")
        |> render_click()

      assert html =~ "Pause Stream"
      refute html =~ "Stream paused"
      assert view.assigns.paused == false
    end

    test "paused stream ignores new events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Pause stream
      view
      |> element("button[phx-click='toggle_pause']")
      |> render_click()

      # Send event
      send(
        view.pid,
        {:system_event,
         %{
           type: "test",
           priority: "normal",
           message: "Test event",
           timestamp: "2025-11-05T12:00:00Z"
         }}
      )

      html = render(view)
      refute html =~ "Test event"
    end
  end

  describe "event display" do
    test "displays events in chronological order", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      html = render(view)

      # Check events are displayed
      assert html =~ "MCP server started"
      assert html =~ "Agent registered"
      assert html =~ "Tool executed successfully"
      assert html =~ "Coordination message sent"
      assert html =~ "Tool registry updated"
    end

    test "displays priority badges with correct colors", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      html = render(view)

      assert html =~ "Critical"
      assert html =~ "High"
      assert html =~ "Normal"
      assert html =~ "Low"
      # Critical priority
      assert html =~ "bg-red-100"
      # High priority
      assert html =~ "bg-orange-100"
      # Normal priority
      assert html =~ "bg-blue-100"
      # Low priority
      assert html =~ "bg-gray-100"
    end

    test "displays event types as badges", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      html = render(view)

      assert html =~ "System"
      assert html =~ "Agent"
      assert html =~ "Execution"
      assert html =~ "Coordination"
      assert html =~ "Tools"
    end

    test "displays formatted timestamps", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      html = render(view)

      assert html =~ "2025-11-05 12:00:00"
      assert html =~ "2025-11-05 12:01:00"
      assert html =~ "2025-11-05 12:02:00"
    end

    test "displays metadata as formatted JSON", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      html = render(view)

      assert html =~ ~s(\\"server\\" => \\"prismatic-mcp\\")
      assert html =~ ~s(\\"agent_id\\" => \\"agent-123\\")
      assert html =~ ~s(\\"tool\\" => \\"blackboard.get\\")
    end

    test "limits displayed events to maximum", %{conn: conn} do
      # Create more than max events
      many_events =
        Enum.map(1..150, fn i ->
          %{
            "id" => "event-#{i}",
            "type" => "system",
            "priority" => "normal",
            "timestamp" => "2025-11-05T12:#{String.pad_leading(to_string(i), 2, "0")}:00Z",
            "message" => "Event #{i}",
            "metadata" => %{},
            "topic" => "mcp:system"
          }
        end)

      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add many events
      view = assign(view, :events, many_events)
      view = assign(view, :filtered_events, Enum.take(many_events, 100))

      html = render(view)

      # Should show count indicating limit
      assert html =~ "100 events"
      assert html =~ "showing latest 100"
    end
  end

  describe "real-time updates" do
    test "handles PubSub system events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Send system event
      send(
        view.pid,
        {:system_event,
         %{
           type: "system",
           priority: "critical",
           message: "Test system event",
           timestamp: "2025-11-05T12:00:00Z",
           metadata: %{"server" => "test"}
         }}
      )

      html = render(view)
      assert html =~ "Test system event"
      assert html =~ "1 events"
    end

    test "handles PubSub agent events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Send agent event
      send(
        view.pid,
        {:agent_event,
         %{
           type: "agent",
           priority: "high",
           message: "Test agent event",
           timestamp: "2025-11-05T12:00:00Z",
           metadata: %{"agent_id" => "test-agent"}
         }}
      )

      html = render(view)
      assert html =~ "Test agent event"
      assert html =~ "1 events"
    end

    test "handles PubSub execution events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Send execution event
      send(
        view.pid,
        {:execution_event,
         %{
           type: "execution",
           priority: "normal",
           message: "Test execution event",
           timestamp: "2025-11-05T12:00:00Z",
           metadata: %{"tool" => "test.tool"}
         }}
      )

      html = render(view)
      assert html =~ "Test execution event"
    end

    test "handles PubSub coordination events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Send coordination event
      send(
        view.pid,
        {:coordination_event,
         %{
           type: "coordination",
           priority: "low",
           message: "Test coordination event",
           timestamp: "2025-11-05T12:00:00Z",
           metadata: %{"from" => "agent1", "to" => "agent2"}
         }}
      )

      html = render(view)
      assert html =~ "Test coordination event"
    end

    test "handles PubSub tools events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Send tools event
      send(
        view.pid,
        {:tools_event,
         %{
           type: "tools",
           priority: "normal",
           message: "Test tools event",
           timestamp: "2025-11-05T12:00:00Z",
           metadata: %{"server" => "test-server"}
         }}
      )

      html = render(view)
      assert html =~ "Test tools event"
    end

    test "applies filters to new incoming events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Set type filter to system only
      view
      |> element("select[name='type']")
      |> render_change(%{type: "system"})

      # Send different event types
      send(
        view.pid,
        {:system_event,
         %{
           type: "system",
           priority: "normal",
           message: "System event",
           timestamp: "2025-11-05T12:00:00Z"
         }}
      )

      send(
        view.pid,
        {:agent_event,
         %{
           type: "agent",
           priority: "normal",
           message: "Agent event",
           timestamp: "2025-11-05T12:01:00Z"
         }}
      )

      html = render(view)
      assert html =~ "System event"
      # Filtered out
      refute html =~ "Agent event"
    end
  end

  describe "clear_events action" do
    test "displays clear events button", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ "Clear Events"
    end

    test "clears all events when clicked", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      # Clear events
      html =
        view
        |> element("button[phx-click='clear_events']")
        |> render_click()

      assert html =~ "0 events"
      refute html =~ "MCP server started"
      assert view.assigns.events == []
    end
  end

  describe "empty state" do
    test "displays empty message when no events", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ "No events to display"
      assert html =~ "Events will appear here as they occur"
    end

    test "displays empty message when search has no results", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Add events to view state
      view = assign(view, :events, events)
      view = assign(view, :filtered_events, events)

      # Search for non-existent term
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "nonexistent"})

      assert html =~ "No events found"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels for filter controls", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ ~r/aria-label=\"Filter events by type\"/
      assert html =~ ~r/aria-label=\"Filter events by priority\"/
      assert html =~ ~r/aria-label=\"Search events\"/
    end

    test "has proper button labels for actions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      assert html =~ ~r/aria-label=\"Pause event stream\"/
      assert html =~ ~r/aria-label=\"Clear all events\"/
    end

    test "has semantic HTML structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      # Check for proper heading structure
      assert html =~ ~r/<h1[^>]*>.*MCP Events.*<\/h1>/s

      # Check for proper list structure
      assert html =~ ~r/<div[^>]*class=\"[^\"]*space-y/
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly layout classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/events")

      # Check for responsive classes
      assert html =~ ~r/flex.*flex-col.*sm:flex-row/
      assert html =~ ~r/grid.*grid-cols-1.*md:grid-cols-2/
    end
  end

  describe "error scenarios" do
    test "handles malformed event data gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Send malformed event
      send(view.pid, {:system_event,
       %{
         # Missing required fields
         type: nil,
         message: nil
       }})

      html = render(view)
      assert html =~ "MCP Events"
      # Should handle gracefully without crashing
    end

    test "handles very large event payloads", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events")

      # Send event with large metadata
      large_metadata = Map.new(1..1000, fn i -> {"key_#{i}", "value_#{i}"} end)

      send(
        view.pid,
        {:system_event,
         %{
           type: "system",
           priority: "normal",
           message: "Large event",
           timestamp: "2025-11-05T12:00:00Z",
           metadata: large_metadata
         }}
      )

      html = render(view)
      assert html =~ "Large event"
      # Should handle without performance issues
    end
  end

  describe "URL parameter handling" do
    test "loads type filter from URL parameter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events?type=system")

      assert view.assigns.filter_type == "system"
    end

    test "loads priority filter from URL parameter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events?priority=critical")

      assert view.assigns.filter_priority == "critical"
    end

    test "loads search term from URL parameter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events?search=server")

      assert view.assigns.search == "server"
    end

    test "applies all filters from URL parameters", %{conn: conn, events: events} do
      {:ok, view, _html} = live(conn, ~p"/mcp/events?type=system&priority=critical&search=server")

      assert view.assigns.filter_type == "system"
      assert view.assigns.filter_priority == "critical"
      assert view.assigns.search == "server"
    end
  end
end
