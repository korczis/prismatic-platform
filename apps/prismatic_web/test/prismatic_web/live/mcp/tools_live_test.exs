defmodule PrismaticWeb.Mcp.ToolsLiveTest do
  @moduledoc """
  Comprehensive test suite for MCP Tools Registry Dashboard

  Tests cover:
  - UI rendering and structure (tools list, filtering, search)
  - Real-time updates via PubSub (mcp:system, mcp:tools)
  - User interactions (server filtering, search, tool execution)
  - Tool registry from all MCP servers
  - Accessibility compliance
  - Error handling and edge cases
  - Execute tool functionality with parameter validation
  """
  use PrismaticWeb.ConnCase

  import Mox
  import Phoenix.LiveViewTest

  # Use mock instead of real implementation
  alias Prismatic.MCP.ServerMock, as: Server

  @moduletag :live_view

  # Set up mocks before each test
  setup :verify_on_exit!

  setup do
    # Mock tools from different servers
    mock_tools = [
      %{
        "name" => "blackboard.get",
        "description" => "Retrieve a value from the blackboard by frame and key",
        "server" => "prismatic-mcp",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "frame" => %{"type" => "string", "description" => "Blackboard frame"},
            "key" => %{"type" => "string", "description" => "Entry key"}
          },
          "required" => ["frame", "key"]
        }
      },
      %{
        "name" => "claude.compile_check",
        "description" => "Check compilation status with zero warnings",
        "server" => "prismatic-mcp",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "env" => %{"type" => "string", "enum" => ["dev", "test", "prod"], "description" => "Environment"}
          }
        }
      },
      %{
        "name" => "context7.search",
        "description" => "Search documentation for any library",
        "server" => "context7",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "query" => %{"type" => "string", "description" => "Search query"},
            "library" => %{"type" => "string", "description" => "Library name"}
          },
          "required" => ["query"]
        }
      },
      %{
        "name" => "github.create_issue",
        "description" => "Create a new GitHub issue",
        "server" => "github",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "title" => %{"type" => "string", "description" => "Issue title"},
            "body" => %{"type" => "string", "description" => "Issue description"},
            "labels" => %{"type" => "array", "items" => %{"type" => "string"}}
          },
          "required" => ["title"]
        }
      }
    ]

    {:ok, tools: mock_tools}
  end

  describe "mount/3" do
    test "renders tools registry page with header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "MCP Tools"
      assert html =~ "Tool registry from all servers"
    end

    test "subscribes to PubSub topics when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      # Verify PubSub subscription by sending message
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:tools",
        {:tools_updated, %{server: "test-server", count: 5}}
      )

      # View should still be alive and processing messages
      assert render(view) =~ "MCP Tools"
    end

    test "loads tools from MCP server on mount", %{conn: conn, tools: tools} do
      # Mock MCP Server response
      expect(Server, :handle_request, fn %{
                                           "jsonrpc" => "2.0",
                                           "id" => "tools-list",
                                           "method" => "tools/list"
                                         } ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "blackboard.get"
      assert html =~ "claude.compile_check"
      assert html =~ "context7.search"
      assert html =~ "github.create_issue"
      assert length(view.assigns.tools) == 4
    end

    test "displays tool count badge", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "#{length(tools)} tools"
    end

    test "defaults to 'all' server filter", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      assert view.assigns.filter_server == "all"
    end
  end

  describe "server filtering" do
    test "displays server filter dropdown", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "Filter by Server"
      assert html =~ "All Servers"
      assert html =~ "prismatic-mcp"
      assert html =~ "context7"
      assert html =~ "github"
    end

    test "filters tools by selected server", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      # Filter by context7 server
      html =
        view
        |> element("select[name='server']")
        |> render_change(%{server: "context7"})

      # Should only show context7 tools
      assert html =~ "context7.search"
      refute html =~ "blackboard.get"
      refute html =~ "github.create_issue"
    end

    test "updates URL when server filter changes", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      # Change server filter
      view
      |> element("select[name='server']")
      |> render_change(%{server: "github"})

      # Should update URL
      assert_patched(view, ~p"/mcp/tools?server=github")
    end

    test "shows all tools when 'all' is selected", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      # Change to specific server first
      view
      |> element("select[name='server']")
      |> render_change(%{server: "github"})

      # Then back to all
      html =
        view
        |> element("select[name='server']")
        |> render_change(%{server: "all"})

      # Should show all tools
      assert html =~ "blackboard.get"
      assert html =~ "context7.search"
      assert html =~ "github.create_issue"
    end
  end

  describe "search functionality" do
    test "displays search input", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "Search Tools"
      assert html =~ "Search by name or description..."
    end

    test "filters tools by search term", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      # Search for "blackboard"
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "blackboard"})

      # Should only show blackboard tools
      assert html =~ "blackboard.get"
      refute html =~ "github.create_issue"
      refute html =~ "context7.search"
    end

    test "searches in both name and description", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      # Search for "compilation" (in description)
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "compilation"})

      # Should show compile_check tool
      assert html =~ "claude.compile_check"
      refute html =~ "blackboard.get"
    end

    test "search is case insensitive", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      # Search with different case
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "GITHUB"})

      # Should find github tools
      assert html =~ "github.create_issue"
    end

    test "combines server filter and search", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      # Set server filter first
      view
      |> element("select[name='server']")
      |> render_change(%{server: "prismatic-mcp"})

      # Then search
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "blackboard"})

      # Should show only prismatic-mcp tools matching search
      assert html =~ "blackboard.get"
      # doesn't match search
      refute html =~ "claude.compile_check"
      # wrong server
      refute html =~ "context7.search"
    end
  end

  describe "tool display" do
    test "displays tools in card layout", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      # Check tool cards are displayed
      assert html =~ "blackboard.get"
      assert html =~ "Retrieve a value from the blackboard"
      assert html =~ "claude.compile_check"
      assert html =~ "Check compilation status"
    end

    test "displays server badges", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "prismatic-mcp"
      assert html =~ "context7"
      assert html =~ "github"
    end

    test "shows required parameters indicator", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      # blackboard.get has required frame and key
      assert html =~ "Required: frame, key"
      # github.create_issue has required title
      assert html =~ "Required: title"
    end

    test "displays execute buttons for each tool", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "Execute Tool"
      # Should have execute buttons for each tool
      assert ~r/Execute Tool/ |> Regex.scan(html) |> length() == 4
    end
  end

  describe "execute_tool event" do
    test "shows success message on successful execution", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, 2, fn
        %{"method" => "tools/list"} ->
          %{"result" => %{"tools" => tools}}

        %{"method" => "tools/call", "params" => %{"name" => "blackboard.get"}} ->
          %{"result" => %{"status" => "success", "data" => %{"value" => "test-value"}}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      html =
        view
        |> element("button[phx-value-tool='blackboard.get']")
        |> render_click()

      assert html =~ "Tool executed successfully"
      assert html =~ "blackboard.get"
    end

    test "shows error message on execution failure", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, 2, fn
        %{"method" => "tools/list"} ->
          %{"result" => %{"tools" => tools}}

        %{"method" => "tools/call", "params" => %{"name" => "blackboard.get"}} ->
          %{"error" => %{"code" => "INVALID_PARAMS", "message" => "Missing required parameter"}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      html =
        view
        |> element("button[phx-value-tool='blackboard.get']")
        |> render_click()

      assert html =~ "Tool execution failed"
      assert html =~ "INVALID_PARAMS"
    end

    test "handles server communication errors", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, 2, fn
        %{"method" => "tools/list"} ->
          %{"result" => %{"tools" => tools}}

        %{"method" => "tools/call"} ->
          # Simulate network error
          nil
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      html =
        view
        |> element("button[phx-value-tool='blackboard.get']")
        |> render_click()

      assert html =~ "Tool execution failed"
      assert html =~ "Server communication error"
    end
  end

  describe "real-time updates" do
    test "refreshes tools periodically", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/tools")

      refute html =~ "blackboard.get"

      # Trigger refresh
      send(view.pid, :refresh_tools)

      html = render(view)
      assert html =~ "blackboard.get"
    end

    test "handles PubSub tools_updated events", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/tools")

      refute html =~ "blackboard.get"

      # Send PubSub update
      send(view.pid, {:tools_updated, %{server: "prismatic-mcp", count: 4}})

      html = render(view)
      assert html =~ "blackboard.get"
    end

    test "handles PubSub system events", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/tools")

      refute html =~ "blackboard.get"

      # Send PubSub system event
      send(view.pid, {:system_update, %{type: "tools_registry_updated"}})

      html = render(view)
      assert html =~ "blackboard.get"
    end
  end

  describe "empty state" do
    test "displays empty message when no tools found", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "No tools found"
    end

    test "displays empty message when search has no results", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools")

      # Search for non-existent tool
      html =
        view
        |> element("input[name='search']")
        |> render_change(%{search: "nonexistent"})

      assert html =~ "No tools found"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels for filter controls", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ ~r/aria-label="Filter tools by server"/
      assert html =~ ~r/aria-label="Search tools"/
    end

    test "has proper button labels for execute actions", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ ~r/aria-label="Execute.*tool"/
    end

    test "has semantic HTML structure", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      # Check for proper heading structure
      assert html =~ ~r/<h1[^>]*>.*MCP Tools.*<\/h1>/s

      # Check for proper list structure if tools exist
      assert html =~ ~r/<div[^>]*class="[^"]*grid/
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly grid classes", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      # Check for responsive grid classes
      assert html =~ ~r/grid.*grid-cols-1.*md:grid-cols-2.*lg:grid-cols-3/
      assert html =~ ~r/flex.*flex-col.*sm:flex-row/
    end
  end

  describe "error scenarios" do
    test "handles MCP server unavailable gracefully", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        # Simulate server error
        nil
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "MCP Tools"
      # Should render empty state
      assert html =~ "No tools found"
    end

    test "handles malformed server response gracefully", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        # Malformed response
        %{"error" => %{"code" => "INTERNAL_ERROR"}}
      end)

      {:ok, _view, html} = live(conn, ~p"/mcp/tools")

      assert html =~ "MCP Tools"
      assert html =~ "No tools found"
    end
  end

  describe "URL parameter handling" do
    test "loads server filter from URL parameter", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools?server=github")

      assert view.assigns.filter_server == "github"
    end

    test "loads search term from URL parameter", %{conn: conn} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => []}}
      end)

      {:ok, view, _html} = live(conn, ~p"/mcp/tools?search=blackboard")

      assert view.assigns.search == "blackboard"
    end

    test "applies both filters from URL parameters", %{conn: conn, tools: tools} do
      expect(Server, :handle_request, fn _ ->
        %{"result" => %{"tools" => tools}}
      end)

      {:ok, view, html} = live(conn, ~p"/mcp/tools?server=prismatic-mcp&search=blackboard")

      assert view.assigns.filter_server == "prismatic-mcp"
      assert view.assigns.search == "blackboard"
      # Should show filtered results
      assert html =~ "blackboard.get"
      refute html =~ "github.create_issue"
    end
  end
end
