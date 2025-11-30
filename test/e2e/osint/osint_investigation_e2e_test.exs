defmodule PrismaticWeb.E2E.OsintInvestigationTest do
  @moduledoc """
  Comprehensive E2E tests for OSINT Investigation workflows.

  Tests cover:
  - Investigation creation
  - Source selection and configuration
  - Investigation execution
  - Results display and verification
  - Report generation
  - Triple-verification workflow

  ## Test Categories
  - **Creation**: New investigation setup
  - **Sources**: OSINT source selection
  - **Execution**: Running investigations
  - **Results**: Data display and export
  - **Verification**: Triple-verification workflow
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :osint
  @moduletag :investigation

  describe "OSINT Investigation - Creation" do
    @tag :authenticated
    test "new investigation form displays all options", %{session: session} do
      session
      |> visit("/investigations/new")
      |> assert_has(css("#identifier-input"))
      |> assert_has(css("#identifier-type-select"))
      |> assert_has(css("#priority-select"))
      |> assert_has(css(".source-selector"))
    end

    @tag :authenticated
    test "identifier type changes available sources", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> assert_has(css(".source-option[data-source='email-lookup']"))
      |> assert_has(css(".source-option[data-source='breach-check']"))
    end

    @tag :authenticated
    test "ICO identifier shows Czech registries", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='ico']"))
      |> assert_has(css(".source-option[data-source='justice-cz']"))
      |> assert_has(css(".source-option[data-source='rzp']"))
      |> assert_has(css(".source-option[data-source='ares']"))
    end

    @tag :authenticated
    test "can select multiple sources", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> click(css(".source-option[data-source='email-lookup']"))
      |> click(css(".source-option[data-source='breach-check']"))
      |> click(css(".source-option[data-source='social-search']"))
      |> assert_has(css(".source-option.selected", count: 3))
    end

    @tag :authenticated
    test "select all sources button works", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> click(css(".select-all-sources"))
      |> assert_has(css(".source-option.selected", count: :any))
    end

    @tag :authenticated
    test "source descriptions visible on hover", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> hover(css(".source-option[data-source='email-lookup']"))
      |> assert_has(css(".source-tooltip"))
    end

    @tag :authenticated
    test "estimated time shown based on sources", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> click(css(".source-option[data-source='email-lookup']"))
      |> assert_has(css(".estimated-time"))
    end
  end

  describe "OSINT Investigation - Execution" do
    @tag :authenticated
    @tag timeout: 120_000
    test "investigation starts and shows progress", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "test@example.com")
      |> click(css(".source-option[data-source='email-lookup']"))
      |> click(css(".start-investigation-button"))
      |> assert_has(css(".investigation-progress"))
      |> assert_has(css(".progress-bar"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "progress page shows source status", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> assert_has(css(".source-status-list"))
      |> assert_has(css(".source-status"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "source status updates as sources complete", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> wait_for(css(".source-status.completed"), timeout: 60_000)
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "failed sources show error and retry option", %{session: session} do
      session
      |> visit("/investigations/123/run/456?simulate_source_failure=true")
      |> wait_for(css(".source-status.failed"), timeout: 30_000)
      |> assert_has(css(".retry-source-button"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can cancel running investigation", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> click(css(".cancel-investigation-button"))
      |> assert_has(css(".cancel-confirmation-modal"))
      |> click(css(".confirm-cancel-button"))
      |> assert_has(css(".investigation-cancelled"))
    end
  end

  describe "OSINT Investigation - Results" do
    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "results page shows all findings", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".results-container"))
      |> assert_has(css(".finding-card", count: :any))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "findings grouped by source", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".source-group"))
      |> assert_has(css(".source-group-header"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "can expand finding details", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> click(css(".finding-card:first-child"))
      |> assert_has(css(".finding-details"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "confidence score displayed", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".confidence-indicator"))
      |> assert_has(css(".confidence-score"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "source attribution shown", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".source-attribution"))
      |> assert_has(css(".source-link"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "timestamp on all findings", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".finding-timestamp"))
    end
  end

  describe "OSINT Investigation - Triple Verification" do
    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "verification status indicators visible", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".verification-status"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "triple-verified findings highlighted", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".finding-card.triple-verified"))
      |> assert_has(css(".verification-badge", text: "3/3"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "partial verification shown", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".verification-badge", text: "2/3"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "verification sources listed", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> click(css(".verification-details-toggle"))
      |> assert_has(css(".verification-sources"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "can filter by verification level", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> click(css(".filter-verification"))
      |> click(css(".filter-option[data-level='triple']"))
      |> assert_has(css(".finding-card.triple-verified"))
      |> assert_element_not_present(css(".finding-card:not(.triple-verified)"))
    end
  end

  describe "OSINT Investigation - Reports" do
    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "generate report button visible", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".generate-report-button"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "report configuration modal", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> click(css(".generate-report-button"))
      |> assert_has(css(".report-config-modal"))
      |> assert_has(css("#include-sources"))
      |> assert_has(css("#include-timeline"))
      |> assert_has(css("#include-verification"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    test "report format selection", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> click(css(".generate-report-button"))
      |> assert_has(css(".format-option[data-format='pdf']"))
      |> assert_has(css(".format-option[data-format='docx']"))
      |> assert_has(css(".format-option[data-format='html']"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations, :investigation_results]
    @tag timeout: 60_000
    test "report generation progress", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> click(css(".generate-report-button"))
      |> click(css(".format-option[data-format='pdf']"))
      |> click(css(".start-generation-button"))
      |> assert_has(css(".generation-progress"))
      |> wait_for(css(".download-report-link"), timeout: 30_000)
    end
  end

  describe "OSINT Investigation - Czech Registries" do
    @tag :authenticated
    test "Czech registry sources available for ICO", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='ico']"))
      |> assert_has(css(".source-option[data-source='justice-cz']"))
      |> assert_has(css(".source-option[data-source='rzp']"))
      |> assert_has(css(".source-option[data-source='ares']"))
      |> assert_has(css(".source-option[data-source='insolvenční-rejstřík']"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "justice.cz results display correctly", %{session: session} do
      session
      |> visit("/investigations/123/results?source=justice-cz")
      |> assert_has(css(".company-info"))
      |> assert_has(css(".statutory-bodies"))
      |> assert_has(css(".company-history"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "cross-reference between Czech sources", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".cross-reference-indicator"))
      |> click(css(".cross-reference-indicator"))
      |> assert_has(css(".cross-reference-details"))
    end
  end

  describe "OSINT Investigation - Email Analysis" do
    @tag :authenticated
    test "email investigation sources", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> assert_has(css(".source-option[data-source='email-lookup']"))
      |> assert_has(css(".source-option[data-source='breach-check']"))
      |> assert_has(css(".source-option[data-source='domain-whois']"))
      |> assert_has(css(".source-option[data-source='social-search']"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "breach check results formatted correctly", %{session: session} do
      session
      |> visit("/investigations/123/results?source=breach-check")
      |> assert_has(css(".breach-list"))
      |> assert_has(css(".breach-item"))
      |> assert_has(css(".breach-date"))
      |> assert_has(css(".breach-severity"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "associated accounts displayed", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".associated-accounts"))
      |> assert_has(css(".account-item"))
    end
  end

  describe "OSINT Investigation - History" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "investigation history visible", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".investigation-list"))
      |> assert_has(css(".investigation-row", count: :any))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can filter by status", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".status-filter"))
      |> click(css(".filter-option[data-status='completed']"))
      |> assert_has(css(".investigation-row.completed"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can filter by type", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".type-filter"))
      |> click(css(".filter-option[data-type='email']"))
      |> assert_has(css(".investigation-row[data-type='email']"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can search investigations", %{session: session} do
      session
      |> visit("/investigations")
      |> fill_in(css(".search-input"), with: "test@example.com")
      |> send_keys([:enter])
      |> assert_has(css(".investigation-row", text: "test@example.com"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can re-run previous investigation", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".investigation-row:first-child .rerun-button"))
      |> assert_has(css(".rerun-confirmation-modal"))
    end
  end

  describe "OSINT Investigation - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "investigation form is keyboard accessible", %{session: session} do
      session
      |> visit("/investigations/new")
      |> send_keys([:tab])
      |> assert_has(css(":focus"))
    end

    @tag :authenticated
    @tag :a11y
    @tag :fixtures, [:investigations, :investigation_results]
    test "results have proper ARIA labels", %{session: session} do
      session
      |> visit("/investigations/123/results")
      |> assert_has(css(".finding-card[aria-label]"))
    end

    @tag :authenticated
    @tag :a11y
    @tag :fixtures, [:investigations]
    test "progress updates announced", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> assert_has(css("[aria-live]"))
    end
  end
end
