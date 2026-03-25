defmodule PrismaticWeb.Live.Routes.AgentRoutesTest do
  @moduledoc """
  Route mount tests for agent pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /hub/agents mounts successfully", %{conn: conn} do
    result = live(conn, "/hub/agents")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /hub/agents/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/hub/agents/test-agent-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /agent-builder mounts successfully", %{conn: conn} do
    result = live(conn, "/agent-builder")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /agent-monitoring mounts successfully", %{conn: conn} do
    result = live(conn, "/agent-monitoring")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /agent-management mounts successfully", %{conn: conn} do
    result = live(conn, "/agent-management")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /agent-coordination mounts successfully", %{conn: conn} do
    result = live(conn, "/agent-coordination")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /agent-performance mounts successfully", %{conn: conn} do
    result = live(conn, "/agent-performance")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /ai-assistant mounts successfully", %{conn: conn} do
    result = live(conn, "/ai-assistant")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /societies mounts successfully", %{conn: conn} do
    result = live(conn, "/societies")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /societies/:tab mounts with sample tab", %{conn: conn} do
    result = live(conn, "/societies/overview")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /multi-agent-chat mounts successfully", %{conn: conn} do
    result = live(conn, "/multi-agent-chat")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
