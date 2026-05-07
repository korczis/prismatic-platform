defmodule PrismaticWeb.E2E.LLMAgents.MCPIntegrationTest do
  @moduledoc """
  E2E tests for MCP Integration.

  Tests Model Context Protocol integration including:
  - MCP server connectivity
  - Tool discovery and execution
  - Blackboard CRUD operations
  - Multi-instance coordination
  - Health check monitoring
  - Error recovery

  **Category**: MCP Integration E2E Tests (12 tests)
  **Mock Services**: MCP servers mocked
  **Fixtures**: mcp_servers, blackboard_frames
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.MCPMocks

  @moduletag :e2e
  @moduletag :llm_agents
  @moduletag timeout: 60_000

  setup do
    # Configure all MCP server mocks
    MCPMocks.configure_prismatic_mcp(
      scenario: :success,
      tools: [
        "blackboard.get",
        "blackboard.put",
        "blackboard.delete",
        "blackboard.query",
        "blackboard.batch_put"
      ],
      latency_ms: 30
    )

    MCPMocks.configure_github_mcp(scenario: :success, latency_ms: 50)
    MCPMocks.configure_postgres_mcp(scenario: :success, latency_ms: 40)
    MCPMocks.configure_memory_mcp(scenario: :success, latency_ms: 60)

    :ok
  end

  @tag :smoke
  @tag :authenticated
  feature "MCP server connectivity status displayed", %{session: session} do
    session
    |> visit("/mcp/dashboard")
    |> assert_has(css("h1", text: "MCP Servers"))
    |> assert_has(css(".server-status.connected", count: 4))
    |> assert_has(css(".server-card", text: "prismatic-mcp"))
    |> assert_has(css(".server-card", text: "github"))
    |> assert_has(css(".server-card", text: "postgres"))
    |> assert_has(css(".server-card", text: "memory"))
  end

  @tag :authenticated
  feature "tool discovery lists available MCP tools", %{session: session} do
    session
    |> visit("/mcp/tools")
    |> assert_has(css(".tool-list"))
    |> assert_has(css(".tool-item", text: "blackboard.get"))
    |> assert_has(css(".tool-item", text: "blackboard.put"))
    |> assert_has(css(".tool-item", text: "blackboard.delete"))
    |> assert_has(css(".tool-item", text: "blackboard.query"))
    |> assert_has(css(".tool-item", text: "blackboard.batch_put"))
    |> click(css(".tool-item:first-child"))
    |> assert_has(css(".tool-details"))
    |> assert_has(css(".tool-description"))
    |> assert_has(css(".tool-parameters"))
  end

  @tag :authenticated
  feature "blackboard CRUD operations work correctly", %{session: session} do
    session
    |> visit("/mcp/blackboard")
    # CREATE
    |> click(button("New Entry"))
    |> fill_in(css("#frame-name"), with: "test_frame")
    |> fill_in(css("#key"), with: "test_key")
    |> fill_in(css("#value"), with: ~s({"data": "test_value"}))
    |> click(button("Create"))
    |> wait_for(css(".alert-success", text: "Entry created"))
    # READ
    |> fill_in(css("#search-key"), with: "test_key")
    |> click(button("Search"))
    |> assert_has(css(".entry-result", text: "test_key"))
    |> assert_has(css(".entry-value", text: "test_value"))
    # UPDATE
    |> click(css(".edit-entry-button"))
    |> fill_in(css("#value"), with: ~s({"data": "updated_value"}))
    |> click(button("Update"))
    |> wait_for(css(".alert-success", text: "Entry updated"))
    # DELETE
    |> click(css(".delete-entry-button"))
    |> wait_for(css(".confirm-delete-modal"))
    |> click(button("Confirm"))
    |> wait_for(css(".alert-success", text: "Entry deleted"))
  end

  @tag :authenticated
  feature "multi-instance coordination via blackboard", %{session: session} do
    session
    |> visit("/mcp/coordination")
    |> click(button("Start Coordination"))
    |> fill_in(css("#coordination-name"), with: "Multi-Instance Test")
    |> fill_in(css("#frame-name"), with: "coord_frame")
    |> click(button("Initialize"))
    |> wait_for(css(".coordination-active"))

    # Simulate multiple instances writing to blackboard
    session
    |> click(button("Add Instance"))
    |> fill_in(css("#instance-name"), with: "instance_1")
    |> click(button("Join"))
    |> wait_for(css(".instance-status.joined"))
    |> click(button("Add Instance"))
    |> fill_in(css("#instance-name"), with: "instance_2")
    |> click(button("Join"))
    |> wait_for(css(".instance-status.joined"))

    # Verify coordination state shared
    session
    |> assert_has(css(".instance-connected", count: 2))
    |> assert_has(css(".blackboard-sync-indicator.active"))

    # Verify MCP blackboard.put calls were made
    put_requests = MCPMocks.prismatic_mcp_requests()
      |> Enum.filter(fn req -> req.params[:name] == "blackboard.put" end)

    assert not Enum.empty?(put_requests)
  end

  @tag :authenticated
  feature "MCP health check monitoring shows server status", %{session: session} do
    session
    |> visit("/mcp/health")
    |> assert_has(css(".health-dashboard"))
    |> assert_has(css(".server-health.healthy", count: 4))
    |> assert_has(css(".metric.response-time"))
    |> assert_has(css(".metric.uptime"))
    |> assert_has(css(".metric.request-count"))

    # Configure one server to fail
    MCPMocks.configure_github_mcp(scenario: :server_error)

    # Wait for health check to detect failure
    session
    |> visit("/mcp/health")  # Refresh
    |> wait_for(css(".server-health.unhealthy"), timeout: 10_000)
    |> assert_has(css(".server-health.healthy", count: 3))
    |> assert_has(css(".server-health.unhealthy", count: 1))
    |> assert_has(css(".alert-warning", text: "github server unhealthy"))
  end

  @tag :authenticated
  feature "MCP error recovery with automatic retry", %{session: session} do
    # Configure server to fail initially
    MCPMocks.configure_prismatic_mcp(scenario: :server_error)

    session
    |> visit("/mcp/blackboard")
    |> click(button("New Entry"))
    |> fill_in(css("#frame-name"), with: "test_frame")
    |> fill_in(css("#key"), with: "test_key")
    |> fill_in(css("#value"), with: ~s({"data": "test"}))
    |> click(button("Create"))
    |> wait_for(css(".alert-error", text: "Server error"))

    # Reconfigure server to succeed
    MCPMocks.configure_prismatic_mcp(scenario: :success)

    # Retry
    session
    |> click(button("Retry"))
    |> wait_for(css(".alert-success", text: "Entry created"))
  end

  @tag :authenticated
  feature "blackboard batch operations execute efficiently", %{session: session} do
    session
    |> visit("/mcp/blackboard")
    |> click(button("Batch Upload"))
    |> fill_in(css("#frame-name"), with: "batch_frame")
    |> attach_file(css("#batch-file"), "test/fixtures/batch_data.json")
    |> click(button("Upload"))
    |> wait_for(css(".upload-progress"))
    |> wait_for(css(".alert-success", text: "Batch upload complete"))
    |> assert_has(css(".entries-created", text: "100"))  # Assuming 100 entries

    # Verify batch_put was called
    batch_requests = MCPMocks.prismatic_mcp_requests()
      |> Enum.filter(fn req -> req.params[:name] == "blackboard.batch_put" end)

    assert not Enum.empty?(batch_requests)
  end

  @tag :authenticated
  feature "MCP tool execution shows real-time progress", %{session: session} do
    session
    |> visit("/mcp/tools/execute")
    |> select_dropdown("#tool-selector", "blackboard.query")
    |> fill_in(css("#param-frame"), with: "test_frame")
    |> click(button("Execute"))
    |> wait_for(css(".execution-progress"))
    |> assert_has(css(".progress-indicator.active"))
    |> wait_for(css(".execution-complete"), timeout: 10_000)
    |> assert_has(css(".result-output"))
    |> assert_has(css(".execution-time"))
  end

  @tag :authenticated
  feature "GitHub MCP integration creates issues", %{session: session} do
    session
    |> visit("/mcp/github")
    |> click(button("Create Issue"))
    |> fill_in(css("#repo"), with: "owner/repo")
    |> fill_in(css("#title"), with: "Test Issue")
    |> fill_in(css("#body"), with: "This is a test issue created via MCP")
    |> click(button("Submit"))
    |> wait_for(css(".alert-success", text: "Issue created"))
    |> assert_has(css(".issue-link"))

    # Verify GitHub MCP was called
    github_requests = MCPMocks.github_mcp_requests()
    assert not Enum.empty?(github_requests)

    [request | _] = github_requests
    assert request.params[:arguments][:title] == "Test Issue"
  end

  @tag :authenticated
  feature "PostgreSQL MCP executes queries", %{session: session} do
    session
    |> visit("/mcp/postgres")
    |> fill_in(css("#query"), with: "SELECT * FROM investigations LIMIT 10")
    |> click(button("Execute Query"))
    |> wait_for(css(".query-result"), timeout: 5000)
    |> assert_has(css(".result-table"))
    |> assert_has(css(".result-row"))
    |> assert_has(css(".row-count", text: "10"))

    # Verify PostgreSQL MCP was called
    postgres_requests = MCPMocks.postgres_mcp_requests()
    assert not Enum.empty?(postgres_requests)
  end

  @tag :authenticated
  feature "Memory MCP stores and retrieves knowledge", %{session: session} do
    session
    |> visit("/mcp/memory")
    # Store memory
    |> click(button("Store Memory"))
    |> fill_in(css("#content"), with: "Important fact about the investigation")
    |> fill_in(css("#metadata-tags"), with: "investigation, fact, evidence")
    |> click(button("Store"))
    |> wait_for(css(".alert-success", text: "Memory stored"))
    # Search memory
    |> fill_in(css("#search-query"), with: "investigation")
    |> click(button("Search"))
    |> wait_for(css(".search-results"))
    |> assert_has(css(".memory-result", text: "Important fact"))
    |> assert_has(css(".similarity-score"))

    # Verify Memory MCP was called
    memory_requests = MCPMocks.memory_mcp_requests()
    store_requests = Enum.filter(memory_requests, fn req ->
      req.params[:name] == "memory.store"
    end)
    assert not Enum.empty?(store_requests)
  end

  @tag :authenticated
  feature "MCP request logging and debugging", %{session: session} do
    session
    |> visit("/mcp/debug")
    |> assert_has(css(".request-log"))
    # Make some MCP requests
    |> click(button("Test Blackboard"))
    |> wait_for(css(".log-entry"), timeout: 3000)
    |> assert_has(css(".log-entry .method", text: "blackboard.put"))
    |> assert_has(css(".log-entry .timestamp"))
    |> assert_has(css(".log-entry .duration"))
    |> assert_has(css(".log-entry .status.success"))
    # Click to view details
    |> click(css(".log-entry:first-child"))
    |> assert_has(css(".request-details"))
    |> assert_has(css(".request-params"))
    |> assert_has(css(".response-body"))
  end
end
