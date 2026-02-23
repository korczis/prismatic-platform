defmodule PrismaticWeb.ArcherSupreme.QualityGatesComprehensiveTest do
  @moduledoc """
  Comprehensive cross-cutting tests for all Archer Supreme LiveViews.

  Verifies all 10 routes mount successfully, use consistent dark theming,
  have responsive CSS classes, and respond within performance limits.
  Verified against actual router.ex routes under /hub scope.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  @archer_supreme_routes [
    {"/hub/archer-supreme", "Mission Orchestration"},
    {"/hub/archer-supreme/mission-orchestration", "Mission Orchestration"},
    {"/hub/archer-supreme/multi-agent-coordination", "Multi-Agent Coordination"},
    {"/hub/archer-supreme/crisis-management", "Crisis Management"},
    {"/hub/archer-supreme/risk-matrix", "Risk Matrix"},
    {"/hub/archer-supreme/quality-gates", "Quality Gates"},
    {"/hub/archer-supreme/optimization", "Optimization"},
    {"/hub/archer-supreme/osint", "OSINT"},
    {"/hub/archer-supreme/storage", "Storage"},
    {"/hub/archer-supreme/strategic-planning", "Strategic Planning"}
  ]

  describe "all Archer Supreme pages mount successfully" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} at #{route} mounts and renders content", %{conn: conn} do
        {:ok, _view, html} = live(conn, unquote(route))

        # Every page should render some content without crashing
        assert is_binary(html)
        assert String.length(html) > 100
      end
    end
  end

  describe "consistent dark theme across all pages" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} uses bg-gray-950 dark theme", %{conn: conn} do
        {:ok, _view, html} = live(conn, unquote(route))

        assert html =~ "bg-gray-950",
               "#{unquote(name)} at #{unquote(route)} should use bg-gray-950 dark theme"
      end
    end
  end

  describe "responsive design across all pages" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} has responsive CSS breakpoint classes", %{conn: conn} do
        {:ok, _view, html} = live(conn, unquote(route))

        has_responsive = html =~ "sm:" or html =~ "md:" or html =~ "lg:" or html =~ "xl:"

        assert has_responsive,
               "#{unquote(name)} at #{unquote(route)} should have responsive CSS breakpoint classes"
      end
    end
  end

  describe "breadcrumb navigation across all pages" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} has breadcrumb with ARCHER SUPREME", %{conn: conn} do
        {:ok, _view, html} = live(conn, unquote(route))

        assert html =~ "ARCHER SUPREME",
               "#{unquote(name)} should include ARCHER SUPREME in breadcrumbs"
      end
    end
  end

  describe "accessibility across all pages" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} has aria attributes", %{conn: conn} do
        {:ok, _view, html} = live(conn, unquote(route))

        assert html =~ "aria-",
               "#{unquote(name)} should have aria attributes for accessibility"
      end
    end
  end

  describe "page load performance" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} loads within 500ms", %{conn: conn} do
        start_time = System.monotonic_time(:millisecond)
        {:ok, _view, _html} = live(conn, unquote(route))
        load_time = System.monotonic_time(:millisecond) - start_time

        assert load_time < 500,
               "#{unquote(name)} at #{unquote(route)} took #{load_time}ms, expected < 500ms"
      end
    end
  end

  describe "consistent container layout" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} uses max-w-7xl container", %{conn: conn} do
        {:ok, _view, html} = live(conn, unquote(route))

        assert html =~ "max-w-7xl",
               "#{unquote(name)} should use max-w-7xl container width"
      end
    end
  end
end
