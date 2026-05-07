defmodule PrismaticWeb.E2E.OSINT.PipelineTest do
  @moduledoc """
  E2E tests for complete OSINT pipeline execution.

  Tests end-to-end OSINT investigation workflows:
  - Full OSINT pipeline execution
  - Multi-engine correlation
  - Result deduplication
  - Confidence scoring
  - Alert generation
  - Pipeline performance SLAs
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.{LLMMocks, OSINTMocks}

  @moduletag :e2e
  @moduletag :osint
  @moduletag :pipeline
  @moduletag timeout: 120_000

  setup do
    {:ok, mock_server} = PrismaticPlatform.MockServices.start_link(log_requests: true)

    # Configure all OSINT and LLM services
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)
    LLMMocks.configure_all_llm(
      scenario: :success,
      latency_ms: 500,
      response_content: "Comprehensive OSINT analysis complete. Target assessment: Medium risk."
    )

    on_exit(fn -> PrismaticPlatform.MockServices.stop(mock_server) end)

    {:ok, mock_server: mock_server}
  end

  @tag :smoke
  @tag :authenticated
  feature "executes complete OSINT investigation pipeline", %{session: session} do
    # Start comprehensive investigation
    session
    |> visit("/investigations/new")
    |> assert_has(css("h1", text: "New Investigation"))
    |> fill_in(text_field("Target"), with: "test@example.com")
    |> select_dropdown("#investigation-type", "Email Intelligence")
    |> select_dropdown("#operation-profile", "Comprehensive")
    |> click(button("Start Investigation"))

    # Monitor pipeline phases
    session
    |> wait_for_text("Investigation started", timeout: 3000)
    |> assert_has(css(".pipeline-phase.collection.active"))

    # Wait for collection to complete
    session
    |> wait_for_text("Data collection complete", timeout: 30_000)
    |> assert_has(css(".pipeline-phase.collection.complete"))
    |> assert_has(css(".pipeline-phase.correlation.active"))

    # Wait for correlation to complete
    session
    |> wait_for_text("Correlation complete", timeout: 15_000)
    |> assert_has(css(".pipeline-phase.correlation.complete"))
    |> assert_has(css(".pipeline-phase.analysis.active"))

    # Wait for analysis to complete
    session
    |> wait_for_text("Analysis complete", timeout: 20_000)
    |> assert_has(css(".pipeline-phase.analysis.complete"))
    |> assert_has(css(".investigation-status.complete"))
  end

  @tag :authenticated
  test "correlates findings from multiple engines", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: "example.com")
    |> select_dropdown("#investigation-type", "Domain Intelligence")
    |> click(button("Start Investigation"))
    |> wait_for_text("Investigation started", timeout: 3000)

    # Wait for correlation phase
    session
    |> wait_for_text("Correlation complete", timeout: 45_000)
    |> click(link("View Correlation Results"))

    # Verify correlation data
    session
    |> assert_has(css(".correlation-matrix"))
    |> assert_has(css(".correlated-finding", count: :any))
    |> assert_has(css(".confidence-score"))

    # Verify cross-source validation
    session
    |> assert_has(css(".validated-by-sources"))
    |> assert_has(css(".contradiction-detected", count: 0))
  end

  @tag :authenticated
  test "deduplicates findings across sources", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: "8.8.8.8")
    |> select_dropdown("#investigation-type", "IP Intelligence")
    |> click(button("Start Investigation"))
    |> wait_for_text("Investigation complete", timeout: 60_000)
    |> click(link("View Results"))

    # Verify deduplication stats
    session
    |> assert_has(css(".deduplication-stats"))
    |> assert_has(css(".total-raw-findings"))
    |> assert_has(css(".unique-findings"))
    |> assert_has(css(".duplicates-removed"))

    # View deduplicated results
    session
    |> click(link("Show Deduplication Details"))
    |> assert_has(css(".duplicate-group", count: :any))
    |> assert_has(css(".merged-from-sources"))
  end

  @tag :authenticated
  test "calculates confidence scores for findings", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: "example.com")
    |> click(button("Start Investigation"))
    |> wait_for_text("Investigation complete", timeout: 60_000)
    |> click(link("View Results"))

    # Verify confidence scoring
    session
    |> assert_has(css(".finding", count: :any))
    |> assert_has(css(".confidence-score", text: ~r/\d+%/))

    # Verify confidence indicators
    session
    |> assert_has(css(".confidence-high", count: :any))
    |> assert_has(css(".confidence-medium", count: :any))

    # Filter by confidence
    session
    |> select_dropdown("#confidence-filter", "High Confidence Only")
    |> assert_has(css(".finding.confidence-high", count: :any))
  end

  @tag :authenticated
  test "generates alerts for high-risk findings", %{session: session} do
    # Configure mock with high-risk indicators
    OSINTMocks.configure_virustotal(
      scenario: :malware_detected,
      response_data: %{
        data: %{
          attributes: %{
            last_analysis_stats: %{malicious: 50, suspicious: 10},
            threat_label: "trojan"
          }
        }
      }
    )

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: "malicious-domain.com")
    |> click(button("Start Investigation"))
    |> wait_for_text("High-risk findings detected", timeout: 60_000)

    # Verify alert generation
    session
    |> assert_has(css(".alert-danger", text: "High Risk"))
    |> assert_has(css(".risk-indicator.critical"))
    |> click(link("View Alerts"))

    # Verify alert details
    session
    |> assert_has(css(".alert-type.malware"))
    |> assert_has(css(".alert-severity.critical"))
    |> assert_has(css(".alert-timestamp"))
    |> assert_has(css(".alert-source", text: "VirusTotal"))
  end

  @tag :authenticated
  test "monitors pipeline performance SLA", %{session: session} do
    start_time = System.monotonic_time(:millisecond)

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: "example.com")
    |> select_dropdown("#operation-profile", "Balanced")
    |> click(button("Start Investigation"))
    |> wait_for_text("Investigation complete", timeout: 60_000)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Verify SLA compliance (Balanced profile: <45s)
    assert duration < 45_000, "Pipeline exceeded SLA: #{duration}ms (max: 45000ms)"

    # Verify performance metrics displayed
    session
    |> assert_has(css(".pipeline-duration"))
    |> assert_has(css(".sla-compliance.pass"))
  end

  @tag :authenticated
  test "executes stealth operation profile", %{session: session} do
    # Configure with realistic latencies for stealth mode
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 3000)

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: "sensitive-target.com")
    |> select_dropdown("#operation-profile", "Stealth")
    |> click(button("Start Investigation"))
    |> wait_for_text("Investigation started", timeout: 3000)

    # Verify stealth characteristics
    session
    |> assert_has(css(".operation-profile.stealth"))
    |> assert_has(css(".concurrency-limit", text: "2"))
    |> assert_has(css(".source-limit", text: "10"))

    # Stealth mode takes longer but completes
    session
    |> wait_for_text("Investigation complete", timeout: 120_000)
  end

  @tag :authenticated
  test "executes aggressive operation profile", %{session: session} do
    # Configure with fast latencies for aggressive mode
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 100)

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: "example.com")
    |> select_dropdown("#operation-profile", "Aggressive")
    |> click(button("Start Investigation"))
    |> wait_for_text("Investigation started", timeout: 3000)

    # Verify aggressive characteristics
    session
    |> assert_has(css(".operation-profile.aggressive"))
    |> assert_has(css(".concurrency-limit", text: "50"))
    |> assert_has(css(".source-limit", text: "1000"))

    # Aggressive mode completes quickly
    session
    |> wait_for_text("Investigation complete", timeout: 30_000)
  end

  @tag :authenticated
  test "generates comprehensive investigation report", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: "example.com")
    |> click(button("Start Investigation"))
    |> wait_for_text("Investigation complete", timeout: 60_000)
    |> click(button("Generate Report"))
    |> wait_for_text("Report generated", timeout: 10_000)

    # Verify report sections
    session
    |> assert_has(css(".report-section.executive-summary"))
    |> assert_has(css(".report-section.findings"))
    |> assert_has(css(".report-section.risk-assessment"))
    |> assert_has(css(".report-section.recommendations"))

    # Verify report metadata
    session
    |> assert_has(css(".report-timestamp"))
    |> assert_has(css(".report-sources-count"))
    |> assert_has(css(".report-confidence-score"))
  end

  @tag :authenticated
  test "exports pipeline results to multiple formats", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: "example.com")
    |> click(button("Start Investigation"))
    |> wait_for_text("Investigation complete", timeout: 60_000)
    |> click(button("Export Results"))

    # Test JSON export
    session
    |> select_dropdown("#export-format", "JSON")
    |> click(button("Download"))
    |> wait_for_text("JSON export ready", timeout: 5000)

    # Test PDF export
    session
    |> click(button("Export Results"))
    |> select_dropdown("#export-format", "PDF")
    |> click(button("Download"))
    |> wait_for_text("PDF export ready", timeout: 10_000)

    # Test CSV export
    session
    |> click(button("Export Results"))
    |> select_dropdown("#export-format", "CSV")
    |> click(button("Download"))
    |> wait_for_text("CSV export ready", timeout: 5000)
  end
end
