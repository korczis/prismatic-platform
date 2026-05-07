defmodule PrismaticPlatform.E2E.Integration.AgentOrchestratorWorkflowTest do
  @moduledoc """
  Cross-Domain Integration E2E Tests: Agent + Orchestrator Coordination

  Tests the integration between Agent system and Orchestrator workflow engine,
  validating agent selection, execution coordination, and result aggregation.

  ## Test Coverage (5 tests)

  1. Agent selection based on workflow step requirements
  2. Parallel agent execution with orchestrator coordination
  3. Agent failure with orchestrator retry mechanism
  4. Agent result aggregation across workflow steps
  5. Agent resource management during orchestrated workflows

  ## Integration Points Tested

  - Orchestrator.WorkflowEngine -> Agent.Selector integration
  - Agent.Executor -> Orchestrator.ProgressTracker updates
  - Agent.Results -> Orchestrator.StepOutput data flow
  - Resource allocation and deallocation coordination
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.{AgentMocks, MCPMocks}
  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :integration
  @moduletag :agent_orchestrator
  @moduletag timeout: 180_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure agent mocks with realistic behavior
    AgentMocks.configure_osint_agents(
      scenario: :success,
      latency_ms: 300,
      response_data: %{
        status: :completed,
        findings: [
          %{type: "domain_info", confidence: 0.95, data: %{registrar: "Test Registrar"}},
          %{type: "ip_info", confidence: 0.90, data: %{country: "CZ", org: "Test Org"}}
        ]
      }
    )

    AgentMocks.configure_analysis_agents(
      scenario: :success,
      latency_ms: 500,
      response_data: %{
        status: :completed,
        analysis: %{
          risk_level: "low",
          confidence: 0.92,
          summary: "No significant risks detected"
        }
      }
    )

    AgentMocks.configure_synthesis_agents(
      scenario: :success,
      latency_ms: 400,
      response_data: %{
        status: :completed,
        report: %{
          executive_summary: "Integration test complete",
          recommendations: ["Continue monitoring"]
        }
      }
    )

    MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

    on_exit(fn ->
      MockServices.stop(mock_server)
      MockServices.clear_requests(:all)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # Agent + Orchestrator Integration Tests
  # ===========================================================================

  @tag :fixtures, [:users, :workflows]
  @tag :authenticated, fixture_user: :admin
  test "agent selection based on workflow step requirements", %{session: session} do
    # Navigate to workflow builder
    session
    |> visit("/orchestrator/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Agent Selection Test")
    |> fill_in(css("#workflow-description"), with: "Tests agent selection based on step requirements")

    # Add step requiring OSINT capability
    session
    |> click_button("Add Step")
    |> fill_in(css(".step-name:last-child"), with: "OSINT Collection")
    |> select_dropdown(".step-capability:last-child", "osint-collection")
    |> select_dropdown(".step-agent-pattern:last-child", "osint-*")

    # Add step requiring analysis capability
    session
    |> click_button("Add Step")
    |> fill_in(css(".step-name:last-child"), with: "Risk Analysis")
    |> select_dropdown(".step-capability:last-child", "risk-analysis")
    |> select_dropdown(".step-agent-pattern:last-child", "analysis-*")
    |> select_dropdown(".step-depends-on:last-child", "OSINT Collection")

    # Save and execute workflow
    session
    |> click_button("Save & Execute")
    |> wait_for(css(".workflow-running"), timeout: 5000)

    # Verify agent selection for step 1
    session
    |> wait_for(css(".step-1.running"), timeout: 10_000)
    |> assert_has(css(".step-1 .assigned-agent", text: ~r/osint-/))

    # Verify agent selection for step 2
    session
    |> wait_for(css(".step-2.running"), timeout: 30_000)
    |> assert_has(css(".step-2 .assigned-agent", text: ~r/analysis-/))

    # Wait for completion
    session
    |> wait_for(css(".workflow-completed"), timeout: 60_000)

    # Verify agent selection audit trail
    session
    |> click(link("Execution Details"))
    |> assert_has(css(".agent-selection-log"))
    |> assert_has(css(".selection-criteria", text: "osint-collection"))
    |> assert_has(css(".selection-criteria", text: "risk-analysis"))
  end

  @tag :fixtures, [:users, :workflows]
  @tag :authenticated, fixture_user: :admin
  test "parallel agent execution with orchestrator coordination", %{session: session} do
    # Create workflow with parallel steps
    session
    |> visit("/orchestrator/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Parallel Agent Test")

    # Add three parallel steps (no dependencies)
    session
    |> click_button("Add Step")
    |> fill_in(css("#step-1-name"), with: "Shodan Scan")
    |> select_dropdown("#step-1-agent", "osint-shodan")
    |> click_button("Add Step")
    |> fill_in(css("#step-2-name"), with: "Censys Scan")
    |> select_dropdown("#step-2-agent", "osint-censys")
    |> click_button("Add Step")
    |> fill_in(css("#step-3-name"), with: "VirusTotal Scan")
    |> select_dropdown("#step-3-agent", "osint-virustotal")

    # Execute workflow
    session
    |> click_button("Save & Execute")
    |> wait_for(css(".workflow-running"), timeout: 5000)

    # Verify all three agents running in parallel
    session
    |> wait_for(css(".agent-running", count: 3), timeout: 10_000)
    |> assert_has(css(".parallel-execution-indicator"))

    # Capture parallel execution start times
    start_times = session
      |> find(css(".agent-start-time"))
      |> Enum.map(&Wallaby.Element.text/1)

    # Verify times are within 1 second of each other (true parallel)
    time_spread = calculate_time_spread(start_times)
    assert time_spread < 1000, "Agents should start within 1s of each other"

    # Wait for completion
    session
    |> wait_for(css(".workflow-completed"), timeout: 60_000)

    # Verify orchestrator coordinated results
    session
    |> click(link("Aggregated Results"))
    |> assert_has(css(".agent-result.shodan"))
    |> assert_has(css(".agent-result.censys"))
    |> assert_has(css(".agent-result.virustotal"))
    |> assert_has(css(".result-merge-indicator"))
  end

  @tag :fixtures, [:users, :workflows]
  @tag :authenticated, fixture_user: :admin
  test "agent failure with orchestrator retry mechanism", %{session: session} do
    # Configure first agent to fail, then succeed on retry
    AgentMocks.configure_osint_agents(
      scenario: :fail_then_succeed,
      failure_count: 1,
      latency_ms: 200
    )

    # Create workflow with single step
    session
    |> visit("/orchestrator/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Retry Test Workflow")
    |> click_button("Add Step")
    |> fill_in(css(".step-name"), with: "OSINT Collection")
    |> select_dropdown(".step-agent-pattern", "osint-*")
    |> fill_in(css(".step-max-retries"), with: "3")
    |> click_button("Save & Execute")

    # Wait for initial failure
    session
    |> wait_for(css(".step-failed"), timeout: 15_000)
    |> assert_has(css(".retry-indicator", text: "Retry 1/3"))

    # Verify orchestrator triggers retry
    session
    |> wait_for(css(".step-retrying"), timeout: 5000)
    |> assert_has(css(".retry-in-progress"))

    # Wait for successful retry
    session
    |> wait_for(css(".step-completed"), timeout: 30_000)
    |> assert_has(css(".retry-succeeded"))

    # Verify workflow completes
    session
    |> wait_for(css(".workflow-completed"), timeout: 10_000)

    # Verify retry audit trail
    session
    |> click(link("Execution Log"))
    |> assert_has(css(".event.agent-failed"))
    |> assert_has(css(".event.retry-triggered"))
    |> assert_has(css(".event.agent-succeeded"))
    |> assert_has(css(".retry-count", text: "1"))
  end

  @tag :fixtures, [:users, :workflows]
  @tag :authenticated, fixture_user: :admin
  test "agent result aggregation across workflow steps", %{session: session} do
    # Create multi-step workflow with data flow
    session
    |> visit("/orchestrator/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Result Aggregation Test")

    # Step 1: Collection
    session
    |> click_button("Add Step")
    |> fill_in(css("#step-1-name"), with: "Collect")
    |> select_dropdown("#step-1-agent", "osint-collector")
    |> fill_in(css("#step-1-output-key"), with: "raw_data")

    # Step 2: Transform (depends on step 1)
    session
    |> click_button("Add Step")
    |> fill_in(css("#step-2-name"), with: "Transform")
    |> select_dropdown("#step-2-agent", "data-transformer")
    |> select_dropdown("#step-2-depends-on", "Collect")
    |> fill_in(css("#step-2-input-key"), with: "raw_data")
    |> fill_in(css("#step-2-output-key"), with: "processed_data")

    # Step 3: Analyze (depends on step 2)
    session
    |> click_button("Add Step")
    |> fill_in(css("#step-3-name"), with: "Analyze")
    |> select_dropdown("#step-3-agent", "analysis-agent")
    |> select_dropdown("#step-3-depends-on", "Transform")
    |> fill_in(css("#step-3-input-key"), with: "processed_data")
    |> fill_in(css("#step-3-output-key"), with: "analysis_result")

    # Execute workflow
    session
    |> click_button("Save & Execute")
    |> wait_for(css(".workflow-completed"), timeout: 90_000)

    # Verify data flow between agents
    session
    |> click(link("Data Flow"))
    |> assert_has(css(".data-flow-diagram"))
    |> assert_has(css(".flow-arrow.step-1-to-2"))
    |> assert_has(css(".flow-arrow.step-2-to-3"))

    # Verify aggregated results
    session
    |> click(link("Final Results"))
    |> assert_has(css(".aggregated-result"))
    |> assert_has(css(".result-source.collect"))
    |> assert_has(css(".result-source.transform"))
    |> assert_has(css(".result-source.analyze"))

    # Verify result chain integrity
    session
    |> assert_has(css(".chain-integrity.valid"))
    |> assert_has(css(".data-lineage-complete"))
  end

  @tag :fixtures, [:users, :workflows]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  test "agent resource management during orchestrated workflows", %{session: session} do
    # Navigate to resource management dashboard
    session
    |> visit("/orchestrator/resources")
    |> assert_has(css(".resource-dashboard"))

    # Capture initial resource state
    initial_agents = get_available_agents(session)

    # Create workflow that consumes resources
    session
    |> visit("/orchestrator/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Resource Management Test")

    # Add 5 parallel steps to consume agents
    Enum.each(1..5, fn i ->
      session
      |> click_button("Add Step")
      |> fill_in(css("#step-#{i}-name"), with: "Parallel Step #{i}")
      |> select_dropdown("#step-#{i}-agent-pattern", "osint-*")
    end)

    # Execute workflow
    session
    |> click_button("Save & Execute")
    |> wait_for(css(".workflow-running"), timeout: 5000)

    # Check resource allocation
    session
    |> visit("/orchestrator/resources")
    |> wait_for(css(".resources-updated"), timeout: 5000)

    in_use_agents = get_in_use_agents(session)
    assert in_use_agents >= 3, "Expected at least 3 agents in use during parallel execution"

    # Wait for workflow completion
    session
    |> visit("/orchestrator/workflows")
    |> wait_for(css(".workflow-completed"), timeout: 90_000)

    # Verify resources released
    session
    |> visit("/orchestrator/resources")
    |> wait_for(css(".resources-updated"), timeout: 5000)

    final_agents = get_available_agents(session)
    assert final_agents == initial_agents, "All agents should be released after workflow completion"

    # Verify resource utilization metrics
    session
    |> click(link("Resource History"))
    |> assert_has(css(".allocation-event", count: :any))
    |> assert_has(css(".deallocation-event", count: :any))
    |> assert_has(css(".peak-utilization"))
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp calculate_time_spread(time_strings) do
    times = time_strings
      |> Enum.map(&parse_timestamp/1)
      |> Enum.sort()

    case times do
      [first | rest] when length(rest) > 0 ->
        last = List.last(rest)
        last - first
      _ ->
        0
    end
  end

  defp parse_timestamp(time_string) do
    # Parse timestamp from UI format (e.g., "12:34:56.789")
    case Regex.run(~r/(\d+):(\d+):(\d+)\.?(\d*)/, time_string) do
      [_, h, m, s, ms] ->
        String.to_integer(h) * 3_600_000 +
        String.to_integer(m) * 60_000 +
        String.to_integer(s) * 1000 +
        String.to_integer(String.pad_trailing(ms, 3, "0"))
      _ ->
        0
    end
  end

  defp get_available_agents(session) do
    session
    |> find(css(".available-agents-count"))
    |> Wallaby.Element.text()
    |> String.to_integer()
  end

  defp get_in_use_agents(session) do
    session
    |> find(css(".in-use-agents-count"))
    |> Wallaby.Element.text()
    |> String.to_integer()
  end
end
