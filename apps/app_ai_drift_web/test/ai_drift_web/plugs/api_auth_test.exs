defmodule AppAiDriftWeb.Plugs.APIAuthTest do
  use ExUnit.Case, async: true
  use Plug.Test

  alias AppAiDriftWeb.Plugs.APIAuth

  describe "call/2" do
    setup do
      # Set up environment variables for testing
      System.put_env(
        "AI_DRIFT_API_KEYS",
        "test-key-1:user1:tenant1:read|write,test-key-2:user2:tenant2:read"
      )

      System.put_env("AI_DRIFT_REQUIRE_AUTH", "true")

      on_exit(fn ->
        System.delete_env("AI_DRIFT_API_KEYS")
        System.delete_env("AI_DRIFT_REQUIRE_AUTH")
      end)

      :ok
    end

    test "allows valid Bearer token" do
      conn =
        conn(:get, "/api/test")
        |> put_req_header("authorization", "Bearer test-key-1")
        |> APIAuth.call([])

      assert conn.assigns.current_user == "user1"
      assert conn.assigns.tenant_id == "tenant1"
      assert conn.assigns.api_scopes == [:read, :write]
      refute conn.halted
    end

    test "allows valid X-API-Key header" do
      conn =
        conn(:get, "/api/test")
        |> put_req_header("x-api-key", "test-key-2")
        |> APIAuth.call([])

      assert conn.assigns.current_user == "user2"
      assert conn.assigns.tenant_id == "tenant2"
      assert conn.assigns.api_scopes == [:read]
      refute conn.halted
    end

    test "rejects invalid token" do
      conn =
        conn(:get, "/api/test")
        |> put_req_header("authorization", "Bearer invalid-token")
        |> APIAuth.call([])

      assert conn.status == 401
      assert conn.halted

      {:ok, body} = Jason.decode(conn.resp_body)
      assert body["error"] == "Unauthorized"
      assert body["message"] == "Invalid or expired token"
    end

    test "rejects missing authorization" do
      conn =
        conn(:get, "/api/test")
        |> APIAuth.call([])

      assert conn.status == 401
      assert conn.halted

      {:ok, body} = Jason.decode(conn.resp_body)
      assert body["error"] == "Unauthorized"
      assert body["message"] == "Missing or invalid Authorization header"
    end

    test "rejects invalid authorization format" do
      conn =
        conn(:get, "/api/test")
        |> put_req_header("authorization", "InvalidFormat token")
        |> APIAuth.call([])

      assert conn.status == 401
      assert conn.halted

      {:ok, body} = Jason.decode(conn.resp_body)
      assert body["error"] == "Unauthorized"
    end

    test "rejects multiple authorization headers" do
      conn =
        conn(:get, "/api/test")
        |> put_req_header("authorization", "Bearer token1")
        |> put_req_header("authorization", "Bearer token2")
        |> APIAuth.call([])

      assert conn.status == 401
      assert conn.halted
    end

    test "bypasses auth in dev mode with ai_drift product" do
      System.put_env("MIX_ENV", "dev")
      System.put_env("PRISMATIC_PRODUCT", "ai_drift")
      System.put_env("AI_DRIFT_REQUIRE_AUTH", "false")

      conn =
        conn(:get, "/api/test")
        |> APIAuth.call([])

      assert conn.assigns.current_user == "anonymous"
      assert conn.assigns.tenant_id == "default"
      # Matches TRUE REVERT (commit 8bc9bc34f) - includes :admin scope
      assert conn.assigns.api_scopes == [:read, :write, :analyze, :audit, :admin]
      refute conn.halted

      System.delete_env("MIX_ENV")
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "bypasses auth ONLY in dev mode with ai_drift product (SAFE - REGRESSION)" do
      # SAFE: Auth bypass requires PRISMATIC_PRODUCT=ai_drift AND MIX_ENV=dev
      System.put_env("MIX_ENV", "dev")
      System.put_env("PRISMATIC_PRODUCT", "ai_drift")
      System.put_env("AI_DRIFT_REQUIRE_AUTH", "false")

      conn =
        conn(:get, "/api/test")
        |> APIAuth.call([])

      assert conn.assigns.current_user == "anonymous"
      assert conn.assigns.tenant_id == "default"
      # Matches TRUE REVERT (commit 8bc9bc34f) - includes :admin scope
      assert conn.assigns.api_scopes == [:read, :write, :analyze, :audit, :admin]
      refute conn.halted

      System.delete_env("MIX_ENV")
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "does NOT bypass auth in production even with AI_DRIFT_REQUIRE_AUTH=false (SECURE)" do
      # SECURE: Production requires auth even if AI_DRIFT_REQUIRE_AUTH=false
      System.put_env("MIX_ENV", "prod")
      System.put_env("PRISMATIC_PRODUCT", "ai_drift")
      System.put_env("AI_DRIFT_REQUIRE_AUTH", "false")

      conn =
        conn(:get, "/api/test")
        |> APIAuth.call([])

      assert conn.status == 401
      assert conn.halted

      System.delete_env("MIX_ENV")
      System.delete_env("PRISMATIC_PRODUCT")
    end

    # NOTE: AI_DRIFT_STANDALONE test removed - feature not present in TRUE REVERT (commit 8bc9bc34f)
    # The TRUE REVERT code only supports AI_DRIFT_REQUIRE_AUTH env var, not AI_DRIFT_STANDALONE

    test "requires auth in production when AI_DRIFT_REQUIRE_AUTH is not false" do
      System.put_env("MIX_ENV", "prod")
      System.put_env("AI_DRIFT_REQUIRE_AUTH", "true")

      conn =
        conn(:get, "/api/test")
        |> APIAuth.call([])

      assert conn.status == 401
      assert conn.halted

      System.delete_env("MIX_ENV")
    end

    test "rejects empty bearer token" do
      conn =
        conn(:get, "/api/test")
        |> put_req_header("authorization", "Bearer ")
        |> APIAuth.call([])

      assert conn.status == 401
      assert conn.halted

      {:ok, body} = Jason.decode(conn.resp_body)
      assert body["error"] == "Unauthorized"
    end
  end

  describe "token blacklisting" do
    test "rejects blacklisted tokens" do
      # Create blacklist table
      :ets.new(:ai_drift_token_blacklist, [:set, :public, :named_table])
      :ets.insert(:ai_drift_token_blacklist, {"test-key-1", true})

      conn =
        conn(:get, "/api/test")
        |> put_req_header("authorization", "Bearer test-key-1")
        |> APIAuth.call([])

      assert conn.status == 401
      assert conn.halted

      {:ok, body} = Jason.decode(conn.resp_body)
      assert body["message"] == "Token has been revoked"

      # Clean up
      :ets.delete(:ai_drift_token_blacklist)
    end
  end
end
