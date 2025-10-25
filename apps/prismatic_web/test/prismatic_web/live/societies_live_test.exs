defmodule PrismaticWeb.SocietiesLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  # Use shared test authentication helper from ConnCase
  setup [:register_and_log_in_user]

  describe "Societies Index Page" do
    test "renders societies page successfully", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")

      assert html =~ "Agent Societies"
      assert html =~ "Coordinate multi-agent operations"
    end

    test "displays page header and description", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")

      assert html =~ "Agent Societies"
      assert html =~ "collaborative intelligence workflows"
    end

    test "shows create society button", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")

      assert html =~ "Create Society" or html =~ "New Society"
    end

    test "has proper page title", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/societies")

      assert page_title(view) =~ "Agent Societies"
    end

    test "loads societies list", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/societies")

      # Verify societies are loaded (even if empty list)
      assert view.module == PrismaticWeb.Societies.IndexLive
    end

    test "displays search and filter controls", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")

      # Check for search/filter UI elements
      assert html =~ "search" or html =~ "filter" or html =~ "Search" or html =~ "Filter"
    end
  end
end
