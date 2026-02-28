defmodule PrismaticWeb.E2E.OSINT.CzechLegalTest do
  @moduledoc """
  E2E tests for Czech Legal OSINT operations.

  Tests Czech-specific OSINT sources:
  - ARES business registry queries
  - Justice department court case lookups
  - ISIR insolvency register searches
  - Commercial register queries
  - Property cadastre lookups
  - Multi-source aggregation for Czech entities
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.OSINTMocks

  @moduletag :e2e
  @moduletag :osint
  @moduletag :czech_legal
  @moduletag timeout: 90_000

  setup do
    # Start mock services for Czech legal APIs
    {:ok, mock_server} = PrismaticPlatform.MockServices.start_link(log_requests: true)

    # Configure ARES mock
    OSINTMocks.configure_ares(
      scenario: :success,
      latency_ms: 150,
      response_data: %{
        ico: "27074358",
        obchodniJmeno: "Test Company s.r.o.",
        sidlo: %{kodStatu: "CZ", nazevObce: "Praha", psc: "110 00"},
        pravniForma: "Společnost s ručením omezeným",
        datumVzniku: "2015-06-15",
        datumZaniku: nil
      }
    )

    on_exit(fn -> PrismaticPlatform.MockServices.stop(mock_server) end)

    {:ok, mock_server: mock_server}
  end

  @tag :smoke
  @tag :authenticated
  feature "queries ARES business registry", %{session: session} do
    session
    |> visit("/osint/czech-legal")
    |> assert_has(css("h1", text: "Czech Legal OSINT"))
    |> click(link("ARES Registry"))

    # Enter IČO (Czech business ID)
    session
    |> fill_in(text_field("IČO"), with: "27074358")
    |> click(button("Search ARES"))
    |> wait_for_text("Test Company s.r.o.", timeout: 5000)

    # Verify business details
    session
    |> assert_has(css(".company-name", text: "Test Company s.r.o."))
    |> assert_has(css(".legal-form", text: "Společnost s ručením omezeným"))
    |> assert_has(css(".established-date", text: "2015-06-15"))
    |> assert_has(css(".address", text: "Praha"))
    |> assert_has(css(".postal-code", text: "110 00"))
  end

  @tag :authenticated
  test "queries ARES with invalid IČO", %{session: session} do
    # Configure ARES mock for not found scenario
    OSINTMocks.configure_ares(scenario: :not_found)

    session
    |> visit("/osint/czech-legal/ares")
    |> fill_in(text_field("IČO"), with: "00000000")
    |> click(button("Search ARES"))
    |> wait_for_text("Not found", timeout: 5000)
    |> assert_has(css(".alert-warning", text: "Business not found in ARES registry"))
  end

  @tag :authenticated
  test "searches justice department court cases", %{session: session} do
    # Configure justice.cz mock
    OSINTMocks.configure_justice(
      scenario: :success,
      latency_ms: 200,
      response_data: %{
        cases: [
          %{
            case_number: "12 C 145/2024",
            court: "Městský soud v Praze",
            case_type: "Občanskoprávní",
            parties: ["Test Company s.r.o.", "Dlužník XYZ"],
            status: "Probíhající"
          }
        ]
      }
    )

    session
    |> visit("/osint/czech-legal/justice")
    |> fill_in(text_field("Entity Name"), with: "Test Company s.r.o.")
    |> click(button("Search Court Cases"))
    |> wait_for_text("12 C 145/2024", timeout: 5000)

    # Verify court case details
    session
    |> assert_has(css(".case-number", text: "12 C 145/2024"))
    |> assert_has(css(".court-name", text: "Městský soud v Praze"))
    |> assert_has(css(".case-type", text: "Občanskoprávní"))
    |> assert_has(css(".case-status", text: "Probíhající"))
  end

  @tag :authenticated
  test "searches ISIR insolvency register", %{session: session} do
    # Configure ISIR mock
    OSINTMocks.configure_isir(
      scenario: :success,
      latency_ms: 180,
      response_data: %{
        proceedings: [
          %{
            file_number: "KSPH 55 INS 12345/2024",
            debtor: "Test Company s.r.o.",
            type: "Reorganizace",
            status: "Probíhá",
            start_date: "2024-03-15"
          }
        ]
      }
    )

    session
    |> visit("/osint/czech-legal/isir")
    |> fill_in(text_field("Debtor Name"), with: "Test Company s.r.o.")
    |> click(button("Search ISIR"))
    |> wait_for_text("KSPH 55 INS 12345/2024", timeout: 5000)

    # Verify insolvency details
    session
    |> assert_has(css(".file-number", text: "KSPH 55 INS 12345/2024"))
    |> assert_has(css(".proceeding-type", text: "Reorganizace"))
    |> assert_has(css(".proceeding-status", text: "Probíhá"))
    |> assert_has(css(".start-date", text: "2024-03-15"))
  end

  @tag :authenticated
  test "queries commercial register", %{session: session} do
    # Configure commercial register mock
    OSINTMocks.configure_commercial_register(
      scenario: :success,
      latency_ms: 160,
      response_data: %{
        company: %{
          business_name: "Test Company s.r.o.",
          registration_number: "C 123456",
          registered_office: "Praha 1",
          share_capital: "200000 CZK",
          statutory_body: [
            %{name: "Jan Novák", function: "jednatel", since: "2015-06-15"}
          ]
        }
      }
    )

    session
    |> visit("/osint/czech-legal/commercial-register")
    |> fill_in(text_field("IČO or Name"), with: "27074358")
    |> click(button("Search Commercial Register"))
    |> wait_for_text("C 123456", timeout: 5000)

    # Verify commercial register details
    session
    |> assert_has(css(".registration-number", text: "C 123456"))
    |> assert_has(css(".share-capital", text: "200000 CZK"))
    |> assert_has(css(".statutory-person", text: "Jan Novák"))
    |> assert_has(css(".function", text: "jednatel"))
  end

  @tag :authenticated
  test "searches property cadastre", %{session: session} do
    # Configure cadastre mock
    OSINTMocks.configure_cadastre(
      scenario: :success,
      latency_ms: 220,
      response_data: %{
        properties: [
          %{
            parcel_number: "123/45",
            cadastral_area: "Praha 1",
            owner: "Test Company s.r.o.",
            area_sqm: "1500",
            usage: "Komerční"
          }
        ]
      }
    )

    session
    |> visit("/osint/czech-legal/cadastre")
    |> fill_in(text_field("Owner Name"), with: "Test Company s.r.o.")
    |> click(button("Search Cadastre"))
    |> wait_for_text("123/45", timeout: 5000)

    # Verify property details
    session
    |> assert_has(css(".parcel-number", text: "123/45"))
    |> assert_has(css(".cadastral-area", text: "Praha 1"))
    |> assert_has(css(".property-area", text: "1500"))
    |> assert_has(css(".property-usage", text: "Komerční"))
  end

  @tag :authenticated
  test "performs multi-source Czech entity aggregation", %{session: session} do
    # Configure all Czech sources
    OSINTMocks.configure_all_czech_legal(scenario: :success, latency_ms: 150)

    session
    |> visit("/osint/czech-legal/comprehensive")
    |> fill_in(text_field("IČO"), with: "27074358")
    |> click(button("Run Comprehensive Search"))
    |> wait_for_text("Aggregating data from 5 sources...", timeout: 3000)

    # Wait for all sources to complete
    session
    |> wait_for_text("Comprehensive search complete", timeout: 15_000)

    # Verify all source results displayed
    session
    |> assert_has(css(".source-result.ares.complete"))
    |> assert_has(css(".source-result.justice.complete"))
    |> assert_has(css(".source-result.isir.complete"))
    |> assert_has(css(".source-result.commercial-register.complete"))
    |> assert_has(css(".source-result.cadastre.complete"))

    # Verify aggregated summary
    session
    |> assert_has(css(".entity-summary"))
    |> assert_has(css(".business-name", text: "Test Company s.r.o."))
    |> assert_has(css(".total-findings-count"))
  end

  @tag :authenticated
  test "handles rate limiting from ARES", %{session: session} do
    # Configure ARES to return rate limit
    OSINTMocks.configure_ares(scenario: :rate_limited)

    session
    |> visit("/osint/czech-legal/ares")
    |> fill_in(text_field("IČO"), with: "27074358")
    |> click(button("Search ARES"))
    |> wait_for_text("Rate limit exceeded", timeout: 5000)
    |> assert_has(css(".alert-warning", text: "Please wait"))
    |> assert_has(css(".retry-countdown"))
  end

  @tag :authenticated
  test "displays source correlation graph", %{session: session} do
    OSINTMocks.configure_all_czech_legal(scenario: :success, latency_ms: 150)

    session
    |> visit("/osint/czech-legal/comprehensive")
    |> fill_in(text_field("IČO"), with: "27074358")
    |> click(button("Run Comprehensive Search"))
    |> wait_for_text("Comprehensive search complete", timeout: 15_000)
    |> click(link("View Correlation Graph"))
    |> assert_has(css(".correlation-graph"))

    # Verify graph visualization (using D3.js or similar)
    session
    |> wait_for(css("svg.graph"), timeout: 5000)
    |> assert_has(css(".node", count: :any))
    |> assert_has(css(".edge", count: :any))
  end

  @tag :authenticated
  test "exports Czech legal report to PDF", %{session: session} do
    OSINTMocks.configure_all_czech_legal(scenario: :success, latency_ms: 150)

    session
    |> visit("/osint/czech-legal/comprehensive")
    |> fill_in(text_field("IČO"), with: "27074358")
    |> click(button("Run Comprehensive Search"))
    |> wait_for_text("Comprehensive search complete", timeout: 15_000)
    |> click(button("Export to PDF"))
    |> assert_has(css(".export-modal"))

    # Configure PDF export
    session
    |> check(css("#include-charts"))
    |> check(css("#include-timeline"))
    |> click(button("Generate PDF"))
    |> wait_for_text("PDF generation started", timeout: 3000)
  end

  @tag :authenticated
  test "validates IČO format before search", %{session: session} do
    session
    |> visit("/osint/czech-legal/ares")

    # Try invalid IČO (too short)
    session
    |> fill_in(text_field("IČO"), with: "123")
    |> click(button("Search ARES"))
    |> assert_has(css(".validation-error", text: "IČO must be 8 digits"))

    # Try invalid IČO (non-numeric)
    session
    |> fill_in(text_field("IČO"), with: "ABCD1234")
    |> click(button("Search ARES"))
    |> assert_has(css(".validation-error", text: "IČO must be numeric"))
  end

  @tag :authenticated
  test "monitors Czech source health status", %{session: session} do
    session
    |> visit("/osint/czech-legal/health")
    |> assert_has(css(".source-health-monitor"))

    # Verify all Czech sources listed
    session
    |> assert_has(css(".source-status.ares"))
    |> assert_has(css(".source-status.justice"))
    |> assert_has(css(".source-status.isir"))
    |> assert_has(css(".source-status.commercial-register"))
    |> assert_has(css(".source-status.cadastre"))

    # Verify health indicators
    session
    |> assert_has(css(".uptime-percentage"))
    |> assert_has(css(".response-time"))
    |> assert_has(css(".last-check-time"))
  end

  @tag :authenticated
  test "saves Czech entity investigation for monitoring", %{session: session} do
    OSINTMocks.configure_all_czech_legal(scenario: :success, latency_ms: 150)

    session
    |> visit("/osint/czech-legal/comprehensive")
    |> fill_in(text_field("IČO"), with: "27074358")
    |> click(button("Run Comprehensive Search"))
    |> wait_for_text("Comprehensive search complete", timeout: 15_000)
    |> click(button("Save & Monitor"))
    |> assert_has(css(".save-modal"))

    # Configure monitoring
    session
    |> fill_in(text_field("Monitor Name"), with: "Test Company Monitoring")
    |> select_dropdown("#check-frequency", "Daily")
    |> check(css("#notify-on-changes"))
    |> click(button("Save Investigation"))
    |> assert_has(css(".alert-success", text: "Investigation saved successfully"))
  end

  @tag :authenticated
  test "displays timeline of Czech entity changes", %{session: session} do
    # Configure mock with historical data
    OSINTMocks.configure_ares(
      scenario: :success,
      latency_ms: 150,
      response_data: %{
        ico: "27074358",
        obchodniJmeno: "Test Company s.r.o.",
        historie: [
          %{datum: "2015-06-15", udalost: "Založení společnosti"},
          %{datum: "2018-03-20", udalost: "Změna jednatele"},
          %{datum: "2020-11-10", udalost: "Zvýšení základního kapitálu"}
        ]
      }
    )

    session
    |> visit("/osint/czech-legal/ares")
    |> fill_in(text_field("IČO"), with: "27074358")
    |> click(button("Search ARES"))
    |> wait_for_text("Test Company s.r.o.", timeout: 5000)
    |> click(link("View Timeline"))
    |> assert_has(css(".timeline-view"))

    # Verify timeline events
    session
    |> assert_has(css(".timeline-event", text: "Založení společnosti"))
    |> assert_has(css(".timeline-event", text: "Změna jednatele"))
    |> assert_has(css(".timeline-event", text: "Zvýšení základního kapitálu"))
  end

  @tag :authenticated
  test "compares multiple Czech entities side-by-side", %{session: session} do
    OSINTMocks.configure_all_czech_legal(scenario: :success, latency_ms: 150)

    session
    |> visit("/osint/czech-legal/compare")
    |> fill_in(text_field("IČO 1"), with: "27074358")
    |> fill_in(text_field("IČO 2"), with: "12345678")
    |> click(button("Compare Entities"))
    |> wait_for_text("Comparison complete", timeout: 15_000)

    # Verify comparison table
    session
    |> assert_has(css(".comparison-table"))
    |> assert_has(css(".entity-column", count: 2))
    |> assert_has(css(".comparison-row.legal-form"))
    |> assert_has(css(".comparison-row.share-capital"))
    |> assert_has(css(".comparison-row.court-cases"))
  end
end
