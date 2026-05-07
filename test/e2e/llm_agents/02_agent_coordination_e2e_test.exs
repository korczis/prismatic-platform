defmodule PrismaticWeb.E2E.LLMAgents.AgentCoordinationTest do
  @moduledoc """
  E2E tests for Agent Coordination.

  Tests multi-agent workflow execution including:
  - Agent discovery and selection
  - Multi-agent workflow execution
  - Agent communication via MCP
  - Blackboard state management
  - Agent fallback mechanisms
  - Concurrent agent execution
  - Result aggregation

  **Category**: Agent Coordination E2E Tests (15 tests)
  **Mock Services**: MCP servers mocked
  **Fixtures**: agents, workflows
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticAgents.Coordination.Orchestrator
  alias PrismaticPlatform.MockServices.MCPMocks

  @moduletag :e2e
  @moduletag :llm_agents
  @moduletag timeout: 60_000

  setup do
    # Configure MCP mocks
    MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

    # Start test agents
    {:ok, _pid1} = PrismaticAgents.start_agent(%{
      id: "test_osint_agent",
      type: "osint",
      capabilities: ["osint", "data_gathering"]
    })

    {:ok, _pid2} = PrismaticAgents.start_agent(%{
      id: "test_analysis_agent",
      type: "analysis",
      capabilities: ["analysis", "risk_assessment"]
    })

    on_exit(fn ->
      PrismaticAgents.stop_agent("test_osint_agent")
      PrismaticAgents.stop_agent("test_analysis_agent")
    end)

    :ok
  end

  @tag :smoke
  @tag :authenticated
  feature "agent discovery finds capable agents", %{session: session} do
    session
    |> visit("/agents/dashboard")
    |> assert_has(css("h1", text: "Agent Dashboard"))
    |> assert_has(css(".agent-card", count: 2))
    |> assert_has(css(".agent-card", text: "test_osint_agent"))
    |> assert_has(css(".agent-card", text: "test_analysis_agent"))
    |> assert_has(css(".capability-badge", text: "osint"))
    |> assert_has(css(".capability-badge", text: "analysis"))
  end

  @tag :authenticated
  feature "multi-agent workflow executes successfully", %{session: session} do
    session
    |> visit("/workflows/new")
    |> fill_in(css("#workflow-name"), with: "OSINT Investigation")
    |> click(button("Add Step"))
    |> fill_in(css(".step-name"), with: "Data Gathering")
    |> select_dropdown("#step-agent", "test_osint_agent")
    |> click(button("Add Step"))
    |> fill_in(css(".step-name:nth-child(2)"), with: "Risk Analysis")
    |> select_dropdown("#step-agent:nth-child(2)", "test_analysis_agent")
    |> click(button("Execute Workflow"))
    |> wait_for(css(".workflow-status.running"), timeout: 5000)
    |> wait_for(css(".workflow-status.completed"), timeout: 30_000)
    |> assert_has(css(".step-result", count: 2))
    |> assert_has(css(".step-result.success", count: 2))
  end

  @tag :authenticated
  feature "agent communication via MCP blackboard", %{session: session} do
    session
    |> visit("/mcp/blackboard")
    |> click(button("Create Frame"))
    |> fill_in(css("#frame-name"), with: "coordination_frame")
    |> click(button("Create"))
    |> wait_for(css(".frame-created"))

    # Execute workflow that uses blackboard
    session
    |> visit("/workflows/execute/multi_agent_osint")
    |> click(button("Run"))
    |> wait_for(css(".workflow-completed"), timeout: 30_000)

    # Verify MCP blackboard was used
    mcp_requests = MCPMocks.prismatic_mcp_requests()
    put_requests = Enum.filter(mcp_requests, fn req ->
      req.params[:name] == "blackboard.put"
    end)
    assert not Enum.empty?(put_requests)
  end

  @tag :authenticated
  feature "blackboard state management across agents", %{session: session} do
    session
    |> visit("/agents/coordination")
    |> click(button("Start Coordination Session"))
    |> fill_in(css("#session-name"), with: "Test Coordination")
    |> click(button("Add Agent"))
    |> select_dropdown("#agent-selector", "test_osint_agent")
    |> click(button("Add Agent"))
    |> select_dropdown("#agent-selector", "test_analysis_agent")
    |> click(button("Initialize"))
    |> wait_for(css(".coordination-active"))
    |> assert_has(css(".blackboard-state"))
    |> assert_has(css(".agent-status", count: 2))
    |> assert_has(css(".agent-status.connected", count: 2))
  end

  @tag :authenticated
  feature "agent fallback mechanism activates on failure", %{session: session} do
    # Configure first agent to fail
    :ok = PrismaticAgents.stop_agent("test_osint_agent")

    # Start fallback agent
    {:ok, _pid} = PrismaticAgents.start_agent(%{
      id: "fallback_osint_agent",
      type: "osint",
      capabilities: ["osint", "data_gathering"]
    })

    session
    |> visit("/workflows/execute/osint_with_fallback")
    |> click(button("Run"))
    |> wait_for(css(".workflow-completed"), timeout: 30_000)
    |> assert_has(css(".alert-warning", text: "Fallback activated"))
    |> assert_has(css(".workflow-result.success"))
    |> assert_has(css(".agent-used", text: "fallback_osint_agent"))

    # Cleanup
    PrismaticAgents.stop_agent("fallback_osint_agent")
  end

  @tag :authenticated
  feature "concurrent agent execution runs in parallel", %{session: session} do
    session
    |> visit("/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Parallel Investigation")
    |> select_dropdown("#execution-strategy", "parallel")
    |> click(button("Add Step"))
    |> fill_in(css(".step-name"), with: "OSINT Gathering")
    |> click(button("Add Step"))
    |> fill_in(css(".step-name:nth-child(2)"), with: "Risk Analysis")
    |> click(button("Execute"))
    |> wait_for(css(".parallel-execution-indicator"))

    # Verify both agents running concurrently
    session
    |> assert_has(css(".agent-status.running", count: 2))
    |> wait_for(css(".workflow-status.completed"), timeout: 30_000)

    # Verify execution time < sequential (both ~200ms, parallel should be ~200ms total)
    execution_time = session
      |> find(css(".execution-time"))
      |> Element.text()
      |> String.to_integer()

    assert execution_time < 500  # Parallel should complete in < 500ms
  end

  @tag :authenticated
  feature "result aggregation combines multi-agent outputs", %{session: session} do
    session
    |> visit("/workflows/execute/comprehensive_investigation")
    |> click(button("Run"))
    |> wait_for(css(".workflow-completed"), timeout: 30_000)
    |> assert_has(css(".aggregated-results"))
    |> assert_has(css(".result-section.osint-data"))
    |> assert_has(css(".result-section.risk-analysis"))
    |> assert_has(css(".result-section.summary"))
    |> assert_has(css(".confidence-score"))
  end

  @tag :authenticated
  feature "agent health monitoring detects failures", %{session: session} do
    session
    |> visit("/agents/health")
    |> assert_has(css(".health-dashboard"))
    |> assert_has(css(".agent-health.healthy", count: 2))

    # Stop one agent
    :ok = PrismaticAgents.stop_agent("test_osint_agent")

    # Wait for health check to detect failure
    session
    |> wait_for(css(".agent-health.unhealthy"), timeout: 10_000)
    |> assert_has(css(".agent-health.healthy", count: 1))
    |> assert_has(css(".agent-health.unhealthy", count: 1))
    |> assert_has(css(".alert-warning", text: "Agent unhealthy"))
  end

  @tag :authenticated
  feature "agent load balancing distributes tasks", %{session: session} do
    # Start additional agents
    {:ok, _pid3} = PrismaticAgents.start_agent(%{
      id: "osint_agent_2",
      type: "osint",
      capabilities: ["osint"]
    })

    {:ok, _pid4} = PrismaticAgents.start_agent(%{
      id: "osint_agent_3",
      type: "osint",
      capabilities: ["osint"]
    })

    session
    |> visit("/agents/load-balancer")
    |> assert_has(css(".agent-load", count: 3))

    # Execute multiple tasks
    Enum.each(1..10, fn _i ->
      session |> click(button("Execute OSINT Task"))
      Process.sleep(100)
    end)

    # Verify load distribution
    session
    |> wait_for(css(".tasks-completed", text: "10"), timeout: 15_000)
    |> assert_has(css(".agent-load-balanced"))

    # All agents should have received some tasks
    load_values = session
      |> find_all(css(".agent-task-count"))
      |> Enum.map(&Element.text/1)
      |> Enum.map(&String.to_integer/1)

    assert Enum.all?(load_values, fn count -> count > 0 end)

    # Cleanup
    PrismaticAgents.stop_agent("osint_agent_2")
    PrismaticAgents.stop_agent("osint_agent_3")
  end

  @tag :authenticated
  feature "agent priority queue handles high-priority tasks", %{session: session} do
    session
    |> visit("/agents/task-queue")
    # Queue low-priority tasks
    |> click(button("Queue Task"))
    |> select_dropdown("#priority", "low")
    |> fill_in(css("#task-data"), with: "Low priority task 1")
    |> click(button("Submit"))
    |> click(button("Queue Task"))
    |> select_dropdown("#priority", "low")
    |> fill_in(css("#task-data"), with: "Low priority task 2")
    |> click(button("Submit"))
    # Queue high-priority task
    |> click(button("Queue Task"))
    |> select_dropdown("#priority", "high")
    |> fill_in(css("#task-data"), with: "High priority task")
    |> click(button("Submit"))
    |> click(button("Process Queue"))

    # Verify high-priority task executed first
    session
    |> wait_for(css(".task-result"), timeout: 10_000)

    first_executed = session
      |> find(css(".task-result:first-child .task-data"))
      |> Element.text()

    assert first_executed == "High priority task"
  end

  @tag :authenticated
  feature "agent capability matching selects correct agent", %{session: session} do
    session
    |> visit("/agents/task-routing")
    |> fill_in(css("#task-type"), with: "risk_assessment")
    |> click(button("Find Agent"))
    |> wait_for(css(".agent-selected"))
    |> assert_has(css(".selected-agent-id", text: "test_analysis_agent"))
    |> assert_has(css(".capability-match.risk_assessment"))
  end

  @tag :authenticated
  feature "agent timeout handling works correctly", %{session: session} do
    session
    |> visit("/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Timeout Test")
    |> fill_in(css("#task-timeout"), with: "1000")  # 1 second timeout
    |> click(button("Add Step"))
    |> select_dropdown("#step-agent", "test_osint_agent")
    |> click(button("Execute"))

    # Configure agent to timeout (mock delay > timeout)
    # ... agent would be configured to delay > 1000ms

    session
    |> wait_for(css(".workflow-status.failed"), timeout: 5000)
    |> assert_has(css(".alert-error", text: "timeout"))
    |> assert_has(css(".retry-button"))
  end

  @tag :authenticated
  feature "agent metrics tracking shows performance", %{session: session} do
    # Execute several tasks
    Enum.each(1..5, fn _i ->
      {:ok, _result} = PrismaticAgents.execute_task("test_osint_agent", %{
        type: "test_task",
        data: %{}
      })
    end)

    session
    |> visit("/agents/metrics")
    |> assert_has(css(".agent-metrics"))
    |> assert_has(css(".metric.task-count", text: "5"))
    |> assert_has(css(".metric.success-rate"))
    |> assert_has(css(".metric.avg-duration"))
    |> assert_has(css(".metric-chart"))
  end

  @tag :authenticated
  feature "agent coordination state persists across sessions", %{session: session} do
    session
    |> visit("/agents/coordination")
    |> click(button("Start Session"))
    |> fill_in(css("#session-name"), with: "Persistent Session")
    |> click(button("Create"))

    # Store coordination ID
    coord_id = session
      |> find(css(".coordination-id"))
      |> Element.text()

    # Reload page
    session
    |> visit("/agents/coordination")
    |> assert_has(css(".coordination-session", text: "Persistent Session"))
    |> click(css(".session-item"))
    |> assert_has(css(".coordination-id", text: coord_id))
  end

  @tag :authenticated
  feature "agent dependency graph visualization displays", %{session: session} do
    session
    |> visit("/workflows/visualize/multi_agent_workflow")
    |> assert_has(css(".workflow-graph"))
    |> assert_has(css(".node.agent", count: 2))
    |> assert_has(css(".edge.dependency"))
    |> assert_has(css(".node", text: "test_osint_agent"))
    |> assert_has(css(".node", text: "test_analysis_agent"))
  end
end
