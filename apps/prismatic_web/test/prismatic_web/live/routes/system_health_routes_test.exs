defmodule PrismaticWeb.Live.Routes.SystemHealthRoutesTest do
  @moduledoc """
  Route mount tests for system health and chaos pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /system/cpu mounts successfully", %{conn: conn} do
    result = live(conn, "/system/cpu")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /system/memory mounts successfully", %{conn: conn} do
    result = live(conn, "/system/memory")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /system/storage mounts successfully", %{conn: conn} do
    result = live(conn, "/system/storage")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /system/chaos mounts successfully", %{conn: conn} do
    result = live(conn, "/system/chaos")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /system/command-center mounts successfully", %{conn: conn} do
    result = live(conn, "/system/command-center")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /system/mirror mounts successfully", %{conn: conn} do
    result = live(conn, "/system/mirror")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /system-health-panel mounts successfully", %{conn: conn} do
    result = live(conn, "/system-health-panel")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /health-dashboard mounts successfully", %{conn: conn} do
    result = live(conn, "/health-dashboard")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
