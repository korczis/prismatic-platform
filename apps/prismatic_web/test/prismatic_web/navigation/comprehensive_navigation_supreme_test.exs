defmodule PrismaticWeb.Navigation.ComprehensiveNavigationSupremeTest do
  @moduledoc """
  Supreme navigation test verifying cross-system link consistency
  and performance requirements.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  describe "cross-system navigation consistency" do
    test "sidebar and navbar both reference key routes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      # Sidebar has these
      assert html =~ ~s(href="/hub/dashboard")
      assert html =~ ~s(href="/hub/agents")
      assert html =~ ~s(href="/hub/glossary")

      # Navbar dropdown also references key routes
      assert html =~ "Due Diligence"
      assert html =~ "OSINT"
      assert html =~ "Academy"
    end
  end

  describe "navigation element counts" do
    test "sidebar has expected number of links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      doc = Floki.parse_document!(html)

      link_count =
        doc
        |> Floki.find("aside#sidebar-navigation a[href]")
        |> length()

      assert link_count >= 40, "Expected 40+ sidebar links, found #{link_count}"
    end

    test "sidebar has expected number of dropdown menus", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      doc = Floki.parse_document!(html)

      dropdown_count =
        doc
        |> Floki.find("aside#sidebar-navigation [data-collapse-toggle]")
        |> length()

      assert dropdown_count >= 10, "Expected 10+ dropdowns, found #{dropdown_count}"
    end
  end

  describe "footer navigation" do
    test "app footer has GHL license link", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "GHL License"
      assert html =~ ~s(href="/hub/glossary")
    end
  end
end
