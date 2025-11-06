defmodule PrismaticWeb.Mcp.ServerDetailLiveTest do
  @moduledoc """
  Comprehensive test suite for MCP Server Detail View

  Tests cover:
  - UI rendering and structure (server details, metrics, logs)
  - Real-time updates via PubSub (mcp:telemetry, mcp:health)
  - Server configuration display
  - Performance metrics visualization
  - Execution logs display
  - Server capabilities listing
  - Reload functionality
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
    # Mock server details
    mock_server_details = %{
      "name" => "prismatic-mcp",
      "description" => "Prismatic MCP Server",
      "type" => "http",
      "enabled" => true,
      "priority" => 1,
      "autoLoad" => true,
      "baseUrl" => "http://localhost:4000/api/mcp",
      "timeout" => 30_000,
      "capabilities" => ["coordination", "diagnostics", "testing"],
      "health" => %{
        "status" => "healthy",
        "response_time_ms" => 45,
        "success_rate" => 98.5,
        "last_check" => "2025-11-05T12:00:00Z",
        "uptime_seconds" => 86_400,
        "errors" => []
      },
      "metrics" => %{
        "total_requests" => 15_234,
        "successful_requests" => 15_012,
        "failed_requests" => 222,
        "average_response_time_ms" => 52,
        "p95_response_time_ms" => 125,
        "p99_response_time_ms" => 250
      },
      "recent_logs" => [
        %{
          "timestamp" => "2025-11-05T12:00:00Z",
          "level" => "info",
          "message" => "Tool executed successfully",
          "metadata" => %{"tool" => "blackboard.get", "duration_ms" => 45}
        },
        %{
          "timestamp" => "2025-11-05T11:59:30Z",
          "level" => "warn",
          "message" => "Slow response detected",
          "metadata" => %{"tool" => "claude.compile_check", "duration_ms" => 2500}
        },
        %{
          "timestamp" => "2025-11-05T11:59:00Z",
          "level" => "error",
          "message" => "Tool execution failed",
          "metadata" => %{"tool" => "test.failing_tool", "error" => "Connection timeout"}
        }
      ]
    }

    {:ok, server_details: mock_server_details}
  end

  describe "mount/3" do
    test "renders server detail page with header", %{conn: conn, server_details: details} do
      # Mock McpAutoLoader response
      expect(McpAutoLoader, :get_server_details, fn "prismatic-mcp" ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "MCP Server: prismatic-mcp"
      assert html =~ "Prismatic MCP Server"
    end

    test "subscribes to PubSub topics when connected", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      # Verify PubSub subscription by sending messages
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:telemetry",
        {:server_metrics_updated, %{server: "prismatic-mcp", metrics: %{}}}
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:health",
        {:health_status_changed, %{server: "prismatic-mcp", status: "healthy"}}
      )

      # View should still be alive and processing messages
      assert render(view) =~ "MCP Server"
    end

    test "loads server details on mount", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn "prismatic-mcp" ->
        {:ok, details}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Prismatic MCP Server"
      assert html =~ "http://localhost:4000/api/mcp"
      assert view.assigns.server_name == "prismatic-mcp"
    end

    test "handles server not found gracefully", %{conn: conn} do
      expect(McpAutoLoader, :get_server_details, fn "nonexistent-server" ->
        {:error, :not_found}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/nonexistent-server")

      assert html =~ "Server not found"
      assert html =~ "nonexistent-server"
    end
  end

  describe "server configuration display" do
    test "displays server configuration details", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Server Configuration"
      assert html =~ "Base URL"
      assert html =~ "http://localhost:4000/api/mcp"
      assert html =~ "Type: http"
      assert html =~ "Priority: 1"
      assert html =~ "Timeout: 30000ms"
    end

    test "displays enabled/disabled status", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Enabled"
      # Enabled status color
      assert html =~ "bg-green-100"
    end

    test "displays auto-load status", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Auto-load: Yes"
    end
  end

  describe "capabilities display" do
    test "displays server capabilities as badges", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Capabilities"
      assert html =~ "coordination"
      assert html =~ "diagnostics"
      assert html =~ "testing"
    end

    test "displays message when no capabilities", %{conn: conn, server_details: details} do
      details_no_caps = Map.put(details, "capabilities", [])

      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details_no_caps}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "No capabilities defined"
    end
  end

  describe "health status display" do
    test "displays health status with badge", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Health Status"
      assert html =~ "Healthy"
      assert html =~ "bg-green-100"
    end

    test "displays response time metric", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Response Time"
      assert html =~ "45ms"
    end

    test "displays success rate metric", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Success Rate"
      assert html =~ "98.5%"
    end

    test "displays uptime information", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Uptime"
      # 86400 seconds
      assert html =~ "24h"
    end

    test "displays last health check timestamp", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Last Check"
      assert html =~ "2025-11-05 12:00:00"
    end

    test "displays error messages for unhealthy server", %{conn: conn, server_details: details} do
      unhealthy_details =
        details
        |> put_in(["health", "status"], "unhealthy")
        |> put_in(["health", "errors"], ["Connection timeout", "Authentication failed"])

      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, unhealthy_details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Unhealthy"
      assert html =~ "bg-red-100"
      assert html =~ "Connection timeout"
      assert html =~ "Authentication failed"
    end
  end

  describe "performance metrics display" do
    test "displays request statistics", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Performance Metrics"
      assert html =~ "Total Requests"
      assert html =~ "15,234"
      assert html =~ "Successful"
      assert html =~ "15,012"
      assert html =~ "Failed"
      assert html =~ "222"
    end

    test "displays response time percentiles", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Average Response Time"
      assert html =~ "52ms"
      assert html =~ "P95"
      assert html =~ "125ms"
      assert html =~ "P99"
      assert html =~ "250ms"
    end

    test "calculates and displays error rate", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Error Rate"
      # 222 failed / 15234 total = ~1.5%
      assert html =~ "1.5%"
    end
  end

  describe "execution logs display" do
    test "displays recent execution logs", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Recent Logs"
      assert html =~ "Tool executed successfully"
      assert html =~ "Slow response detected"
      assert html =~ "Tool execution failed"
    end

    test "displays log levels with correct colors", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "INFO"
      assert html =~ "WARN"
      assert html =~ "ERROR"
      # Info level
      assert html =~ "bg-blue-100"
      # Warn level
      assert html =~ "bg-yellow-100"
      # Error level
      assert html =~ "bg-red-100"
    end

    test "displays log timestamps", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "2025-11-05 12:00:00"
      assert html =~ "2025-11-05 11:59:30"
      assert html =~ "2025-11-05 11:59:00"
    end

    test "displays log metadata as formatted JSON", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "blackboard.get"
      assert html =~ "claude.compile_check"
      assert html =~ "Connection timeout"
    end

    test "displays empty message when no logs", %{conn: conn, server_details: details} do
      details_no_logs = Map.put(details, "recent_logs", [])

      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details_no_logs}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "No recent logs available"
    end
  end

  describe "reload server functionality" do
    test "displays reload server button", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Reload Server"
    end

    test "reloads server successfully", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      expect(McpAutoLoader, :load_server, fn "prismatic-mcp" ->
        {:ok, %{status: "loaded"}}
      end)

      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      html =
        view
        |> element("button[phx-click='reload_server']")
        |> render_click()

      assert html =~ "Server reloaded successfully"
    end

    test "shows error message on reload failure", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      expect(McpAutoLoader, :load_server, fn "prismatic-mcp" ->
        {:error, "Connection failed"}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      html =
        view
        |> element("button[phx-click='reload_server']")
        |> render_click()

      assert html =~ "Failed to reload"
      assert html =~ "Connection failed"
    end
  end

  describe "real-time updates" do
    test "handles PubSub metrics update events", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      expect(McpAutoLoader, :get_server_details, fn _ ->
        updated_details = put_in(details, ["metrics", "total_requests"], 16_000)
        {:ok, updated_details}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      # Send metrics update
      send(view.pid, {:server_metrics_updated, %{server: "prismatic-mcp", metrics: %{total_requests: 16_000}}})

      html = render(view)
      assert html =~ "16,000"
    end

    test "handles PubSub health status change events", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      expect(McpAutoLoader, :get_server_details, fn _ ->
        updated_details = put_in(details, ["health", "status"], "degraded")
        {:ok, updated_details}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      # Send health update
      send(view.pid, {:health_status_changed, %{server: "prismatic-mcp", status: "degraded"}})

      html = render(view)
      assert html =~ "Degraded"
    end
  end

  describe "navigation" do
    test "displays back to servers list link", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Back to Servers"
      assert html =~ "href=\"/mcp/servers\""
    end

    test "displays edit server link", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Edit Configuration"
      assert html =~ "href=\"/mcp/config?server=prismatic-mcp\""
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels for metric sections", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ ~r/aria-label=\"Health status\"/
      assert html =~ ~r/aria-label=\"Performance metrics\"/
      assert html =~ ~r/aria-label=\"Server capabilities\"/
    end

    test "has proper button labels for actions", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ ~r/aria-label=\"Reload server\"/
      assert html =~ ~r/aria-label=\"Edit server configuration\"/
    end

    test "has semantic HTML structure", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      # Check for proper heading structure
      assert html =~ ~r/<h1[^>]*>.*MCP Server.*<\/h1>/s

      # Check for proper sections
      assert html =~ ~r/<section[^>]*>/
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly grid classes", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      # Check for responsive grid classes
      assert html =~ ~r/grid.*grid-cols-1.*md:grid-cols-2.*lg:grid-cols-3/
      assert html =~ ~r/flex.*flex-col.*sm:flex-row/
    end
  end

  describe "error scenarios" do
    test "handles server details loading failure gracefully", %{conn: conn} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:error, "Connection failed"}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Failed to load server details"
      assert html =~ "Connection failed"
    end

    test "handles malformed server data gracefully", %{conn: conn} do
      malformed_details = %{
        "name" => "prismatic-mcp",
        "health" => %{
          # Invalid status
          "status" => "unknown_status",
          # Invalid type
          "response_time_ms" => "invalid"
        }
      }

      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, malformed_details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "MCP Server"
      # Should handle gracefully and display what it can
      assert html =~ "prismatic-mcp"
    end

    test "handles missing metrics gracefully", %{conn: conn, server_details: details} do
      details_no_metrics = Map.delete(details, "metrics")

      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details_no_metrics}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "MCP Server"
      assert html =~ "No performance metrics available"
    end
  end

  describe "refresh functionality" do
    test "handles manual refresh action", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, 2, fn _ ->
        {:ok, details}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      html =
        view
        |> element("button[phx-click='refresh_details']")
        |> render_click()

      assert html =~ "Server details refreshed"
    end

    test "shows last refresh timestamp", %{conn: conn, server_details: details} do
      expect(McpAutoLoader, :get_server_details, fn _ ->
        {:ok, details}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers/prismatic-mcp")

      assert html =~ "Last updated:"
      assert html =~ ~r/\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}/
    end
  end
end
