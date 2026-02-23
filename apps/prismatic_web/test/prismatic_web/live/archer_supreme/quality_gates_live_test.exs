defmodule PrismaticWeb.ArcherSupreme.QualityGatesLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.ArcherSupreme.QualityGatesLive LiveView.

  Tests mount, rendering, periodic updates, and actual rendered content
  based on the real LiveView implementation.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders quality gates dashboard with title", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      assert html =~ "Quality Gates Dashboard"
    end

    test "sets page title to Quality Gates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      assert page_title(view) =~ "Quality Gates"
    end

    test "displays quality score as percentage", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      # All 7 gates are :passed, so score = trunc(7/7 * 100) = 100
      assert html =~ "Quality Score"
      assert html =~ "100%"
    end

    test "renders all 7 quality gate names", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      assert html =~ "Compilation (dev)"
      assert html =~ "Compilation (test)"
      assert html =~ "Compilation (prod)"
      assert html =~ "Trait Compliance"
      assert html =~ "Dependencies"
      assert html =~ "Module Structure"
      assert html =~ "Ecosystem Readiness"
    end

    test "shows PASSED status badge for each gate", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      # All 7 gates show PASSED
      assert html =~ "PASSED"
    end

    test "shows gate durations in seconds", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      assert html =~ "Duration: 12.3s"
      assert html =~ "Duration: 11.8s"
      assert html =~ "Duration: 13.1s"
      assert html =~ "Duration: 2.4s"
      assert html =~ "Duration: 1.2s"
      assert html =~ "Duration: 0.8s"
      assert html =~ "Duration: 3.5s"
    end
  end

  describe "rendering structure" do
    test "uses dark theme with bg-gray-950", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      assert html =~ "bg-gray-950"
    end

    test "uses 3-column grid layout for gate cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      assert html =~ "lg:grid-cols-3"
    end

    test "renders green border on gate cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      assert html =~ "border-green-500"
    end

    test "renders quality score in large green text", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      assert html =~ "text-6xl"
      assert html =~ "text-green-600"
    end
  end

  describe "handle_info/2 - periodic updates" do
    test "handles :update_gates message without crashing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      # Simulate the periodic update message
      send(view.pid, :update_gates)

      # Should still render correctly after update
      html = render(view)
      assert html =~ "Quality Gates Dashboard"
      assert html =~ "PASSED"
    end

    test "continues displaying all gates after update", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/quality-gates")

      send(view.pid, :update_gates)

      html = render(view)
      assert html =~ "Compilation (dev)"
      assert html =~ "Ecosystem Readiness"
    end
  end
end
