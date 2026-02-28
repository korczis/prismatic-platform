defmodule PrismaticWeb.Live.Routes.AdapterRoutesTest do
  @moduledoc """
  Route mount tests for adapter and migration pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /adapters mounts successfully", %{conn: conn} do
    result = live(conn, "/adapters")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /adapters/new mounts successfully", %{conn: conn} do
    result = live(conn, "/adapters/new")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /adapters/status mounts successfully", %{conn: conn} do
    result = live(conn, "/adapters/status")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /adapters/health mounts successfully", %{conn: conn} do
    result = live(conn, "/adapters/health")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /adapters/test mounts successfully", %{conn: conn} do
    result = live(conn, "/adapters/test")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /adapters/deploy mounts successfully", %{conn: conn} do
    result = live(conn, "/adapters/deploy")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /adapters named adapters mount successfully", %{conn: conn} do
    adapters = ["ets", "postgresql", "meilisearch", "kuzudb", "redis"]

    for adapter <- adapters do
      result = live(conn, "/adapters/#{adapter}")

      assert match?({:ok, _, _}, result) or
               match?({:error, {:redirect, _}}, result) or
               match?({:error, {:live_redirect, _}}, result),
             "Failed for adapter: #{adapter}"
    end
  end

  @tag :skip_db
  test "GET /adapters/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/adapters/test-adapter-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /adapters/:id/edit mounts with sample id", %{conn: conn} do
    result = live(conn, "/adapters/test-adapter-1/edit")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /migrations mounts successfully", %{conn: conn} do
    result = live(conn, "/migrations")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /migrations/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/migrations/migration-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
