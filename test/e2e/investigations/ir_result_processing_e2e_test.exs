defmodule PrismaticPlatform.E2E.Investigations.IRResultProcessingTest do
  @moduledoc """
  E2E tests for IR (Investigation Result) Processing workflows.

  Tests cover result viewing, aggregation, correlation, export, and comparison.

  ## Test Coverage (15 tests)

  1. View individual agent results
  2. Result detail modal
  3. Result aggregation by source
  4. Result correlation and linking
  5. Data quality validation
  6. Export results as JSON
  7. Export results as CSV
  8. Export results as PDF
  9. Result comparison and diff
  10. Historical result tracking
  11. Result filtering and search
  12. Result confidence scoring
  13. Source credibility indicators
  14. Result timeline view
  15. Batch result operations
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.OSINTMocks
  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :investigations
  @moduletag :ir_results
  @moduletag timeout: 60_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 50)

    on_exit(fn -> MockServices.stop(mock_server) end)

    {:ok, mock_server: mock_server}
  end

  # ==========================================================================
  # Individual Result Viewing Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  @tag :smoke
  test "views individual agent results", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> assert_has(css("h1", text: "Epistemic Run Results"))
    |> assert_has(css(".ir-result-card", count: :any))
    |> click(css(".ir-result-card:first-child"))
    |> assert_has(css(".result-detail-modal"))
    |> assert_has(css(".result-type"))
    |> assert_has(css(".result-timestamp"))
    |> assert_has(css(".result-data"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "displays result detail modal with full data", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)
    result = FixtureLoader.get_fixture(:ir_results, :email_shodan_result)

    session
    |> visit("/investigations/runs/#{run.id}/results/#{result.id}")
    |> assert_has(css(".result-modal"))
    |> assert_has(css(".agent-name", text: "Shodan"))
    |> assert_has(css(".confidence-score"))
    |> assert_has(css(".raw-data-toggle"))
    |> click(css(".raw-data-toggle"))
    |> assert_has(css(".json-viewer"))
    |> assert_has(css(".copy-data-button"))
  end

  # ==========================================================================
  # Result Aggregation Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "aggregates results by source", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".aggregate-by-source"))
    |> assert_has(css(".source-group.shodan"))
    |> assert_has(css(".source-group.censys"))
    |> assert_has(css(".source-group.virustotal"))
    |> assert_has(css(".result-count"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "correlates and links related results", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".show-correlations"))
    |> assert_has(css(".correlation-graph"))
    |> assert_has(css(".correlation-link", count: :any))
    |> click(css(".correlation-link:first-child"))
    |> assert_has(css(".correlation-detail"))
    |> assert_has(css(".correlation-strength"))
  end

  # ==========================================================================
  # Data Quality Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "validates data quality of results", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".quality-validation"))
    |> assert_has(css(".quality-score"))
    |> assert_has(css(".quality-indicator.high"))
    |> assert_has(css(".validation-checks"))
    |> assert_has(css(".check-completeness.passed"))
    |> assert_has(css(".check-consistency.passed"))
  end

  # ==========================================================================
  # Export Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "exports results as JSON", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".export-dropdown"))
    |> click(link("Export as JSON"))
    |> assert_has(css(".download-modal"))
    |> click_button("Download")

    # Verify download initiated (check for download attribute or new tab)
    session
    |> assert_has(css(".download-success", text: "Export started"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "exports results as CSV", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".export-dropdown"))
    |> click(link("Export as CSV"))
    |> assert_has(css(".csv-export-options"))
    |> click(checkbox("Include metadata"))
    |> click(checkbox("Include timestamps"))
    |> click_button("Download CSV")
    |> assert_has(css(".download-success"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "exports results as PDF report", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".export-dropdown"))
    |> click(link("Export as PDF"))
    |> assert_has(css(".pdf-export-options"))
    |> select_dropdown("#pdf-template", "Detailed Report")
    |> click(checkbox("Include charts"))
    |> click_button("Generate PDF")
    |> wait_for_text("PDF generation started", timeout: 5000)
    |> assert_has(css(".generation-progress"))
  end

  # ==========================================================================
  # Comparison Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "compares results and shows diff", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(checkbox(".select-result:nth-child(1)"))
    |> click(checkbox(".select-result:nth-child(2)"))
    |> click_button("Compare Selected")
    |> assert_has(css(".comparison-view"))
    |> assert_has(css(".diff-viewer"))
    |> assert_has(css(".diff-added"))
    |> assert_has(css(".diff-removed"))
    |> assert_has(css(".diff-changed"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "tracks historical results for comparison", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_completed)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click(css(".historical-results-tab"))
    |> assert_has(css(".result-timeline"))
    |> assert_has(css(".timeline-event", count: :any))
    |> click(css(".compare-with-latest"))
    |> assert_has(css(".historical-comparison"))
    |> assert_has(css(".changes-summary"))
  end

  # ==========================================================================
  # Filtering and Search Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "filters results by source", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".filter-dropdown"))
    |> click(checkbox("Shodan"))
    |> click(checkbox("Censys"))
    |> click_button("Apply Filters")
    |> assert_has(css(".filtered-results"))
    |> assert_has(css(".result-source.shodan"))
    |> assert_has(css(".result-source.censys"))
    |> assert_element_not_present(css(".result-source.virustotal"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "searches within result data", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> fill_in(css(".result-search-input"), with: "8.8.8.8")
    |> click_button("Search")
    |> assert_has(css(".search-highlight", text: "8.8.8.8"))
    |> assert_has(css(".search-match-count"))
  end

  # ==========================================================================
  # Confidence and Credibility Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "displays result confidence scoring", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)
    result = FixtureLoader.get_fixture(:ir_results, :email_shodan_result)

    session
    |> visit("/investigations/runs/#{run.id}/results/#{result.id}")
    |> assert_has(css(".confidence-score"))
    |> assert_has(css(".confidence-bar"))
    |> assert_has(css(".confidence-breakdown"))
    |> assert_has(css(".confidence-factor", count: :any))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "shows source credibility indicators", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> assert_has(css(".source-credibility"))
    |> click(css(".source-info.shodan"))
    |> assert_has(css(".credibility-score"))
    |> assert_has(css(".credibility-factors"))
    |> assert_has(css(".historical-reliability"))
  end

  # ==========================================================================
  # Timeline and History Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "displays result timeline view", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".timeline-view-toggle"))
    |> assert_has(css(".result-timeline"))
    |> assert_has(css(".timeline-axis"))
    |> assert_has(css(".timeline-marker", count: :any))
    |> click(css(".timeline-marker:first-child"))
    |> assert_has(css(".timeline-result-detail"))
  end

  # ==========================================================================
  # Batch Operations Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations, :epistemic_runs, :ir_results]
  @tag :authenticated, fixture_user: :analyst
  test "performs batch operations on results", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> click(css(".select-all-results"))
    |> assert_has(css(".batch-actions"))
    |> click_button("Batch Export")
    |> select_dropdown("#batch-export-format", "JSON")
    |> click_button("Export Selected")
    |> wait_for_text("Exporting 3 results", timeout: 3000)
    |> assert_has(css(".batch-export-progress"))
  end
end
