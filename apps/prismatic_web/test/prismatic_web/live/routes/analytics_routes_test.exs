defmodule PrismaticWeb.Live.Routes.AnalyticsRoutesTest do
  @moduledoc """
  Route mount tests for analytics pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /analytics/operations mounts successfully", %{conn: conn} do
    result = live(conn, "/analytics/operations")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /analytics/latency mounts successfully", %{conn: conn} do
    result = live(conn, "/analytics/latency")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /analytics/ml mounts successfully", %{conn: conn} do
    result = live(conn, "/analytics/ml")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /analytics/datascience mounts successfully", %{conn: conn} do
    result = live(conn, "/analytics/datascience")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /analytics/predictive mounts successfully", %{conn: conn} do
    result = live(conn, "/analytics/predictive")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /analytics/bi mounts successfully", %{conn: conn} do
    result = live(conn, "/analytics/bi")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /analytics/dashboard mounts successfully", %{conn: conn} do
    result = live(conn, "/analytics/dashboard")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /analytics/golden-path mounts successfully", %{conn: conn} do
    result = live(conn, "/analytics/golden-path")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /evo_stats mounts successfully", %{conn: conn} do
    result = live(conn, "/evo_stats")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /ab-results mounts successfully", %{conn: conn} do
    result = live(conn, "/ab-results")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
