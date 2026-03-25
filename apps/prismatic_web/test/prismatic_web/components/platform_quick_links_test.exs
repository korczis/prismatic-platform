defmodule PrismaticWeb.Components.PlatformQuickLinksTest do
  @moduledoc """
  Tests for the platform quick links cross-navigation component.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "platform_quick_links/1" do
    test "renders all navigation sections on labs page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      assert html =~ "Labs"
      assert html =~ "Academy"
      assert html =~ "IDE"
      assert html =~ "DD"
      assert html =~ "LLM"
      assert html =~ "Agents"
      assert html =~ "Analytics"
      assert html =~ "Blackboard"
      assert html =~ "API"
    end

    test "renders navigation links with correct paths", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      assert html =~ "/labs"
      assert html =~ "/academy"
      assert html =~ "/ide-revamped"
      assert html =~ "/dd/cases"
      assert html =~ "/hub/agents"
      assert html =~ "/swaggerui"
    end

    test "marks active section correctly on labs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      # Labs page should have aria-current="page" on the Labs link
      assert html =~ "aria-current=\"page\""
    end

    test "renders quick links on academy page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/academy")

      assert html =~ "Platform Quick Links"
      assert html =~ "Labs"
      assert html =~ "Academy"
      assert html =~ "DD"
    end

    test "renders ARIA navigation landmark", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      assert html =~ "role=\"navigation\""
      assert html =~ "Platform Quick Links"
    end
  end
end
