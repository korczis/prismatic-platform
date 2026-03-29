defmodule PrismaticWeb.Navigation.RegressionNavigationTest do
  @moduledoc """
  Regression tests for navigation bugs that were previously fixed.
  Each test documents a specific bug and verifies it stays fixed.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  describe "sidebar drawer toggle regression" do
    test "sidebar toggle button exists with correct data attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ ~s(data-drawer-toggle="sidebar-navigation")
      assert html =~ ~s(data-drawer-target="sidebar-navigation")
    end

    test "sidebar uses fixed positioning with correct height", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ "fixed top-16 left-0"
      assert html =~ "w-64"
    end
  end

  describe "auth state preservation regression" do
    test "authenticated user stays signed in across navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")
      assert html =~ "Sign out"
      refute html =~ "Sign In"
    end
  end

  describe "ARIA accessibility regression" do
    test "navbar has Main navigation aria-label", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")
      assert html =~ ~s(aria-label="Main navigation")
    end

    test "sidebar has Sidebar aria-label", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")
      assert html =~ ~s(aria-label="Sidebar")
    end

    test "dropdown toggles have aria-controls", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")
      assert html =~ ~s(aria-controls="sidebar-)
    end
  end

  describe "dark mode regression" do
    test "page uses dark theme classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")
      assert html =~ "bg-gray-950"
    end
  end

  describe "responsive navigation regression" do
    test "sidebar hidden on mobile by default", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")
      assert html =~ "-translate-x-full sm:translate-x-0"
    end

    test "main content offset by sidebar width", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")
      assert html =~ "sm:ml-64"
    end
  end
end
