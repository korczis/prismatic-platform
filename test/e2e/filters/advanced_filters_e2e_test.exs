defmodule PrismaticWeb.E2E.AdvancedFiltersTest do
  @moduledoc """
  Comprehensive E2E tests for Advanced Filtering functionality.

  Tests cover:
  - Filter panel
  - Multi-select filters
  - Date range filters
  - Numeric range filters
  - Saved filter presets
  - Filter combinations
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :filters

  describe "Advanced Filters - Panel" do
    @tag :authenticated
    test "filter panel opens", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> assert_has(css(".filter-panel"))
    end

    @tag :authenticated
    test "filter categories visible", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> assert_has(css(".filter-category[data-category='status']"))
      |> assert_has(css(".filter-category[data-category='priority']"))
      |> assert_has(css(".filter-category[data-category='date']"))
    end

    @tag :authenticated
    test "filter panel closes", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".close-filters-button"))
      |> assert_element_not_present(css(".filter-panel"))
    end
  end

  describe "Advanced Filters - Multi-Select" do
    @tag :authenticated
    test "multi-select filter available", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> assert_has(css(".multi-select-filter"))
    end

    @tag :authenticated
    test "can select multiple values", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".filter-option[data-value='pending']"))
      |> click(css(".filter-option[data-value='in_progress']"))
      |> assert_has(css(".filter-option.selected", count: 2))
    end

    @tag :authenticated
    test "selected values shown as tags", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".filter-option[data-value='pending']"))
      |> assert_has(css(".selected-filter-tag", text: "Pending"))
    end

    @tag :authenticated
    test "can remove selected value", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".filter-option[data-value='pending']"))
      |> click(css(".selected-filter-tag .remove-button"))
      |> assert_element_not_present(css(".filter-option[data-value='pending'].selected"))
    end
  end

  describe "Advanced Filters - Date Range" do
    @tag :authenticated
    test "date range picker visible", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> assert_has(css(".date-range-filter"))
    end

    @tag :authenticated
    test "preset date ranges available", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".date-range-filter"))
      |> assert_has(css(".preset-range[data-preset='today']"))
      |> assert_has(css(".preset-range[data-preset='last7days']"))
      |> assert_has(css(".preset-range[data-preset='last30days']"))
    end

    @tag :authenticated
    test "custom date range selection", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".date-range-filter"))
      |> fill_in(css("#date-from"), with: "2025-11-01")
      |> fill_in(css("#date-to"), with: "2025-11-30")
      |> click(css(".apply-date-range"))
      |> assert_has(css(".date-range-active"))
    end

    @tag :authenticated
    test "date validation prevents invalid range", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".date-range-filter"))
      |> fill_in(css("#date-from"), with: "2025-12-01")
      |> fill_in(css("#date-to"), with: "2025-11-01")
      |> click(css(".apply-date-range"))
      |> assert_has(css(".date-error"))
    end
  end

  describe "Advanced Filters - Numeric Range" do
    @tag :authenticated
    test "numeric range slider visible", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> click(css(".advanced-filters-button"))
      |> assert_has(css(".numeric-range-filter"))
    end

    @tag :authenticated
    test "can set min/max values", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> click(css(".advanced-filters-button"))
      |> fill_in(css("#min-value"), with: "100")
      |> fill_in(css("#max-value"), with: "1000")
      |> assert_has(css(".range-applied"))
    end
  end

  describe "Advanced Filters - Saved Presets" do
    @tag :authenticated
    test "save filter preset button", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".filter-option[data-value='high']"))
      |> assert_has(css(".save-preset-button"))
    end

    @tag :authenticated
    test "save preset modal", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".filter-option[data-value='high']"))
      |> click(css(".save-preset-button"))
      |> assert_has(css(".save-preset-modal"))
      |> fill_in(css("#preset-name"), with: "High Priority")
      |> click(css(".save-button"))
      |> assert_has(css(".preset-saved"))
    end

    @tag :authenticated
    test "load saved preset", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".saved-presets-dropdown"))
      |> click(css(".preset-option:first-child"))
      |> assert_has(css(".filter-option.selected"))
    end

    @tag :authenticated
    test "delete saved preset", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".saved-presets-dropdown"))
      |> click(css(".preset-option:first-child .delete-preset"))
      |> assert_has(css(".confirm-delete-modal"))
    end
  end

  describe "Advanced Filters - Application" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "apply filters updates results", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".filter-option[data-value='completed']"))
      |> click(css(".apply-filters-button"))
      |> assert_has(css(".investigation-row"))
    end

    @tag :authenticated
    test "active filters shown as chips", %{session: session} do
      session
      |> visit("/investigations?status=completed")
      |> assert_has(css(".active-filter-chip"))
    end

    @tag :authenticated
    test "reset all filters", %{session: session} do
      session
      |> visit("/investigations?status=completed&priority=high")
      |> click(css(".reset-all-filters"))
      |> assert_element_not_present(css(".active-filter-chip"))
    end

    @tag :authenticated
    test "URL updates with filters", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".advanced-filters-button"))
      |> click(css(".filter-option[data-value='completed']"))
      |> click(css(".apply-filters-button"))
      |> execute_script("return window.location.search.includes('status=completed')")
    end
  end
end
