defmodule PrismaticWeb.ArcherSupreme.QualityGatesComprehensiveTest do
  @moduledoc """
  Comprehensive cross-cutting tests for all Archer Supreme LiveViews.
  Verifies all pages mount, use consistent theming, and respond within performance limits.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  @archer_supreme_routes [
    {"/hub/archer-supreme", "Index"},
    {"/hub/archer-supreme/mission-orchestration", "Mission Orchestration"},
    {"/hub/archer-supreme/multi-agent-coordination", "Multi-Agent Coordination"},
    {"/hub/archer-supreme/crisis-management", "Crisis Management"},
    {"/hub/archer-supreme/risk-matrix", "Risk Matrix"},
    {"/hub/archer-supreme/quality-gates", "Quality Gates"},
    {"/hub/archer-supreme/optimization", "Optimization"},
    {"/hub/archer-supreme/osint", "OSINT"},
    {"/hub/archer-supreme/storage", "Storage Operations"},
    {"/hub/archer-supreme/strategic-planning", "Strategic Planning"}
  ]

  describe "all Archer Supreme pages mount successfully" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} (#{route}) mounts", %{conn: conn} do
        {:ok, _view, html} = live(conn, unquote(route))

        assert html =~ "bg-gray-950"
      end
    end
  end

  describe "consistent dark theme across all pages" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} (#{route}) uses dark theme", %{conn: conn} do
        {:ok, _view, html} = live(conn, unquote(route))

        assert html =~ "bg-gray-950"
      end
    end
  end

  describe "responsive design across all pages" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} (#{route}) has responsive classes", %{conn: conn} do
        {:ok, _view, html} = live(conn, unquote(route))

        has_responsive = html =~ "sm:" or html =~ "md:" or html =~ "lg:" or html =~ "xl:"
        assert has_responsive, "#{unquote(name)} should have responsive CSS classes"
      end
    end
  end

  describe "page load performance" do
    for {route, name} <- @archer_supreme_routes do
      test "#{name} (#{route}) loads within 500ms", %{conn: conn} do
        start_time = System.monotonic_time(:millisecond)
        {:ok, _view, _html} = live(conn, unquote(route))
        load_time = System.monotonic_time(:millisecond) - start_time

        assert load_time < 500,
               "#{unquote(name)} took #{load_time}ms, expected < 500ms"
      end
    end
  end
end
