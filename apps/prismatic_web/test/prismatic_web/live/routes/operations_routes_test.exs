defmodule PrismaticWeb.Live.Routes.OperationsRoutesTest do
  @moduledoc """
  Route mount tests for operations pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /operations/devops mounts successfully", %{conn: conn} do
    result = live(conn, "/operations/devops")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /operations/performance mounts successfully", %{conn: conn} do
    result = live(conn, "/operations/performance")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /operations/health mounts successfully", %{conn: conn} do
    result = live(conn, "/operations/health")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /ops mounts successfully", %{conn: conn} do
    result = live(conn, "/ops")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /ops/center mounts successfully", %{conn: conn} do
    result = live(conn, "/ops/center")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /ops/legacy mounts successfully", %{conn: conn} do
    result = live(conn, "/ops/legacy")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /deploy mounts successfully", %{conn: conn} do
    result = live(conn, "/deploy")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /intelligence-export mounts successfully", %{conn: conn} do
    result = live(conn, "/intelligence-export")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /intelligence-export/history mounts successfully", %{conn: conn} do
    result = live(conn, "/intelligence-export/history")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /intelligence-export/preview/:export_id mounts", %{conn: conn} do
    result = live(conn, "/intelligence-export/preview/export-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
