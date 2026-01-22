defmodule SparklineWeb.Plugs.JWTContractGuardInfiniteLoopTest do
  use ExUnit.Case, async: true
  import Plug.Test
  import Plug.Conn

  alias SparklineWeb.Plugs.JWTContractGuard

  describe "JWT Contract Guard Infinite Loop Bug" do
    test "prevents infinite loop on error responses from JWT endpoints" do
      # Simulate the exact error response from AuthErrorHandler
      auth_error_response = %{
        error: %{
          code: "unauthorized",
          message: "Authentication required"
        }
      }

      # Create connection simulating the JWT endpoint with auth error
      conn =
        conn(:post, "/api/v1/analyze_jwt")
        |> put_resp_content_type("application/json")
        |> put_resp_body(Jason.encode!(auth_error_response))
        |> put_status(401)

      # This should NOT trigger contract validation since it's an error response
      result = JWTContractGuard.validate_jwt_response(conn)

      # Should pass through without modification (no infinite loop)
      assert result.status == 401
      assert result.resp_body == Jason.encode!(auth_error_response)
      assert result.halted != true
    end

    test "prevents infinite loop on contract violation error responses" do
      # Simulate the contract violation error response
      contract_error_response = %{
        error: "JWT Contract Violation",
        message: "JWT Contract violations: Expected exactly 10 top-level keys, got 2",
        violations: ["Expected exactly 10 top-level keys, got 2"]
      }

      conn =
        conn(:post, "/api/v1/analyze_jwt")
        |> put_resp_content_type("application/json")
        |> put_resp_body(Jason.encode!(contract_error_response))
        |> put_status(500)

      # This should NOT trigger validation again
      result = JWTContractGuard.validate_jwt_response(conn)

      # Should pass through without modification
      assert result.status == 500
      assert result.resp_body == Jason.encode!(contract_error_response)
    end

    test "reproduces the exact infinite loop scenario" do
      # This test demonstrates the bug: error responses trigger more error responses

      # Step 1: Authentication fails, AuthErrorHandler returns 401 JSON
      auth_conn =
        conn(:post, "/api/v1/analyze_jwt")
        |> put_resp_content_type("application/json")
        |> put_resp_body(
          Jason.encode!(%{
            error: %{code: "unauthorized", message: "Authentication required"}
          })
        )
        |> put_status(401)

      # Step 2: JWT Contract Guard runs on this error response
      # BUG: This should pass through but currently validates and creates 500

      # The guard detects this as a JWT endpoint (using our helper function)
      assert is_jwt_endpoint?(auth_conn) == true

      # The guard attempts to validate the error JSON
      # This should NOT happen - error responses should be excluded
      result = JWTContractGuard.validate_jwt_response(auth_conn)

      # Currently this would create a 500 response which would trigger the guard again
      # The fix should prevent this by skipping validation on error status codes

      # AFTER FIX: Should pass through unchanged
      # Should remain 401, not become 500
      assert result.status == 401
    end
  end

  # Helper functions for testing
  defp is_jwt_endpoint?(conn) do
    case conn.path_info do
      ["api", "v1", "analyze_jwt"] -> true
      ["api", "v1", "analyses", _id] when conn.method == "GET" -> true
      _ -> false
    end
  end

  defp put_resp_body(conn, body) do
    %{conn | resp_body: body}
  end
end
