defmodule PrismaticWeb.Live.Routes.ExecutiveRoutesTest do
  @moduledoc """
  Route mount tests for Executive Command Center.
  Verifies each route mounts or redirects without crashing.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /executive mounts successfully", %{conn: conn} do
    result = live(conn, "/executive")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /executive/ai-governance mounts successfully", %{conn: conn} do
    result = live(conn, "/executive/ai-governance")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /executive/security-perimeter mounts successfully", %{conn: conn} do
    result = live(conn, "/executive/security-perimeter")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /executive/business-intelligence mounts successfully", %{conn: conn} do
    result = live(conn, "/executive/business-intelligence")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /executive/due-diligence mounts successfully", %{conn: conn} do
    result = live(conn, "/executive/due-diligence")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /executive/visitor-intelligence mounts successfully", %{conn: conn} do
    result = live(conn, "/executive/visitor-intelligence")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /executive/automation-platform mounts successfully", %{conn: conn} do
    result = live(conn, "/executive/automation-platform")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /executive/compliance-framework mounts successfully", %{conn: conn} do
    result = live(conn, "/executive/compliance-framework")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /executive/enterprise-api mounts successfully", %{conn: conn} do
    result = live(conn, "/executive/enterprise-api")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
