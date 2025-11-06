defmodule PrismaticWeb.Mcp.ServersLiveTest do
  @moduledoc """
  Comprehensive test suite for MCP Servers Dashboard

  Tests cover:
  - UI rendering and structure
  - Real-time updates via PubSub
  - User interactions (toggle, reload, search, filter)
  - Accessibility compliance
  - Error handling
  - Integration with McpAutoLoader backend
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
    # Mock MCP configuration
    mock_config = %{
      "mcpServers" => %{
        "test-server-1" => %{
          "description" => "Test Server 1",
          "type" => "http",
          "enabled" => true,
          "priority" => 1,
          "autoLoad" => true,
          "capabilities" => ["testing", "coordination"],
          "baseUrl" => "http://localhost:4000/api/mcp"
        },
        "test-server-2" => %{
          "description" => "Test Server 2",
          "type" => "stdio",
          "enabled" => false,
          "priority" => 2,
          "autoLoad" => false,
          "capabilities" => ["documentation"],
          "command" => "npx"
        },
        "test-server-3" => %{
          "description" => "Test Server 3",
          "type" => "http",
          "enabled" => true,
          "priority" => 3,
          "autoLoad" => true,
          "capabilities" => [],
          "baseUrl" => "http://localhost:5000/api"
        }
      },
      "policy" => %{
        "autoLoadOnStartup" => true,
        "loadOrder" => "priority",
        "failureMode" => "continue"
      }
    }

    mock_health = %{
      "test-server-1" => :healthy,
      "test-server-2" => :not_loaded,
      "test-server-3" => :degraded
    }

    {:ok, config: mock_config, health: mock_health}
  end

  describe "mount/3" do
    test "renders server management page with header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "MCP Server Management"
      assert html =~ "Manage Model Context Protocol servers"
    end

    test "subscribes to PubSub topics when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      # Verify PubSub subscription by sending message
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:telemetry",
        {:mcp_health_update, %{"test-server-1" => :unhealthy}}
      )

      # View should still be alive and processing messages
      assert render(view) =~ "MCP Server Management"
    end

    test "loads server configuration on mount", %{conn: conn, config: config} do
      # Mock McpAutoLoader responses
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "test-server-1"
      assert html =~ "test-server-2"
      assert html =~ "test-server-3"
    end

    test "displays statistics cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "Total Servers"
      assert html =~ "Enabled Servers"
      assert html =~ "Healthy Servers"
      assert html =~ "Auto-Load Enabled"
    end

    test "displays action buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "Reload Config"
      assert html =~ "Reload All Servers"
    end
  end

  describe "server list display" do
    test "renders all servers from configuration", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      # Check all server names are present
      assert html =~ "test-server-1"
      assert html =~ "Test Server 1"
      assert html =~ "test-server-2"
      assert html =~ "Test Server 2"
      assert html =~ "test-server-3"
      assert html =~ "Test Server 3"
    end

    test "displays server priorities", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      # Priorities should be visible
      assert html =~ "Priority 1"
      assert html =~ "Priority 2"
      assert html =~ "Priority 3"
    end

    test "displays server types with badges", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "HTTP"
      assert html =~ "STDIO"
    end

    test "displays health status badges", %{conn: conn, config: config, health: health} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> health end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "Healthy"
      assert html =~ "Not Loaded"
      assert html =~ "Degraded"
    end

    test "displays capabilities", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "testing"
      assert html =~ "coordination"
      assert html =~ "documentation"
    end

    test "shows auto-load indicators", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      # Should have checkmarks for auto-load enabled servers
      assert html =~ "hero-check-circle"
      assert html =~ "hero-x-circle"
    end

    test "sorts servers by priority", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      # Extract server names in order they appear
      html = render(view)
      server_1_pos = html |> :binary.match("test-server-1") |> elem(0)
      server_2_pos = html |> :binary.match("test-server-2") |> elem(0)
      server_3_pos = html |> :binary.match("test-server-3") |> elem(0)

      # Should be sorted by priority (1, 2, 3)
      assert server_1_pos < server_2_pos
      assert server_2_pos < server_3_pos
    end
  end

  describe "statistics calculation" do
    test "calculates total servers correctly", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html = render(view)
      assert html =~ ~r/Total Servers.*?3/s
    end

    test "calculates enabled servers correctly", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html = render(view)
      # test-server-1 and test-server-3 are enabled
      assert html =~ ~r/Enabled Servers.*?2/s
    end

    test "calculates auto-load servers correctly", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html = render(view)
      # test-server-1 and test-server-3 have autoLoad: true
      assert html =~ ~r/Auto-Load Enabled.*?2/s
    end

    test "calculates healthy servers correctly", %{conn: conn, config: config, health: health} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> health end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html = render(view)
      # Only test-server-1 is healthy
      assert html =~ ~r/Healthy Servers.*?1/s
    end
  end

  describe "toggle_server event" do
    test "toggles server from enabled to disabled", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, 2, fn -> config end)
      expect(McpAutoLoader, :health_status, 2, fn -> %{} end)

      expect(McpAutoLoader, :toggle_server, fn "test-server-1", false ->
        :ok
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("input[type='checkbox'][phx-value-server='test-server-1']")
        |> render_click(%{server: "test-server-1", enabled: "false"})

      assert html =~ "Server test-server-1 disabled"
    end

    test "toggles server from disabled to enabled", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, 2, fn -> config end)
      expect(McpAutoLoader, :health_status, 2, fn -> %{} end)

      expect(McpAutoLoader, :toggle_server, fn "test-server-2", true ->
        :ok
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("input[type='checkbox'][phx-value-server='test-server-2']")
        |> render_click(%{server: "test-server-2", enabled: "true"})

      assert html =~ "Server test-server-2 enabled"
    end

    test "shows error flash on toggle failure", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      expect(McpAutoLoader, :toggle_server, fn _name, _enabled ->
        {:error, :connection_failed}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("input[type='checkbox'][phx-value-server='test-server-1']")
        |> render_click(%{server: "test-server-1", enabled: "false"})

      assert html =~ "Failed to toggle server"
      assert html =~ "connection_failed"
    end
  end

  describe "reload_server event" do
    test "reloads individual server successfully", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, 2, fn -> config end)
      expect(McpAutoLoader, :health_status, 2, fn -> %{} end)

      expect(McpAutoLoader, :load_server, fn "test-server-1" ->
        {:ok, %{status: :loaded}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("button[phx-value-server='test-server-1'][phx-click='reload_server']")
        |> render_click()

      assert html =~ "Server test-server-1 reloaded successfully"
    end

    test "shows error on reload failure", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      expect(McpAutoLoader, :load_server, fn _name ->
        {:error, :timeout}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("button[phx-value-server='test-server-1'][phx-click='reload_server']")
        |> render_click()

      assert html =~ "Failed to reload server"
      assert html =~ "timeout"
    end
  end

  describe "reload_all event" do
    test "reloads all servers successfully", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, 2, fn -> config end)
      expect(McpAutoLoader, :health_status, 2, fn -> %{} end)

      expect(McpAutoLoader, :load_all, fn [force: true] ->
        {:ok,
         [
           {"test-server-1", {:ok, %{}}},
           {"test-server-2", {:ok, %{}}},
           {"test-server-3", {:ok, %{}}}
         ]}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("button[phx-click='reload_all']")
        |> render_click()

      assert html =~ "Reloaded 3/3 servers successfully"
    end

    test "reports partial reload success", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, 2, fn -> config end)
      expect(McpAutoLoader, :health_status, 2, fn -> %{} end)

      expect(McpAutoLoader, :load_all, fn [force: true] ->
        {:ok,
         [
           {"test-server-1", {:ok, %{}}},
           {"test-server-2", {:error, :failed}},
           {"test-server-3", {:ok, %{}}}
         ]}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("button[phx-click='reload_all']")
        |> render_click()

      assert html =~ "Reloaded 2/3 servers successfully"
    end

    test "shows error on reload_all failure", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      expect(McpAutoLoader, :load_all, fn [force: true] ->
        {:error, :system_unavailable}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("button[phx-click='reload_all']")
        |> render_click()

      assert html =~ "Failed to reload servers"
      assert html =~ "system_unavailable"
    end
  end

  describe "reload_config event" do
    test "reloads configuration successfully", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, 2, fn -> config end)
      expect(McpAutoLoader, :health_status, 2, fn -> %{} end)

      expect(McpAutoLoader, :reload_config, fn -> :ok end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("button[phx-click='reload_config']")
        |> render_click()

      assert html =~ "Configuration reloaded from .claude/mcp-servers.json"
    end

    test "shows error on config reload failure", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      expect(McpAutoLoader, :reload_config, fn -> {:error, :file_not_found} end)

      {:ok, view, _html} = live(conn, ~p"/mcp/servers")

      html =
        view
        |> element("button[phx-click='reload_config']")
        |> render_click()

      assert html =~ "Failed to reload config"
      assert html =~ "file_not_found"
    end
  end

  describe "real-time updates" do
    test "refreshes health status periodically", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, 2, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{"test-server-1" => :healthy} end)
      expect(McpAutoLoader, :health_status, fn -> %{"test-server-1" => :unhealthy} end)

      {:ok, view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "Healthy"

      # Trigger refresh
      send(view.pid, :refresh_health)

      html = render(view)
      assert html =~ "Unhealthy"
    end

    test "handles PubSub health updates", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, 2, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{"test-server-1" => :healthy} end)
      expect(McpAutoLoader, :health_status, fn -> %{"test-server-1" => :degraded} end)

      {:ok, view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "Healthy"

      # Send PubSub update
      send(view.pid, {:mcp_health_update, %{"test-server-1" => :degraded}})

      html = render(view)
      assert html =~ "Degraded"
    end
  end

  describe "configuration policy display" do
    test "displays policy settings", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "Configuration Policy"
      assert html =~ "Auto-Load on Startup"
      assert html =~ "Enabled"
      assert html =~ "Load Order"
      assert html =~ "priority"
      assert html =~ "Failure Mode"
      assert html =~ "continue"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels for toggle switches", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ ~r/aria-label="Toggle .+ server"/
    end

    test "has proper button labels", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ ~r/aria-label="Reload configuration from file"/
      assert html =~ ~r/aria-label="Reload all enabled servers"/
    end

    test "has semantic HTML structure", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      # Check for proper heading structure
      assert html =~ ~r/<h1[^>]*>.*MCP Server Management.*<\/h1>/s
      assert html =~ ~r/<h2[^>]*>.*Configuration Policy.*<\/h2>/s

      # Check for proper table structure
      assert html =~ "<table"
      assert html =~ "<thead"
      assert html =~ "<tbody"
      assert html =~ ~r/<th scope="col"/
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly viewport classes", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn -> config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      # Check for responsive grid classes
      assert html =~ ~r/grid.*grid-cols-1.*sm:grid-cols-2.*lg:grid-cols-4/
      assert html =~ ~r/flex.*flex-col.*sm:flex-row/
    end
  end

  describe "error scenarios" do
    test "handles empty server configuration gracefully", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn -> %{"mcpServers" => %{}} end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "MCP Server Management"
      # Should show 0 servers
      assert html =~ ~r/Total Servers.*?0/s
    end

    test "handles nil configuration values gracefully", %{conn: conn} do
      bad_config = %{
        "mcpServers" => %{
          "incomplete-server" => %{
            "description" => nil,
            "enabled" => nil,
            "priority" => nil,
            "autoLoad" => nil
          }
        }
      }

      expect(McpAutoLoader, :get_config, fn -> bad_config end)
      expect(McpAutoLoader, :health_status, fn -> %{} end)

      {:ok, _view, html} = live(conn, ~p"/mcp/servers")

      assert html =~ "incomplete-server"
      # Should use default values
      refute html =~ "Priority null"
    end
  end
end
