defmodule PrismaticPlatform.E2E.Integration.InvestigationOSINTWorkflowTest do
  @moduledoc """
  Cross-Domain Integration E2E Tests: Investigation + OSINT Coordination

  Tests the complete integration between Investigation domain and OSINT
  collection pipelines, validating end-to-end data flow across domains.

  ## Test Coverage (5 tests)

  1. Complete investigation with OSINT collection and correlation
  2. Multi-engine OSINT coordination within investigation
  3. OSINT failure handling in investigation context
  4. Investigation metadata enrichment from OSINT results
  5. Cross-domain event propagation verification

  ## Integration Points Tested

  - Investigation.Case -> OSINT.Pipeline integration
  - OSINT.Engine -> Investigation.IRResults data flow
  - Event propagation via Phoenix.PubSub
  - Shared database transactions across contexts
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.{LLMMocks, MCPMocks, OSINTMocks}
  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :integration
  @moduletag :cross_domain
  @moduletag timeout: 180_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure comprehensive OSINT mock responses
    OSINTMocks.configure_shodan(
      scenario: :success,
      latency_ms: 150,
      response_data: %{
        matches: [
          %{
            ip_str: "192.168.1.1",
            port: 443,
            org: "Test Organization",
            hostnames: ["test.example.com"],
            data: "HTTP/1.1 200 OK"
          }
        ],
        total: 1
      }
    )

    OSINTMocks.configure_censys(
      scenario: :success,
      latency_ms: 200,
      response_data: %{
        status: "ok",
        results: [
          %{
            ip: "192.168.1.1",
            services: [%{port: 443, service_name: "HTTPS"}],
            location: %{country: "CZ", city: "Prague"}
          }
        ]
      }
    )

    OSINTMocks.configure_virustotal(
      scenario: :success,
      latency_ms: 250,
      response_data: %{
        data: %{
          attributes: %{
            last_analysis_stats: %{malicious: 0, suspicious: 0, harmless: 70},
            reputation: 0,
            last_analysis_date: DateTime.to_unix(DateTime.utc_now())
          }
        }
      }
    )

    OSINTMocks.configure_ares(
      scenario: :success,
      latency_ms: 100,
      response_data: %{
        ico: "12345678",
        obchodniJmeno: "Integration Test Company s.r.o.",
        sidlo: %{kodStatu: "CZ", nazevObce: "Prague", psc: "110 00"},
        pravniForma: "Spolecnost s rucenim omezenym"
      }
    )

    LLMMocks.configure_all_llm(
      scenario: :success,
      latency_ms: 400,
      response_content: """
      CROSS-DOMAIN ANALYSIS REPORT

      OSINT CORRELATION SUMMARY:
      - Primary target verified across 3 independent sources
      - No malicious indicators detected
      - Network infrastructure appears legitimate

      RISK ASSESSMENT: LOW
      Confidence: 95%

      RECOMMENDATIONS:
      - Standard monitoring protocol
      - No immediate action required
      """
    )

    MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

    on_exit(fn ->
      MockServices.stop(mock_server)
      MockServices.clear_requests(:all)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # Cross-Domain Integration Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :smoke
  test "complete investigation with OSINT collection and correlation", %{session: session} do
    # Phase 1: Create investigation case
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "integration-test@example.com",
      identifier_type: "email",
      priority: "high",
      description: "Cross-domain integration test"
    })
    |> click_button("Create Investigation")
    |> assert_flash(:success, "Investigation case created")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # Phase 2: Start epistemic run (triggers OSINT collection)
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"), timeout: 5000)

    # Phase 3: Monitor OSINT collection phases
    session
    |> wait_for(css(".osint-phase.collection"), timeout: 10_000)
    |> wait_for(css(".osint-engine.shodan.active"), timeout: 5000)
    |> wait_for(css(".osint-engine.censys.active"), timeout: 5000)
    |> wait_for(css(".osint-engine.virustotal.active"), timeout: 5000)

    # Phase 4: Wait for OSINT correlation
    session
    |> wait_for(css(".osint-phase.correlation"), timeout: 30_000)
    |> wait_for(css(".correlation-progress"), timeout: 5000)

    # Phase 5: Verify run completion with OSINT data
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 60_000)
    |> click(css(".view-results"))
    |> assert_has(css(".osint-results"))
    |> assert_has(css(".shodan-result"))
    |> assert_has(css(".censys-result"))
    |> assert_has(css(".virustotal-result"))

    # Phase 6: Verify cross-domain data correlation
    session
    |> assert_has(css(".correlation-matrix"))
    |> assert_has(css(".cross-source-validation"))
    |> assert_has(css(".confidence-score", text: "95%"))

    # Phase 7: Generate report with OSINT intelligence
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)
    |> assert_has(css(".osint-summary"))
    |> assert_has(css(".risk-assessment", text: "LOW"))

    # Verify OSINT requests were made
    assert length(OSINTMocks.shodan_requests()) >= 1
    assert length(OSINTMocks.censys_requests()) >= 1
    assert length(OSINTMocks.virustotal_requests()) >= 1
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "multi-engine OSINT coordination within investigation", %{session: session} do
    # Create domain-based investigation (triggers multiple OSINT engines)
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "test-domain.example.com",
      identifier_type: "domain",
      priority: "normal"
    })
    |> select_dropdown("#osint-profile", "Comprehensive")
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")

    # Monitor parallel OSINT engine execution
    session
    |> wait_for(css(".osint-engines-panel"), timeout: 10_000)
    |> assert_has(css(".engine-status.active", count: :any))

    # Verify engines are running in parallel
    engine_statuses = session
      |> find(css(".engine-status"))
      |> Enum.map(&Wallaby.Element.text/1)

    active_count = Enum.count(engine_statuses, &(&1 == "Running"))
    assert active_count >= 2, "Expected at least 2 engines running in parallel"

    # Wait for all engines to complete
    session
    |> wait_for(css(".osint-collection-complete"), timeout: 60_000)
    |> assert_has(css(".engine-result.shodan"))
    |> assert_has(css(".engine-result.censys"))
    |> assert_has(css(".engine-result.virustotal"))

    # Verify data deduplication across engines
    session
    |> click(link("View Correlation"))
    |> assert_has(css(".dedup-stats"))
    |> assert_has(css(".unique-findings"))

    # Verify engine execution metrics
    session
    |> click(link("Engine Metrics"))
    |> assert_has(css(".engine-latency.shodan"))
    |> assert_has(css(".engine-latency.censys"))
    |> assert_has(css(".total-data-collected"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "OSINT failure handling in investigation context", %{session: session} do
    # Configure partial OSINT failure
    OSINTMocks.configure_shodan(scenario: :server_error)
    OSINTMocks.configure_censys(scenario: :success, latency_ms: 100)
    OSINTMocks.configure_virustotal(scenario: :rate_limited)

    # Create and start investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "failure-test@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Verify error handling for failed engines
    session
    |> wait_for(css(".engine-error.shodan"), timeout: 15_000)
    |> assert_has(css(".error-badge", text: "Shodan Error"))
    |> wait_for(css(".engine-error.virustotal"), timeout: 15_000)
    |> assert_has(css(".error-badge", text: "Rate Limited"))

    # Verify successful engine continues
    session
    |> wait_for(css(".engine-success.censys"), timeout: 30_000)
    |> assert_has(css(".censys-data"))

    # Verify investigation completes with partial results
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 60_000)
    |> assert_has(css(".partial-results-warning"))
    |> assert_has(css(".data-gaps-notice"))

    # Verify report generation handles missing data
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)
    |> assert_has(css(".data-completeness-indicator"))
    |> assert_has(css(".missing-sources-notice"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "investigation metadata enrichment from OSINT results", %{session: session} do
    # Create business investigation (triggers ARES + other Czech sources)
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "12345678",
      identifier_type: "ico",
      description: "Business metadata enrichment test"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Verify initial metadata (minimal)
    session
    |> assert_has(css(".investigation-metadata"))
    |> assert_has(css(".metadata-ico", text: "12345678"))
    |> assert_element_not_present(css(".metadata-company-name"))

    # Start epistemic run
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Wait for ARES data to enrich metadata
    session
    |> wait_for(css(".ares-enrichment-complete"), timeout: 30_000)

    # Verify metadata was enriched from OSINT
    session
    |> visit(investigation_path)
    |> wait_for(css(".metadata-enriched"), timeout: 5000)
    |> assert_has(css(".metadata-company-name", text: "Integration Test Company"))
    |> assert_has(css(".metadata-legal-form", text: "s.r.o."))
    |> assert_has(css(".metadata-location", text: "Prague"))

    # Verify enrichment audit trail
    session
    |> click(link("Enrichment History"))
    |> assert_has(css(".enrichment-event.ares"))
    |> assert_has(css(".enrichment-source", text: "ARES"))
    |> assert_has(css(".enrichment-timestamp"))
    |> assert_has(css(".enrichment-fields-added", text: "4"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "cross-domain event propagation verification", %{session: session} do
    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "event-propagation@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # Open event stream monitor in separate tab concept (via dashboard)
    session
    |> visit("/admin/events")
    |> fill_in(css("#event-filter"), with: "investigation:#{investigation_id}")
    |> click_button("Subscribe")
    |> assert_has(css(".event-stream-connected"))

    # Return to investigation and start run
    session
    |> visit(investigation_path)
    |> click_button("Start Epistemic Run")

    # Verify events propagated to event stream
    session
    |> visit("/admin/events?filter=investigation:#{investigation_id}")
    |> wait_for(css(".event-item.investigation_created"), timeout: 5000)
    |> wait_for(css(".event-item.run_started"), timeout: 5000)
    |> wait_for(css(".event-item.osint_collection_started"), timeout: 10_000)

    # Wait for OSINT events
    session
    |> wait_for(css(".event-item.osint_engine_started"), timeout: 15_000)
    |> wait_for(css(".event-item.osint_data_received"), timeout: 30_000)

    # Verify event chain integrity
    events = session
      |> find(css(".event-item"))
      |> Enum.map(fn el ->
        %{
          type: Wallaby.Element.attr(el, "data-event-type"),
          timestamp: Wallaby.Element.attr(el, "data-timestamp")
        }
      end)

    # Verify events are in chronological order
    timestamps = Enum.map(events, & &1.timestamp)
    assert timestamps == Enum.sort(timestamps), "Events should be in chronological order"

    # Verify expected event types present
    event_types = Enum.map(events, & &1.type)
    assert "investigation_created" in event_types
    assert "run_started" in event_types
    assert "osint_collection_started" in event_types
  end
end
