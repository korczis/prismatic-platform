defmodule PrismaticWeb.DevTools.PlaceholdersTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "Docs placeholder" do
    test "renders docs page", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dev/docs")

      assert html =~ "Documentation Browser"
      assert html =~ "Phase 2"
      assert has_element?(view, "h1", "Documentation Browser")
    end

    test "shows breadcrumb", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/docs")

      assert html =~ "Dev Tools"
      assert html =~ "Documentation"
    end

    test "shows mix docs instruction", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/docs")

      assert html =~ "mix docs"
    end
  end

  describe "Tests placeholder" do
    test "renders tests page", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dev/tests")

      assert html =~ "Test Dashboard"
      assert html =~ "Phase 2"
      assert has_element?(view, "h1", "Test Dashboard")
    end

    test "shows breadcrumb", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/tests")

      assert html =~ "Dev Tools"
      assert html =~ "Tests"
    end

    test "shows mix test instruction", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/tests")

      assert html =~ "mix test"
    end
  end

  describe "Benchmarks placeholder" do
    test "renders benchmarks page", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dev/benchmarks")

      assert html =~ "Performance Benchmarks"
      assert html =~ "Phase 3"
      assert has_element?(view, "h1", "Performance Benchmarks")
    end

    test "shows breadcrumb", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/benchmarks")

      assert html =~ "Dev Tools"
      assert html =~ "Benchmarks"
    end

    test "shows mix bench instruction", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/benchmarks")

      assert html =~ "mix bench"
    end
  end
end
