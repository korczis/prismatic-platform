defmodule PrismaticWeb.E2E.OSINT.SourceManagementTest do
  @moduledoc """
  E2E tests for OSINT source management operations.

  Tests the complete OSINT source catalog workflow (27K+ sources):
  - View source catalog with pagination
  - Search and filter sources
  - Source health status monitoring
  - Enable/disable source configurations
  - Batch source operations
  - Source performance metrics
  """

  use PrismaticPlatform.E2ECase, async: false

  alias Prismatic.OSINT.SourcesLoader

  @moduletag :e2e
  @moduletag :osint
  @moduletag timeout: 60_000

  @tag :smoke
  @tag :authenticated
  feature "views OSINT source catalog", %{session: session} do
    # Visit OSINT sources page
    session
    |> visit("/osint/sources")
    |> assert_has(css("h1", text: "OSINT Sources"))
    |> assert_has(css(".source-count", text: "27,332 sources"))
    |> assert_has(css(".source-table"))

    # Verify pagination controls
    session
    |> assert_has(css(".pagination"))
    |> assert_has(css(".page-size-selector"))
  end

  @tag :authenticated
  test "searches sources by name", %{session: session} do
    session
    |> visit("/osint/sources")
    |> fill_in(text_field("Search"), with: "Hlídač Státu")
    |> click(button("Search"))
    |> wait_for_text("Hlídač Státu - Veřejné Zakázky", timeout: 5000)
    |> assert_has(css(".source-row", count: :any))

    # Verify search results contain Czech sources
    session
    |> assert_has(css(".country-code", text: "CZ"))
    |> assert_has(css(".source-type", text: "Government Registry"))
  end

  @tag :authenticated
  test "filters sources by country", %{session: session} do
    session
    |> visit("/osint/sources")
    |> select_dropdown("#country-filter", "Czech Republic (CZ)")
    |> wait_for_text("Filtered by: Czech Republic", timeout: 3000)
    |> assert_has(css(".country-code", text: "CZ"))

    # Verify only Czech sources shown
    case Wallaby.Browser.find(session, css(".country-code", text: "US"), wait: 0) do
      {:ok, _} -> flunk("Expected only Czech sources, found US sources")
      {:error, _} -> session
    end
  end

  @tag :authenticated
  test "filters sources by category", %{session: session} do
    session
    |> visit("/osint/sources")
    |> select_dropdown("#category-filter", "Government & Public Records")
    |> wait_for_text("Category: Government & Public Records", timeout: 3000)
    |> assert_has(css(".category-name", text: "Government & Public Records"))

    # Verify category count badge
    session
    |> assert_has(css(".category-count", text: ~r/\d+/))
  end

  @tag :authenticated
  test "views source health status", %{session: session} do
    session
    |> visit("/osint/sources")
    |> click(link("Health Status"))
    |> wait_for_text("Source Health Monitor", timeout: 3000)

    # Verify health indicators
    session
    |> assert_has(css(".health-status.active", count: :any))
    |> assert_has(css(".health-status.degraded", count: :any))
    |> assert_has(css(".uptime-percentage"))
    |> assert_has(css(".last-check-timestamp"))
  end

  @tag :authenticated
  test "monitors source availability in real-time", %{session: session} do
    session
    |> visit("/osint/sources/health")
    |> assert_has(css(".real-time-monitor"))

    # Wait for health check updates (Phoenix LiveView)
    session
    |> wait_for_text("Last updated:", timeout: 5000)
    |> assert_has(css(".health-check-interval", text: "30s"))

    # Verify health metrics
    session
    |> assert_has(css(".sources-online"))
    |> assert_has(css(".sources-offline"))
    |> assert_has(css(".response-time-avg"))
  end

  @tag :authenticated
  test "enables specific OSINT source", %{session: session} do
    session
    |> visit("/osint/sources")
    |> fill_in(text_field("Search"), with: "Shodan")
    |> click(button("Search"))
    |> wait_for_text("Shodan", timeout: 3000)
    |> click(css(".source-row:first-child .enable-toggle"))
    |> assert_has(css(".alert-success", text: "Source enabled successfully"))
    |> assert_has(css(".source-status.enabled"))
  end

  @tag :authenticated
  test "disables specific OSINT source", %{session: session} do
    session
    |> visit("/osint/sources")
    |> fill_in(text_field("Search"), with: "Censys")
    |> click(button("Search"))
    |> wait_for_text("Censys", timeout: 3000)
    |> click(css(".source-row:first-child .enable-toggle"))
    |> assert_has(css(".alert-success", text: "Source disabled successfully"))
    |> assert_has(css(".source-status.disabled"))
  end

  @tag :authenticated
  test "configures source settings", %{session: session} do
    session
    |> visit("/osint/sources")
    |> fill_in(text_field("Search"), with: "VirusTotal")
    |> click(button("Search"))
    |> wait_for_text("VirusTotal", timeout: 3000)
    |> click(link("Configure"))
    |> assert_has(css(".source-config-modal"))

    # Update configuration
    session
    |> fill_in(text_field("API Key"), with: "test_api_key_123")
    |> fill_in(text_field("Rate Limit"), with: "100")
    |> click(button("Save Configuration"))
    |> assert_has(css(".alert-success", text: "Configuration saved"))
  end

  @tag :authenticated
  test "performs batch source operations", %{session: session} do
    session
    |> visit("/osint/sources")
    |> select_dropdown("#category-filter", "Technical & Infrastructure")
    |> wait_for_text("Category: Technical & Infrastructure", timeout: 3000)

    # Select multiple sources
    session
    |> click(css("#select-all"))
    |> assert_has(css(".source-row.selected", count: :any))

    # Batch enable
    session
    |> click(button("Batch Enable"))
    |> assert_has(css(".alert-success", text: ~r/Enabled \d+ sources/))
  end

  @tag :authenticated
  test "views source performance metrics", %{session: session} do
    session
    |> visit("/osint/sources/metrics")
    |> assert_has(css(".metrics-dashboard"))

    # Verify metric categories
    session
    |> assert_has(css(".metric-response-time"))
    |> assert_has(css(".metric-success-rate"))
    |> assert_has(css(".metric-data-quality"))
    |> assert_has(css(".metric-cost-per-query"))

    # Verify charts
    session
    |> assert_has(css("canvas#performance-chart"))
    |> wait_for(css(".chart-legend"), timeout: 5000)
  end

  @tag :authenticated
  test "exports source catalog to CSV", %{session: session} do
    session
    |> visit("/osint/sources")
    |> click(button("Export Catalog"))
    |> assert_has(css(".export-modal"))

    # Configure export
    session
    |> check(css("#include-disabled"))
    |> select_dropdown("#format", "CSV")
    |> click(button("Download"))

    # Would verify download in real browser test
    session
    |> wait_for_text("Export started", timeout: 3000)
  end

  @tag :authenticated
  test "paginates through large source catalog", %{session: session} do
    session
    |> visit("/osint/sources")
    |> assert_has(css(".pagination"))

    # Verify current page
    session
    |> assert_has(css(".current-page", text: "1"))

    # Go to next page
    session
    |> click(link("Next"))
    |> wait_for_text("Page 2", timeout: 3000)
    |> assert_has(css(".current-page", text: "2"))

    # Go to specific page
    session
    |> fill_in(text_field("Go to page"), with: "5")
    |> click(button("Go"))
    |> wait_for_text("Page 5", timeout: 3000)
    |> assert_has(css(".current-page", text: "5"))
  end
end
