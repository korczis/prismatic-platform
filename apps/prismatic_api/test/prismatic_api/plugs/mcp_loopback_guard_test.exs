defmodule PrismaticApi.Plugs.McpLoopbackGuardTest do
  @moduledoc """
  Direct unit tests for `PrismaticApi.Plugs.McpLoopbackGuard` — refuses
  external (non-loopback) requests to `/api/mcp/*` unless explicitly
  overridden via `PRISMATIC_MCP_ALLOW_EXTERNAL=true`.
  """

  use ExUnit.Case, async: false

  import Plug.Test

  alias PrismaticApi.Plugs.McpLoopbackGuard

  setup do
    original = System.get_env("PRISMATIC_MCP_ALLOW_EXTERNAL")
    System.delete_env("PRISMATIC_MCP_ALLOW_EXTERNAL")

    on_exit(fn ->
      if original, do: System.put_env("PRISMATIC_MCP_ALLOW_EXTERNAL", original)
    end)

    :ok
  end

  test "loopback IPv4 127.0.0.1 passes" do
    conn = %{conn(:get, "/api/mcp/describe") | remote_ip: {127, 0, 0, 1}}
    out = McpLoopbackGuard.call(conn, [])
    refute out.halted
  end

  test "loopback IPv6 ::1 passes" do
    conn = %{conn(:get, "/api/mcp/describe") | remote_ip: {0, 0, 0, 0, 0, 0, 0, 1}}
    out = McpLoopbackGuard.call(conn, [])
    refute out.halted
  end

  test "non-loopback IPv4 192.168.1.10 is denied with 403 EXTERNAL_BIND_DENIED" do
    conn = %{conn(:get, "/api/mcp/exec") | remote_ip: {192, 168, 1, 10}}
    out = McpLoopbackGuard.call(conn, [])

    assert out.halted
    assert out.status == 403
    body = Jason.decode!(out.resp_body)
    assert body["error"]["code"] == "EXTERNAL_BIND_DENIED"
  end

  test "non-loopback IP passes when PRISMATIC_MCP_ALLOW_EXTERNAL=true" do
    System.put_env("PRISMATIC_MCP_ALLOW_EXTERNAL", "true")
    conn = %{conn(:get, "/api/mcp/exec") | remote_ip: {10, 0, 0, 5}}
    out = McpLoopbackGuard.call(conn, [])
    refute out.halted
  end
end
