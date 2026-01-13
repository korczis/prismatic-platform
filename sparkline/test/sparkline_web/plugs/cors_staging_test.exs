defmodule SparklineWeb.Plugs.CORSStagingTest do
  use SparklineWeb.ConnCase

  alias SparklineWeb.Plugs.CORS

  describe "staging environment CORS" do
    test "allows api.viral.expert origin in staging", %{conn: conn} do
      # Set staging environment
      System.put_env("ENVIRONMENT", "staging")

      conn =
        conn
        |> put_req_header("origin", "https://api.viral.expert")
        |> CORS.call([])

      assert get_resp_header(conn, "access-control-allow-origin") == ["https://api.viral.expert"]

      # Clean up
      System.delete_env("ENVIRONMENT")
    end

    test "handles preflight OPTIONS for api.viral.expert", %{conn: conn} do
      # Set staging environment
      System.put_env("ENVIRONMENT", "staging")

      conn =
        conn
        |> Map.put(:method, "OPTIONS")
        |> put_req_header("origin", "https://api.viral.expert")
        |> CORS.call([])

      assert conn.status == 200
      assert get_resp_header(conn, "access-control-allow-origin") == ["https://api.viral.expert"]
      assert get_resp_header(conn, "access-control-allow-methods") != []

      # Clean up
      System.delete_env("ENVIRONMENT")
    end

    test "does not allow api.viral.expert in production", %{conn: conn} do
      # Ensure not in staging
      System.delete_env("ENVIRONMENT")
      System.delete_env("FLY_APP_NAME")
      System.delete_env("PHX_HOST")

      conn =
        conn
        |> put_req_header("origin", "https://api.viral.expert")
        |> CORS.call([])

      # Should not have CORS headers for this origin in production
      assert get_resp_header(conn, "access-control-allow-origin") == []
    end
  end
end
