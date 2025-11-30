defmodule PrismaticWeb.E2E.DataTablesTest do
  @moduledoc """
  Comprehensive E2E tests for Data Tables.

  Tests cover:
  - Table rendering
  - Sorting
  - Filtering
  - Pagination
  - Row selection
  - Bulk actions
  - Column customization
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :tables

  describe "Data Tables - Rendering" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "table displays with headers", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".data-table"))
      |> assert_has(css("th", count: :any))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "table displays rows", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css("tbody tr", count: :any))
    end

    @tag :authenticated
    test "empty state displayed when no data", %{session: session} do
      session
      |> visit("/investigations?empty=true")
      |> assert_has(css(".empty-table-message"))
    end

    @tag :authenticated
    test "loading state during fetch", %{session: session} do
      session
      |> visit("/investigations?slow=true")
      |> assert_has(css(".table-loading"))
    end
  end

  describe "Data Tables - Sorting" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "clicking header sorts column", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("th[data-sort='created_at']"))
      |> assert_has(css("th[data-sort='created_at'].sort-asc"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "clicking again reverses sort", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("th[data-sort='created_at']"))
      |> click(css("th[data-sort='created_at']"))
      |> assert_has(css("th[data-sort='created_at'].sort-desc"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "sort indicator visible", %{session: session} do
      session
      |> visit("/investigations?sort=created_at:desc")
      |> assert_has(css(".sort-indicator"))
    end
  end

  describe "Data Tables - Filtering" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "column filter dropdown", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("th[data-filter='status'] .filter-trigger"))
      |> assert_has(css(".filter-dropdown"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "selecting filter updates table", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("th[data-filter='status'] .filter-trigger"))
      |> click(css(".filter-option[data-value='completed']"))
      |> assert_has(css(".status-badge.completed"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "text filter in header", %{session: session} do
      session
      |> visit("/investigations")
      |> fill_in(css(".header-search"), with: "test")
      |> send_keys([:enter])
      |> assert_has(css("tbody tr"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "active filters shown", %{session: session} do
      session
      |> visit("/investigations?status=completed")
      |> assert_has(css(".active-filter-chip"))
    end

    @tag :authenticated
    test "clear filters button", %{session: session} do
      session
      |> visit("/investigations?status=completed&priority=high")
      |> click(css(".clear-filters-button"))
      |> assert_element_not_present(css(".active-filter-chip"))
    end
  end

  describe "Data Tables - Pagination" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "pagination controls visible", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".pagination"))
      |> assert_has(css(".page-info"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can navigate to next page", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".pagination .next-page"))
      |> assert_has(css(".current-page", text: "2"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can change page size", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".page-size-select"))
      |> click(css(".page-size-option[data-size='50']"))
    end

    @tag :authenticated
    test "shows total count", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".total-count"))
    end
  end

  describe "Data Tables - Row Selection" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "checkbox selects row", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("tbody tr:first-child .row-checkbox"))
      |> assert_has(css("tbody tr:first-child.selected"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "header checkbox selects all", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("thead .select-all-checkbox"))
      |> assert_has(css("tbody tr.selected", count: :any))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "selection count displayed", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("tbody tr:first-child .row-checkbox"))
      |> click(css("tbody tr:nth-child(2) .row-checkbox"))
      |> assert_has(css(".selection-count", text: "2"))
    end
  end

  describe "Data Tables - Bulk Actions" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "bulk actions appear with selection", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("tbody tr:first-child .row-checkbox"))
      |> assert_has(css(".bulk-actions"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can bulk delete", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("thead .select-all-checkbox"))
      |> click(css(".bulk-delete-button"))
      |> assert_has(css(".confirmation-modal"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can bulk export", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("thead .select-all-checkbox"))
      |> click(css(".bulk-export-button"))
      |> assert_has(css(".export-modal"))
    end
  end

  describe "Data Tables - Column Customization" do
    @tag :authenticated
    test "column visibility toggle", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".column-settings-button"))
      |> assert_has(css(".column-visibility-menu"))
    end

    @tag :authenticated
    test "can hide column", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".column-settings-button"))
      |> click(css(".column-toggle[data-column='priority']"))
      |> assert_element_not_present(css("th[data-column='priority']"))
    end

    @tag :authenticated
    test "column order remembered", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".column-settings-button"))
      |> click(css(".column-toggle[data-column='priority']"))
      |> visit("/dashboard")
      |> visit("/investigations")
      |> assert_element_not_present(css("th[data-column='priority']"))
    end
  end
end
