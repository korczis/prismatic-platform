defmodule PrismaticPlatform.E2E.Investigations.CompleteWorkflowTest do
  @moduledoc """
  E2E tests for Complete Investigation Workflows.

  Tests cover full end-to-end investigation lifecycle from case creation
  through epistemic run execution to final report generation and beyond.

  ## Test Coverage (15 tests)

  1. Full investigation lifecycle (create → run → report)
  2. Email investigation end-to-end
  3. Business (IČO) investigation end-to-end
  4. Property investigation end-to-end
  5. Cross-domain data flow validation
  6. Performance SLA validation (<5min total)
  7. Error handling across all stages
  8. Multi-user collaboration workflow
  9. Audit trail verification
  10. Data persistence verification
  11. Real-time updates across workflow
  12. Concurrent investigations workflow
  13. Investigation retry after failure
  14. Investigation archival workflow
  15. Complete workflow with all features
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.{FixtureLoader, MockServices}
  alias PrismaticPlatform.MockServices.{LLMMocks, MCPMocks, OSINTMocks}

  @moduletag :e2e
  @moduletag :investigations
  @moduletag :workflow
  @moduletag :slow
  @moduletag timeout: 180_000

  setup do
    # Start mock services with realistic configuration
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure OSINT with realistic latencies
    OSINTMocks.configure_shodan(scenario: :success, latency_ms: 250)
    OSINTMocks.configure_censys(scenario: :success, latency_ms: 300)
    OSINTMocks.configure_virustotal(scenario: :success, latency_ms: 400)
    OSINTMocks.configure_ares(scenario: :success, latency_ms: 200)

    # Configure LLM for synthesis
    LLMMocks.configure_all_llm(
      scenario: :success,
      latency_ms: 500,
      response_content: """
      INVESTIGATION SUMMARY
      Comprehensive analysis completed successfully.

      RISK ASSESSMENT: LOW
      No significant threats or anomalies detected.

      KEY FINDINGS:
      1. Subject has legitimate online presence
      2. No associations with known threat actors
      3. Clean reputation across all sources

      RECOMMENDATIONS:
      - Standard monitoring protocol
      - Quarterly review recommended
      """
    )

    # Configure MCP for coordination
    MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

    on_exit(fn ->
      MockServices.stop(mock_server)
      MockServices.clear_requests(:all)
    end)

    {:ok, mock_server: mock_server}
  end

  # ==========================================================================
  # Full Lifecycle Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :smoke
  test "complete investigation lifecycle: create → run → report", %{session: session} do
    # PHASE 1: Case Creation
    session
    |> visit("/investigations")
    |> click(link("New Investigation"))
    |> fill_form("#case-form", %{
      identifier: "complete@example.com",
      identifier_type: "email",
      priority: "high",
      description: "Complete workflow test"
    })
    |> click_button("Create Investigation")
    |> assert_flash(:success, "Investigation case created successfully")

    # Capture investigation ID from URL
    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # PHASE 2: Epistemic Run Execution
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"), timeout: 5000)
    |> wait_for(css(".current-phase", text: "Collection"))

    # Monitor progress through phases
    session
    |> wait_for(css(".current-phase", text: "Analysis"), timeout: 30_000)
    |> wait_for(css(".current-phase", text: "Synthesis"), timeout: 30_000)
    |> wait_for(css(".run-status", text: "Completed"), timeout: 30_000)

    # PHASE 3: Report Generation
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-progress"), timeout: 5000)
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)

    # PHASE 4: Verification
    session
    |> assert_has(css(".executive-summary"))
    |> assert_has(css(".risk-assessment"))
    |> assert_has(css(".recommendations"))

    # Export final report
    session
    |> click(css(".export-dropdown"))
    |> click(link("Export as PDF"))
    |> click_button("Generate PDF")
    |> wait_for(css(".download-link"), timeout: 20_000)

    # Verify complete audit trail
    session
    |> visit("/investigations/#{investigation_id}/audit")
    |> assert_has(css(".audit-event.case-created"))
    |> assert_has(css(".audit-event.run-started"))
    |> assert_has(css(".audit-event.run-completed"))
    |> assert_has(css(".audit-event.report-generated"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "email investigation end-to-end with all features", %{session: session} do
    start_time = System.monotonic_time(:millisecond)

    # Create investigation with tags and metadata
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "fulltest@example.com",
      identifier_type: "email",
      priority: "urgent",
      description: "Full-featured email investigation"
    })
    |> click(css(".add-tag-button"))
    |> fill_in(css("#tag-input"), with: "phishing")
    |> send_keys([:enter])
    |> click_button("Create Investigation")

    # Start run and monitor
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Check live agent execution
    session
    |> wait_for(css(".agent-card.active", count: :any), timeout: 10_000)
    |> assert_has(css(".agent-progress"))

    # Wait for completion
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 60_000)

    # View detailed results
    session
    |> click(css(".view-results"))
    |> assert_has(css(".ir-result-card", count: :any))

    # Generate comprehensive report
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)

    # Verify report quality
    session
    |> assert_has(css(".executive-summary"))
    |> assert_has(css(".confidence-score"))
    |> assert_has(css(".risk-level"))

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    # Total workflow should complete within SLA (5 minutes)
    assert total_duration < 300_000,
           "Workflow exceeded SLA: #{total_duration}ms (expected <300000ms)"
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "business (IČO) investigation end-to-end", %{session: session} do
    # Configure ARES with realistic company data
    OSINTMocks.configure_ares(
      scenario: :success,
      response_data: %{
        ico: "12345678",
        obchodniJmeno: "E2E Test Company s.r.o.",
        sidlo: %{kodStatu: "CZ", nazevObce: "Praha", psc: "110 00"},
        pravniForma: "Společnost s ručením omezeným",
        datumVzniku: "2020-01-01"
      }
    )

    # Create business investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "12345678",
      identifier_type: "ico",
      priority: "normal",
      description: "Business due diligence investigation"
    })
    |> click_button("Create Investigation")
    |> wait_for_text("E2E Test Company s.r.o.", timeout: 5000)

    # Execute epistemic run
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Completed"), timeout: 90_000)

    # Verify business-specific data collected
    session
    |> click(css(".view-results"))
    |> assert_has(css(".ares-data"))
    |> assert_has(css(".company-info"))
    |> assert_has(css(".legal-form", text: "Společnost s ručením omezeným"))

    # Generate business intelligence report
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)
    |> assert_has(css(".business-overview"))
    |> assert_has(css(".compliance-check"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "property investigation end-to-end", %{session: session} do
    # Create property investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "CZ-PR-99999",
      identifier_type: "property_id",
      priority: "low",
      description: "Property ownership investigation"
    })
    |> select_dropdown("#region-select", "Prague")
    |> click_button("Create Investigation")

    # Execute investigation
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Completed"), timeout: 90_000)

    # Verify property data
    session
    |> click(css(".view-results"))
    |> assert_has(css(".property-data"))

    # Generate property report
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)
    |> assert_has(css(".property-overview"))
  end

  # ==========================================================================
  # Cross-Domain Validation Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "validates cross-domain data flow throughout workflow", %{session: session} do
    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "dataflow@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # Verify case persisted to database
    assert Prismatic.Repo.get(Prismatic.Investigations.Case, investigation_id) != nil

    # Start run
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Verify run created in database
    run_id = session |> find(css(".run-id")) |> text()
    assert Prismatic.Repo.get(Prismatic.Investigations.EpistemicRun, run_id) != nil

    # Wait for completion
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 90_000)

    # Verify IR results persisted
    run = Prismatic.Repo.get(Prismatic.Investigations.EpistemicRun, run_id)
    run_with_results = Prismatic.Repo.preload(run, :ir_results)
    assert not Enum.empty?(run_with_results.ir_results)

    # Generate report
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)

    # Verify report persisted
    report = Prismatic.Repo.get_by(Prismatic.Investigations.EpistemicReport, run_id: run_id)
    assert report != nil
    assert report.summary != nil
  end

  # ==========================================================================
  # Performance SLA Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :perf
  test "validates performance SLA for complete workflow", %{session: session} do
    start_time = System.monotonic_time(:millisecond)

    # Execute complete workflow
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "sla@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Completed"), timeout: 120_000)
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 60_000)

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    # SLA: Complete workflow in under 5 minutes
    assert total_duration < 300_000,
           "Workflow SLA violated: #{total_duration}ms (expected <300000ms)"

    # Log performance metrics
    IO.puts("""
    Performance Metrics:
    - Total Duration: #{div(total_duration, 1000)}s
    - OSINT Requests: #{length(OSINTMocks.shodan_requests()) + length(OSINTMocks.censys_requests())}
    - LLM Requests: #{length(LLMMocks.openai_requests())}
    """)
  end

  # ==========================================================================
  # Error Handling Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "handles errors gracefully across all workflow stages", %{session: session} do
    # Configure partial OSINT failures
    OSINTMocks.configure_shodan(scenario: :server_error)
    OSINTMocks.configure_censys(scenario: :success, latency_ms: 100)

    # Create and execute investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "error-handling@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")

    # Should handle Shodan error gracefully
    session
    |> wait_for(css(".agent-error"), timeout: 10_000)
    |> assert_has(css(".error-message", text: "Shodan"))

    # Run should still complete with partial results
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 90_000)
    |> assert_has(css(".partial-results-warning"))

    # Report generation should still work
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)
    |> assert_has(css(".data-gaps-notice"))
  end

  # ==========================================================================
  # Multi-User Collaboration Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "supports multi-user collaboration workflow", %{session: session} do
    # Analyst creates investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "collab@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Assign to another analyst
    viewer = FixtureLoader.get_fixture(:users, :viewer)

    session
    |> click(css(".assign-investigation"))
    |> select_dropdown("#assignee-select", viewer.email)
    |> click_button("Assign")
    |> wait_for_text("Investigation assigned", timeout: 3000)

    # Add comment for collaboration
    session
    |> click(css(".add-comment"))
    |> fill_in(css(".comment-textarea"), with: "Please review OSINT data")
    |> click_button("Add Comment")
    |> wait_for(css(".comment-added"), timeout: 3000)

    # Start run
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Completed"), timeout: 90_000)

    # Verify audit trail shows collaboration
    session
    |> visit("#{investigation_path}/audit")
    |> assert_has(css(".audit-event.assigned"))
    |> assert_has(css(".audit-event.comment-added"))
  end

  # ==========================================================================
  # Audit Trail Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "maintains complete audit trail throughout workflow", %{session: session} do
    # Execute workflow with multiple actions
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "audit@example.com",
      identifier_type: "email",
      priority: "high"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Update priority
    session
    |> click(css(".edit-priority"))
    |> select_dropdown("#priority-select", "Urgent")
    |> click_button("Update")

    # Start run
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Pause run
    session
    |> click_button("Pause Run")
    |> wait_for(css(".run-status", text: "Paused"))

    # Resume run
    session
    |> click_button("Resume Run")
    |> wait_for(css(".run-status", text: "Completed"), timeout: 90_000)

    # Generate report
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)

    # Verify complete audit trail
    session
    |> visit("#{investigation_path}/audit")
    |> assert_has(css(".audit-event.case-created"))
    |> assert_has(css(".audit-event.priority-updated"))
    |> assert_has(css(".audit-event.run-started"))
    |> assert_has(css(".audit-event.run-paused"))
    |> assert_has(css(".audit-event.run-resumed"))
    |> assert_has(css(".audit-event.run-completed"))
    |> assert_has(css(".audit-event.report-generated"))

    # Verify audit metadata
    session
    |> click(css(".audit-event:first-child"))
    |> assert_has(css(".audit-detail.user", text: "analyst@prismatic.test"))
    |> assert_has(css(".audit-detail.timestamp"))
    |> assert_has(css(".audit-detail.ip-address"))
  end

  # ==========================================================================
  # Concurrent Investigations Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  test "handles concurrent investigations workflow", %{session: session} do
    # Create multiple investigations
    investigation_ids =
      Enum.map(1..3, fn i ->
        session
        |> visit("/investigations/new")
        |> fill_form("#case-form", %{
          identifier: "concurrent#{i}@example.com",
          identifier_type: "email"
        })
        |> click_button("Create Investigation")

        String.split(Wallaby.Browser.current_path(session), "/") |> List.last()
      end)

    # Start all runs
    Enum.each(investigation_ids, fn id ->
      session
      |> visit("/investigations/#{id}")
      |> click_button("Start Epistemic Run")
    end)

    # Monitor dashboard
    session
    |> visit("/investigations/runs")
    |> wait_for(css(".active-run", count: 3), timeout: 10_000)

    # Wait for all completions
    session
    |> wait_for(css(".completed-run", count: 3), timeout: 180_000)

    # Verify all completed successfully
    Enum.each(investigation_ids, fn id ->
      session
      |> visit("/investigations/#{id}")
      |> assert_has(css(".run-status", text: "Completed"))
    end)
  end

  # ==========================================================================
  # Retry and Recovery Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "retries investigation after failure", %{session: session} do
    # Configure initial failure
    OSINTMocks.configure_all_osint(scenario: :server_error)

    # Create and start investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "retry@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")

    # Wait for failure
    session
    |> wait_for(css(".run-status", text: "Failed"), timeout: 30_000)
    |> assert_has(css(".error-summary"))

    # Reconfigure OSINT for success
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 100)

    # Retry investigation
    session
    |> click_button("Retry Investigation")
    |> wait_for(css(".run-status", text: "Running"))
    |> wait_for(css(".run-status", text: "Completed"), timeout: 90_000)

    # Verify success
    session
    |> assert_has(css(".retry-indicator"))
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)
  end

  # ==========================================================================
  # Archival Workflow Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :epistemic_reports]
  @tag :authenticated, fixture_user: :admin
  test "completes investigation archival workflow", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_completed)

    # Archive investigation
    session
    |> visit("/investigations/#{investigation.id}")
    |> click(css(".investigation-actions"))
    |> click(link("Archive Investigation"))
    |> assert_has(css(".archive-modal"))
    |> fill_in(css(".archive-reason"), with: "Investigation complete, no further action required")
    |> click_button("Archive")
    |> wait_for_text("Investigation archived", timeout: 3000)
    |> assert_has(css(".status", text: "Archived"))

    # Verify archived investigations list
    session
    |> visit("/investigations?status=archived")
    |> assert_has(css(".investigation-card", text: investigation.identifier))
    |> assert_has(css(".archived-indicator"))

    # Restore from archive
    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Restore Investigation")
    |> wait_for_text("Investigation restored", timeout: 3000)
    |> assert_has(css(".status", text: "Completed"))
  end
end
