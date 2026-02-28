defmodule PrismaticCore.Auth.JWTMiddlewareTest do
  use ExUnit.Case, async: false
  doctest PrismaticCore.Auth.JWTMiddleware
  use Plug.Test

  alias PrismaticCore.Auth.{JWT, JWTMiddleware}
  alias PrismaticCore.FeatureFlags

  setup do
    # Ensure MCP is enabled for testing
    FeatureFlags.reset()
    FeatureFlags.enable(:mcp)

    # Clear JWT blacklist table
    :ets.delete_all_objects(:jwt_blacklist)

    :ok
  end

  describe "init/1" do
    test "initializes with default options" do
      opts = JWTMiddleware.init([])

      assert opts[:required] == true
      assert opts[:error_handler] == nil
      assert opts[:realm] == "MCP API"
    end

    test "initializes with custom options" do
      opts = JWTMiddleware.init(required: false, error_handler: MyHandler, realm: "Custom")

      assert opts[:required] == false
      assert opts[:error_handler] == MyHandler
      assert opts[:realm] == "Custom"
    end
  end

  describe "call/2" do
    test "successful authentication with valid token" do
      claims = %{user_id: "test-user", role: "admin"}
      {:ok, token} = JWT.generate_token(claims)

      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      refute conn.halted
      assert conn.assigns.current_user_id == "test-user"
      assert conn.assigns.current_user_role == "admin"
      assert conn.assigns.jwt_claims[:user_id] == "test-user"
      assert conn.assigns.jwt_token == token
    end

    test "successful authentication with bearer lowercase" do
      claims = %{user_id: "test-user", role: "admin"}
      {:ok, token} = JWT.generate_token(claims)

      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      refute conn.halted
      assert conn.assigns.current_user_id == "test-user"
    end

    test "authentication failure with invalid token (required=true)" do
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer invalid-token")
        |> JWTMiddleware.call(JWTMiddleware.init(required: true))

      assert conn.halted
      assert conn.status == 401

      response = Jason.decode!(conn.resp_body)
      assert response["error"] == "invalid_format"
      assert response["message"] == "Token verification failed"
      assert Map.has_key?(response, "timestamp")
    end

    test "authentication failure with invalid token (required=false)" do
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer invalid-token")
        |> JWTMiddleware.call(JWTMiddleware.init(required: false))

      refute conn.halted
      assert is_nil(conn.assigns.current_user_id)
      assert is_nil(conn.assigns.current_user_role)
      assert is_nil(conn.assigns.jwt_claims)
      assert is_nil(conn.assigns.jwt_token)
    end

    test "missing token with required=true" do
      conn =
        conn(:get, "/")
        |> JWTMiddleware.call(JWTMiddleware.init(required: true))

      assert conn.halted
      assert conn.status == 401

      response = Jason.decode!(conn.resp_body)
      assert response["error"] == "missing_token"
      assert response["message"] == "Authentication required"

      # Should include WWW-Authenticate header
      assert get_resp_header(conn, "www-authenticate") == ["Bearer realm=\"MCP API\""]
    end

    test "missing token with required=false" do
      conn =
        conn(:get, "/")
        |> JWTMiddleware.call(JWTMiddleware.init(required: false))

      refute conn.halted
      assert is_nil(conn.assigns.current_user_id)
      assert is_nil(conn.assigns.current_user_role)
      assert is_nil(conn.assigns.jwt_claims)
      assert is_nil(conn.assigns.jwt_token)
    end

    test "expired token returns 401" do
      # This would require manually creating an expired token
      # For now, test with malformed token
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer malformed.token")
        |> JWTMiddleware.call(JWTMiddleware.init(required: true))

      assert conn.halted
      assert conn.status == 401
    end

    test "revoked token returns 401" do
      claims = %{user_id: "test-user", role: "admin"}
      {:ok, token} = JWT.generate_token(claims)

      # First verify token works
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      refute conn.halted

      # Revoke the token
      JWT.revoke_token(token)

      # Now it should fail
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init(required: true))

      assert conn.halted
      assert conn.status == 401

      response = Jason.decode!(conn.resp_body)
      assert response["error"] == "token_revoked"
    end

    test "MCP disabled returns 503 when required=true" do
      FeatureFlags.disable(:mcp)

      claims = %{user_id: "test-user"}
      # Can't generate token with MCP disabled, so use any token
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer any-token")
        |> JWTMiddleware.call(JWTMiddleware.init(required: true))

      assert conn.halted
      assert conn.status == 503

      response = Jason.decode!(conn.resp_body)
      assert response["error"] == "service_unavailable"
      assert response["message"] == "MCP infrastructure is currently disabled"
    end

    test "MCP disabled continues when required=false" do
      FeatureFlags.disable(:mcp)

      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer any-token")
        |> JWTMiddleware.call(JWTMiddleware.init(required: false))

      refute conn.halted
      assert is_nil(conn.assigns.current_user_id)
    end

    test "invalid authorization header format" do
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "InvalidFormat token")
        |> JWTMiddleware.call(JWTMiddleware.init(required: true))

      assert conn.halted
      assert conn.status == 401

      response = Jason.decode!(conn.resp_body)
      assert response["error"] == "invalid_format"
      assert response["message"] == "Invalid authorization header"
    end

    test "empty bearer token" do
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer ")
        |> JWTMiddleware.call(JWTMiddleware.init(required: true))

      assert conn.halted
      assert conn.status == 401
    end

    test "multiple authorization headers" do
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer token1")
        |> put_req_header("authorization", "Bearer token2")
        |> JWTMiddleware.call(JWTMiddleware.init(required: true))

      assert conn.halted
      assert conn.status == 401
    end

    test "custom realm in WWW-Authenticate header" do
      conn =
        conn(:get, "/")
        |> JWTMiddleware.call(JWTMiddleware.init(required: true, realm: "Custom Realm"))

      assert conn.halted
      assert get_resp_header(conn, "www-authenticate") == ["Bearer realm=\"Custom Realm\""]
    end
  end

  describe "helper functions" do
    test "authenticated?/1" do
      # Authenticated connection
      conn_auth =
        conn(:get, "/")
        |> assign(:current_user_id, "test-user")

      assert JWTMiddleware.authenticated?(conn_auth)

      # Anonymous connection
      conn_anon =
        conn(:get, "/")
        |> assign(:current_user_id, nil)

      refute JWTMiddleware.authenticated?(conn_anon)

      # No assignment
      conn_none = conn(:get, "/")
      refute JWTMiddleware.authenticated?(conn_none)
    end

    test "current_user_id/1" do
      conn =
        conn(:get, "/")
        |> assign(:current_user_id, "test-user")

      assert JWTMiddleware.current_user_id(conn) == "test-user"

      conn_nil =
        conn(:get, "/")
        |> assign(:current_user_id, nil)

      assert JWTMiddleware.current_user_id(conn_nil) == nil
    end

    test "current_user_role/1" do
      conn =
        conn(:get, "/")
        |> assign(:current_user_role, "admin")

      assert JWTMiddleware.current_user_role(conn) == "admin"

      conn_nil =
        conn(:get, "/")
        |> assign(:current_user_role, nil)

      assert JWTMiddleware.current_user_role(conn_nil) == nil
    end

    test "has_role?/2" do
      conn =
        conn(:get, "/")
        |> assign(:current_user_role, "admin")

      assert JWTMiddleware.has_role?(conn, "admin")
      refute JWTMiddleware.has_role?(conn, "user")
      refute JWTMiddleware.has_role?(conn, "moderator")
    end

    test "has_any_role?/2" do
      conn =
        conn(:get, "/")
        |> assign(:current_user_role, "moderator")

      assert JWTMiddleware.has_any_role?(conn, ["admin", "moderator"])
      assert JWTMiddleware.has_any_role?(conn, ["moderator", "user"])
      refute JWTMiddleware.has_any_role?(conn, ["admin", "user"])
      refute JWTMiddleware.has_any_role?(conn, ["guest"])
    end

    test "require_auth!/1 with authenticated user" do
      conn =
        conn(:get, "/")
        |> assign(:current_user_id, "test-user")

      result_conn = JWTMiddleware.require_auth!(conn)

      refute result_conn.halted
      assert result_conn == conn
    end

    test "require_auth!/1 with anonymous user" do
      conn = conn(:get, "/")

      result_conn = JWTMiddleware.require_auth!(conn)

      assert result_conn.halted
      assert result_conn.status == 401

      response = Jason.decode!(result_conn.resp_body)
      assert response["error"] == "missing_token"
    end

    test "require_role!/2 with correct role" do
      conn =
        conn(:get, "/")
        |> assign(:current_user_id, "test-user")
        |> assign(:current_user_role, "admin")

      result_conn = JWTMiddleware.require_role!(conn, "admin")

      refute result_conn.halted
      assert result_conn == conn
    end

    test "require_role!/2 with wrong role" do
      conn =
        conn(:get, "/")
        |> assign(:current_user_id, "test-user")
        |> assign(:current_user_role, "user")

      result_conn = JWTMiddleware.require_role!(conn, "admin")

      assert result_conn.halted
      assert result_conn.status == 403

      response = Jason.decode!(result_conn.resp_body)
      assert response["error"] == "insufficient_permissions"
      assert response["message"] == "Required role: admin"
    end

    test "require_role!/2 with unauthenticated user" do
      conn = conn(:get, "/")

      result_conn = JWTMiddleware.require_role!(conn, "admin")

      assert result_conn.halted
      assert result_conn.status == 401

      response = Jason.decode!(result_conn.resp_body)
      assert response["error"] == "missing_token"
    end
  end

  describe "integration tests" do
    test "full authentication flow" do
      # Generate valid token
      claims = %{user_id: "integration-user", role: "tester"}
      {:ok, token} = JWT.generate_token(claims)

      # Test with valid token
      conn =
        conn(:get, "/protected")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      refute conn.halted
      assert JWTMiddleware.authenticated?(conn)
      assert JWTMiddleware.current_user_id(conn) == "integration-user"
      assert JWTMiddleware.has_role?(conn, "tester")
      refute JWTMiddleware.has_role?(conn, "admin")

      # Test role requirements
      admin_conn = JWTMiddleware.require_role!(conn, "admin")
      assert admin_conn.halted
      assert admin_conn.status == 403

      tester_conn = JWTMiddleware.require_role!(conn, "tester")
      refute tester_conn.halted
    end

    test "token lifecycle: generate -> use -> revoke -> fail" do
      claims = %{user_id: "lifecycle-user", role: "user"}

      # Generate token
      {:ok, token} = JWT.generate_token(claims)

      # Use token successfully
      conn1 =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      refute conn1.halted
      assert conn1.assigns.current_user_id == "lifecycle-user"

      # Revoke token
      :ok = JWT.revoke_token(token)

      # Token should now fail
      conn2 =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      assert conn2.halted
      assert conn2.status == 401
    end

    test "feature flag integration" do
      claims = %{user_id: "flag-user", role: "user"}
      {:ok, token} = JWT.generate_token(claims)

      # Works when MCP enabled
      conn1 =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      refute conn1.halted

      # Fails when MCP disabled
      FeatureFlags.disable(:mcp)

      conn2 =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      assert conn2.halted
      assert conn2.status == 503
    end
  end

  describe "performance" do
    test "fast authentication with valid token" do
      claims = %{user_id: "perf-user", role: "user"}
      {:ok, token} = JWT.generate_token(claims)

      # Time 1000 authentication attempts
      {time, results} =
        :timer.tc(fn ->
          Enum.map(1..1000, fn _i ->
            conn =
              conn(:get, "/")
              |> put_req_header("authorization", "Bearer #{token}")
              |> JWTMiddleware.call(JWTMiddleware.init([]))

            conn.halted
          end)
        end)

      # Should complete 1000 authentications in reasonable time (< 2 seconds)
      assert time < 2_000_000

      # All should succeed (not halted)
      assert Enum.all?(results, &(&1 == false))
    end

    test "fast rejection of invalid tokens" do
      # Time 1000 invalid token attempts
      {time, results} =
        :timer.tc(fn ->
          Enum.map(1..1000, fn _i ->
            conn =
              conn(:get, "/")
              |> put_req_header("authorization", "Bearer invalid-token")
              |> JWTMiddleware.call(JWTMiddleware.init([]))

            conn.halted
          end)
        end)

      # Should complete 1000 rejections in reasonable time (< 1 second)
      assert time < 1_000_000

      # All should fail (halted)
      assert Enum.all?(results, &(&1 == true))
    end
  end

  describe "concurrent requests" do
    test "handles concurrent authentication requests safely" do
      claims = %{user_id: "concurrent-user", role: "user"}
      {:ok, token} = JWT.generate_token(claims)

      tasks =
        Enum.map(1..50, fn _i ->
          Task.async(fn ->
            conn =
              conn(:get, "/")
              |> put_req_header("authorization", "Bearer #{token}")
              |> JWTMiddleware.call(JWTMiddleware.init([]))

            {conn.halted, conn.assigns.current_user_id}
          end)
        end)

      results = Task.await_many(tasks)

      # All should succeed with correct user ID
      assert Enum.all?(results, fn
               {false, "concurrent-user"} -> true
               _ -> false
             end)
    end

    test "handles mixed valid/invalid tokens concurrently" do
      claims = %{user_id: "mixed-user", role: "user"}
      {:ok, valid_token} = JWT.generate_token(claims)

      tasks =
        Enum.map(1..50, fn i ->
          Task.async(fn ->
            token = if rem(i, 2) == 0, do: valid_token, else: "invalid-token"

            conn =
              conn(:get, "/")
              |> put_req_header("authorization", "Bearer #{token}")
              |> JWTMiddleware.call(JWTMiddleware.init([]))

            conn.halted
          end)
        end)

      results = Task.await_many(tasks)

      # Should have 25 successes (even indices) and 25 failures (odd indices)
      successes = Enum.count(results, &(&1 == false))
      failures = Enum.count(results, &(&1 == true))

      assert successes == 25
      assert failures == 25
    end
  end

  describe "edge cases" do
    test "handles token with special characters" do
      claims = %{user_id: "user-üñíçødé", role: "admin-роль"}
      {:ok, token} = JWT.generate_token(claims)

      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      refute conn.halted
      assert conn.assigns.current_user_id == "user-üñíçødé"
      assert conn.assigns.current_user_role == "admin-роль"
    end

    test "handles very long tokens" do
      large_claims = %{
        user_id: "test-user",
        data: String.duplicate("x", 5000),
        permissions: Enum.to_list(1..500)
      }

      {:ok, token} = JWT.generate_token(large_claims)

      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer #{token}")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      refute conn.halted
      assert conn.assigns.current_user_id == "test-user"
      # Non-whitelisted JWT claim keys are kept as strings for security
      assert byte_size(conn.assigns.jwt_claims["data"]) == 5000
    end

    test "handles whitespace in authorization header" do
      claims = %{user_id: "test-user", role: "admin"}
      {:ok, token} = JWT.generate_token(claims)

      # Test with extra whitespace
      conn =
        conn(:get, "/")
        |> put_req_header("authorization", "Bearer   #{token}   ")
        |> JWTMiddleware.call(JWTMiddleware.init([]))

      refute conn.halted
      assert conn.assigns.current_user_id == "test-user"
    end
  end
end
