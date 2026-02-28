defmodule PrismaticWeb.Live.Routes.LegalRoutesTest do
  @moduledoc """
  Route mount tests for legal pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /legal/performance mounts successfully", %{conn: conn} do
    result = live(conn, "/legal/performance")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /legal/cases mounts successfully", %{conn: conn} do
    result = live(conn, "/legal/cases")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /legal/cases/new mounts successfully", %{conn: conn} do
    result = live(conn, "/legal/cases/new")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /legal/cases/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/legal/cases/case-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /legal/compliance mounts successfully", %{conn: conn} do
    result = live(conn, "/legal/compliance")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /legal/compliance/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/legal/compliance/compliance-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /legal/documents mounts successfully", %{conn: conn} do
    result = live(conn, "/legal/documents")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /legal/documents/:id/preview mounts with sample id", %{conn: conn} do
    result = live(conn, "/legal/documents/doc-1/preview")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
