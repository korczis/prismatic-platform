defmodule PrismaticWeb.Live.Routes.AutoevolveRoutesTest do
  @moduledoc """
  Route mount tests for AutoEvolve and AutoHeal pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /autoevolve mounts successfully", %{conn: conn} do
    result = live(conn, "/autoevolve")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /autoevolve/:tab mounts with sample tab", %{conn: conn} do
    result = live(conn, "/autoevolve/overview")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /autoheal mounts successfully", %{conn: conn} do
    result = live(conn, "/autoheal")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /autoheal/:tab mounts with sample tab", %{conn: conn} do
    result = live(conn, "/autoheal/overview")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /validation mounts successfully", %{conn: conn} do
    result = live(conn, "/validation")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /validation/sessions mounts successfully", %{conn: conn} do
    result = live(conn, "/validation/sessions")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /validation/sessions/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/validation/sessions/session-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
