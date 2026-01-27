defmodule SparklineWeb.Api.V1.JwtAuthNilUserTest do
  @moduledoc """
  Test that JWT endpoints handle nil user (authentication failure) gracefully.
  Regression test for 500 error when JWT authentication fails.
  """
  use SparklineWeb.ConnCase
  import Phoenix.ConnTest

  describe "JWT endpoints with nil user (authentication failure)" do
    test "POST /api/v1/analyze_jwt returns 401 when user is nil", %{conn: conn} do
      # Simulate failed authentication - no auth header
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt", %{
          content: "Test content",
          platform: "linkedin"
        })

      assert %{"error" => error} = json_response(conn, 401)
      assert error["code"] == "unauthorized" || error["code"] == "invalid_token"
      assert error["message"] =~ ~r/Authentication required|Invalid or expired token/i
    end

    test "GET /api/v1/analyses/:id returns 401 when user is nil", %{conn: conn} do
      analysis_id = Ecto.UUID.generate()

      # Simulate failed authentication - no auth header
      conn =
        conn
        |> get("/api/v1/analyses/#{analysis_id}")

      assert %{"error" => error} = json_response(conn, 401)
      assert error["code"] == "unauthorized" || error["code"] == "invalid_token"
      assert error["message"] =~ ~r/Authentication required|Invalid or expired token/i
    end

    test "POST /api/v1/analyze_jwt with invalid JWT returns 401", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer ***REMOVED***")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt", %{
          content: "Test content",
          platform: "linkedin"
        })

      assert %{"error" => error} = json_response(conn, 401)
      assert error["code"] == "unauthorized" || error["code"] == "invalid_token"
      assert error["message"] =~ ~r/Authentication required|Invalid or expired token/i
    end

    test "GET /api/v1/analyses/:id with invalid JWT returns 401", %{conn: conn} do
      analysis_id = Ecto.UUID.generate()

      conn =
        conn
        |> put_req_header("authorization", "Bearer ***REMOVED***")
        |> get("/api/v1/analyses/#{analysis_id}")

      assert %{"error" => error} = json_response(conn, 401)
      assert error["code"] == "unauthorized" || error["code"] == "invalid_token"
      assert error["message"] =~ ~r/Authentication required|Invalid or expired token/i
    end

    test "POST /api/v1/analyze_jwt with expired JWT returns 401", %{conn: conn} do
      # This is an expired JWT token
      expired_token =
        "eyJhbGciOiJIUzUxMiIsInR5cCI6IkpXVCJ9.eyJhdWQiOiJzcGFya2xpbmUiLCJleHAiOjE2MDAwMDAwMDAsImlhdCI6MTYwMDAwMDAwMCwiaXNzIjoic3BhcmtsaW5lIiwianRpIjoiZXhwaXJlZCIsIm5iZiI6MTYwMDAwMDAwMCwic3ViIjoidGVzdCIsInR5cCI6ImFjY2VzcyJ9.test"

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{expired_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt", %{
          content: "Test content",
          platform: "linkedin"
        })

      assert %{"error" => error} = json_response(conn, 401)
      assert error["code"] == "unauthorized" || error["code"] == "invalid_token"
      assert error["message"] =~ ~r/Authentication required|Invalid or expired token/i
    end
  end
end
