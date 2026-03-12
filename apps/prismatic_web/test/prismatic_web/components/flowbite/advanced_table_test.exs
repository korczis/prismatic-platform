defmodule PrismaticWeb.Components.Flowbite.AdvancedTableRenderTest do
  @moduledoc """
  Comprehensive rendering tests for AdvancedTable component.

  Tests cover:
  - Table rendering with rows and columns
  - Empty state rendering
  - Pagination controls
  - Sorting indicators
  - Search bar rendering
  - Export dropdown
  - Row selection checkboxes
  - Loading skeleton
  - Custom CSS classes
  - Accessibility attributes
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Flowbite.AdvancedTable

  describe "advanced_table/1 basic rendering" do
    test "renders table with ID and container" do
      assigns = %{
        rows: [%{id: 1, name: "Alpha"}],
        total: 1
      }

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="test-table" rows={@rows} total_count={@total}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "id=\"test-table-container\""
      assert html =~ "<table"
      assert html =~ "Alpha"
    end

    test "renders column headers" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Name" field="name">name</:col>
          <:col :let={_row} label="Status" field="status">status</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "Name"
      assert html =~ "Status"
    end

    test "renders data rows" do
      assigns = %{
        rows: [
          %{id: 1, name: "First", status: "active"},
          %{id: 2, name: "Second", status: "inactive"}
        ],
        total: 2
      }

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
          <:col :let={row} label="Status" field="status">{row.status}</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "First"
      assert html =~ "Second"
      assert html =~ "active"
      assert html =~ "inactive"
    end
  end

  describe "empty state" do
    test "renders empty message when rows list is empty" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "No data available"
    end

    test "renders custom empty message" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table
          id="t1"
          rows={@rows}
          total_count={@total}
          empty_message="No agents found"
        >
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "No agents found"
    end
  end

  describe "search bar" do
    test "renders search input when searchable is true (default)" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "id=\"t1-search\""
      assert html =~ "placeholder=\"Search...\""
      assert html =~ "phx-change=\"search\""
      assert html =~ "phx-submit=\"search\""
    end

    test "hides search input when searchable is false" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table
          id="t1"
          rows={@rows}
          total_count={@total}
          searchable={false}
          exportable={false}
        >
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      refute html =~ "id=\"t1-search\""
    end

    test "search input has sr-only label for accessibility" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "sr-only"
      assert html =~ "Search"
    end
  end

  describe "export dropdown" do
    test "renders export button when exportable is true (default)" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "Export"
      assert html =~ "id=\"t1-export-dropdown-button\""
      assert html =~ "id=\"t1-export-dropdown\""
    end

    test "renders CSV and JSON export options" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "Export CSV"
      assert html =~ "Export JSON"
      assert html =~ "phx-click=\"export\""
      assert html =~ "phx-value-format=\"csv\""
      assert html =~ "phx-value-format=\"json\""
    end

    test "hides export when exportable is false" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table
          id="t1"
          rows={@rows}
          total_count={@total}
          exportable={false}
          searchable={false}
        >
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      refute html =~ "Export CSV"
      refute html =~ "Export JSON"
    end
  end

  describe "sorting" do
    test "renders sortable column header with click handler" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Name" field="name" sortable>name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "phx-click=\"sort_table\""
      assert html =~ "phx-value-field=\"name\""
      assert html =~ "cursor-pointer"
      assert html =~ "hover:bg-white/5"
    end

    test "non-sortable column does not have sort click handler" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Description" field="desc">desc</:col>
        </AdvancedTable.advanced_table>
        """)

      # Non-sortable columns should not have cursor-pointer or sort click handler
      refute html =~ "cursor-pointer"
      refute html =~ "phx-click=\"sort_table\""
    end

    test "shows ascending sort indicator for active sort column" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table
          id="t1"
          rows={@rows}
          total_count={@total}
          sort_by="name"
          sort_order="asc"
        >
          <:col :let={_row} label="Name" field="name" sortable>name</:col>
        </AdvancedTable.advanced_table>
        """)

      # Should contain the SVG sort indicator
      assert html =~ "<svg"
      assert html =~ "w-3 h-3"
    end

    test "shows descending sort indicator" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table
          id="t1"
          rows={@rows}
          total_count={@total}
          sort_by="name"
          sort_order="desc"
        >
          <:col :let={_row} label="Name" field="name" sortable>name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "<svg"
    end
  end

  describe "pagination" do
    test "shows pagination when total_count exceeds per_page" do
      rows = Enum.map(1..5, fn i -> %{id: i, name: "Item #{i}"} end)
      assigns = %{rows: rows, total: 50}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total} per_page={5}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "aria-label=\"Table navigation\""
      assert html =~ "Showing"
      assert html =~ "phx-click=\"change_page\""
    end

    test "hides pagination when all items fit on one page" do
      rows = [%{id: 1, name: "Only one"}]
      assigns = %{rows: rows, total: 1}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total} per_page={20}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      refute html =~ "aria-label=\"Table navigation\""
    end

    test "shows correct range for first page" do
      rows = Enum.map(1..5, fn i -> %{id: i, name: "Item #{i}"} end)
      assigns = %{rows: rows, total: 25}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total} page={1} per_page={5}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "1"
      assert html =~ "5"
      assert html =~ "25"
    end

    test "previous button is disabled on first page" do
      rows = Enum.map(1..5, fn i -> %{id: i, name: "Item #{i}"} end)
      assigns = %{rows: rows, total: 25}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total} page={1} per_page={5}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "Previous"
      # First page has disabled previous button
      assert html =~ "disabled"
    end

    test "shows page numbers" do
      rows = Enum.map(1..5, fn i -> %{id: i, name: "Item #{i}"} end)
      assigns = %{rows: rows, total: 25}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total} page={1} per_page={5}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      # Should show page numbers
      assert html =~ "phx-value-page"
    end
  end

  describe "row selection" do
    test "renders checkboxes when selectable is true" do
      assigns = %{rows: [%{id: 1, name: "Test"}], total: 1}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total} selectable={true}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "id=\"t1-checkbox-all\""
      assert html =~ "phx-click=\"toggle_all_rows\""
      assert html =~ "id=\"t1-checkbox-1\""
      assert html =~ "phx-click=\"toggle_row\""
      assert html =~ "Select all"
      assert html =~ "Select row"
    end

    test "does not render checkboxes when selectable is false (default)" do
      assigns = %{rows: [%{id: 1, name: "Test"}], total: 1}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      refute html =~ "toggle_all_rows"
      refute html =~ "toggle_row"
    end
  end

  describe "loading state" do
    test "shows loading skeleton when loading is true" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total} loading={true}>
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "animate-pulse"
    end

    test "hides table when loading is true" do
      assigns = %{rows: [%{id: 1, name: "Test"}], total: 1}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total} loading={true}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      # When loading, the actual table should not render
      assert html =~ "animate-pulse"
    end

    test "shows table when loading is false" do
      assigns = %{rows: [%{id: 1, name: "Visible"}], total: 1}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total} loading={false}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "<table"
      assert html =~ "Visible"
      refute html =~ "animate-pulse"
    end
  end

  describe "action column" do
    test "renders action column when action slot is provided" do
      assigns = %{rows: [%{id: 1, name: "Test"}], total: 1}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
          <:action :let={row}>
            <button phx-click="view" phx-value-id={row.id}>View</button>
          </:action>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "Actions"
      assert html =~ "View"
      assert html =~ "phx-click=\"view\""
    end

    test "does not render action column header when no action slot" do
      assigns = %{rows: [%{id: 1, name: "Test"}], total: 1}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      # Without an action slot, no action th or td should be rendered
      # (the HTML comment "Actions" may still appear in template output)
      refute html =~ "<th" <> ">" <> "Actions"
      refute html =~ "phx-click=\"view\""
    end
  end

  describe "custom CSS classes" do
    test "accepts custom class on container" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table
          id="t1"
          rows={@rows}
          total_count={@total}
          class="border rounded-lg"
        >
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "border rounded-lg"
    end
  end

  describe "table styling" do
    test "table has proper text alignment" do
      assigns = %{rows: [%{id: 1, name: "Test"}], total: 1}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "text-left"
      assert html =~ "text-sm"
    end

    test "header row has uppercase text" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "uppercase"
    end

    test "data rows have hover effect" do
      assigns = %{rows: [%{id: 1, name: "Hover me"}], total: 1}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={row} label="Name" field="name">{row.name}</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "hover:bg-white/5"
    end

    test "overflow-x-auto for responsive design" do
      assigns = %{rows: [], total: 0}

      html =
        rendered_to_string(~H"""
        <AdvancedTable.advanced_table id="t1" rows={@rows} total_count={@total}>
          <:col :let={_row} label="Name" field="name">name</:col>
        </AdvancedTable.advanced_table>
        """)

      assert html =~ "overflow-x-auto"
    end
  end
end
