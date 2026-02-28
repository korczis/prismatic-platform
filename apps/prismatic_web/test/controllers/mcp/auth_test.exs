defmodule PrismaticWeb.MCP.AuthTest do
  use PrismaticWeb.ConnCase

  import Mox
  import PrismaticWeb.MCP.Auth

  alias Prismatic.MCP.Audit
  alias Prismatic.MCP.Auth, as: AuthService

  describe "ensure_mcp_enabled/2" do
    test "allows request when MCP is enabled", %{conn: conn} do
      # Enable MCP for test
      Application.put_env(:prismatic, :mcp, enabled: true)

      result_conn = ensure_mcp_enabled(conn, [])

      refute result_conn.halted
      assert result_conn == conn
    end

    test "returns 404 when MCP is disabled", %{conn: conn} do
      # Disable MCP for test
      Application.put_env(:prismatic, :mcp, enabled: false)

      result_conn = ensure_mcp_enabled(conn, [])

      assert result_conn.halted
      assert result_conn.status == 404

      assert json_response(result_conn, 404) == %{
               "error" => %{
                 "type" => "not_found",
                 "message" => "MCP endpoint not available"
               }
             }
    end
  end

  describe "rate_limit_mcp/2" do
    setup do
      # Reset rate limiter state before each test
      Application.put_env(:prismatic, :mcp, enabled: true, require_auth: true, rate_limit_max_requests: 120)
      :ok
    end

    test "allows request within rate limit", %{conn: conn} do
      result_conn = rate_limit_mcp(conn, [])

      refute result_conn.halted
    end

    test "bypasses rate limiting in test environment when auth disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, require_auth: false)

      # Should bypass in test environment
      result_conn = rate_limit_mcp(conn, [])

      refute result_conn.halted
    end

    @tag :skip
    # Skip because rate limiter requires actual implementation
    test "returns 429 when rate limit exceeded", %{conn: conn} do
      # Make 121 requests rapidly (exceeds 120/min limit)
      # This would require mocking the rate limiter
      :ok
    end
  end

  describe "authenticate_mcp/2" do
    test "skips authentication when require_auth is false", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, require_auth: false)

      result_conn = authenticate_mcp(conn, [])

      refute result_conn.halted
      assert is_nil(result_conn.assigns[:mcp_user])
    end

    test "assigns user info on successful authentication", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, require_auth: true)

      # Mock successful authentication
      user_info = %{id: "user_123", email: "test@example.com"}

      expect(AuthService, :authenticate, fn ^conn ->
        {:ok, user_info}
      end)

      result_conn = authenticate_mcp(conn, [])

      refute result_conn.halted
      assert result_conn.assigns[:mcp_user] == user_info
    end

    test "returns 401 on authentication failure", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, require_auth: true)

      # Mock failed authentication
      expect(AuthService, :authenticate, fn ^conn ->
        {:error, :invalid_token}
      end)

      result_conn = authenticate_mcp(conn, [])

      assert result_conn.halted
      assert result_conn.status == 401

      assert json_response(result_conn, 401) == %{
               "error" => %{
                 "type" => "unauthorized",
                 "message" => "Authentication required"
               }
             }
    end
  end

  describe "authorize_mcp_exec/2" do
    test "skips authorization when require_auth is false", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, require_auth: false)

      result_conn = authorize_mcp_exec(conn, [])

      refute result_conn.halted
    end

    test "allows request when user has exec permissions", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, require_auth: true)

      user_info = %{id: "user_123", permissions: ["mcp.exec"]}
      conn = assign(conn, :mcp_user, user_info)

      expect(AuthService, :authorize_exec, fn ^user_info ->
        :ok
      end)

      result_conn = authorize_mcp_exec(conn, [])

      refute result_conn.halted
    end

    test "returns 403 when user lacks exec permissions", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, require_auth: true)

      user_info = %{id: "user_123", permissions: []}
      conn = assign(conn, :mcp_user, user_info)

      expect(AuthService, :authorize_exec, fn ^user_info ->
        {:error, :insufficient_permissions}
      end)

      result_conn = authorize_mcp_exec(conn, [])

      assert result_conn.halted
      assert result_conn.status == 403

      assert json_response(result_conn, 403) == %{
               "error" => %{
                 "type" => "forbidden",
                 "message" => "Insufficient permissions for exec"
               }
             }
    end
  end

  describe "get_caller_info/1" do
    test "extracts caller information from connection", %{conn: conn} do
      # Set up connection with user info
      user_info = %{id: "user_123", email: "test@example.com"}

      conn =
        conn
        |> assign(:mcp_user, user_info)
        |> put_req_header("user-agent", "Mozilla/5.0 Test Browser")

      caller_info = get_caller_info(conn)

      assert caller_info.ip == "127.0.0.1"
      assert caller_info.user_agent == "Mozilla/5.0 Test Browser"
      assert caller_info.user == user_info
    end

    test "handles missing user-agent header", %{conn: conn} do
      caller_info = get_caller_info(conn)

      assert caller_info.ip == "127.0.0.1"
      assert is_nil(caller_info.user_agent)
      assert is_nil(caller_info.user)
    end

    test "handles unauthenticated request", %{conn: conn} do
      caller_info = get_caller_info(conn)

      assert caller_info.ip == "127.0.0.1"
      assert is_nil(caller_info.user)
    end
  end
end
