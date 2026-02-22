defmodule PrismaticWeb.Live.Routes.DeveloperPortalRoutesTest do
  @moduledoc """
  Route mount tests for Developer Portal & SDK pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /developers mounts successfully", %{conn: conn} do
    result = live(conn, "/developers")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /developers/:tab mounts with valid tabs", %{conn: conn} do
    tabs = ["overview", "api", "sdk", "docs"]

    for tab <- tabs do
      result = live(conn, "/developers/#{tab}")

      assert match?({:ok, _, _}, result) or
               match?({:error, {:redirect, _}}, result) or
               match?({:error, {:live_redirect, _}}, result),
             "Failed for tab: #{tab}"
    end
  end

  @tag :skip_db
  test "GET /sdk mounts successfully", %{conn: conn} do
    result = live(conn, "/sdk")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /sdk/playground mounts successfully", %{conn: conn} do
    result = live(conn, "/sdk/playground")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /plugin-kit mounts successfully", %{conn: conn} do
    result = live(conn, "/plugin-kit")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /ui-components mounts successfully", %{conn: conn} do
    result = live(conn, "/ui-components")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /security mounts successfully", %{conn: conn} do
    result = live(conn, "/security")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
