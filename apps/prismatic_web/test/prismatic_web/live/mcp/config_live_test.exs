defmodule PrismaticWeb.Mcp.ConfigLiveTest do
  @moduledoc """
  Comprehensive test suite for MCP Server Configuration Dashboard

  Tests cover:
  - UI rendering and structure (config forms, server list, validation)
  - Configuration management (add/edit/delete servers)
  - Import/export functionality
  - API key management and security
  - Connection testing
  - Form validation and error handling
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
    # Mock server configurations
    mock_config = %{
      "mcpServers" => %{
        "prismatic-mcp" => %{
          "description" => "Prismatic MCP Server",
          "type" => "http",
          "enabled" => true,
          "priority" => 1,
          "autoLoad" => true,
          "baseUrl" => "http://localhost:4000/api/mcp",
          "apiKey" => "secret-key-123",
          "timeout" => 30_000,
          "capabilities" => ["coordination", "diagnostics"]
        },
        "context7" => %{
          "description" => "Context7 Documentation Server",
          "type" => "http",
          "enabled" => true,
          "priority" => 2,
          "autoLoad" => true,
          "baseUrl" => "https://api.context7.ai",
          "apiKey" => "context7-key-456",
          "timeout" => 15_000,
          "capabilities" => ["documentation", "search"]
        }
      }
    }

    {:ok, config: mock_config}
  end

  describe "mount/3" do
    test "renders configuration management page with header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "MCP Configuration"
      assert html =~ "Add/Edit MCP server configurations"
    end

    test "loads existing configuration on mount", %{conn: conn, config: config} do
      # Mock McpAutoLoader response
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "prismatic-mcp"
      assert html =~ "context7"
      assert html =~ "Prismatic MCP Server"
      assert html =~ "Context7 Documentation Server"
      assert length(view.assigns.servers) == 2
    end

    test "defaults to view mode", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      assert view.assigns.mode == :view
      assert view.assigns.selected_server == nil
    end

    test "displays server count badge", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "2 servers configured"
    end
  end

  describe "server list display" do
    test "displays servers in table format", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      # Check server table headers
      assert html =~ "Server Name"
      assert html =~ "Description"
      assert html =~ "Type"
      assert html =~ "Status"
      assert html =~ "Priority"
      assert html =~ "Actions"
    end

    test "displays server properties correctly", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "prismatic-mcp"
      assert html =~ "Prismatic MCP Server"
      assert html =~ "http"
      assert html =~ "Priority 1"
      assert html =~ "Priority 2"
    end

    test "displays enabled/disabled status", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "Enabled"
      # Enabled status color
      assert html =~ "bg-green-100"
    end

    test "shows edit and delete buttons for each server", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "Edit Server"
      assert html =~ "Delete Server"
      # Should have buttons for each server
      assert ~r/Edit Server/ |> Regex.scan(html) |> length() == 2
      assert ~r/Delete Server/ |> Regex.scan(html) |> length() == 2
    end

    test "displays API key status (masked)", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "API Key: ****"
      # Should be masked
      refute html =~ "secret-key-123"
      # Should be masked
      refute html =~ "context7-key-456"
    end
  end

  describe "add server functionality" do
    test "displays add server button", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "Add New Server"
    end

    test "shows add server form when clicked", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      html =
        view
        |> element("button[phx-click='add_server']")
        |> render_click()

      assert html =~ "Add MCP Server"
      assert html =~ "Server Name"
      assert html =~ "Description"
      assert html =~ "Base URL"
      assert html =~ "API Key"
    end

    test "validates required fields in add form", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Open add form
      view
      |> element("button[phx-click='add_server']")
      |> render_click()

      # Submit empty form
      html =
        view
        |> element("form[phx-submit='save_server']")
        |> render_submit(%{server: %{}})

      assert html =~ "Server name is required"
      assert html =~ "Description is required"
      assert html =~ "Base URL is required"
    end

    test "validates URL format", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Open add form
      view
      |> element("button[phx-click='add_server']")
      |> render_click()

      # Submit form with invalid URL
      html =
        view
        |> element("form[phx-submit='save_server']")
        |> render_submit(%{
          server: %{
            "name" => "test-server",
            "description" => "Test Server",
            "base_url" => "invalid-url"
          }
        })

      assert html =~ "Invalid URL format"
    end

    test "successfully adds new server", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      expect(McpAutoLoader, :save_config, fn new_config ->
        assert new_config["mcpServers"]["test-server"]["description"] == "Test Server"
        :ok
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Open add form
      view
      |> element("button[phx-click='add_server']")
      |> render_click()

      # Submit valid form
      html =
        view
        |> element("form[phx-submit='save_server']")
        |> render_submit(%{
          server: %{
            "name" => "test-server",
            "description" => "Test Server",
            "base_url" => "https://api.test.com",
            "api_key" => "test-key",
            "enabled" => "true",
            "priority" => "3"
          }
        })

      assert html =~ "Server added successfully"
      assert html =~ "test-server"
    end
  end

  describe "edit server functionality" do
    test "navigates to edit mode when server selected", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config?server=prismatic-mcp")

      assert view.assigns.mode == :edit
      assert view.assigns.selected_server == "prismatic-mcp"
    end

    test "displays edit form with current values", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      html =
        view
        |> element("button[phx-value-server='prismatic-mcp']", "Edit Server")
        |> render_click()

      assert html =~ "Edit MCP Server"
      # Pre-filled description
      assert html =~ "Prismatic MCP Server"
      # Pre-filled URL
      assert html =~ "http://localhost:4000/api/mcp"
    end

    test "updates server configuration successfully", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      expect(McpAutoLoader, :save_config, fn updated_config ->
        assert updated_config["mcpServers"]["prismatic-mcp"]["description"] == "Updated Description"
        :ok
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Edit server
      view
      |> element("button[phx-value-server='prismatic-mcp']", "Edit Server")
      |> render_click()

      # Update description
      html =
        view
        |> element("form[phx-submit='save_server']")
        |> render_submit(%{
          server: %{
            "name" => "prismatic-mcp",
            "description" => "Updated Description",
            "base_url" => "http://localhost:4000/api/mcp",
            "enabled" => "true",
            "priority" => "1"
          }
        })

      assert html =~ "Server updated successfully"
    end

    test "cancels edit mode", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Enter edit mode
      view
      |> element("button[phx-value-server='prismatic-mcp']", "Edit Server")
      |> render_click()

      # Cancel edit
      html =
        view
        |> element("button[phx-click='cancel_edit']")
        |> render_click()

      assert view.assigns.mode == :view
      refute html =~ "Edit MCP Server"
    end
  end

  describe "delete server functionality" do
    test "shows confirmation dialog for delete", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      html =
        view
        |> element("button[phx-value-server='context7']", "Delete Server")
        |> render_click()

      assert html =~ "Delete Server Confirmation"
      assert html =~ "Are you sure you want to delete"
      assert html =~ "context7"
    end

    test "deletes server when confirmed", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      expect(McpAutoLoader, :save_config, fn updated_config ->
        refute Map.has_key?(updated_config["mcpServers"], "context7")
        :ok
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Delete server
      view
      |> element("button[phx-value-server='context7']", "Delete Server")
      |> render_click()

      # Confirm deletion
      html =
        view
        |> element("button[phx-click='confirm_delete']")
        |> render_click()

      assert html =~ "Server deleted successfully"
      refute html =~ "context7"
    end

    test "cancels delete operation", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Start delete
      view
      |> element("button[phx-value-server='context7']", "Delete Server")
      |> render_click()

      # Cancel delete
      html =
        view
        |> element("button[phx-click='cancel_delete']")
        |> render_click()

      # Still present
      assert html =~ "context7"
      refute html =~ "Delete Server Confirmation"
    end
  end

  describe "connection testing" do
    test "displays test connection button for each server", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "Test Connection"
      # Should have test buttons for each server
      assert ~r/Test Connection/ |> Regex.scan(html) |> length() == 2
    end

    test "shows success message on successful connection test", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      expect(McpAutoLoader, :test_connection, fn "prismatic-mcp" ->
        {:ok, %{status: "connected", response_time: 45}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      html =
        view
        |> element("button[phx-value-server='prismatic-mcp']", "Test Connection")
        |> render_click()

      assert html =~ "Connection test successful"
      assert html =~ "Response time: 45ms"
    end

    test "shows error message on failed connection test", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      expect(McpAutoLoader, :test_connection, fn "context7" ->
        {:error, %{code: "TIMEOUT", message: "Connection timeout"}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      html =
        view
        |> element("button[phx-value-server='context7']", "Test Connection")
        |> render_click()

      assert html =~ "Connection test failed"
      assert html =~ "TIMEOUT"
      assert html =~ "Connection timeout"
    end
  end

  describe "import/export functionality" do
    test "displays import/export buttons", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "Export Configuration"
      assert html =~ "Import Configuration"
    end

    test "exports configuration as JSON", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      html =
        view
        |> element("button[phx-click='export_config']")
        |> render_click()

      assert html =~ "Configuration exported"
      assert html =~ "Download"
    end

    test "validates imported configuration format", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Import invalid JSON
      html =
        view
        |> element("form[phx-submit='import_config']")
        |> render_submit(%{config: %{content: "invalid json"}})

      assert html =~ "Invalid configuration format"
    end

    test "successfully imports valid configuration", %{conn: conn} do
      valid_config =
        Jason.encode!(%{
          "mcpServers" => %{
            "imported-server" => %{
              "description" => "Imported Server",
              "type" => "http",
              "baseUrl" => "https://api.imported.com"
            }
          }
        })

      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      expect(McpAutoLoader, :save_config, fn imported_config ->
        assert imported_config["mcpServers"]["imported-server"]["description"] == "Imported Server"
        :ok
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      html =
        view
        |> element("form[phx-submit='import_config']")
        |> render_submit(%{config: %{content: valid_config}})

      assert html =~ "Configuration imported successfully"
      assert html =~ "imported-server"
    end
  end

  describe "API key management" do
    test "masks API keys in display", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "****"
      refute html =~ "secret-key-123"
      refute html =~ "context7-key-456"
    end

    test "allows toggling API key visibility", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      html =
        view
        |> element("button[phx-click='toggle_api_key_visibility']")
        |> render_click()

      # Now visible
      assert html =~ "secret-key-123"
    end

    test "validates API key format", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Open add form
      view
      |> element("button[phx-click='add_server']")
      |> render_click()

      # Submit with weak API key
      html =
        view
        |> element("form[phx-submit='save_server']")
        |> render_submit(%{
          server: %{
            "name" => "test-server",
            "description" => "Test Server",
            "base_url" => "https://api.test.com",
            # Too short
            "api_key" => "123"
          }
        })

      assert html =~ "API key must be at least 8 characters"
    end
  end

  describe "empty state" do
    test "displays empty message when no servers configured", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "No MCP servers configured"
      assert html =~ "Add your first server to get started"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels for form controls", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Open add form
      view
      |> element("button[phx-click='add_server']")
      |> render_click()

      html = render(view)

      assert html =~ ~r/aria-label=\"Server name\"/
      assert html =~ ~r/aria-label=\"Server description\"/
      assert html =~ ~r/aria-label=\"Base URL\"/
      assert html =~ ~r/aria-label=\"API key\"/
    end

    test "has proper button labels for actions", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ ~r/aria-label=\"Edit.*server\"/
      assert html =~ ~r/aria-label=\"Delete.*server\"/
      assert html =~ ~r/aria-label=\"Test connection\"/
    end

    test "has semantic HTML structure", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      # Check for proper heading structure
      assert html =~ ~r/<h1[^>]*>.*MCP Configuration.*<\/h1>/s

      # Check for proper table structure
      assert html =~ ~r/<table[^>]*>/
      assert html =~ ~r/<thead[^>]*>/
      assert html =~ ~r/<tbody[^>]*>/
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly form classes", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Open add form
      view
      |> element("button[phx-click='add_server']")
      |> render_click()

      html = render(view)

      # Check for responsive form classes
      assert html =~ ~r/grid.*grid-cols-1.*md:grid-cols-2/
      assert html =~ ~r/flex.*flex-col.*sm:flex-row/
    end
  end

  describe "error scenarios" do
    test "handles configuration loading failure gracefully", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        # Simulate config loading failure
        raise "Config file not found"
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/config")

      assert html =~ "MCP Configuration"
      # Should render empty state
      assert html =~ "No MCP servers configured"
    end

    test "handles configuration save failure gracefully", %{conn: conn} do
      expect(McpAutoLoader, :get_config, fn ->
        %{"mcpServers" => %{}}
      end)

      expect(McpAutoLoader, :save_config, fn _ ->
        {:error, "Permission denied"}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      # Open add form
      view
      |> element("button[phx-click='add_server']")
      |> render_click()

      # Submit form
      html =
        view
        |> element("form[phx-submit='save_server']")
        |> render_submit(%{
          server: %{
            "name" => "test-server",
            "description" => "Test Server",
            "base_url" => "https://api.test.com"
          }
        })

      assert html =~ "Failed to save configuration"
      assert html =~ "Permission denied"
    end

    test "handles connection test timeout gracefully", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      expect(McpAutoLoader, :test_connection, fn _ ->
        # Simulate very slow response
        Process.sleep(100)
        {:error, %{code: "TIMEOUT", message: "Request timed out"}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config")

      html =
        view
        |> element("button[phx-value-server='prismatic-mcp']", "Test Connection")
        |> render_click()

      assert html =~ "Connection test failed"
      assert html =~ "TIMEOUT"
    end
  end

  describe "URL parameter handling" do
    test "loads server for editing from URL parameter", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config?server=prismatic-mcp")

      assert view.assigns.mode == :edit
      assert view.assigns.selected_server == "prismatic-mcp"
    end

    test "handles invalid server name in URL gracefully", %{conn: conn, config: config} do
      expect(McpAutoLoader, :get_config, fn ->
        config
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/config?server=nonexistent-server")

      # Should default to view mode
      assert view.assigns.mode == :view
      assert view.assigns.selected_server == "nonexistent-server"
    end
  end
end
