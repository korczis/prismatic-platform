defmodule PrismaticWeb.Ops.OpsLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  import PrismaticWeb.OpsFixtures

  describe "Ops Dashboard" do
    test "displays operations dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ops")
      assert html =~ "Operations Dashboard"
    end

    test "displays empty state when no operations", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ops")
      assert html =~ "No operations yet"
    end
  end
end
