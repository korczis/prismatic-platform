defmodule PrismaticWeb.Live.Routes.LandingRoutesTest do
  @moduledoc """
  Route mount tests for landing and home pages.
  Verifies each route mounts or redirects without crashing.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET / mounts successfully", %{conn: conn} do
    result = live(conn, "/")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /home mounts successfully", %{conn: conn} do
    result = live(conn, "/home")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /old-landing mounts successfully", %{conn: conn} do
    result = live(conn, "/old-landing")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /landing-enhanced mounts successfully", %{conn: conn} do
    result = live(conn, "/landing-enhanced")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /catch mounts successfully", %{conn: conn} do
    result = live(conn, "/catch")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /contact mounts successfully", %{conn: conn} do
    result = live(conn, "/contact")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
