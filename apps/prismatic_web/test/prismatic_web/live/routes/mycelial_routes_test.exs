defmodule PrismaticWeb.Live.Routes.MycelialRoutesTest do
  @moduledoc """
  Route mount tests for Mycelial system pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /mycelial/dashboard mounts successfully", %{conn: conn} do
    result = live(conn, "/mycelial/dashboard")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /mycelial/network mounts successfully", %{conn: conn} do
    result = live(conn, "/mycelial/network")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /mycelial/bridge mounts successfully", %{conn: conn} do
    result = live(conn, "/mycelial/bridge")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /mycelial/living mounts successfully", %{conn: conn} do
    result = live(conn, "/mycelial/living")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
