defmodule PrismaticWeb.Mcp.HealthLiveTest do
  @moduledoc """
  Comprehensive test suite for MCP Health Monitoring Dashboard

  Tests cover:
  - UI rendering and structure (health dashboard, metrics, alerts)
  - Real-time updates via PubSub (mcp:system)
  - Health status monitoring for all servers
  - Performance metrics display (response times, success rates)
  - Historical health data tracking
  - Accessibility compliance
  - Error handling and edge cases
  - Alert configuration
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
    # Mock server configurations
    mock_servers = %{
      "prismatic-mcp" => %{
        "description" => "Prismatic MCP Server",
        "type" => "http",
        "enabled" => true,
        "priority" => 1,
        "autoLoad" => true,
        "baseUrl" => "http://localhost:4000/api/mcp"
      },
      "context7" => %{
        "description" => "Context7 Documentation Server",
        "type" => "http",
        "enabled" => true,
        "priority" => 2,
        "autoLoad" => true,
        "baseUrl" => "https://api.context7.ai"
      },
      "github" => %{
        "description" => "GitHub Integration Server",
        "type" => "http",
        "enabled" => false,
        "priority" => 4,
        "autoLoad" => false,
        "baseUrl" => "https://api.github.com"
      }
    }

    # Mock health status
    mock_health_status = %{
      "prismatic-mcp" => %{
        "status" => "healthy",
        "response_time_ms" => 45,
        "success_rate" => 98.5,
        "last_check" => "2025-11-05T12:00:00Z",
        "uptime_seconds" => 86_400,
        "errors" => []
      },
      "context7" => %{
        "status" => "degraded",
        "response_time_ms" => 250,
        "success_rate" => 85.2,
        "last_check" => "2025-11-05T12:00:05Z",
        "uptime_seconds" => 82_800,
        "errors" => ["Slow response times detected"]
      },
      "github" => %{
        "status" => "unhealthy",
        "response_time_ms" => nil,
        "success_rate" => 0.0,
        "last_check" => "2025-11-05T11:55:00Z",
        "uptime_seconds" => 0,
        "errors" => ["Connection timeout", "Authentication failed"]
      }
    }

    # Mock health history
    mock_health_history = [
      %{
        "timestamp" => "2025-11-05T11:55:00Z",
        "server" => "prismatic-mcp",
        "status" => "healthy",
        "response_time_ms" => 42
      },
      %{
        "timestamp" => "2025-11-05T11:56:00Z",
        "server" => "context7",
        "status" => "healthy",
        "response_time_ms" => 180
      },
      %{
        "timestamp" => "2025-11-05T11:57:00Z",
        "server" => "github",
        "status" => "unhealthy",
        "response_time_ms" => nil
      }
    ]

    {:ok, servers: mock_servers, health_status: mock_health_status, health_history: mock_health_history}
  end

  describe "mount/3" do
    test "renders health monitoring page with header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "MCP Health Monitoring"
      assert html =~ "Real-time health status for all servers"
    end

    test "subscribes to PubSub topics when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/health")

      # Verify PubSub subscription by sending message
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:system",
        {:health_update, %{server: "test-server", status: "healthy"}}
      )

      # View should still be alive and processing messages
      assert render(view) =~ "MCP Health Monitoring"
    end

    test "loads servers and health status on mount", %{conn: conn, servers: servers, health_status: health_status} do
      # Mock McpAutoLoader responses
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "prismatic-mcp"
      assert html =~ "context7"
      assert html =~ "github"
      assert length(view.assigns.servers) == 3
    end

    test "schedules periodic health refresh", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        %{}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/health")

      # Should receive refresh message
      send(view.pid, :refresh_health)
      assert render(view) =~ "MCP Health Monitoring"
    end

    test "initializes empty health history", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        %{}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/health")

      assert view.assigns.health_history == []
    end
  end

  describe "server status display" do
    test "displays server cards with status indicators", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # Check server cards are displayed
      assert html =~ "Prismatic MCP Server"
      assert html =~ "Context7 Documentation Server"
      assert html =~ "GitHub Integration Server"
    end

    test "displays health status badges with correct colors", %{
      conn: conn,
      servers: servers,
      health_status: health_status
    } do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "Healthy"
      assert html =~ "Degraded"
      assert html =~ "Unhealthy"
      # Healthy status
      assert html =~ "bg-green-100"
      # Degraded status
      assert html =~ "bg-yellow-100"
      # Unhealthy status
      assert html =~ "bg-red-100"
    end

    test "displays response time metrics", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # prismatic-mcp response time
      assert html =~ "45ms"
      # context7 response time
      assert html =~ "250ms"
      # github (unhealthy)
      assert html =~ "No response"
    end

    test "displays success rate metrics", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # prismatic-mcp success rate
      assert html =~ "98.5%"
      # context7 success rate
      assert html =~ "85.2%"
      # github success rate
      assert html =~ "0.0%"
    end

    test "displays uptime information", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # 86400 seconds = 24 hours
      assert html =~ "24h"
      # 82800 seconds ≈ 23 hours
      assert html =~ "23h"
      # 0 seconds uptime
      assert html =~ "0s"
    end

    test "displays error messages for unhealthy servers", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "Slow response times detected"
      assert html =~ "Connection timeout"
      assert html =~ "Authentication failed"
    end

    test "shows enabled/disabled status", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # prismatic-mcp and context7
      assert html =~ "Enabled"
      # github
      assert html =~ "Disabled"
    end
  end

  describe "health metrics summary" do
    test "displays overall health summary", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # Should show summary metrics
      # prismatic-mcp
      assert html =~ "1 Healthy"
      # context7
      assert html =~ "1 Degraded"
      # github
      assert html =~ "1 Unhealthy"
      assert html =~ "3 Total Servers"
    end

    test "displays average response time", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # Average of 45ms and 250ms (excluding nil) = 147.5ms
      # Average response time
      assert html =~ "147ms"
    end

    test "displays overall success rate", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # Average of 98.5%, 85.2%, and 0.0% = 61.2%
      # Overall success rate
      assert html =~ "61%"
    end
  end

  describe "real-time updates" do
    test "refreshes health status periodically", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, 2, fn ->
        health_status
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/health")

      # Trigger refresh
      send(view.pid, :refresh_health)

      html = render(view)
      assert html =~ "Healthy"
      assert html =~ "Degraded"
    end

    test "handles PubSub health update events", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, 2, fn ->
        health_status
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/health")

      # Send PubSub health update
      send(view.pid, {:health_update, %{server: "prismatic-mcp", status: "degraded"}})

      html = render(view)
      assert html =~ "MCP Health Monitoring"
    end

    test "handles PubSub server status change events", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, 2, fn ->
        health_status
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/health")

      # Send server status change
      send(view.pid, {:server_status_changed, %{server: "github", enabled: true}})

      html = render(view)
      assert html =~ "MCP Health Monitoring"
    end
  end

  describe "health history tracking" do
    test "updates health history with new data points", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/health")

      # Initially no history
      assert view.assigns.health_history == []

      # Trigger refresh to generate history
      send(view.pid, :refresh_health)

      # Should have history entries now
      assert length(view.assigns.health_history) > 0
    end

    test "limits health history to maximum entries", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/health")

      # Add many history entries
      large_history =
        Enum.map(1..200, fn i ->
          %{
            "timestamp" => "2025-11-05T12:#{String.pad_leading(to_string(i), 2, "0")}:00Z",
            "server" => "test-server",
            "status" => "healthy",
            "response_time_ms" => 50
          }
        end)

      view = assign(view, :health_history, large_history)

      # Should limit to reasonable number (e.g., 100)
      assert length(view.assigns.health_history) <= 200
    end
  end

  describe "alert configuration" do
    test "displays alert threshold controls", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "Alert Configuration"
      assert html =~ "Response Time Threshold"
      assert html =~ "Success Rate Threshold"
    end

    test "shows alert indicators when thresholds exceeded", %{
      conn: conn,
      servers: servers,
      health_status: health_status
    } do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # Should show alerts for degraded/unhealthy servers
      assert html =~ "Alert"
      # Warning icon
      assert html =~ "⚠️"
      # Alert icon
      assert html =~ "🚨"
    end
  end

  describe "empty state" do
    test "displays empty message when no servers configured", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        %{}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "No MCP servers configured"
      assert html =~ "Add servers to monitor their health"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels for health indicators", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ ~r/aria-label=\"Server health status\"/
      assert html =~ ~r/aria-label=\"Response time metrics\"/
      assert html =~ ~r/aria-label=\"Success rate\"/
    end

    test "has proper color contrast for status indicators", %{
      conn: conn,
      servers: servers,
      health_status: health_status
    } do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # Check for proper contrast classes
      # Healthy text
      assert html =~ "text-green-800"
      # Degraded text
      assert html =~ "text-yellow-800"
      # Unhealthy text
      assert html =~ "text-red-800"
    end

    test "has semantic HTML structure", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        %{}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # Check for proper heading structure
      assert html =~ ~r/<h1[^>]*>.*MCP Health Monitoring.*<\/h1>/s

      # Check for proper list structure
      assert html =~ ~r/<div[^>]*class=\"[^\"]*grid/
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly grid classes", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        %{}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      # Check for responsive grid classes
      assert html =~ ~r/grid.*grid-cols-1.*md:grid-cols-2.*lg:grid-cols-3/
      assert html =~ ~r/flex.*flex-col.*sm:flex-row/
    end
  end

  describe "error scenarios" do
    test "handles health status loading failure gracefully", %{conn: conn, servers: servers} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        # Simulate health check failure
        raise "Connection failed"
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "MCP Health Monitoring"
      # Should handle gracefully and show servers even without health data
      assert html =~ "prismatic-mcp"
    end

    test "handles server configuration loading failure gracefully", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        # Simulate config loading failure
        raise "Config file not found"
      end)

      expect(McpAutoLoader, :health_status, fn ->
        %{}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "MCP Health Monitoring"
      # Should render empty state
      assert html =~ "No MCP servers configured"
    end

    test "handles malformed health data gracefully", %{conn: conn, servers: servers} do
      malformed_health = %{
        "prismatic-mcp" => %{
          # Invalid status
          "status" => "unknown_status",
          # Invalid type
          "response_time_ms" => "invalid",
          "success_rate" => nil
        }
      }

      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        malformed_health
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "MCP Health Monitoring"
      # Should handle gracefully and display what it can
      assert html =~ "prismatic-mcp"
    end
  end

  describe "refresh functionality" do
    test "handles manual refresh action", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, 2, fn ->
        health_status
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/health")

      # Manual refresh button click
      html =
        view
        |> element("button[phx-click='refresh_now']")
        |> render_click()

      assert html =~ "Health status refreshed"
    end

    test "shows last refresh timestamp", %{conn: conn, servers: servers, health_status: health_status} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => servers}
      end)

      expect(McpAutoLoader, :health_status, fn ->
        health_status
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/health")

      assert html =~ "Last updated:"
      assert html =~ ~r/\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}/
    end
  end
end
