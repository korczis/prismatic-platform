defmodule PrismaticWeb.Live.Routes.CerRoutesTest do
  @moduledoc """
  Route mount tests for CER (Clinical Evaluation Reports) pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /cer mounts successfully", %{conn: conn} do
    result = live(conn, "/cer")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /cer/results mounts successfully", %{conn: conn} do
    result = live(conn, "/cer/results")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /cer/results/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/cer/results/test-123")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /cer/dashboard mounts successfully", %{conn: conn} do
    result = live(conn, "/cer/dashboard")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
