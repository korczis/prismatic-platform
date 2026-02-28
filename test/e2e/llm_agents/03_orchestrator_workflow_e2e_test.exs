defmodule PrismaticWeb.E2E.LLMAgents.OrchestratorWorkflowTest do
  @moduledoc """
  E2E tests for Orchestrator Workflow.

  Tests workflow engine functionality including:
  - Workflow creation and configuration
  - DAG-based execution
  - Step dependencies validation
  - Parallel step execution
  - Error handling and retry
  - Workflow cancellation
  - Event sourcing and replay

  **Category**: Orchestrator Workflow E2E Tests (15 tests)
  **Mock Services**: MCP servers, agents mocked
  **Fixtures**: workflows, steps
  """

  use PrismaticPlatform.E2ECase, async: false

  alias Prismatic.Orchestrator.{Workflow, WorkflowEngine}

  @moduletag :e2e
  @moduletag :llm_agents
  @moduletag timeout: 60_000

  @tag :smoke
  @tag :authenticated
  feature "workflow creation with UI wizard", %{session: session} do
    session
    |> visit("/orchestrator/dashboard")
    |> click(button("Create Workflow"))
    |> fill_in(css("#workflow-name"), with: "Test Investigation Workflow")
    |> fill_in(css("#workflow-description"), with: "End-to-end OSINT investigation")
    |> select_dropdown("#workflow-type", "investigation")
    |> click(button("Next"))
    |> assert_has(css(".workflow-builder"))
    |> click(button("Add Step"))
    |> fill_in(css(".step-name"), with: "Data Collection")
    |> select_dropdown(".step-agent-pattern", "osint-*")
    |> click(button("Save Workflow"))
    |> wait_for(css(".alert-success", text: "Workflow created"))
    |> assert_path("/orchestrator/workflows/:id")
  end

  @tag :authenticated
  feature "DAG-based execution respects dependencies", %{session: session} do
    session
    |> visit("/orchestrator/workflows/new")
    # Create workflow with dependencies: Step1 -> Step2 -> Step3
    |> fill_in(css("#workflow-name"), with: "Sequential Workflow")
    |> click(button("Add Step"))
    |> fill_in(css("#step-1-name"), with: "Step 1")
    |> click(button("Add Step"))
    |> fill_in(css("#step-2-name"), with: "Step 2")
    |> select_dropdown("#step-2-depends-on", "Step 1")
    |> click(button("Add Step"))
    |> fill_in(css("#step-3-name"), with: "Step 3")
    |> select_dropdown("#step-3-depends-on", "Step 2")
    |> click(button("Save & Execute"))
    |> wait_for(css(".workflow-running"))

    # Verify execution order
    session
    |> wait_for(css(".step-1.completed"), timeout: 10_000)
    |> wait_for(css(".step-2.running"))
    |> wait_for(css(".step-2.completed"), timeout: 10_000)
    |> wait_for(css(".step-3.running"))
    |> wait_for(css(".step-3.completed"), timeout: 10_000)
    |> assert_has(css(".workflow-status.completed"))
  end

  @tag :authenticated
  feature "step dependencies validation prevents cycles", %{session: session} do
    session
    |> visit("/orchestrator/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Circular Test")
    |> click(button("Add Step"))
    |> fill_in(css("#step-1-name"), with: "Step 1")
    |> click(button("Add Step"))
    |> fill_in(css("#step-2-name"), with: "Step 2")
    |> select_dropdown("#step-2-depends-on", "Step 1")
    |> click(button("Add Step"))
    |> fill_in(css("#step-3-name"), with: "Step 3")
    |> select_dropdown("#step-3-depends-on", "Step 2")
    # Try to create circular dependency: Step 1 depends on Step 3
    |> select_dropdown("#step-1-depends-on", "Step 3")
    |> click(button("Save"))
    |> wait_for(css(".alert-error"))
    |> assert_has(css(".alert-error", text: "Circular dependency detected"))
    |> assert_has(css(".validation-error.circular-dependency"))
  end

  @tag :authenticated
  feature "parallel step execution runs concurrently", %{session: session} do
    session
    |> visit("/orchestrator/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Parallel Workflow")
    # Add 3 independent parallel steps
    |> click(button("Add Step"))
    |> fill_in(css("#step-1-name"), with: "OSINT Collection")
    |> click(button("Add Step"))
    |> fill_in(css("#step-2-name"), with: "Social Media Scan")
    |> click(button("Add Step"))
    |> fill_in(css("#step-3-name"), with: "Domain Analysis")
    |> click(button("Save & Execute"))
    |> wait_for(css(".workflow-running"))

    # Verify all 3 steps running concurrently
    session
    |> wait_for(css(".step.running", count: 3), timeout: 5000)
    |> wait_for(css(".workflow-status.completed"), timeout: 15_000)

    # Verify execution time indicates parallelism
    execution_time = session
      |> find(css(".execution-time"))
      |> Element.text()
      |> String.to_integer()

    # Parallel should complete in ~200ms (not 600ms sequential)
    assert execution_time < 500
  end

  @tag :authenticated
  feature "workflow error handling with retry mechanism", %{session: session} do
    session
    |> visit("/orchestrator/workflows/:id/execute")
    |> click(button("Execute"))
    # Simulate step failure
    |> wait_for(css(".step-status.failed"), timeout: 10_000)
    |> assert_has(css(".alert-error", text: "Step failed"))
    |> assert_has(css(".retry-button"))
    |> click(button("Retry Failed Steps"))
    |> wait_for(css(".step-status.running"))
    |> wait_for(css(".step-status.completed"), timeout: 10_000)
    |> assert_has(css(".workflow-status.completed"))
  end

  @tag :authenticated
  feature "workflow cancellation stops execution", %{session: session} do
    session
    |> visit("/orchestrator/workflows/:id/execute")
    |> click(button("Execute"))
    |> wait_for(css(".workflow-running"))
    |> click(button("Cancel Workflow"))
    |> wait_for(css(".confirm-cancel-modal"))
    |> click(button("Confirm Cancel"))
    |> wait_for(css(".workflow-status.cancelled"), timeout: 5000)
    |> assert_has(css(".alert-warning", text: "Workflow cancelled"))
    |> assert_has(css(".steps-cancelled"))
  end

  @tag :authenticated
  feature "event sourcing captures all workflow events", %{session: session} do
    session
    |> visit("/orchestrator/workflows/:id/execute")
    |> click(button("Execute"))
    |> wait_for(css(".workflow-completed"), timeout: 30_000)
    |> click(link("Event Log"))
    |> assert_has(css(".event-log"))
    |> assert_has(css(".event.workflow_started"))
    |> assert_has(css(".event.step_started"))
    |> assert_has(css(".event.step_completed"))
    |> assert_has(css(".event.workflow_completed"))
    # Verify event timestamps
    |> assert_has(css(".event .timestamp"))
    # Verify event payload
    |> assert_has(css(".event .payload"))
  end

  @tag :authenticated
  feature "workflow replay from event log", %{session: session} do
    # Execute workflow first
    session
    |> visit("/orchestrator/workflows/:id/execute")
    |> click(button("Execute"))
    |> wait_for(css(".workflow-completed"), timeout: 30_000)

    # Access replay functionality
    session
    |> click(link("Replay"))
    |> assert_has(css(".replay-controls"))
    |> click(button("Start Replay"))
    |> wait_for(css(".replay-active"))
    # Replay should show each step executing
    |> wait_for(css(".step.replaying", count: 1))
    |> wait_for(css(".replay-status.completed"), timeout: 30_000)
    |> assert_has(css(".replay-result.success"))
  end

  @tag :authenticated
  feature "workflow template creation and reuse", %{session: session} do
    session
    |> visit("/orchestrator/workflows/:id")
    |> click(button("Save as Template"))
    |> fill_in(css("#template-name"), with: "OSINT Investigation Template")
    |> fill_in(css("#template-description"), with: "Standard OSINT workflow")
    |> click(button("Save Template"))
    |> wait_for(css(".alert-success", text: "Template saved"))

    # Create new workflow from template
    session
    |> visit("/orchestrator/workflows/new")
    |> click(button("From Template"))
    |> select_dropdown("#template-selector", "OSINT Investigation Template")
    |> click(button("Create"))
    |> assert_has(css(".workflow-builder"))
    # Verify steps from template loaded
    |> assert_has(css(".step", count: 3))  # Assuming template has 3 steps
  end

  @tag :authenticated
  feature "workflow progress tracking shows real-time updates", %{session: session} do
    session
    |> visit("/orchestrator/workflows/:id/execute")
    |> click(button("Execute"))
    |> wait_for(css(".workflow-running"))
    # Verify progress bar updates
    |> assert_has(css(".progress-bar"))
    |> wait_for(css(".progress-bar[value='33']"), timeout: 10_000)  # 1/3 complete
    |> wait_for(css(".progress-bar[value='66']"), timeout: 10_000)  # 2/3 complete
    |> wait_for(css(".progress-bar[value='100']"), timeout: 10_000) # Complete
    |> assert_has(css(".workflow-status.completed"))
  end

  @tag :authenticated
  feature "workflow step output passed to dependent steps", %{session: session} do
    session
    |> visit("/orchestrator/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Data Pipeline")
    |> click(button("Add Step"))
    |> fill_in(css("#step-1-name"), with: "Extract")
    |> fill_in(css("#step-1-output-key"), with: "raw_data")
    |> click(button("Add Step"))
    |> fill_in(css("#step-2-name"), with: "Transform")
    |> select_dropdown("#step-2-depends-on", "Extract")
    |> fill_in(css("#step-2-input-key"), with: "raw_data")
    |> click(button("Save & Execute"))
    |> wait_for(css(".workflow-completed"), timeout: 30_000)

    # Verify data flow
    session
    |> click(link("Execution Details"))
    |> assert_has(css(".step-1-output"))
    |> assert_has(css(".step-2-input.received"))
    |> assert_has(css(".data-flow-indicator.connected"))
  end

  @tag :authenticated
  feature "workflow conditional execution based on step results", %{session: session} do
    session
    |> visit("/orchestrator/workflows/new")
    |> fill_in(css("#workflow-name"), with: "Conditional Workflow")
    |> click(button("Add Step"))
    |> fill_in(css("#step-1-name"), with: "Risk Check")
    |> click(button("Add Step"))
    |> fill_in(css("#step-2-name"), with: "High Risk Path")
    |> select_dropdown("#step-2-condition", "if risk_level > high")
    |> click(button("Add Step"))
    |> fill_in(css("#step-3-name"), with: "Low Risk Path")
    |> select_dropdown("#step-3-condition", "if risk_level <= high")
    |> click(button("Save & Execute"))
    |> wait_for(css(".workflow-completed"), timeout: 30_000)

    # Verify only one conditional path executed
    completed_steps = session
      |> find_all(css(".step.completed"))
      |> length()

    assert completed_steps == 2  # Risk Check + one conditional path
  end

  @tag :authenticated
  feature "workflow execution history and audit trail", %{session: session} do
    # Execute workflow multiple times
    Enum.each(1..3, fn _i ->
      session
      |> visit("/orchestrator/workflows/:id/execute")
      |> click(button("Execute"))
      |> wait_for(css(".workflow-completed"), timeout: 30_000)
    end)

    # View history
    session
    |> visit("/orchestrator/workflows/:id/history")
    |> assert_has(css(".execution-history"))
    |> assert_has(css(".execution-record", count: 3))
    |> assert_has(css(".execution-timestamp"))
    |> assert_has(css(".execution-duration"))
    |> assert_has(css(".execution-status.completed", count: 3))
  end

  @tag :authenticated
  feature "workflow performance metrics visualization", %{session: session} do
    session
    |> visit("/orchestrator/workflows/:id/metrics")
    |> assert_has(css(".metrics-dashboard"))
    |> assert_has(css(".metric.avg-duration"))
    |> assert_has(css(".metric.success-rate"))
    |> assert_has(css(".metric.total-executions"))
    |> assert_has(css(".chart.execution-time-trend"))
    |> assert_has(css(".chart.step-performance"))
  end

  @tag :authenticated
  feature "workflow pause and resume functionality", %{session: session} do
    session
    |> visit("/orchestrator/workflows/:id/execute")
    |> click(button("Execute"))
    |> wait_for(css(".workflow-running"))
    |> click(button("Pause"))
    |> wait_for(css(".workflow-status.paused"), timeout: 5000)
    |> assert_has(css(".alert-info", text: "Workflow paused"))
    |> click(button("Resume"))
    |> wait_for(css(".workflow-status.running"))
    |> wait_for(css(".workflow-status.completed"), timeout: 30_000)
  end
end
