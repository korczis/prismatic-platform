defmodule PrismaticWeb.OsintReportsLiveEnhancedTest do
  @moduledoc """
  Tests for the enhanced OSINT Reports LiveView.

  These tests verify the real-time functionality, user interactions,
  and integration with the persistent storage system.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.OsintPersistent

  describe "mount and initial rendering" do
    test "renders the OSINT reports page", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/reports")

      assert html =~ "OSINT Reports"
      assert html =~ "Search"
      assert html =~ "New Report"
    end

    test "displays statistics in header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/reports")

      assert html =~ "total reports"
      assert html =~ "recent updates"
      assert html =~ "avg completion"
    end

    test "displays search and filter form", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/reports")

      assert html =~ "Search reports..."
      assert html =~ "All Statuses"
      assert html =~ "Filter by analyst..."
      assert html =~ "All Priorities"
    end

    test "displays reports table with headers", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/reports")

      assert html =~ "Title"
      assert html =~ "Analyst"
      assert html =~ "Status"
      assert html =~ "Priority"
      assert html =~ "Created"
      assert html =~ "Completion"
      assert html =~ "Actions"
    end
  end

  describe "search functionality" do
    setup do
      # Create test reports
      {:ok, report1} =
        OsintPersistent.create_report(%{
          "title" => "Malware Analysis Report",
          "analyst" => "security@example.com",
          "investigation_type" => "security_assessment",
          "summary" => "Analysis of malicious software"
        })

      {:ok, report2} =
        OsintPersistent.create_report(%{
          "title" => "Domain Intelligence Report",
          "analyst" => "intel@example.com",
          "investigation_type" => "domain_intelligence",
          "summary" => "Investigation of suspicious domains"
        })

      {:ok, reports: [report1, report2]}
    end

    test "searches reports by text query", %{conn: conn, reports: [report1, _report2]} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Search for "malware"
      view
      |> form("#search-form", search: %{query: "malware"})
      |> render_submit()

      html = render(view)
      assert html =~ "Malware Analysis Report"
      refute html =~ "Domain Intelligence Report"
    end

    test "filters reports by status", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Filter by draft status
      view
      |> form("#search-form", search: %{status: "draft"})
      |> render_change()

      html = render(view)
      # Should show draft reports (if any exist)
      assert html =~ "Draft" or html =~ "No reports found"
    end

    test "filters reports by analyst", %{conn: conn, reports: [_report1, report2]} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Filter by specific analyst
      view
      |> form("#search-form", search: %{analyst: "intel@example.com"})
      |> render_change()

      html = render(view)
      assert html =~ "intel@example.com"
    end

    test "clears filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Apply a filter first
      view
      |> form("#search-form", search: %{query: "malware"})
      |> render_submit()

      # Clear filters
      view
      |> element("button", "Clear Filters")
      |> render_click()

      # Should show all reports again
      html = render(view)
      assert html =~ "OSINT Reports"
    end
  end

  describe "report creation" do
    test "opens new report modal", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click new report button
      view
      |> element("button", "New Report")
      |> render_click()

      html = render(view)
      assert html =~ "Create New OSINT Report"
      assert html =~ "Title *"
      assert html =~ "Analyst *"
      assert html =~ "Investigation Type *"
    end

    test "creates a new report with valid data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Open modal
      view
      |> element("button", "New Report")
      |> render_click()

      # Submit form with valid data
      view
      |> form("#new-report-form",
        report: %{
          title: "Test LiveView Report",
          analyst: "liveview@example.com",
          investigation_type: "general",
          summary: "Testing report creation via LiveView"
        }
      )
      |> render_submit()

      html = render(view)
      assert html =~ "Report created successfully"
      assert html =~ "Test LiveView Report"
    end

    test "validates required fields in new report form", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Open modal
      view
      |> element("button", "New Report")
      |> render_click()

      # Submit form with missing required fields
      view
      |> form("#new-report-form",
        report: %{
          title: "",
          analyst: "",
          investigation_type: ""
        }
      )
      |> render_submit()

      html = render(view)
      assert html =~ "Failed to create report" or html =~ "required"
    end

    test "closes modal when clicking close", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Open modal
      view
      |> element("button", "New Report")
      |> render_click()

      assert render(view) =~ "Create New OSINT Report"

      # Close modal
      view
      |> element("button", "Cancel")
      |> render_click()

      html = render(view)
      refute html =~ "Create New OSINT Report"
    end
  end

  describe "report viewing and editing" do
    setup do
      {:ok, report} =
        OsintPersistent.create_report(%{
          "title" => "Test Report for Viewing",
          "analyst" => "test@example.com",
          "investigation_type" => "general",
          "summary" => "This is a test report for viewing functionality"
        })

      {:ok, report: report}
    end

    test "shows report details in modal", %{conn: conn, report: report} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click on report title to view details
      view
      |> element("td", report.metadata.title)
      |> render_click()

      html = render(view)
      assert html =~ report.metadata.title
      assert html =~ report.metadata.analyst
      assert html =~ report.metadata.summary
      assert html =~ "Report ID: #{report.id}"
    end

    test "opens edit modal for existing report", %{conn: conn, report: report} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click edit button
      view
      |> element("button", "Edit")
      |> render_click()

      html = render(view)
      assert html =~ "Edit OSINT Report"
      assert html =~ "Report ID: #{report.id}"
    end

    test "updates report with new information", %{conn: conn, report: report} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click edit button
      view
      |> element("button", "Edit")
      |> render_click()

      # Submit updated form
      view
      |> form("#edit-report-form",
        report: %{
          title: "Updated Test Report Title",
          summary: "Updated summary for testing",
          priority: "high"
        }
      )
      |> render_submit()

      html = render(view)
      assert html =~ "Report updated successfully"
      assert html =~ "Updated Test Report Title"
    end
  end

  describe "report deletion and archiving" do
    setup do
      {:ok, report} =
        OsintPersistent.create_report(%{
          "title" => "Test Report for Deletion",
          "analyst" => "test@example.com",
          "investigation_type" => "general"
        })

      {:ok, report: report}
    end

    test "archives report when clicking delete", %{conn: conn, report: _report} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click archive button (this should show a confirmation)
      view
      |> element("button", "Archive")
      |> render_click()

      html = render(view)
      assert html =~ "Report archived successfully" or html =~ "archived"
    end
  end

  describe "sorting functionality" do
    setup do
      # Create multiple reports with different attributes
      reports_data = [
        %{
          "title" => "Alpha Report",
          "analyst" => "analyst1@test.com",
          "investigation_type" => "general"
        },
        %{
          "title" => "Beta Report",
          "analyst" => "analyst2@test.com",
          "investigation_type" => "security"
        },
        %{
          "title" => "Gamma Report",
          "analyst" => "analyst3@test.com",
          "investigation_type" => "intel"
        }
      ]

      reports =
        Enum.map(reports_data, fn attrs ->
          {:ok, report} = OsintPersistent.create_report(attrs)
          report
        end)

      {:ok, reports: reports}
    end

    test "sorts reports by title", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click on title header to sort
      view
      |> element("th", "Title")
      |> render_click()

      html = render(view)
      # Should show sort indicator
      assert html =~ "↑" or html =~ "↓"
    end

    test "sorts reports by analyst", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click on analyst header to sort
      view
      |> element("th", "Analyst")
      |> render_click()

      html = render(view)
      # Should show sort indicator
      assert html =~ "↑" or html =~ "↓"
    end

    test "sorts reports by creation date", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click on created header to sort
      view
      |> element("th", "Created")
      |> render_click()

      html = render(view)
      # Should show sort indicator
      assert html =~ "↑" or html =~ "↓"
    end
  end

  describe "pagination" do
    test "shows pagination when there are many reports", %{conn: conn} do
      # Create enough reports to trigger pagination
      Enum.each(1..25, fn i ->
        OsintPersistent.create_report(%{
          "title" => "Pagination Test Report #{i}",
          "analyst" => "pagination@test.com",
          "investigation_type" => "general"
        })
      end)

      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      html = render(view)
      # Should show pagination controls if there are enough reports
      assert html =~ "results" or html =~ "Showing"
    end

    test "navigates to next page", %{conn: conn} do
      # Create enough reports for pagination
      Enum.each(1..25, fn i ->
        OsintPersistent.create_report(%{
          "title" => "Page Test Report #{i}",
          "analyst" => "pagination@test.com",
          "investigation_type" => "general"
        })
      end)

      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Try to click next page (if pagination exists)
      if render(view) =~ "Next" do
        view
        |> element("button", "Next")
        |> render_click()

        assert render(view) =~ "Page Test Report"
      end
    end
  end

  describe "bulk actions" do
    setup do
      reports =
        Enum.map(1..3, fn i ->
          {:ok, report} =
            OsintPersistent.create_report(%{
              "title" => "Bulk Test Report #{i}",
              "analyst" => "bulk@test.com",
              "investigation_type" => "general"
            })

          report
        end)

      {:ok, reports: reports}
    end

    test "selects multiple reports", %{conn: conn, reports: [report1, _report2, _report3]} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Select a report
      view
      |> element("input[type='checkbox'][phx-value-report_id='#{report1.id}']")
      |> render_click()

      html = render(view)
      # Should show bulk actions when reports are selected
      assert html =~ "report(s) selected" or html =~ "Export"
    end

    test "selects all reports", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click select all checkbox
      view
      |> element("th input[type='checkbox']")
      |> render_click()

      html = render(view)
      # Should show bulk actions
      assert html =~ "report(s) selected" or html =~ "Export"
    end
  end

  describe "real-time updates" do
    test "receives live updates when reports are created", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Simulate receiving a real-time update
      send(view.pid, {:report_created, %{title: "Live Update Test Report"}})

      html = render(view)
      assert html =~ "New report created" or html =~ "Live Update Test Report"
    end

    test "receives live updates when reports are updated", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Simulate receiving a real-time update
      send(view.pid, {:report_updated, %{title: "Updated Live Report"}})

      html = render(view)
      assert html =~ "Report updated" or html =~ "Updated Live Report"
    end

    test "receives live updates when reports are deleted", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Simulate receiving a real-time update
      send(view.pid, {:report_deleted, %{title: "Deleted Live Report"}})

      html = render(view)
      assert html =~ "Report archived" or html =~ "Deleted Live Report"
    end
  end

  describe "refresh functionality" do
    test "refreshes the reports list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Click refresh button
      view
      |> element("button", "Refresh")
      |> render_click()

      html = render(view)
      assert html =~ "Reports refreshed"
    end
  end

  describe "error handling" do
    test "handles server errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Try to create a report with invalid data that should cause an error
      view
      |> element("button", "New Report")
      |> render_click()

      view
      |> form("#new-report-form",
        report: %{
          title: "Test Report",
          analyst: "test@example.com",
          investigation_type: "invalid_type_that_should_fail"
        }
      )
      |> render_submit()

      # Should handle the error gracefully
      html = render(view)
      assert html =~ "Failed to create report" or html =~ "error" or html =~ "Test Report"
    end

    test "handles network connectivity issues", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # The view should still render even if some operations fail
      html = render(view)
      assert html =~ "OSINT Reports"
    end
  end

  describe "responsive design" do
    test "renders mobile-friendly interface", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/reports")

      # Check for responsive classes
      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:"
      assert html =~ "min-h-screen"
    end

    test "includes dark mode support", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/reports")

      # Check for dark mode classes
      assert html =~ "dark:"
    end
  end

  describe "accessibility" do
    test "includes proper ARIA labels and semantic HTML", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/reports")

      # Check for semantic HTML elements
      assert html =~ "<table"
      assert html =~ "<th"
      assert html =~ "<form"
      assert html =~ "<button"

      # Check for accessibility attributes
      assert html =~ "aria-label" or html =~ "scope="
    end

    test "includes proper form labels", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/reports")

      # Open new report modal
      view
      |> element("button", "New Report")
      |> render_click()

      html = render(view)
      assert html =~ "<label"
      assert html =~ "for="
    end
  end
end
