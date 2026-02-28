defmodule PrismaticWeb.Live.Routes.CognitionRoutesTest do
  @moduledoc """
  Route mount tests for cognition and biological systems pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /cognition mounts successfully", %{conn: conn} do
    result = live(conn, "/cognition")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /cognition/traits mounts successfully", %{conn: conn} do
    result = live(conn, "/cognition/traits")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /cognition/modalities mounts successfully", %{conn: conn} do
    result = live(conn, "/cognition/modalities")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /cognition/entities/:entity_type/:entity_id mounts", %{conn: conn} do
    result = live(conn, "/cognition/entities/agent/agent-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /biological-systems mounts successfully", %{conn: conn} do
    result = live(conn, "/biological-systems")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /prolog mounts successfully", %{conn: conn} do
    result = live(conn, "/prolog")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /bifurcation mounts successfully", %{conn: conn} do
    result = live(conn, "/bifurcation")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /singularity mounts successfully", %{conn: conn} do
    result = live(conn, "/singularity")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
