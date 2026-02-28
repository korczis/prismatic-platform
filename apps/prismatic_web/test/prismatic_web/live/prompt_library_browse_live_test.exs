defmodule PrismaticWeb.PromptLibraryBrowseLiveTest do
  @moduledoc """
  Tests for PromptLibraryBrowseLive - browse, search, filter, paginate prompts.

  Tests cover:
  - Page rendering and initial state
  - Search events with debounce
  - Category, type, provider filter events
  - View mode toggling (table, grid, list)
  - Sort events (field selection, direction toggle)
  - Pagination events
  - Clear filters
  - Prompt selection (sidebar detail)
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # ---------------------------------------------------------------------------
  # Page Rendering
  # ---------------------------------------------------------------------------

  describe "GET /hub/prompts" do
    test "renders the prompt library page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts")

      assert html =~ "Prompt Library"
      assert html =~ "prompts"
    end

    test "has search input", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts")

      assert html =~ "Search prompts"
    end

    test "has category filter dropdown", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts")

      assert html =~ "All Categories"
    end

    test "has view mode toggle buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts")

      assert html =~ "hero-table-cells"
      assert html =~ "hero-squares-2x2"
      assert html =~ "hero-bars-3"
    end

    test "displays stats section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts")

      # Should show total count
      assert html =~ "Total"
    end

    test "has type filter", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts")

      assert html =~ "All Types"
    end

    test "has provider filter", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts")

      assert html =~ "All AI"
    end
  end

  # ---------------------------------------------------------------------------
  # Search Events
  # ---------------------------------------------------------------------------

  describe "search events" do
    test "handles search event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_keyup(view, "search", %{"value" => "osint"})
      assert is_binary(result)
    end

    test "handles empty search", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_keyup(view, "search", %{"value" => ""})
      assert is_binary(result)
    end

    test "handles clear_filters event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "clear_filters")
      assert is_binary(result)
    end
  end

  # ---------------------------------------------------------------------------
  # Filter Events
  # ---------------------------------------------------------------------------

  describe "filter events" do
    test "handles category filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_change(view, "filter_category", %{"category" => "system"})
      assert is_binary(result)
    end

    test "handles clearing category filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      # Set a category first
      render_change(view, "filter_category", %{"category" => "system"})

      # Then clear it
      result = render_change(view, "filter_category", %{"category" => ""})
      assert is_binary(result)
    end

    test "handles type filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_change(view, "filter_type", %{"type" => "template"})
      assert is_binary(result)
    end

    test "handles provider filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_change(view, "filter_provider", %{"provider" => "claude"})
      assert is_binary(result)
    end

    test "handles multiple filters simultaneously", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      render_change(view, "filter_category", %{"category" => "osint"})
      render_change(view, "filter_type", %{"type" => "system"})
      result = render_change(view, "filter_provider", %{"provider" => "any"})
      assert is_binary(result)
    end
  end

  # ---------------------------------------------------------------------------
  # View Mode Events
  # ---------------------------------------------------------------------------

  describe "view mode events" do
    test "switches to grid view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "set_view_mode", %{"mode" => "grid"})
      assert is_binary(result)
    end

    test "switches to list view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "set_view_mode", %{"mode" => "list"})
      assert is_binary(result)
    end

    test "switches to table view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "set_view_mode", %{"mode" => "table"})
      assert is_binary(result)
    end
  end

  # ---------------------------------------------------------------------------
  # Sort Events
  # ---------------------------------------------------------------------------

  describe "sort events" do
    test "handles sort by category", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "sort", %{"field" => "category"})
      assert is_binary(result)
    end

    test "handles sort by title", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "sort", %{"field" => "title"})
      assert is_binary(result)
    end

    test "handles sort by complexity", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "sort", %{"field" => "complexity"})
      assert is_binary(result)
    end

    test "handles sort by token_estimate", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "sort", %{"field" => "token_estimate"})
      assert is_binary(result)
    end

    test "handles toggle_sort_direction", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "toggle_sort_direction")
      assert is_binary(result)
    end

    test "handles change_sort_field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_change(view, "change_sort_field", %{"sort_field" => "complexity"})
      assert is_binary(result)
    end

    test "toggles sort direction on same field click", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      # Click title sort twice to toggle direction
      render_click(view, "sort", %{"field" => "title"})
      result = render_click(view, "sort", %{"field" => "title"})
      assert is_binary(result)
    end
  end

  # ---------------------------------------------------------------------------
  # Pagination Events
  # ---------------------------------------------------------------------------

  describe "pagination events" do
    test "handles page change to page 1", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "change_page", %{"page" => "1"})
      assert is_binary(result)
    end

    test "handles page change to page 2", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "change_page", %{"page" => "2"})
      assert is_binary(result)
    end
  end

  # ---------------------------------------------------------------------------
  # Prompt Selection (Sidebar)
  # ---------------------------------------------------------------------------

  describe "prompt selection" do
    test "handles select_prompt event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "select_prompt", %{"id" => "test-prompt"})
      assert is_binary(result)
    end

    test "handles close_detail event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "close_detail")
      assert is_binary(result)
    end
  end
end
