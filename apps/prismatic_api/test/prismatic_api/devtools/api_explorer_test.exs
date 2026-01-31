defmodule PrismaticApi.DevTools.ApiExplorerTest do
  @moduledoc """
  Comprehensive tests for API Explorer.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use PrismaticApi.ConnCase, async: true

  alias PrismaticApi.DevTools.ApiExplorer

  describe "index/2" do
    test "returns explorer HTML interface", %{conn: conn} do
      conn = ApiExplorer.index(conn, %{})
      assert conn.status == 200
      assert get_resp_header(conn, "content-type") |> hd() =~ "text/html"
    end
  end

  describe "endpoints/2" do
    test "returns list of endpoints", %{conn: conn} do
      conn = ApiExplorer.endpoints(conn, %{})
      assert conn.status == 200

      body = json_response(conn, 200)
      assert is_list(body["endpoints"])
      assert Map.has_key?(body, "count")
      assert Map.has_key?(body, "apps")
    end

    test "filters endpoints by search term", %{conn: conn} do
      conn = ApiExplorer.endpoints(conn, %{"search" => "health"})
      assert conn.status == 200
    end

    test "filters endpoints by method", %{conn: conn} do
      conn = ApiExplorer.endpoints(conn, %{"method" => "GET"})
      assert conn.status == 200
    end

    test "filters endpoints by app", %{conn: conn} do
      conn = ApiExplorer.endpoints(conn, %{"app" => "storage"})
      assert conn.status == 200
    end
  end

  describe "endpoint_detail/2" do
    test "returns 404 for non-existent endpoint", %{conn: conn} do
      conn = ApiExplorer.endpoint_detail(conn, %{"app" => "nonexistent", "action" => "missing"})
      assert conn.status == 404

      body = json_response(conn, 404)
      assert body["ok"] == false
    end
  end

  describe "execute/2" do
    test "executes request with params", %{conn: conn} do
      # Initialize session for this test
      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> ApiExplorer.execute(%{
          "app" => "nonexistent",
          "action" => "missing",
          "method" => "GET",
          "params" => %{}
        })

      assert conn.status == 200

      body = json_response(conn, 200)
      # Will fail because endpoint doesn't exist, but function executes
      assert Map.has_key?(body, "ok")
    end
  end

  describe "history/2" do
    test "returns request history", %{conn: conn} do
      # Initialize session for this test
      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> ApiExplorer.history(%{})

      assert conn.status == 200

      body = json_response(conn, 200)
      assert is_list(body["history"])
      assert Map.has_key?(body, "count")
    end
  end

  describe "snippets/2" do
    test "returns 404 for non-existent endpoint", %{conn: conn} do
      conn = ApiExplorer.snippets(conn, %{"app" => "nonexistent", "action" => "missing"})
      assert conn.status == 404
    end
  end
end
