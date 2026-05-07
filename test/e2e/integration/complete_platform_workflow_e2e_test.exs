defmodule PrismaticPlatform.E2E.Integration.CompletePlatformWorkflowTest do
  @moduledoc """
  Cross-Domain Integration E2E Tests: Complete Platform Integration Scenarios

  Tests full platform integration across all domains: Investigation, OSINT,
  LLM, Storage, Web, and Orchestrator working together.

  ## Test Coverage (5 tests)

  1. Full platform investigation workflow (all domains)
  2. Multi-user collaboration with real-time sync
  3. Platform-wide error recovery scenario
  4. Complete audit trail across all domains
  5. Platform performance under integrated load

  ## Integration Points Tested

  - All domain integrations working together
  - Cross-domain event propagation
  - Platform-wide transaction consistency
  - End-to-end data flow verification
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.{FixtureLoader, MockServices}
  alias PrismaticPlatform.MockServices.{AgentMocks, LLMMocks, MCPMocks, OSINTMocks}

  @moduletag :e2e
  @moduletag :integration
  @moduletag :platform_complete
  @moduletag :slow
  @moduletag timeout: 300_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure all services for realistic behavior
    configure_full_platform_mocks()

    on_exit(fn ->
      MockServices.stop(mock_server)
      MockServices.clear_requests(:all)
    end)

    {:ok, mock_server: mock_server}
  end

  defp configure_full_platform_mocks do
    # OSINT services
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)

    # LLM services
    LLMMocks.configure_all_llm(
      scenario: :success,
      latency_ms: 500,
      response_content: """
      COMPREHENSIVE PLATFORM ANALYSIS

      EXECUTIVE SUMMARY:
      Full platform investigation completed successfully across all integrated systems.

      KEY FINDINGS:
      1. OSINT data collected from 5 sources
      2. Storage operations completed with integrity
      3. Agent orchestration successful
      4. No security threats detected

      RISK ASSESSMENT: LOW
      CONFIDENCE: 96%

      RECOMMENDATIONS:
      - Continue standard monitoring
      - Schedule follow-up in 30 days
      """
    )

    # MCP services
    MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

    # Agent services
    AgentMocks.configure_all_agents(scenario: :success, latency_ms: 300)
  end

  # ===========================================================================
  # Complete Platform Integration Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :smoke
  test "full platform investigation workflow integrating all domains", %{session: session} do
    start_time = System.monotonic_time(:millisecond)

    # PHASE 1: Investigation Creation (Web + Storage)
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "full-platform-test@example.com",
      identifier_type: "email",
      priority: "high",
      description: "Complete platform integration test"
    })
    |> click_button("Create Investigation")
    |> assert_flash(:success, "Investigation case created")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # PHASE 2: Orchestrated OSINT Collection (Orchestrator + OSINT + Agents)
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"), timeout: 5000)

    # Monitor orchestrator assigning agents
    session
    |> wait_for(css(".orchestrator-active"), timeout: 10_000)
    |> assert_has(css(".agent-assignment"))
    |> assert_has(css(".osint-pipeline-active"))

    # Wait for OSINT collection from multiple sources
    session
    |> wait_for(css(".osint-source.shodan.complete"), timeout: 30_000)
    |> wait_for(css(".osint-source.censys.complete"), timeout: 30_000)
    |> wait_for(css(".osint-source.virustotal.complete"), timeout: 30_000)

    # PHASE 3: LLM Analysis (LLM + Investigation)
    session
    |> wait_for(css(".phase.analysis.active"), timeout: 15_000)
    |> assert_has(css(".llm-processing"))
    |> wait_for(css(".phase.analysis.complete"), timeout: 60_000)

    # PHASE 4: Storage Operations (Storage + Web)
    session
    |> wait_for(css(".data-persisted"), timeout: 10_000)

    # Verify data in storage via dashboard
    session
    |> visit("/admin/storage")
    |> fill_in(css("#search-key"), with: investigation_id)
    |> click_button("Search")
    |> assert_has(css(".storage-entry", text: investigation_id))

    # PHASE 5: Report Generation (LLM + Web + Storage)
    session
    |> visit(investigation_path)
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 60_000)
    |> assert_has(css(".executive-summary"))
    |> assert_has(css(".risk-assessment", text: "LOW"))

    # PHASE 6: Verify Complete Data Flow
    session
    |> click(link("Data Lineage"))
    |> assert_has(css(".lineage-graph"))
    |> assert_has(css(".lineage-node.creation"))
    |> assert_has(css(".lineage-node.osint"))
    |> assert_has(css(".lineage-node.analysis"))
    |> assert_has(css(".lineage-node.report"))

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    # Full workflow SLA: 5 minutes
    assert total_duration < 300_000,
           "Full platform workflow exceeded SLA: #{div(total_duration, 1000)}s (expected <300s)"
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :liveview
  test "multi-user collaboration with real-time sync", %{session: session} do
    # User 1 creates investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "collab-test@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Start epistemic run
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Simulate User 2 viewing same investigation (via activity indicator)
    session
    |> assert_has(css(".live-users-indicator"))

    # Add comment (collaboration feature)
    session
    |> click(css(".add-comment"))
    |> fill_in(css(".comment-textarea"), with: "Initial analysis looks promising")
    |> click_button("Post Comment")
    |> wait_for(css(".comment-posted"), timeout: 5000)

    # Verify real-time activity feed
    session
    |> assert_has(css(".activity-feed"))
    |> assert_has(css(".activity-item.comment-added"))

    # Assign to another user
    viewer = FixtureLoader.get_fixture(:users, :viewer)

    session
    |> click(css(".assign-button"))
    |> select_dropdown("#assignee", viewer.email)
    |> click_button("Assign")
    |> wait_for(css(".assignment-updated"), timeout: 5000)

    # Verify collaboration audit
    session
    |> click(link("Collaboration History"))
    |> assert_has(css(".collab-event.comment"))
    |> assert_has(css(".collab-event.assignment"))

    # Wait for run completion
    session
    |> visit(investigation_path)
    |> wait_for(css(".run-status", text: "Completed"), timeout: 120_000)
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "platform-wide error recovery scenario", %{session: session} do
    # Configure cascading failures
    OSINTMocks.configure_shodan(scenario: :server_error)
    LLMMocks.configure_claude(scenario: :rate_limited)

    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "error-recovery@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")

    # OSINT failure handling
    session
    |> wait_for(css(".osint-error.shodan"), timeout: 20_000)
    |> assert_has(css(".error-recovery-initiated"))
    |> assert_has(css(".alternative-source-used"))

    # LLM failure with fallback
    session
    |> wait_for(css(".llm-rate-limited"), timeout: 30_000)
    |> assert_has(css(".fallback-llm-active"))

    # Wait for recovered completion
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 120_000)
    |> assert_has(css(".recovery-notice"))
    |> assert_has(css(".partial-data-warning"))

    # Verify error recovery audit
    session
    |> click(link("Error Recovery Log"))
    |> assert_has(css(".error-event.osint-failure"))
    |> assert_has(css(".recovery-event.alternative-source"))
    |> assert_has(css(".error-event.llm-rate-limit"))
    |> assert_has(css(".recovery-event.llm-fallback"))

    # Verify investigation still produces valid report
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)
    |> assert_has(css(".data-completeness-note"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  test "complete audit trail across all domains", %{session: session} do
    # Create and execute full investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "audit-test@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # Execute full workflow
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Completed"), timeout: 120_000)
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)

    # Navigate to platform-wide audit
    session
    |> visit("/admin/audit")
    |> fill_in(css("#audit-filter"), with: investigation_id)
    |> click_button("Search")

    # Verify Investigation domain events
    session
    |> assert_has(css(".audit-event.investigation.created"))
    |> assert_has(css(".audit-event.investigation.run_started"))
    |> assert_has(css(".audit-event.investigation.run_completed"))
    |> assert_has(css(".audit-event.investigation.report_generated"))

    # Verify OSINT domain events
    session
    |> assert_has(css(".audit-event.osint.collection_started"))
    |> assert_has(css(".audit-event.osint.source_queried"))
    |> assert_has(css(".audit-event.osint.collection_completed"))

    # Verify LLM domain events
    session
    |> assert_has(css(".audit-event.llm.analysis_started"))
    |> assert_has(css(".audit-event.llm.model_invoked"))
    |> assert_has(css(".audit-event.llm.analysis_completed"))

    # Verify Storage domain events
    session
    |> assert_has(css(".audit-event.storage.data_written"))
    |> assert_has(css(".audit-event.storage.index_updated"))

    # Verify Orchestrator domain events
    session
    |> assert_has(css(".audit-event.orchestrator.workflow_started"))
    |> assert_has(css(".audit-event.orchestrator.agent_assigned"))
    |> assert_has(css(".audit-event.orchestrator.workflow_completed"))

    # Verify audit chain integrity
    session
    |> click(link("Verify Integrity"))
    |> wait_for(css(".integrity-check-complete"), timeout: 10_000)
    |> assert_has(css(".integrity-status.valid"))
    |> assert_has(css(".chain-hash-verified"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  test "platform performance under integrated load", %{session: session} do
    # Navigate to performance dashboard
    session
    |> visit("/admin/performance")
    |> assert_has(css(".performance-dashboard"))

    # Capture baseline metrics
    baseline = capture_performance_metrics(session)

    # Create 5 concurrent investigations
    investigation_ids =
      Enum.map(1..5, fn i ->
        session
        |> visit("/investigations/new")
        |> fill_form("#case-form", %{
          identifier: "load-test-#{i}@example.com",
          identifier_type: "email"
        })
        |> click_button("Create Investigation")

        path = Wallaby.Browser.current_path(session)
        String.split(path, "/") |> List.last()
      end)

    # Start all investigations
    Enum.each(investigation_ids, fn id ->
      session
      |> visit("/investigations/#{id}")
      |> click_button("Start Epistemic Run")
    end)

    # Monitor load via dashboard
    session
    |> visit("/admin/performance")
    |> wait_for(css(".active-investigations", text: "5"), timeout: 10_000)

    # Capture under-load metrics
    under_load = capture_performance_metrics(session)

    # Verify performance degradation within acceptable bounds
    assert under_load.cpu < 80, "CPU usage too high under load: #{under_load.cpu}%"
    assert under_load.memory < 80, "Memory usage too high: #{under_load.memory}%"
    assert under_load.latency < baseline.latency * 3, "Latency degraded too much"

    # Wait for all to complete
    session
    |> visit("/investigations?status=running")
    |> wait_for(css(".investigation-row.completed", count: 5), timeout: 300_000)

    # Capture post-load metrics (should return to baseline)
    post_load = capture_performance_metrics(session)

    assert post_load.cpu < baseline.cpu + 10, "CPU did not recover after load"
    assert post_load.memory < baseline.memory + 10, "Memory did not recover after load"

    # Verify all investigations completed successfully
    Enum.each(investigation_ids, fn id ->
      session
      |> visit("/investigations/#{id}")
      |> assert_has(css(".run-status", text: "Completed"))
    end)
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp capture_performance_metrics(session) do
    session
    |> visit("/admin/performance/metrics")

    %{
      cpu: get_metric_value(session, ".cpu-usage"),
      memory: get_metric_value(session, ".memory-usage"),
      latency: get_metric_value(session, ".avg-latency"),
      throughput: get_metric_value(session, ".throughput")
    }
  end

  defp get_metric_value(session, selector) do
    session
    |> find(css(selector))
    |> Wallaby.Element.text()
    |> String.replace(~r/[^\d.]/, "")
    |> String.to_float()
  end
end
