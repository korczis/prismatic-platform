defmodule SparklineWeb.Plugs.CORSLovableIntegrationTest do
  use SparklineWeb.ConnCase
  alias SparklineWeb.Router

  describe "CORS preflight for Lovable API routes" do
    test "OPTIONS request to /api/v1/workspaces/:id/api_keys succeeds without authentication", %{
      conn: conn
    } do
      conn =
        conn
        |> put_req_header("origin", "https://test.lovableproject.com")
        |> put_req_header("access-control-request-method", "POST")
        |> put_req_header(
          "access-control-request-headers",
          "authorization,content-type,x-workspace-id"
        )
        |> options("/api/v1/workspaces/123/api_keys")

      # Should return 200 OK for preflight
      assert conn.status == 200
      assert conn.resp_body == ""

      # Should include proper CORS headers
      assert get_resp_header(conn, "access-control-allow-origin") == [
               "https://test.lovableproject.com"
             ]

      assert get_resp_header(conn, "access-control-allow-methods") ==
               ["GET, POST, PUT, PATCH, DELETE, OPTIONS"]

      headers = get_resp_header(conn, "access-control-allow-headers")
      assert length(headers) == 1
      header_string = hd(headers)
      assert header_string =~ "authorization"
      assert header_string =~ "content-type"
      assert header_string =~ "x-workspace-id"

      assert get_resp_header(conn, "access-control-max-age") == ["3600"]
    end

    test "OPTIONS request to /api/v1/workspaces succeeds without authentication", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://app.lovable.dev")
        |> put_req_header("access-control-request-method", "GET")
        |> put_req_header("access-control-request-headers", "authorization")
        |> options("/api/v1/workspaces")

      assert conn.status == 200
      assert get_resp_header(conn, "access-control-allow-origin") == ["https://app.lovable.dev"]
    end

    test "OPTIONS request from multiple Lovable domains", %{conn: conn} do
      domains = [
        "https://lovable.dev",
        "https://app.lovable.dev",
        "https://preview.lovable.dev",
        "https://lovable.app",
        "https://id-preview.lovable.app",
        "https://test.lovableproject.com",
        "https://1e316acd-3789-4da6-aa1e-e26c3a0fe4b9.lovableproject.com"
      ]

      for domain <- domains do
        conn =
          build_conn()
          |> put_req_header("origin", domain)
          |> put_req_header("access-control-request-method", "POST")
          |> options("/api/v1/workspaces/test/api_keys")

        assert conn.status == 200,
               "Expected 200 for OPTIONS from #{domain}, got #{conn.status}"

        assert get_resp_header(conn, "access-control-allow-origin") == [domain],
               "Expected origin header for #{domain}"
      end
    end

    test "regular POST request still requires authentication", %{conn: conn} do
      # Without auth token, should fail
      conn =
        conn
        |> put_req_header("origin", "https://test.lovableproject.com")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/workspaces/123/api_keys", %{})

      # Should return 401 Unauthorized
      assert conn.status == 401
    end

    test "CORS headers are present even on error responses", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://test.lovableproject.com")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/workspaces/123/api_keys", %{})

      # Even though it's a 401, CORS headers should still be present
      assert get_resp_header(conn, "access-control-allow-origin") == [
               "https://test.lovableproject.com"
             ]
    end

    test "credentials flag is NOT set for security", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://test.lovableproject.com")
        |> options("/api/v1/workspaces/123/api_keys")

      # Should NOT have credentials header (JWT-only auth, no cookies)
      assert get_resp_header(conn, "access-control-allow-credentials") == []
    end
  end
end
