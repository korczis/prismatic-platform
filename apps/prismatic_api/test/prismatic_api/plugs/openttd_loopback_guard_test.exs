defmodule PrismaticApi.Plugs.OpenttdLoopbackGuardTest do
  @moduledoc """
  Direct unit tests for `PrismaticApi.Plugs.OpenttdLoopbackGuard` — refuses
  external (non-loopback) requests to `/api/openttd/*` unless explicitly
  overridden via `PRISMATIC_OPENTTD_ALLOW_EXTERNAL=true`. Mirrors
  `McpLoopbackGuardTest` for the sibling MCP plug.
  """

  use ExUnit.Case, async: false

  import Plug.Test

  alias PrismaticApi.Plugs.OpenttdLoopbackGuard

  setup do
    original = System.get_env("PRISMATIC_OPENTTD_ALLOW_EXTERNAL")
    System.delete_env("PRISMATIC_OPENTTD_ALLOW_EXTERNAL")

    on_exit(fn ->
      if original, do: System.put_env("PRISMATIC_OPENTTD_ALLOW_EXTERNAL", original)
    end)

    :ok
  end

  test "loopback IPv4 127.0.0.1 passes" do
    conn = %{conn(:get, "/api/openttd/decision") | remote_ip: {127, 0, 0, 1}}
    out = OpenttdLoopbackGuard.call(conn, [])
    refute out.halted
  end

  test "loopback IPv6 ::1 passes" do
    conn = %{conn(:get, "/api/openttd/decision") | remote_ip: {0, 0, 0, 0, 0, 0, 0, 1}}
    out = OpenttdLoopbackGuard.call(conn, [])
    refute out.halted
  end

  test "non-loopback IPv4 192.168.1.10 is denied with 403 EXTERNAL_BIND_DENIED" do
    conn = %{conn(:get, "/api/openttd/decision") | remote_ip: {192, 168, 1, 10}}
    out = OpenttdLoopbackGuard.call(conn, [])

    assert out.halted
    assert out.status == 403
    body = Jason.decode!(out.resp_body)
    assert body["error"]["code"] == "EXTERNAL_BIND_DENIED"
  end

  test "non-loopback IP passes when PRISMATIC_OPENTTD_ALLOW_EXTERNAL=true" do
    System.put_env("PRISMATIC_OPENTTD_ALLOW_EXTERNAL", "true")
    conn = %{conn(:get, "/api/openttd/decision") | remote_ip: {10, 0, 0, 5}}
    out = OpenttdLoopbackGuard.call(conn, [])
    refute out.halted
  end
end
