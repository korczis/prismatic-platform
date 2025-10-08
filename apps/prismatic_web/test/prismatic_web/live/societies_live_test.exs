defmodule PrismaticWeb.SocietiesLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "Societies Placeholder Page" do
    test "renders societies page successfully", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")

      assert html =~ "Agent Societies"
      assert html =~ "Hierarchical agent organizations"
      assert html =~ "Coming Online - Full Implementation Pending"
    end

    test "displays feature preview cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")

      assert html =~ "180+"
      assert html =~ "Total Agents"
      assert html =~ "15+"
      assert html =~ "Society Types"
      assert html =~ "Real-time"
      assert html =~ "Coordination"
    end

    test "shows TODO implementation notice", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")

      assert html =~ "Implementation Required"
      assert html =~ "societies management UI implementation"
    end

    test "has proper page title", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")

      assert html =~ "Agent Societies - Coordinated Intelligence"
    end
  end
end
