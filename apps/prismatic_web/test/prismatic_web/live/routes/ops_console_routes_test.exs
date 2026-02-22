defmodule PrismaticWeb.Live.Routes.OpsConsoleRoutesTest do
  @moduledoc """
  Route mount tests for ops console and quality pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /console mounts successfully", %{conn: conn} do
    result = live(conn, "/console")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /console/:view mounts with sample view", %{conn: conn} do
    result = live(conn, "/console/overview")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /traits mounts successfully", %{conn: conn} do
    result = live(conn, "/traits")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /modalities mounts successfully", %{conn: conn} do
    result = live(conn, "/modalities")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /quality-gates mounts successfully", %{conn: conn} do
    result = live(conn, "/quality-gates")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /hygiene mounts successfully", %{conn: conn} do
    result = live(conn, "/hygiene")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /rollout mounts successfully", %{conn: conn} do
    result = live(conn, "/rollout")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /chaos mounts successfully", %{conn: conn} do
    result = live(conn, "/chaos")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /safety-proofs mounts successfully", %{conn: conn} do
    result = live(conn, "/safety-proofs")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /playground mounts successfully", %{conn: conn} do
    result = live(conn, "/playground")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /playground/:panel mounts with sample panel", %{conn: conn} do
    result = live(conn, "/playground/editor")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
