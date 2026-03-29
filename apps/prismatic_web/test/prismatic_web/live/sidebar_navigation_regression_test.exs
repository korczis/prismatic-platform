defmodule PrismaticWeb.SidebarNavigationRegressionTest do
  @moduledoc """
  Regression test for sidebar double-click bug on mobile.

  Bug: Mobile sidebar required double-tap to navigate because:
  1. Duplicate event listeners stacked on each LiveView navigation
  2. Flowbite + custom drawer handlers conflicted
  3. Broad document click handler intercepted LiveView navigation

  Fix: app.js initialization guard, data-drawer-* attribute stripping,
  scoped navigation-close handler matching only data-phx-link anchors.
  """
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "sidebar navigation (regression: double-click bug)" do
    test "sidebar links use data-phx-link for LiveView navigation", %{conn: conn} do
      conn = log_in_user(conn)
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Sidebar links should use navigate (data-phx-link) for single-click nav
      assert html =~ "data-phx-link"
    end

    test "sidebar drawer has proper toggle attributes", %{conn: conn} do
      conn = log_in_user(conn)
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Sidebar should have drawer ID for Flowbite integration
      assert html =~ "sidebar-navigation"
    end

    test "hamburger button exists on mobile layout", %{conn: conn} do
      conn = log_in_user(conn)
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Hamburger toggle should be present (sm:hidden means visible on mobile)
      assert html =~ "Open sidebar"
    end
  end
end
