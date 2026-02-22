defmodule PrismaticWeb.Live.Routes.SettingsRoutesTest do
  @moduledoc """
  Route mount tests for settings and configuration pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /settings/system mounts successfully", %{conn: conn} do
    result = live(conn, "/settings/system")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /settings/users mounts successfully", %{conn: conn} do
    result = live(conn, "/settings/users")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /settings/security mounts successfully", %{conn: conn} do
    result = live(conn, "/settings/security")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /settings/llm-providers mounts successfully", %{conn: conn} do
    result = live(conn, "/settings/llm-providers")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /routes/status mounts successfully", %{conn: conn} do
    result = live(conn, "/routes/status")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
