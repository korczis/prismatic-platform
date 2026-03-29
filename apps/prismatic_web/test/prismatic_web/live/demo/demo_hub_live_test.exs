defmodule PrismaticWeb.Demo.DemoHubLiveTest do
  @moduledoc """
  Tests for the public demo hub landing page.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders demo hub page", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/demo")

    assert html =~ "Prismatic Platform"
    assert html =~ "Decision Infrastructure Demo"
    assert html =~ "DEMO MODE"
  end

  test "shows all demo flow cards", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/demo")

    assert html =~ "Email OSINT Investigation"
    assert html =~ "Company Due Diligence"
    assert html =~ "Agent Decision Process"
    assert html =~ "Decision Trace Explorer"
    assert html =~ "Platform Architecture"
    assert html =~ "System Health"
  end

  test "shows what is visible vs protected", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/demo")

    assert html =~ "Visible"
    assert html =~ "Protected"
    assert html =~ "decision traces"
    assert html =~ "API keys, credentials"
  end
end
