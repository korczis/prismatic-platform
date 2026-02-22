defmodule PrismaticWeb.PromptLibraryBrowseLiveTest do
  @moduledoc """
  Tests for PromptLibraryBrowseLive - browse, search, filter, paginate prompts.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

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

    test "has category filter", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts")

      assert html =~ "All Categories"
    end

    test "has view mode toggle buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts")

      assert html =~ "hero-table-cells"
      assert html =~ "hero-squares-2x2"
      assert html =~ "hero-bars-3"
    end
  end

  describe "search events" do
    test "handles search event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_keyup(view, "search", %{"value" => "osint"})
      assert is_binary(result)
    end

    test "handles clear_filters event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "clear_filters")
      assert is_binary(result)
    end
  end

  describe "filter events" do
    test "handles category filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_change(view, "filter_category", %{"category" => "system"})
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
  end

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
  end

  describe "sort events" do
    test "handles sort by category", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "sort", %{"field" => "category"})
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
  end

  describe "pagination events" do
    test "handles page change", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/prompts")

      result = render_click(view, "change_page", %{"page" => "1"})
      assert is_binary(result)
    end
  end
end
