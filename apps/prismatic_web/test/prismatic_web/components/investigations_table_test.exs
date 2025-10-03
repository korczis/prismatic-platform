defmodule PrismaticWeb.Components.InvestigationsTableTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.InvestigationsTable

  alias Prismatic.OSINT.Investigation

  describe "investigations_table/1" do
    setup do
      investigations = [
        %Investigation{
          id: "inv-1",
          case_number: "CASE-2025-000001",
          target_type: :email,
          target_value: "test@example.com",
          status: :completed,
          priority: :normal,
          risk_score: 45,
          started_at: ~U[2025-10-01 10:00:00Z],
          inserted_at: ~U[2025-10-01 10:00:00Z],
          updated_at: ~U[2025-10-01 10:00:00Z]
        },
        %Investigation{
          id: "inv-2",
          case_number: "CASE-2025-000002",
          target_type: :person,
          target_value: "John Doe",
          status: :in_progress,
          priority: :high,
          risk_score: 75,
          started_at: ~U[2025-10-02 12:00:00Z],
          inserted_at: ~U[2025-10-02 12:00:00Z],
          updated_at: ~U[2025-10-02 12:00:00Z]
        },
        %Investigation{
          id: "inv-3",
          case_number: "CASE-2025-000003",
          target_type: :domain,
          target_value: "example.com",
          status: :failed,
          priority: :critical,
          risk_score: 90,
          started_at: ~U[2025-10-03 14:00:00Z],
          inserted_at: ~U[2025-10-03 14:00:00Z],
          updated_at: ~U[2025-10-03 14:00:00Z]
        }
      ]

      %{investigations: investigations}
    end

    test "renders table with investigations", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "OSINT Investigations"
      assert html =~ "CASE-2025-000001"
      assert html =~ "CASE-2025-000002"
      assert html =~ "CASE-2025-000003"
      assert html =~ "test@example.com"
      assert html =~ "John Doe"
      assert html =~ "example.com"
    end

    test "displays correct total count", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: 100,
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "100 investigation"
    end

    test "shows selected count when items selected", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: ["inv-1", "inv-2"],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "Export (2)"
    end

    test "displays sort indicators", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :case_number,
        sort_order: :asc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      # Should show ascending arrow for case_number column
      assert html =~ "Case Number"
      assert html =~ "M5 15l7-7 7 7"
    end

    test "renders filter options", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: :completed,
        filter_type: :email,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "Status:"
      assert html =~ "Type:"
      assert html =~ "Clear filters"
    end

    test "renders pagination controls", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: 100,
        page: 2,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "Showing 26 to 50 of 100 results"
      assert html =~ "Per page:"
    end

    test "shows empty state when no investigations", _context do
      assigns = %{
        investigations: [],
        total_count: 0,
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "No investigations found"
    end

    test "renders type badges correctly", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "Email"
      assert html =~ "Person"
      assert html =~ "Domain"
    end

    test "renders status badges correctly", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "Completed"
      assert html =~ "In Progress"
      assert html =~ "Failed"
    end

    test "renders risk indicators", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      # Check risk scores are displayed
      assert html =~ "45"
      assert html =~ "75"
      assert html =~ "90"
    end

    test "renders action dropdowns", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "View Details"
      assert html =~ "Export"
      assert html =~ "Delete"
    end

    test "shows re-run option for failed investigations", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "Re-run"
    end
  end

  describe "pagination" do
    test "calculates correct page range for first pages" do
      assigns = %{
        investigations: [],
        total_count: 100,
        page: 1,
        per_page: 10,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      # Should show pages 1-5 when on page 1
      assert html =~ "phx-value-page=\"1\""
      assert html =~ "phx-value-page=\"2\""
      assert html =~ "phx-value-page=\"3\""
      assert html =~ "phx-value-page=\"4\""
      assert html =~ "phx-value-page=\"5\""
    end

    test "disables previous button on first page" do
      assigns = %{
        investigations: [],
        total_count: 100,
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "disabled"
      assert html =~ "phx-value-page=\"0\""
    end

    test "disables next button on last page" do
      assigns = %{
        investigations: [],
        total_count: 25,
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      # Should have disabled next button
      assert html =~ "disabled"
    end
  end

  describe "accessibility" do
    test "includes proper ARIA labels", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "aria-label=\"Pagination\""
      assert html =~ "<span class=\"sr-only\">Actions</span>"
    end

    test "includes proper table structure", %{investigations: investigations} do
      assigns = %{
        investigations: investigations,
        total_count: length(investigations),
        page: 1,
        per_page: 25,
        sort_by: :started_at,
        sort_order: :desc,
        selected_ids: [],
        filter_status: nil,
        filter_type: nil,
        search_query: "",
        on_sort: "sort_table",
        on_select: "select_row",
        on_select_all: "select_all",
        on_page_change: "change_page",
        on_export: "export_data",
        on_bulk_action: "bulk_action",
        show_insights: false,
        class: ""
      }

      html = render_component(&investigations_table/1, assigns)

      assert html =~ "<table"
      assert html =~ "<thead"
      assert html =~ "<tbody"
      assert html =~ "scope=\"col\""
    end
  end
end
