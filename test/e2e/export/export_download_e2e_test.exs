defmodule PrismaticWeb.E2E.ExportDownloadTest do
  @moduledoc """
  Comprehensive E2E tests for Export and Download functionality.

  Tests cover:
  - Report exports (PDF, CSV, JSON)
  - Investigation export
  - Data export
  - Bulk export
  - Download progress
  - Export history
  - Error handling

  ## Test Categories
  - **Report Export**: Investigation reports, analytics
  - **Data Export**: Investigation data, agent data
  - **Bulk Export**: Multiple items, large datasets
  - **History**: Previous exports, re-download
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :export
  @moduletag :download

  describe "Export - Investigation Reports" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "export button is visible on investigation detail", %{session: session} do
      session
      |> visit("/investigations/123")
      |> assert_has(css(".export-button"))
      |> assert_has(css(".export-dropdown"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "export dropdown shows format options", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> assert_has(css(".export-option[data-format='pdf']", text: "PDF Report"))
      |> assert_has(css(".export-option[data-format='csv']", text: "CSV Data"))
      |> assert_has(css(".export-option[data-format='json']", text: "JSON Export"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "PDF export shows configuration modal", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> assert_has(css(".export-config-modal"))
      |> assert_has(css("#include-sources"))
      |> assert_has(css("#include-timeline"))
      |> assert_has(css("#include-charts"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    @tag timeout: 60_000
    test "PDF export generates and downloads", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".start-export-button"))
      |> wait_for(css(".export-progress"), timeout: 5_000)
      |> wait_for(css(".download-ready"), timeout: 30_000)
      |> assert_has(css(".download-link"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "CSV export includes all data fields", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='csv']"))
      |> assert_has(css(".field-selector"))
      |> assert_has(css(".field-checkbox", count: :any))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "JSON export format selection", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='json']"))
      |> assert_has(css(".json-format-select"))
      |> click(css("#json-format"))
      |> assert_has(css("option[value='full']"))
      |> assert_has(css("option[value='compact']"))
      |> assert_has(css("option[value='api']"))
    end
  end

  describe "Export - Bulk Operations" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can select multiple investigations for export", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".bulk-select-toggle"))
      |> click(css(".investigation-checkbox:first-child"))
      |> click(css(".investigation-checkbox:nth-child(2)"))
      |> click(css(".investigation-checkbox:nth-child(3)"))
      |> assert_has(css(".selected-count", text: "3 selected"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "bulk export button appears with selection", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".bulk-select-toggle"))
      |> click(css(".investigation-checkbox:first-child"))
      |> assert_has(css(".bulk-export-button"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "select all checkbox works", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".bulk-select-toggle"))
      |> click(css(".select-all-checkbox"))
      |> assert_has(css(".investigation-checkbox.selected", count: :any))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    @tag timeout: 120_000
    test "bulk export shows progress for multiple items", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".bulk-select-toggle"))
      |> click(css(".select-all-checkbox"))
      |> click(css(".bulk-export-button"))
      |> click(css(".export-option[data-format='csv']"))
      |> click(css(".start-export-button"))
      |> assert_has(css(".bulk-progress"))
      |> assert_has(css(".progress-bar"))
      |> assert_has(css(".items-processed"))
    end
  end

  describe "Export - Analytics/Dashboard Data" do
    @tag :authenticated
    test "dashboard can export current view", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".dashboard-export-button"))
      |> assert_has(css(".export-modal"))
    end

    @tag :authenticated
    test "analytics export date range selection", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> click(css(".export-button"))
      |> assert_has(css("#export-start-date"))
      |> assert_has(css("#export-end-date"))
    end

    @tag :authenticated
    test "chart export as image", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> click(css(".chart-actions .export-image"))
      |> assert_has(css(".image-format-select"))
      |> assert_has(css("option[value='png']"))
      |> assert_has(css("option[value='svg']"))
    end

    @tag :authenticated
    test "chart export as data", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> click(css(".chart-actions .export-data"))
      |> assert_has(css(".data-format-select"))
    end
  end

  describe "Export - Progress and Status" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "export progress shows percentage", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".start-export-button"))
      |> assert_has(css(".progress-percentage"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "export can be cancelled", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".start-export-button"))
      |> wait_for(css(".cancel-export-button"), timeout: 5_000)
      |> click(css(".cancel-export-button"))
      |> assert_has(css(".export-cancelled"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "export shows estimated time", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".start-export-button"))
      |> assert_has(css(".estimated-time"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "completed export shows download button", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='csv']"))
      |> click(css(".start-export-button"))
      |> wait_for(css(".download-ready"), timeout: 30_000)
      |> assert_has(css(".download-button"))
    end
  end

  describe "Export - History" do
    @tag :authenticated
    test "export history page is accessible", %{session: session} do
      session
      |> visit("/exports")
      |> assert_has(css("h1", text: "Export History"))
      |> assert_has(css(".export-list"))
    end

    @tag :authenticated
    @tag :fixtures, [:exports]
    test "export history shows previous exports", %{session: session} do
      session
      |> visit("/exports")
      |> assert_has(css(".export-item", count: :any))
      |> assert_has(css(".export-date"))
      |> assert_has(css(".export-type"))
      |> assert_has(css(".export-status"))
    end

    @tag :authenticated
    @tag :fixtures, [:exports]
    test "can re-download previous export", %{session: session} do
      session
      |> visit("/exports")
      |> click(css(".export-item:first-child .download-button"))
      |> assert_has(css(".download-started"))
    end

    @tag :authenticated
    @tag :fixtures, [:exports]
    test "expired exports show warning", %{session: session} do
      session
      |> visit("/exports")
      |> assert_has(css(".export-item.expired"))
      |> assert_has(css(".expired-warning"))
    end

    @tag :authenticated
    @tag :fixtures, [:exports]
    test "can delete export from history", %{session: session} do
      session
      |> visit("/exports")
      |> click(css(".export-item:first-child .delete-button"))
      |> assert_has(css(".confirm-delete-modal"))
      |> click(css(".confirm-delete-button"))
      |> assert_has(css(".alert-success", text: "Export deleted"))
    end

    @tag :authenticated
    test "export history can be filtered by type", %{session: session} do
      session
      |> visit("/exports")
      |> click(css(".filter-type-select"))
      |> click(css("option[value='pdf']"))
      |> assert_has(css(".export-item[data-type='pdf']"))
    end

    @tag :authenticated
    test "export history can be filtered by date", %{session: session} do
      session
      |> visit("/exports")
      |> fill_in(css("#filter-date-from"), with: "2025-11-01")
      |> fill_in(css("#filter-date-to"), with: "2025-11-30")
      |> click(css(".apply-filter-button"))
      |> assert_has(css(".export-item"))
    end
  end

  describe "Export - Error Handling" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "export failure shows error message", %{session: session} do
      session
      |> visit("/investigations/123?simulate_export_error=true")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".start-export-button"))
      |> wait_for(css(".export-error"), timeout: 10_000)
      |> assert_has(css(".error-message"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can retry failed export", %{session: session} do
      session
      |> visit("/investigations/123?simulate_export_error=true")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".start-export-button"))
      |> wait_for(css(".export-error"), timeout: 10_000)
      |> click(css(".retry-export-button"))
      |> assert_has(css(".export-progress"))
    end

    @tag :authenticated
    test "large export shows warning", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".bulk-select-toggle"))
      |> click(css(".select-all-checkbox"))
      |> click(css(".bulk-export-button"))
      |> assert_has(css(".large-export-warning"))
    end

    @tag :authenticated
    test "handles network error gracefully", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> execute_script("window.fetch = () => Promise.reject(new Error('Network error'))")
      |> click(css(".start-export-button"))
      |> assert_has(css(".network-error-message"))
    end
  end

  describe "Export - Email Delivery" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can send export via email", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".email-delivery-toggle"))
      |> assert_has(css("#delivery-email"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "email delivery validates address", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".email-delivery-toggle"))
      |> fill_in(css("#delivery-email"), with: "invalid-email")
      |> click(css(".start-export-button"))
      |> assert_has(css(".field-error", text: "Invalid email"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can add multiple email recipients", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".email-delivery-toggle"))
      |> fill_in(css("#delivery-email"), with: "user1@example.com")
      |> click(css(".add-recipient-button"))
      |> fill_in(css("#delivery-email-2"), with: "user2@example.com")
      |> assert_has(css(".recipient-tag", count: 2))
    end
  end

  describe "Export - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "export modal is keyboard navigable", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> send_keys([:tab])
      |> assert_has(css(".export-option:focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "progress updates are announced", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".export-button"))
      |> click(css(".export-option[data-format='pdf']"))
      |> click(css(".start-export-button"))
      |> assert_has(css(".progress-bar[aria-valuenow]"))
      |> assert_has(css("[aria-live='polite']"))
    end

    @tag :authenticated
    @tag :a11y
    test "download links have accessible names", %{session: session} do
      session
      |> visit("/exports")
      |> assert_has(css(".download-button[aria-label]"))
    end
  end
end
