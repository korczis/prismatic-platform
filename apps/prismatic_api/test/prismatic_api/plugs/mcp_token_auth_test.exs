defmodule PrismaticApi.Plugs.McpTokenAuthTest do
  @moduledoc """
  Direct unit tests for `PrismaticApi.Plugs.McpTokenAuth` — bearer-token
  gate for `/api/mcp/*`. We construct minimal `%Plug.Conn{}` values via
  `Plug.Test.conn/3` and call the plug's `call/2` directly.
  """

  use ExUnit.Case, async: false

  import Plug.Conn, only: [put_req_header: 3]
  import Plug.Test

  alias PrismaticApi.Plugs.McpTokenAuth

  describe "token unset (loopback dev mode)" do
    setup do
      original = System.get_env("PRISMATIC_MCP_TOKEN")
      System.delete_env("PRISMATIC_MCP_TOKEN")

      on_exit(fn ->
        if original, do: System.put_env("PRISMATIC_MCP_TOKEN", original)
      end)

      :ok
    end

    test "passes through with no header" do
      conn = conn(:get, "/api/mcp/describe") |> McpTokenAuth.call([])
      refute conn.halted
    end

    test "passes through even with bogus bearer header" do
      conn =
        conn(:get, "/api/mcp/describe")
        |> put_req_header("authorization", "Bearer anything")
        |> McpTokenAuth.call([])

      refute conn.halted
    end
  end

  describe "token set" do
    setup do
      original = System.get_env("PRISMATIC_MCP_TOKEN")
      System.put_env("PRISMATIC_MCP_TOKEN", "secret-test-credential-abc")

      on_exit(fn ->
        if original do
          System.put_env("PRISMATIC_MCP_TOKEN", original)
        else
          System.delete_env("PRISMATIC_MCP_TOKEN")
        end
      end)

      :ok
    end

    test "rejects request with no Authorization header → 401 MISSING_BEARER" do
      conn = conn(:get, "/api/mcp/describe") |> McpTokenAuth.call([])

      assert conn.halted
      assert conn.status == 401
      body = Jason.decode!(conn.resp_body)
      assert body["error"]["code"] == "MISSING_BEARER"
    end

    test "rejects request with wrong credential → 401 INVALID_TOKEN" do
      conn =
        conn(:get, "/api/mcp/describe")
        |> put_req_header("authorization", "Bearer wrong-credential")
        |> McpTokenAuth.call([])

      assert conn.halted
      assert conn.status == 401
      body = Jason.decode!(conn.resp_body)
      assert body["error"]["code"] == "INVALID_TOKEN"
    end

    test "accepts request with correct credential and sets :mcp_authenticated?" do
      conn =
        conn(:get, "/api/mcp/describe")
        |> put_req_header("authorization", "Bearer secret-test-credential-abc")
        |> McpTokenAuth.call([])

      refute conn.halted
      assert conn.assigns[:mcp_authenticated?] == true
    end
  end
end
