defmodule PrismaticWeb.Mcp.ServerLiveTest do
  @moduledoc """
  Comprehensive test suite for MCP Server Detail Page (Legacy)

  Tests cover:
  - UI rendering and structure (server details, tabs, metrics)
  - Real-time updates via PubSub (mcp:system)
  - Tab navigation (overview, tools, logs, config)
  - Server connection controls (connect/disconnect)
  - Tool and resource discovery
  - Error history display
  - Manual control functionality
  - Accessibility compliance
  - Error handling and edge cases
  """
  use PrismaticWeb.ConnCase

  import Mox
  import Phoenix.LiveViewTest

  # Use mock instead of real implementation
  alias PrismaticClaude.McpAutoLoaderMock, as: McpAutoLoader

  @moduletag :live_view

  # Set up mocks before each test
  setup :verify_on_exit!

  setup do
    # Mock server data
    mock_server_data = %{
      "name" => "context7",
      "description" => "Context7 Documentation Server",
      "type" => "http",
      "enabled" => true,
      "priority" => 2,
      "autoLoad" => true,
      "baseUrl" => "https://api.context7.ai",
      "connection_status" => "connected",
      "health" => %{
        "status" => "healthy",
        "response_time_ms" => 180,
        "success_rate" => 92.3
      },
      "tools" => [
        %{"name" => "search", "description" => "Search documentation"},
        %{"name" => "get_library", "description" => "Get library information"}
      ],
      "resources" => [
        %{"name" => "documentation", "type" => "docs"},
        %{"name" => "examples", "type" => "code"}
      ],
      "logs" => [
        %{
          "timestamp" => "2025-11-05T12:00:00Z",
          "level" => "info",
          "message" => "Connected successfully"
        },
        %{
          "timestamp" => "2025-11-05T11:55:00Z",
          "level" => "warn",
          "message" => "Slow response time detected"
        }
      ],
      "error_history" => [
        %{
          "timestamp" => "2025-11-05T11:30:00Z",
          "error" => "Timeout connecting to server",
          "severity" => "high"
        }
      ]
    }

    {:ok, server_data: mock_server_data}
  end

  describe "mount/3" do
    test "renders server detail page with header", %{conn: conn, server_data: data} do
      # Mock McpAutoLoader response
      expect(McpAutoLoader, :get_server_data, fn "context7" ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "MCP Server: context7"
      assert html =~ "Context7 Documentation Server"
    end

    test "subscribes to PubSub topics when connected", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      # Verify PubSub subscription by sending message
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:system",
        {:server_status_changed, %{server: "context7", status: "connected"}}
      )

      # View should still be alive and processing messages
      assert render(view) =~ "MCP Server"
    end

    test "loads server data on mount", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn "context7" ->
        {:ok, data}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Context7 Documentation Server"
      assert html =~ "https://api.context7.ai"
      assert view.assigns.server_name == "context7"
    end

    test "defaults to overview tab", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      assert view.assigns.tab == "overview"
    end

    test "schedules periodic refresh", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      # Should receive refresh message
      send(view.pid, :refresh)
      assert render(view) =~ "MCP Server"
    end

    test "handles server not found gracefully", %{conn: conn} do
      expect(McpAutoLoader, :get_server_data, fn "nonexistent" ->
        {:error, :not_found}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/nonexistent")

      assert html =~ "Server not found"
      assert html =~ "nonexistent"
    end
  end

  describe "tab navigation" do
    test "displays tab navigation bar", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Overview"
      assert html =~ "Tools"
      assert html =~ "Logs"
      assert html =~ "Configuration"
    end

    test "highlights active tab", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      # Overview tab should be active by default
      assert html =~ ~r/border-indigo-500.*text-indigo-600.*Overview/s
    end

    test "switches to tools tab", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      html =
        view
        |> element("button[phx-value-tab='tools']")
        |> render_click()

      assert_patched(view, ~p"/mcp/servers/context7?tab=tools")
      assert html =~ "Tools & Resources"
    end

    test "switches to logs tab", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      html =
        view
        |> element("button[phx-value-tab='logs']")
        |> render_click()

      assert_patched(view, ~p"/mcp/servers/context7?tab=logs")
      assert html =~ "Server Logs"
    end

    test "switches to config tab", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      html =
        view
        |> element("button[phx-value-tab='config']")
        |> render_click()

      assert_patched(view, ~p"/mcp/servers/context7?tab=config")
      assert html =~ "Server Configuration"
    end

    test "loads tab from URL parameter", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/servers/context7?tab=tools")

      assert view.assigns.tab == "tools"
      assert html =~ "Tools & Resources"
    end
  end

  describe "overview tab display" do
    test "displays server configuration summary", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Server Overview"
      assert html =~ "Base URL"
      assert html =~ "https://api.context7.ai"
      assert html =~ "Type: http"
      assert html =~ "Priority: 2"
    end

    test "displays connection status", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Connection Status"
      assert html =~ "Connected"
      assert html =~ "bg-green-100"
    end

    test "displays health metrics", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Health Status"
      assert html =~ "Healthy"
      assert html =~ "Response Time"
      assert html =~ "180ms"
      assert html =~ "Success Rate"
      assert html =~ "92.3%"
    end

    test "displays quick stats summary", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "2 tools"
      assert html =~ "2 resources"
    end
  end

  describe "tools tab display" do
    test "displays discovered tools list", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7?tab=tools")

      assert html =~ "Available Tools"
      assert html =~ "search"
      assert html =~ "Search documentation"
      assert html =~ "get_library"
      assert html =~ "Get library information"
    end

    test "displays resources list", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7?tab=tools")

      assert html =~ "Available Resources"
      assert html =~ "documentation"
      assert html =~ "docs"
      assert html =~ "examples"
      assert html =~ "code"
    end

    test "displays empty message when no tools", %{conn: conn, server_data: data} do
      data_no_tools = Map.put(data, "tools", [])

      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data_no_tools}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7?tab=tools")

      assert html =~ "No tools available"
    end
  end

  describe "logs tab display" do
    test "displays server logs", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7?tab=logs")

      assert html =~ "Server Logs"
      assert html =~ "Connected successfully"
      assert html =~ "Slow response time detected"
    end

    test "displays log levels with colors", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7?tab=logs")

      assert html =~ "INFO"
      assert html =~ "WARN"
      # Info
      assert html =~ "bg-blue-100"
      # Warn
      assert html =~ "bg-yellow-100"
    end

    test "displays error history section", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7?tab=logs")

      assert html =~ "Error History"
      assert html =~ "Timeout connecting to server"
      # severity
      assert html =~ "high"
    end

    test "displays empty message when no logs", %{conn: conn, server_data: data} do
      data_no_logs = Map.put(data, "logs", [])

      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data_no_logs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7?tab=logs")

      assert html =~ "No logs available"
    end
  end

  describe "config tab display" do
    test "displays full server configuration", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7?tab=config")

      assert html =~ "Server Configuration"
      assert html =~ "Name: context7"
      assert html =~ "Description: Context7 Documentation Server"
      assert html =~ "Base URL: https://api.context7.ai"
      assert html =~ "Type: http"
      assert html =~ "Priority: 2"
      assert html =~ "Enabled: Yes"
      assert html =~ "Auto-load: Yes"
    end

    test "displays edit configuration link", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7?tab=config")

      assert html =~ "Edit Configuration"
      assert html =~ "href=\"/mcp/config?server=context7\""
    end
  end

  describe "connection controls" do
    test "displays connect button when disconnected", %{conn: conn, server_data: data} do
      disconnected_data = Map.put(data, "connection_status", "disconnected")

      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, disconnected_data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Connect Server"
    end

    test "displays disconnect button when connected", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Disconnect Server"
    end

    test "connects server successfully", %{conn: conn, server_data: data} do
      disconnected_data = Map.put(data, "connection_status", "disconnected")

      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, disconnected_data}
      end)

      expect(McpAutoLoader, :connect_server, fn "context7" ->
        {:ok, %{status: "connected"}}
      end)

      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      html =
        view
        |> element("button[phx-click='connect_server']")
        |> render_click()

      assert html =~ "Server connected successfully"
    end

    test "disconnects server successfully", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      expect(McpAutoLoader, :disconnect_server, fn "context7" ->
        {:ok, %{status: "disconnected"}}
      end)

      disconnected_data = Map.put(data, "connection_status", "disconnected")

      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, disconnected_data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      html =
        view
        |> element("button[phx-click='disconnect_server']")
        |> render_click()

      assert html =~ "Server disconnected successfully"
    end

    test "shows error on connection failure", %{conn: conn, server_data: data} do
      disconnected_data = Map.put(data, "connection_status", "disconnected")

      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, disconnected_data}
      end)

      expect(McpAutoLoader, :connect_server, fn "context7" ->
        {:error, "Connection timeout"}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      html =
        view
        |> element("button[phx-click='connect_server']")
        |> render_click()

      assert html =~ "Failed to connect server"
      assert html =~ "Connection timeout"
    end
  end

  describe "real-time updates" do
    test "refreshes data periodically", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, 2, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      # Trigger refresh
      send(view.pid, :refresh)

      html = render(view)
      assert html =~ "Context7 Documentation Server"
    end

    test "handles PubSub server status change events", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      disconnected_data = Map.put(data, "connection_status", "disconnected")

      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, disconnected_data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      # Send status change event
      send(view.pid, {:server_status_changed, %{server: "context7", status: "disconnected"}})

      html = render(view)
      assert html =~ "Disconnected"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels for tab navigation", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ ~r/aria-label=\"Server navigation tabs\"/
      assert html =~ ~r/role=\"tablist\"/
    end

    test "has proper button labels for actions", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ ~r/aria-label=\"Disconnect server\"/
      assert html =~ ~r/aria-label=\"Refresh server data\"/
    end

    test "has semantic HTML structure", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      # Check for proper heading structure
      assert html =~ ~r/<h1[^>]*>.*MCP Server.*<\/h1>/s

      # Check for proper navigation structure
      assert html =~ ~r/<nav[^>]*role=\"tablist\"/
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly layout classes", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      # Check for responsive classes
      assert html =~ ~r/grid.*grid-cols-1.*md:grid-cols-2.*lg:grid-cols-3/
      assert html =~ ~r/flex.*flex-col.*sm:flex-row/
    end
  end

  describe "error scenarios" do
    test "handles server data loading failure gracefully", %{conn: conn} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:error, "Connection failed"}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Failed to load server data"
      assert html =~ "Connection failed"
    end

    test "handles malformed server data gracefully", %{conn: conn} do
      malformed_data = %{
        "name" => "context7",
        # Invalid
        "connection_status" => "unknown_status",
        "health" => %{
          "status" => nil,
          "response_time_ms" => "invalid"
        }
      }

      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, malformed_data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "MCP Server"
      # Should handle gracefully
      assert html =~ "context7"
    end

    test "handles tab switching during data load", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      # Switch tabs rapidly
      view
      |> element("button[phx-value-tab='tools']")
      |> render_click()

      view
      |> element("button[phx-value-tab='logs']")
      |> render_click()

      html = render(view)
      assert html =~ "Server Logs"
    end
  end

  describe "refresh functionality" do
    test "displays refresh button", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Refresh Data"
    end

    test "refreshes data on button click", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, 2, fn _ ->
        {:ok, data}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/context7")

      html =
        view
        |> element("button[phx-click='refresh_data']")
        |> render_click()

      assert html =~ "Server data refreshed"
    end

    test "shows last refresh timestamp", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Last updated:"
      assert html =~ ~r/\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}/
    end
  end

  describe "navigation links" do
    test "displays back to servers list link", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "Back to Servers"
      assert html =~ "href=\"/mcp/servers\""
    end

    test "displays link to main MCP dashboard", %{conn: conn, server_data: data} do
      expect(McpAutoLoader, :get_server_data, fn _ ->
        {:ok, data}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/context7")

      assert html =~ "MCP Dashboard"
      assert html =~ "href=\"/mcp\""
    end
  end
end
