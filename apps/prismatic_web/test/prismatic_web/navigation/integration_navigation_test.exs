defmodule PrismaticWeb.Navigation.IntegrationNavigationTest do
  @moduledoc """
  Integration tests for navigation component interactions.
  Tests cross-component behavior: navbar + sidebar + breadcrumbs.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  describe "navbar and sidebar coexistence" do
    test "both navbar and sidebar render on hub pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "<nav"
      assert html =~ ~s(id="sidebar-navigation")
    end

    test "navbar fixed at top, sidebar below it", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "fixed top-0 z-50"
      assert html =~ "fixed top-16 left-0 z-40"
    end
  end

  describe "cross-domain navigation consistency" do
    test "sidebar sections consistent across Investigate routes", %{conn: conn} do
      routes = ["/hub/dashboard", "/hub/dd/cases"]

      for route <- routes do
        case live(conn, route) do
          {:ok, _view, html} ->
            assert html =~ "Investigate"
            assert html =~ "Monitor"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "MCP status integration" do
    test "MCP indicator renders in navbar", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "MCP Status"
      assert html =~ ~s(href="/hub/mcp")
    end
  end

  describe "version badge integration" do
    test "version badge links to changelog", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "View changelog"
      assert html =~ ~s(href="/hub/commits")
    end
  end

  describe "GitHub link integration" do
    test "GitHub link present with external target", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "github.com/korczis/prismatic-platform"
      assert html =~ ~s(target="_blank")
    end
  end
end
