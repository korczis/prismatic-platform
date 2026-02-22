defmodule PrismaticWeb.Live.Routes.MiscRoutesTest do
  @moduledoc """
  Route mount tests for miscellaneous pages (DD, Crawler, MCP, etc).
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /dd/legacy mounts successfully", %{conn: conn} do
    result = live(conn, "/dd/legacy")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /dd/legacy/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/dd/legacy/dd-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /crawler mounts successfully", %{conn: conn} do
    result = live(conn, "/crawler")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /autocrawler mounts successfully", %{conn: conn} do
    result = live(conn, "/autocrawler")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /autocrawler/runs mounts successfully", %{conn: conn} do
    result = live(conn, "/autocrawler/runs")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /autocrawler/evidence mounts successfully", %{conn: conn} do
    result = live(conn, "/autocrawler/evidence")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /mcp mounts successfully", %{conn: conn} do
    result = live(conn, "/mcp")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /mcp/monitoring mounts successfully", %{conn: conn} do
    result = live(conn, "/mcp/monitoring")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /flowbite-ai mounts successfully", %{conn: conn} do
    result = live(conn, "/flowbite-ai")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /claude-import mounts successfully", %{conn: conn} do
    result = live(conn, "/claude-import")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /customer-discovery mounts successfully", %{conn: conn} do
    result = live(conn, "/customer-discovery")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /voice-test mounts successfully", %{conn: conn} do
    result = live(conn, "/voice-test")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /audio/live mounts successfully", %{conn: conn} do
    result = live(conn, "/audio/live")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /demo-run mounts successfully", %{conn: conn} do
    result = live(conn, "/demo-run")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /sessions/:session_id/collaborate mounts", %{conn: conn} do
    result = live(conn, "/sessions/session-1/collaborate")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /api mounts successfully", %{conn: conn} do
    result = live(conn, "/api")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /disclosure mounts successfully", %{conn: conn} do
    result = live(conn, "/disclosure")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /disclosure/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/disclosure/disc-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /evidence mounts successfully", %{conn: conn} do
    result = live(conn, "/evidence")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /evidence/:investigation_id mounts", %{conn: conn} do
    result = live(conn, "/evidence/inv-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /graph mounts successfully", %{conn: conn} do
    result = live(conn, "/graph")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /graph/:investigation_id mounts", %{conn: conn} do
    result = live(conn, "/graph/inv-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /graph/entity/:entity_id mounts", %{conn: conn} do
    result = live(conn, "/graph/entity/entity-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /eliminator mounts successfully", %{conn: conn} do
    result = live(conn, "/eliminator")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /learn/:type/:slug mounts with sample params", %{conn: conn} do
    result = live(conn, "/learn/article/getting-started")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
