defmodule PrismaticWeb.Live.Routes.DashboardRoutesTest do
  @moduledoc """
  Route mount tests for dashboard and performance pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /dashboard mounts successfully", %{conn: conn} do
    result = live(conn, "/dashboard")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /performance mounts successfully", %{conn: conn} do
    result = live(conn, "/performance")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /dashboard/visitors mounts successfully", %{conn: conn} do
    result = live(conn, "/dashboard/visitors")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /revenue-dashboard mounts successfully", %{conn: conn} do
    result = live(conn, "/revenue-dashboard")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /app mounts successfully", %{conn: conn} do
    result = live(conn, "/app")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigate mounts successfully", %{conn: conn} do
    result = live(conn, "/investigate")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
