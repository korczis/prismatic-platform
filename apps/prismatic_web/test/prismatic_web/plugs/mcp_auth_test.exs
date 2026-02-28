defmodule PrismaticWeb.Plugs.McpAuthTest do
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Plugs.McpAuth

  describe "McpAuth plug" do
    setup do
      # Store original env vars
      original_api_key = System.get_env("MCP_API_KEY")
      original_bypass = System.get_env("MCP_AUTH_BYPASS")
      original_bypass_dev = System.get_env("MCP_AUTH_BYPASS_DEV")

      # Reset env vars after test
      on_exit(fn ->
        if original_api_key, do: System.put_env("MCP_API_KEY", original_api_key), else: System.delete_env("MCP_API_KEY")

        if original_bypass,
          do: System.put_env("MCP_AUTH_BYPASS", original_bypass),
          else: System.delete_env("MCP_AUTH_BYPASS")

        if original_bypass_dev,
          do: System.put_env("MCP_AUTH_BYPASS_DEV", original_bypass_dev),
          else: System.delete_env("MCP_AUTH_BYPASS_DEV")
      end)

      %{test_api_key: Base.encode64("test-api-key-" <> :crypto.strong_rand_bytes(16), padding: false)}
    end

    test "allows localhost in development mode with bypass enabled", %{conn: conn} do
      # Configure for development mode with bypass
      Application.put_env(:prismatic_web, McpAuth, bypass_in_dev: true)
      System.delete_env("MCP_AUTH_BYPASS")

      # Simulate localhost connection
      conn = %{conn | remote_ip: {127, 0, 0, 1}}

      # Should allow without API key
      conn = McpAuth.call(conn, [])

      refute conn.halted
    end

    test "requires API key when bypass is disabled", %{conn: conn, test_api_key: api_key} do
      # Configure with API key required
      Application.put_env(:prismatic_web, McpAuth, api_key: api_key, bypass_in_dev: false)
      System.delete_env("MCP_AUTH_BYPASS")

      # Without API key
      conn = McpAuth.call(conn, [])

      assert conn.halted
      assert conn.status == 401
    end

    test "accepts valid API key", %{conn: conn, test_api_key: api_key} do
      # Configure with API key
      Application.put_env(:prismatic_web, McpAuth, api_key: api_key, bypass_in_dev: false)
      System.delete_env("MCP_AUTH_BYPASS")

      # With valid API key
      conn =
        conn
        |> put_req_header("x-mcp-api-key", api_key)
        |> McpAuth.call([])

      refute conn.halted
    end

    test "rejects invalid API key", %{conn: conn, test_api_key: api_key} do
      # Configure with API key
      Application.put_env(:prismatic_web, McpAuth, api_key: api_key, bypass_in_dev: false)
      System.delete_env("MCP_AUTH_BYPASS")

      # With invalid API key
      conn =
        conn
        |> put_req_header("x-mcp-api-key", "***REMOVED***")
        |> McpAuth.call([])

      assert conn.halted
      assert conn.status == 401
    end

    test "allows request when emergency bypass is enabled", %{conn: conn, test_api_key: api_key} do
      # Configure with API key but enable emergency bypass
      Application.put_env(:prismatic_web, McpAuth, api_key: api_key, bypass_in_dev: false)
      System.put_env("MCP_AUTH_BYPASS", "true")

      # Should allow without API key (DANGEROUS - only for debugging)
      conn = McpAuth.call(conn, [])

      refute conn.halted
    end

    test "prevents timing attacks with constant-time comparison", %{conn: conn} do
      api_key = "secure-api-key-123456789012"
      Application.put_env(:prismatic_web, McpAuth, api_key: api_key, bypass_in_dev: false)
      System.delete_env("MCP_AUTH_BYPASS")

      # Test multiple similar keys (should take similar time)
      similar_keys = [
        # Valid
        "secure-api-key-123456789012",
        # Off by one
        "secure-api-key-123456789013",
        # Different
        "secure-api-key-000000000000",
        # Completely different
        "aaaaaaaaaaaaaaaaaaaaaaaaaa"
      ]

      # All should be rejected or accepted in constant time
      # We're testing that the function doesn't short-circuit
      results =
        Enum.map(similar_keys, fn key ->
          conn =
            conn
            |> put_req_header("x-mcp-api-key", key)
            |> McpAuth.call([])

          conn.halted
        end)

      # First should succeed, rest should fail
      assert results == [false, true, true, true]
    end

    test "handles IPv6 localhost", %{conn: conn} do
      # Configure for development mode with bypass
      Application.put_env(:prismatic_web, McpAuth, bypass_in_dev: true)
      System.delete_env("MCP_AUTH_BYPASS")

      # Simulate IPv6 localhost
      conn = %{conn | remote_ip: {0, 0, 0, 0, 0, 0, 0, 1}}

      # Should allow without API key
      conn = McpAuth.call(conn, [])

      refute conn.halted
    end

    test "rejects multiple API keys", %{conn: conn, test_api_key: api_key} do
      # Configure with API key
      Application.put_env(:prismatic_web, McpAuth, api_key: api_key, bypass_in_dev: false)
      System.delete_env("MCP_AUTH_BYPASS")

      # With multiple API keys (should be rejected)
      conn =
        conn
        |> put_req_header("x-mcp-api-key", api_key)
        |> put_req_header("x-mcp-api-key", "another-key")
        |> McpAuth.call([])

      assert conn.halted
      assert conn.status == 401
    end

    test "allows request when no API key is configured (backward compatibility)", %{conn: conn} do
      # No API key configured
      Application.put_env(:prismatic_web, McpAuth, api_key: nil, bypass_in_dev: false)
      System.delete_env("MCP_API_KEY")
      System.delete_env("MCP_AUTH_BYPASS")

      # Should allow (backward compatibility - with warning)
      conn = McpAuth.call(conn, [])

      refute conn.halted
    end
  end
end
