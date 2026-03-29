defmodule PrismaticWeb.Demo.DecisionTraceLiveTest do
  @moduledoc """
  Tests for the decision trace explorer LiveView.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders decision trace page", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/demo/decision-trace")

    assert html =~ "Decision Trace Explorer"
    assert html =~ "DEMO MODE"
  end

  test "shows scenario selector buttons", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/demo/decision-trace")

    assert html =~ "Email OSINT"
    assert html =~ "Company DD"
    assert html =~ "Agent Decision"
  end

  test "shows run simulation button", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/demo/decision-trace")

    assert html =~ "Run Simulation"
  end
end
