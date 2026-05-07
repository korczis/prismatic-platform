defmodule PrismaticPlatform.E2E.Investigations.ReportGenerationTest do
  @moduledoc """
  E2E tests for Epistemic Report Generation workflows.

  Tests cover report generation, customization, export, sharing, and versioning.

  ## Test Coverage (15 tests)

  1. Generate basic epistemic report
  2. Report customization options
  3. Multi-format export (PDF)
  4. Multi-format export (Markdown)
  5. Multi-format export (HTML)
  6. Report sharing and permissions
  7. Report versioning
  8. Template-based generation
  9. Executive summary generation
  10. Technical detail report
  11. Report preview before generation
  12. Automated report scheduling
  13. Report annotation and comments
  14. Report comparison (versions)
  15. Bulk report generation
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.LLMMocks
  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :investigations
  @moduletag :reports
  @moduletag timeout: 60_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure LLM for report synthesis
    LLMMocks.configure_all_llm(
      scenario: :success,
      latency_ms: 200,
      response_content: """
      EXECUTIVE SUMMARY
      The investigation revealed no significant security threats.

      KEY FINDINGS
      - Email domain is legitimate
      - No presence in breach databases
      - Clean reputation across all sources

      RECOMMENDATIONS
      - Continue standard monitoring
      - No immediate action required
      """
    )

    on_exit(fn -> MockServices.stop(mock_server) end)

    {:ok, mock_server: mock_server}
  end

  # ==========================================================================
  # Basic Report Generation Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  @tag :smoke
  test "generates basic epistemic report", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click_button("Generate Report")
    |> wait_for_text("Report generation started", timeout: 5000)
    |> assert_has(css(".report-progress"))
    |> wait_for(css(".report-status", text: "Completed"), timeout: 30_000)
    |> assert_has(css(".report-preview"))
    |> assert_has(css(".executive-summary"))
    |> assert_has(css(".key-findings"))
    |> assert_has(css(".recommendations"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "customizes report generation options", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".report-options"))
    |> click(checkbox("Include raw data"))
    |> click(checkbox("Include timeline"))
    |> click(checkbox("Include correlation graph"))
    |> select_dropdown("#detail-level", "Detailed")
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 30_000)
    |> assert_has(css(".raw-data-section"))
    |> assert_has(css(".timeline-section"))
    |> assert_has(css(".correlation-graph"))
  end

  # ==========================================================================
  # Multi-Format Export Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :epistemic_reports]
  @tag :authenticated, fixture_user: :analyst
  test "exports report as PDF", %{session: session} do
    report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)

    session
    |> visit("/investigations/reports/#{report.id}")
    |> click(css(".export-dropdown"))
    |> click(link("Export as PDF"))
    |> assert_has(css(".pdf-options"))
    |> select_dropdown("#pdf-quality", "High")
    |> click(checkbox("Include cover page"))
    |> click_button("Generate PDF")
    |> wait_for_text("PDF generation in progress", timeout: 5000)
    |> wait_for(css(".download-link"), timeout: 15_000)
    |> assert_has(link("Download PDF"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :epistemic_reports]
  @tag :authenticated, fixture_user: :analyst
  test "exports report as Markdown", %{session: session} do
    report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)

    session
    |> visit("/investigations/reports/#{report.id}")
    |> click(css(".export-dropdown"))
    |> click(link("Export as Markdown"))
    |> assert_has(css(".markdown-preview"))
    |> click_button("Download Markdown")
    |> assert_has(css(".download-success"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :epistemic_reports]
  @tag :authenticated, fixture_user: :analyst
  test "exports report as HTML", %{session: session} do
    report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)

    session
    |> visit("/investigations/reports/#{report.id}")
    |> click(css(".export-dropdown"))
    |> click(link("Export as HTML"))
    |> assert_has(css(".html-options"))
    |> click(checkbox("Standalone (include CSS)"))
    |> click(checkbox("Interactive charts"))
    |> click_button("Generate HTML")
    |> wait_for(css(".download-link"), timeout: 5000)
    |> assert_has(link("Download HTML"))
  end

  # ==========================================================================
  # Sharing and Permissions Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :epistemic_reports]
  @tag :authenticated, fixture_user: :analyst
  test "shares report with permissions", %{session: session} do
    report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)
    viewer = FixtureLoader.get_fixture(:users, :viewer)

    session
    |> visit("/investigations/reports/#{report.id}")
    |> click_button("Share Report")
    |> assert_has(css(".share-modal"))
    |> fill_in(css(".share-email-input"), with: viewer.email)
    |> select_dropdown("#permission-level", "View Only")
    |> click(checkbox("Send notification email"))
    |> click_button("Share")
    |> wait_for_text("Report shared successfully", timeout: 3000)
    |> assert_has(css(".shared-with", text: viewer.email))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :epistemic_reports]
  @tag :authenticated, fixture_user: :admin
  test "manages report access permissions", %{session: session} do
    report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)

    session
    |> visit("/investigations/reports/#{report.id}/permissions")
    |> assert_has(css(".permissions-list"))
    |> assert_has(css(".permission-entry", count: :any))
    |> click(css(".edit-permission:first-child"))
    |> select_dropdown("#permission-level", "Edit")
    |> click_button("Update Permission")
    |> wait_for_text("Permission updated", timeout: 3000)
    |> assert_has(css(".permission-level", text: "Edit"))
  end

  # ==========================================================================
  # Versioning Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :epistemic_reports]
  @tag :authenticated, fixture_user: :analyst
  test "creates report version", %{session: session} do
    report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)

    session
    |> visit("/investigations/reports/#{report.id}")
    |> click_button("Create New Version")
    |> assert_has(css(".version-modal"))
    |> fill_in(css(".version-notes"), with: "Updated with latest findings")
    |> click_button("Create Version")
    |> wait_for_text("Version created", timeout: 5000)
    |> assert_has(css(".version-badge", text: "v2"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :epistemic_reports]
  @tag :authenticated, fixture_user: :analyst
  test "compares report versions", %{session: session} do
    report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)

    session
    |> visit("/investigations/reports/#{report.id}/versions")
    |> assert_has(css(".version-history"))
    |> click(checkbox(".version-select:nth-child(1)"))
    |> click(checkbox(".version-select:nth-child(2)"))
    |> click_button("Compare Versions")
    |> assert_has(css(".version-diff"))
    |> assert_has(css(".diff-summary"))
    |> assert_has(css(".diff-changes", count: :any))
  end

  # ==========================================================================
  # Template-Based Generation Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "generates report from template", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".report-templates"))
    |> click(link("Executive Brief Template"))
    |> assert_has(css(".template-preview"))
    |> click_button("Use Template")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 30_000)
    |> assert_has(css(".executive-brief"))
    |> assert_has(css(".template-indicator", text: "Executive Brief"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "generates executive summary", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".report-types"))
    |> click(link("Executive Summary Only"))
    |> click_button("Generate")
    |> wait_for(css(".executive-summary"), timeout: 15_000)
    |> assert_has(css(".summary-highlights"))
    |> assert_has(css(".risk-level"))
    |> assert_has(css(".quick-recommendations"))
    |> assert_element_not_present(css(".detailed-findings"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "generates technical detail report", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".report-types"))
    |> click(link("Technical Detail"))
    |> click_button("Generate")
    |> wait_for(css(".technical-report"), timeout: 30_000)
    |> assert_has(css(".methodology-section"))
    |> assert_has(css(".data-sources"))
    |> assert_has(css(".technical-findings"))
    |> assert_has(css(".raw-data-appendix"))
  end

  # ==========================================================================
  # Preview and Scheduling Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "previews report before generation", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click_button("Preview Report")
    |> wait_for(css(".report-preview"), timeout: 10_000)
    |> assert_has(css(".preview-section", count: :any))
    |> assert_has(css(".preview-warning", text: "This is a preview"))
    |> click_button("Generate Final Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 30_000)
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs]
  @tag :authenticated, fixture_user: :admin
  test "schedules automated report generation", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}/settings")
    |> click(css(".report-automation"))
    |> click(checkbox("Auto-generate reports"))
    |> select_dropdown("#report-frequency", "After each run")
    |> select_dropdown("#report-template", "Executive Brief")
    |> click_button("Save Automation")
    |> wait_for_text("Report automation configured", timeout: 3000)
    |> assert_has(css(".automation-status.active"))
  end

  # ==========================================================================
  # Annotation and Collaboration Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :epistemic_reports]
  @tag :authenticated, fixture_user: :analyst
  test "adds annotations and comments to report", %{session: session} do
    report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)

    session
    |> visit("/investigations/reports/#{report.id}")
    |> click(css(".finding:first-child"))
    |> click(css(".add-comment"))
    |> fill_in(css(".comment-textarea"), with: "This finding requires follow-up")
    |> click_button("Add Comment")
    |> wait_for(css(".comment-added"), timeout: 3000)
    |> assert_has(css(".comment-bubble"))
    |> assert_has(css(".comment-author", text: "analyst@prismatic.test"))
  end

  # ==========================================================================
  # Bulk Operations Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :admin
  test "generates reports in bulk for multiple runs", %{session: session} do
    session
    |> visit("/investigations/runs")
    |> click(checkbox(".select-run:nth-child(1)"))
    |> click(checkbox(".select-run:nth-child(2)"))
    |> click(checkbox(".select-run:nth-child(3)"))
    |> click_button("Bulk Generate Reports")
    |> assert_has(css(".bulk-generation-modal"))
    |> select_dropdown("#bulk-template", "Standard Report")
    |> click_button("Generate All")
    |> wait_for_text("Generating 3 reports", timeout: 5000)
    |> assert_has(css(".bulk-progress"))
    |> wait_for(css(".bulk-status", text: "Completed"), timeout: 60_000)
  end
end
