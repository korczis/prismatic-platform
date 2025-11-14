defmodule PrismaticIrPvmWebWeb.WorkflowLiveTest do
  use PrismaticIrPvmWebWeb.ConnCase

  import Phoenix.LiveViewTest

  test "GET /workflows", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/workflows")
    assert html =~ "IR Workflows"
  end
end
