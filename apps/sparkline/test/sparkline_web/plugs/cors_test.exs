defmodule SparklineWeb.Plugs.CORSTest do
  use SparklineWeb.ConnCase
  alias SparklineWeb.Plugs.CORS

  describe "CORS headers" do
    test "allows requests from lovable.dev domains", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://app.lovable.dev")
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-origin") == ["https://app.lovable.dev"]
    end

    test "allows requests from lovable.app domains", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://id-preview.lovable.app")
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-origin") == [
               "https://id-preview.lovable.app"
             ]
    end

    test "allows requests from any lovable.app subdomain", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://test-app.lovable.app")
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-origin") == [
               "https://test-app.lovable.app"
             ]
    end

    test "allows requests from lovableproject.com preview domains", %{conn: conn} do
      conn =
        conn
        |> put_req_header(
          "origin",
          "https://1e316acd-3789-4da6-aa1e-e26c3a0fe4b9.lovableproject.com"
        )
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-origin") ==
               ["https://1e316acd-3789-4da6-aa1e-e26c3a0fe4b9.lovableproject.com"]
    end

    test "allows requests from any lovableproject.com subdomain", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://test-preview.lovableproject.com")
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-origin") ==
               ["https://test-preview.lovableproject.com"]
    end

    test "allows requests from localhost", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "http://localhost:3000")
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-origin") == ["http://localhost:3000"]
    end

    test "handles OPTIONS preflight requests from lovableproject.com", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://app.lovableproject.com")
        |> Map.put(:method, "OPTIONS")
        |> CORS.call([])

      assert conn.status == 200
      assert conn.halted == true

      assert get_resp_header(conn, "access-control-allow-origin") == [
               "https://app.lovableproject.com"
             ]

      assert get_resp_header(conn, "access-control-allow-methods") ==
               ["GET, POST, PUT, PATCH, DELETE, OPTIONS"]
    end

    test "handles OPTIONS preflight requests from lovable.app", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://id-preview.lovable.app")
        |> Map.put(:method, "OPTIONS")
        |> CORS.call([])

      assert conn.status == 200
      assert conn.halted == true

      assert get_resp_header(conn, "access-control-allow-origin") == [
               "https://id-preview.lovable.app"
             ]

      assert get_resp_header(conn, "access-control-allow-methods") ==
               ["GET, POST, PUT, PATCH, DELETE, OPTIONS"]

      assert get_resp_header(conn, "access-control-allow-headers") ==
               [
                 "authorization, content-type, accept, origin, user-agent, cache-control, x-requested-with, x-workspace-id"
               ]
    end

    test "does not set CORS headers for non-allowed origins", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://malicious-site.com")
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-origin") == []
      assert get_resp_header(conn, "access-control-allow-credentials") == []
    end

    test "includes all required CORS headers", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://lovableproject.com")
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-methods") ==
               ["GET, POST, PUT, PATCH, DELETE, OPTIONS"]

      assert get_resp_header(conn, "access-control-allow-headers") ==
               [
                 "authorization, content-type, accept, origin, user-agent, cache-control, x-requested-with, x-workspace-id"
               ]

      assert get_resp_header(conn, "access-control-expose-headers") ==
               ["content-disposition, content-length, content-type"]

      assert get_resp_header(conn, "access-control-max-age") == ["3600"]
    end

    test "allows requests from viral.expert on staging environment", %{conn: conn} do
      # Simulate staging environment
      System.put_env("ENVIRONMENT", "staging")

      conn =
        conn
        |> put_req_header("origin", "https://viral.expert")
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-origin") == ["https://viral.expert"]

      # Clean up
      System.delete_env("ENVIRONMENT")
    end

    test "handles OPTIONS preflight requests from viral.expert on staging", %{conn: conn} do
      # Simulate staging environment
      System.put_env("FLY_APP_NAME", "sparkline-staging")

      conn =
        conn
        |> put_req_header("origin", "https://viral.expert")
        |> Map.put(:method, "OPTIONS")
        |> CORS.call([])

      assert conn.status == 200
      assert conn.halted == true
      assert get_resp_header(conn, "access-control-allow-origin") == ["https://viral.expert"]

      assert get_resp_header(conn, "access-control-allow-methods") ==
               ["GET, POST, PUT, PATCH, DELETE, OPTIONS"]

      # Clean up
      System.delete_env("FLY_APP_NAME")
    end
  end
end
