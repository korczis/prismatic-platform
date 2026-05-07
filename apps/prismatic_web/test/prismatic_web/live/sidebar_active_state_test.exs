defmodule PrismaticWeb.SidebarActiveStateTest do
  @moduledoc """
  Regression coverage for sidebar state after LiveView navigation.

  The sidebar must re-render with the current route so active items and expanded
  groups do not stay stale across in-session navigation.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  test "DD Cases route renders active cases navigation", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/hub/dd/cases")

    assert html =~ ~s(href="/hub/dd/cases")

    assert html =~ "border-red-500",
           "expected DD Cases sidebar entry to render with active styling"
  end

  test "Dashboard route does not keep stale DD Cases active state", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/hub/dashboard")

    assert html =~ ~s(href="/hub/dashboard")

    refute html =~
             ~s(href="/hub/dd/cases" class="flex items-center w-full p-2 pl-11 text-sm rounded-lg transition-all duration-200 text-white bg-white/10 font-medium border-l-2 border-red-500 -ml-px"),
           "expected DD Cases sublink to lose active styling outside the DD Cases route"
  end
end
