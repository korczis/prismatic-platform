defmodule PrismaticWeb.Live.Routes.TelemetryRoutesTest do
  @moduledoc """
  Route mount tests for telemetry and observability pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /observability mounts successfully", %{conn: conn} do
    result = live(conn, "/observability")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /telemetry/dashboard mounts successfully", %{conn: conn} do
    result = live(conn, "/telemetry/dashboard")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /telemetry/metrics mounts successfully", %{conn: conn} do
    result = live(conn, "/telemetry/metrics")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /releases mounts successfully", %{conn: conn} do
    result = live(conn, "/releases")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /releases/:version mounts with sample version", %{conn: conn} do
    result = live(conn, "/releases/1.0.0")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
