defmodule PrismaticWeb.ArcherSupreme.OptimizationDashboardLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.ArcherSupreme.OptimizationDashboardLive.

  Validates mount behavior, page rendering, convergence metrics display,
  and active optimization cards with progress indicators.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders optimization dashboard page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "Optimization Dashboard"
    end

    test "sets page title to Optimization Dashboard", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert view |> element("title") |> render() =~ "Optimization Dashboard"
    end
  end

  describe "convergence metrics rendering" do
    test "displays all four convergence metric labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "Gradient Norm"
      assert html =~ "Function Change"
      assert html =~ "Parameter Change"
      assert html =~ "Iterations"
    end

    test "displays convergence metrics section heading", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "Convergence Metrics"
    end

    test "shows CONVERGED status", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "CONVERGED"
    end

    test "displays iteration count of 142", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "142"
    end

    test "renders convergence status with green styling", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "bg-green-500/10"
      assert html =~ "text-green-300"
    end
  end

  describe "active optimizations rendering" do
    test "displays Gradient Descent optimization", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "Gradient Descent"
    end

    test "displays Neural Network Tuning optimization", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "Neural Network Tuning"
    end

    test "displays Statistical Model Fit optimization", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "Statistical Model Fit"
    end

    test "shows progress percentages for all optimizations", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "85%"
      assert html =~ "60%"
      assert html =~ "95%"
    end

    test "shows convergence percentages for optimizations", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      # Convergence values rendered as trunc(value * 100)%
      assert html =~ "Convergence: 92%"
      assert html =~ "Convergence: 78%"
      assert html =~ "Convergence: 98%"
    end

    test "renders optimization type descriptions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "Gradient optimization"
      assert html =~ "Hyperparameter tuning"
      assert html =~ "Statistical modeling"
    end

    test "renders progress bars with blue color", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "bg-blue-600"
    end
  end

  describe "layout and styling" do
    test "uses dark theme with bg-gray-950", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "bg-gray-950"
    end

    test "uses glass-morphism card backgrounds", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "bg-white/[0.03]"
    end

    test "uses responsive grid for convergence metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")

      assert html =~ "md:grid-cols-4"
    end
  end
end
