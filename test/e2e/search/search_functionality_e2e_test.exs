defmodule PrismaticWeb.E2E.SearchFunctionalityTest do
  @moduledoc """
  Comprehensive E2E tests for Search functionality across the platform.

  Tests cover:
  - Global search
  - Entity-specific search
  - Search suggestions
  - Search filters
  - Search results display
  - Recent searches
  - Advanced search

  ## Test Categories
  - **Global**: Platform-wide search
  - **Entity**: Investigations, agents, reports
  - **Filters**: Type, date, status
  - **Results**: Display, pagination, sorting
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :search

  describe "Search - Global Search" do
    @tag :authenticated
    test "global search accessible from header", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".global-search-input"))
    end

    @tag :authenticated
    test "search opens with keyboard shortcut", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:command, :k])
      |> assert_has(css(".search-modal"))
    end

    @tag :authenticated
    test "search input receives focus", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> assert_has(css(".search-modal input:focus"))
    end

    @tag :authenticated
    test "shows recent searches on focus", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> assert_has(css(".recent-searches"))
    end

    @tag :authenticated
    test "can close search with escape", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> assert_has(css(".search-modal"))
      |> send_keys([:escape])
      |> assert_element_not_present(css(".search-modal"))
    end
  end

  describe "Search - Query Input" do
    @tag :authenticated
    test "shows suggestions while typing", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "invest")
      |> assert_has(css(".search-suggestions"))
    end

    @tag :authenticated
    test "suggestions update with each keystroke", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "inv")
      |> assert_has(css(".suggestion-item"))
      |> fill_in(css(".search-input"), with: "inves")
      |> assert_has(css(".suggestion-item"))
    end

    @tag :authenticated
    test "can select suggestion with keyboard", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "invest")
      |> send_keys([:arrow_down])
      |> assert_has(css(".suggestion-item.highlighted"))
      |> send_keys([:enter])
    end

    @tag :authenticated
    test "can select suggestion with click", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "invest")
      |> click(css(".suggestion-item:first-child"))
    end

    @tag :authenticated
    test "minimum query length enforced", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "ab")
      |> assert_has(css(".search-hint", text: "Enter at least 3 characters"))
    end
  end

  describe "Search - Results Display" do
    @tag :authenticated
    @tag :fixtures, [:investigations, :agents]
    test "results grouped by type", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "test")
      |> send_keys([:enter])
      |> assert_has(css(".result-group[data-type='investigations']"))
      |> assert_has(css(".result-group[data-type='agents']"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "results show preview info", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "investigation")
      |> send_keys([:enter])
      |> assert_has(css(".result-item .result-title"))
      |> assert_has(css(".result-item .result-preview"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "results highlight matching terms", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "investigation")
      |> send_keys([:enter])
      |> assert_has(css(".result-item mark"))
    end

    @tag :authenticated
    test "no results message shown", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "xyznonexistent123")
      |> send_keys([:enter])
      |> assert_has(css(".no-results-message"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "result count displayed", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "test")
      |> send_keys([:enter])
      |> assert_has(css(".result-count"))
    end
  end

  describe "Search - Filters" do
    @tag :authenticated
    test "type filter available", %{session: session} do
      session
      |> visit("/search?q=test")
      |> assert_has(css(".filter-type"))
      |> click(css(".filter-type"))
      |> assert_has(css(".filter-option[data-type='investigations']"))
      |> assert_has(css(".filter-option[data-type='agents']"))
      |> assert_has(css(".filter-option[data-type='reports']"))
    end

    @tag :authenticated
    test "date range filter", %{session: session} do
      session
      |> visit("/search?q=test")
      |> assert_has(css(".filter-date"))
      |> click(css(".filter-date"))
      |> assert_has(css(".date-range-picker"))
    end

    @tag :authenticated
    test "status filter for investigations", %{session: session} do
      session
      |> visit("/search?q=test&type=investigations")
      |> assert_has(css(".filter-status"))
      |> click(css(".filter-status"))
      |> assert_has(css(".filter-option[data-status='completed']"))
      |> assert_has(css(".filter-option[data-status='in_progress']"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "filters update results", %{session: session} do
      session
      |> visit("/search?q=test")
      |> click(css(".filter-type"))
      |> click(css(".filter-option[data-type='investigations']"))
      |> assert_has(css(".result-item[data-type='investigation']"))
      |> assert_element_not_present(css(".result-item[data-type='agent']"))
    end

    @tag :authenticated
    test "active filters shown as chips", %{session: session} do
      session
      |> visit("/search?q=test&type=investigations")
      |> assert_has(css(".filter-chip[data-filter='type']"))
    end

    @tag :authenticated
    test "can remove filter by clicking chip", %{session: session} do
      session
      |> visit("/search?q=test&type=investigations")
      |> assert_has(css(".filter-chip"))
      |> click(css(".filter-chip .remove-filter"))
      |> assert_element_not_present(css(".filter-chip[data-filter='type']"))
    end

    @tag :authenticated
    test "clear all filters button", %{session: session} do
      session
      |> visit("/search?q=test&type=investigations&status=completed")
      |> assert_has(css(".filter-chip", count: 2))
      |> click(css(".clear-filters-button"))
      |> assert_element_not_present(css(".filter-chip"))
    end
  end

  describe "Search - Sorting" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "sort options available", %{session: session} do
      session
      |> visit("/search?q=test")
      |> assert_has(css(".sort-select"))
      |> click(css(".sort-select"))
      |> assert_has(css(".sort-option[data-sort='relevance']"))
      |> assert_has(css(".sort-option[data-sort='date']"))
      |> assert_has(css(".sort-option[data-sort='name']"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "default sort is relevance", %{session: session} do
      session
      |> visit("/search?q=test")
      |> assert_has(css(".sort-select", text: "Relevance"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "changing sort updates results", %{session: session} do
      session
      |> visit("/search?q=test")
      |> click(css(".sort-select"))
      |> click(css(".sort-option[data-sort='date']"))
      |> assert_has(css(".result-item"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "sort direction toggle", %{session: session} do
      session
      |> visit("/search?q=test&sort=date")
      |> assert_has(css(".sort-direction"))
      |> click(css(".sort-direction"))
      |> assert_has(css(".sort-direction.ascending"))
    end
  end

  describe "Search - Pagination" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "pagination shown for many results", %{session: session} do
      session
      |> visit("/search?q=test")
      |> assert_has(css(".pagination"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can navigate to next page", %{session: session} do
      session
      |> visit("/search?q=test")
      |> click(css(".pagination .next-page"))
      |> assert_has(css(".pagination .current-page", text: "2"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can navigate to specific page", %{session: session} do
      session
      |> visit("/search?q=test")
      |> click(css(".pagination .page-number[data-page='3']"))
      |> assert_has(css(".pagination .current-page", text: "3"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "results per page selector", %{session: session} do
      session
      |> visit("/search?q=test")
      |> assert_has(css(".per-page-select"))
      |> click(css(".per-page-select"))
      |> click(css(".per-page-option[data-value='50']"))
    end
  end

  describe "Search - Recent and Saved" do
    @tag :authenticated
    test "recent searches saved", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "my search query")
      |> send_keys([:enter])
      |> click(css(".global-search-input"))
      |> assert_has(css(".recent-searches"))
      |> assert_has(css(".recent-search-item", text: "my search query"))
    end

    @tag :authenticated
    test "can clear recent searches", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> click(css(".clear-recent-button"))
      |> assert_element_not_present(css(".recent-search-item"))
    end

    @tag :authenticated
    test "can save search", %{session: session} do
      session
      |> visit("/search?q=important search")
      |> click(css(".save-search-button"))
      |> assert_has(css(".save-search-modal"))
      |> fill_in(css("#search-name"), with: "My Important Search")
      |> click(css(".confirm-save-button"))
      |> assert_has(css(".alert-success", text: "Search saved"))
    end

    @tag :authenticated
    test "can access saved searches", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> click(css(".saved-searches-tab"))
      |> assert_has(css(".saved-search-item"))
    end

    @tag :authenticated
    test "can delete saved search", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> click(css(".saved-searches-tab"))
      |> click(css(".saved-search-item:first-child .delete-button"))
      |> assert_has(css(".confirm-delete-modal"))
      |> click(css(".confirm-delete-button"))
    end
  end

  describe "Search - Advanced Search" do
    @tag :authenticated
    test "advanced search link available", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> assert_has(css(".advanced-search-link"))
    end

    @tag :authenticated
    test "advanced search form", %{session: session} do
      session
      |> visit("/search/advanced")
      |> assert_has(css("#keywords-input"))
      |> assert_has(css("#exact-phrase-input"))
      |> assert_has(css("#exclude-words-input"))
      |> assert_has(css("#date-from"))
      |> assert_has(css("#date-to"))
    end

    @tag :authenticated
    test "advanced search operators", %{session: session} do
      session
      |> visit("/search/advanced")
      |> fill_in(css("#keywords-input"), with: "investigation")
      |> fill_in(css("#exact-phrase-input"), with: "test company")
      |> fill_in(css("#exclude-words-input"), with: "draft")
      |> click(css(".search-button"))
      |> assert_path("/search")
    end

    @tag :authenticated
    test "field-specific search", %{session: session} do
      session
      |> visit("/search/advanced")
      |> click(css(".field-select"))
      |> click(css(".field-option[data-field='title']"))
      |> fill_in(css("#field-value-input"), with: "important")
      |> click(css(".add-field-button"))
      |> assert_has(css(".field-condition"))
    end
  end

  describe "Search - Entity-Specific" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "investigation search", %{session: session} do
      session
      |> visit("/investigations")
      |> fill_in(css(".search-input"), with: "test@example.com")
      |> send_keys([:enter])
      |> assert_has(css(".investigation-row"))
    end

    @tag :authenticated
    test "agent search", %{session: session} do
      session
      |> visit("/agent-registry")
      |> fill_in(css(".search-input"), with: "analyst")
      |> send_keys([:enter])
      |> assert_has(css(".agent-card"))
    end

    @tag :authenticated
    @tag :fixtures, [:reports]
    test "report search", %{session: session} do
      session
      |> visit("/reports")
      |> fill_in(css(".search-input"), with: "quarterly")
      |> send_keys([:enter])
      |> assert_has(css(".report-item"))
    end
  end

  describe "Search - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "search modal has proper ARIA", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> assert_has(css(".search-modal[role='dialog']"))
      |> assert_has(css(".search-modal[aria-label]"))
    end

    @tag :authenticated
    @tag :a11y
    test "search input has accessible label", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> assert_has(css(".search-input[aria-label]"))
    end

    @tag :authenticated
    @tag :a11y
    test "results announced to screen readers", %{session: session} do
      session
      |> visit("/search?q=test")
      |> assert_has(css("[aria-live='polite']"))
    end

    @tag :authenticated
    @tag :a11y
    test "keyboard navigation through results", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".global-search-input"))
      |> fill_in(css(".search-input"), with: "test")
      |> send_keys([:arrow_down])
      |> assert_has(css(".result-item:focus, .suggestion-item:focus"))
    end
  end
end
