defmodule PrismaticWeb.Navigation.ComprehensiveNavigationTest do
  @moduledoc """
  Comprehensive navigation tests covering dropdown groups, role-based access,
  and navigation element rendering across the main navbar.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  describe "navbar dropdown groups" do
    test "Platform dropdown renders with key items", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "Platform"
      assert html =~ "Due Diligence"
      assert html =~ "OSINT"
    end

    test "Developers dropdown renders with key items", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "Developers"
      assert html =~ "Agents"
      assert html =~ "API Reference"
    end

    test "Learn dropdown renders with key items", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "Learn"
      assert html =~ "Academy"
      assert html =~ "Glossary"
    end

    test "System dropdown renders with key items", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "System"
    end
  end

  describe "sidebar navigation" do
    test "five sidebar sections render", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "Investigate"
      assert html =~ "Monitor"
      assert html =~ "Decide"
      assert html =~ "Learn"
      assert html =~ "System"
    end

    test "sidebar contains key navigation links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ ~s(href="/hub/dashboard")
      assert html =~ ~s(href="/hub/dd/investigate")
      assert html =~ ~s(href="/hub/agents")
      assert html =~ ~s(href="/hub/glossary")
    end
  end

  describe "navigation accessibility" do
    test "navbar has proper ARIA landmarks", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ ~s(aria-label="Main navigation")
      assert html =~ ~s(aria-label="Sidebar")
    end

    test "dropdown toggles have aria-expanded", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ ~s(aria-expanded)
    end
  end

  describe "mobile navigation" do
    test "sidebar hamburger toggle exists", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ ~s(data-drawer-toggle="sidebar-navigation")
      assert html =~ "Open sidebar"
    end

    test "mobile menu toggle exists", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "Open main menu"
    end
  end

  describe "authenticated navigation elements" do
    test "sign out displayed for logged-in user", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "Sign out"
    end

    test "MCP status indicator present", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "MCP Status"
    end
  end
end
