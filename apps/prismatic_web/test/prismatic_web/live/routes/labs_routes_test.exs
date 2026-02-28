defmodule PrismaticWeb.Live.Routes.LabsRoutesTest do
  @moduledoc """
  Route mount tests for Labs and Experiments pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /labs/experiments mounts successfully", %{conn: conn} do
    result = live(conn, "/labs/experiments")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /labs/experiment/ai-governance-simulator mounts", %{conn: conn} do
    result = live(conn, "/labs/experiment/ai-governance-simulator")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /labs/experiment/security-scanner mounts", %{conn: conn} do
    result = live(conn, "/labs/experiment/security-scanner")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /labs/experiment/osint-intelligence mounts", %{conn: conn} do
    result = live(conn, "/labs/experiment/osint-intelligence")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /labs/experiment/compliance-simulator mounts", %{conn: conn} do
    result = live(conn, "/labs/experiment/compliance-simulator")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /labs/experiment/:id mounts with unknown id", %{conn: conn} do
    result = live(conn, "/labs/experiment/unknown-experiment")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
