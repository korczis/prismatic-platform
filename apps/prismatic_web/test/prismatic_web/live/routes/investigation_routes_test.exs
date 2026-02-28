defmodule PrismaticWeb.Live.Routes.InvestigationRoutesTest do
  @moduledoc """
  Route mount tests for investigation pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /investigations mounts successfully", %{conn: conn} do
    result = live(conn, "/investigations")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/investigations/inv-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/cases/:case_id/workflow mounts", %{conn: conn} do
    result = live(conn, "/investigations/cases/case-1/workflow")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/cases/:case_id/sources mounts", %{conn: conn} do
    result = live(conn, "/investigations/cases/case-1/sources")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/cases/:case_id/graph mounts", %{conn: conn} do
    result = live(conn, "/investigations/cases/case-1/graph")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/cases/:case_id/evidence mounts", %{conn: conn} do
    result = live(conn, "/investigations/cases/case-1/evidence")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/cases/:case_id/legal mounts", %{conn: conn} do
    result = live(conn, "/investigations/cases/case-1/legal")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/console mounts successfully", %{conn: conn} do
    result = live(conn, "/investigations/console")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/console/:case_id mounts", %{conn: conn} do
    result = live(conn, "/investigations/console/case-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/runs mounts successfully", %{conn: conn} do
    result = live(conn, "/investigations/runs")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/runs/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/investigations/runs/run-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/:run_id/progress mounts", %{conn: conn} do
    result = live(conn, "/investigations/run-1/progress")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigation mounts successfully", %{conn: conn} do
    result = live(conn, "/investigation")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigation/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/investigation/inv-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /workflows/monitor mounts successfully", %{conn: conn} do
    result = live(conn, "/workflows/monitor")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /workflows/:session_id/monitor mounts", %{conn: conn} do
    result = live(conn, "/workflows/session-1/monitor")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /orchestration/:session_id mounts", %{conn: conn} do
    result = live(conn, "/orchestration/session-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/sources/templates mounts", %{conn: conn} do
    result = live(conn, "/investigations/sources/templates")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /investigations/sources/templates/:template_id mounts", %{conn: conn} do
    result = live(conn, "/investigations/sources/templates/tmpl-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
