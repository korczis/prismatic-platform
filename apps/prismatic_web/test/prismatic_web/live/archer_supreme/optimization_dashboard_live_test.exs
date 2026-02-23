[38;2;248;248;242mdefmodule PrismaticWeb.ArcherSupreme.OptimizationDashboardLiveTest do[0m
[38;2;248;248;242m  @moduledoc """[0m
[38;2;248;248;242m  Tests for PrismaticWeb.ArcherSupreme.OptimizationDashboardLive.[0m

[38;2;248;248;242m  Validates mount behavior, page rendering, convergence metrics display,[0m
[38;2;248;248;242m  and active optimization cards with progress indicators.[0m
[38;2;248;248;242m  """[0m

[38;2;248;248;242m  use PrismaticWeb.ConnCase, async: false[0m

[38;2;248;248;242m  setup :register_and_log_in_user[0m

[38;2;248;248;242m  import Phoenix.LiveViewTest[0m

[38;2;248;248;242m  describe "mount/3" do[0m
[38;2;248;248;242m    test "renders optimization dashboard page", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "Optimization Dashboard"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "sets page title to Optimization Dashboard", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert view |> element("title") |> render() =~ "Optimization Dashboard"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "convergence metrics rendering" do[0m
[38;2;248;248;242m    test "displays all four convergence metric labels", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "Gradient Norm"[0m
[38;2;248;248;242m      assert html =~ "Function Change"[0m
[38;2;248;248;242m      assert html =~ "Parameter Change"[0m
[38;2;248;248;242m      assert html =~ "Iterations"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays convergence metrics section heading", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "Convergence Metrics"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows CONVERGED status", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "CONVERGED"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays iteration count of 142", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "142"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "renders convergence status with green styling", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "bg-green-500/10"[0m
[38;2;248;248;242m      assert html =~ "text-green-300"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "active optimizations rendering" do[0m
[38;2;248;248;242m    test "displays Gradient Descent optimization", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "Gradient Descent"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays Neural Network Tuning optimization", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "Neural Network Tuning"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays Statistical Model Fit optimization", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "Statistical Model Fit"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows progress percentages for all optimizations", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "85%"[0m
[38;2;248;248;242m      assert html =~ "60%"[0m
[38;2;248;248;242m      assert html =~ "95%"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows convergence percentages for optimizations", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      # Convergence values rendered as trunc(value * 100)%[0m
[38;2;248;248;242m      assert html =~ "Convergence: 92%"[0m
[38;2;248;248;242m      assert html =~ "Convergence: 78%"[0m
[38;2;248;248;242m      assert html =~ "Convergence: 98%"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "renders optimization type descriptions", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "Gradient optimization"[0m
[38;2;248;248;242m      assert html =~ "Hyperparameter tuning"[0m
[38;2;248;248;242m      assert html =~ "Statistical modeling"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "renders progress bars with blue color", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "bg-blue-600"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "layout and styling" do[0m
[38;2;248;248;242m    test "uses dark theme with bg-gray-950", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "bg-gray-950"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "uses glass-morphism card backgrounds", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "bg-white/[0.03]"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "uses responsive grid for convergence metrics", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/optimization")[0m

[38;2;248;248;242m      assert html =~ "md:grid-cols-4"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m
[38;2;248;248;242mend[0m
