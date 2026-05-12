defmodule PrismaticApi.Plugs.McpRateLimitTest do
  @moduledoc """
  Direct unit tests for `PrismaticApi.Plugs.McpRateLimit`. The plug is
  fail-open by design (request passes if the RateLimiter GenServer is
  unavailable) and respects `PRISMATIC_MCP_RATE_LIMIT=false`.
  """

  use ExUnit.Case, async: false

  import Plug.Test

  alias PrismaticApi.Plugs.McpRateLimit

  setup do
    original = System.get_env("PRISMATIC_MCP_RATE_LIMIT")

    on_exit(fn ->
      if original do
        System.put_env("PRISMATIC_MCP_RATE_LIMIT", original)
      else
        System.delete_env("PRISMATIC_MCP_RATE_LIMIT")
      end
    end)

    :ok
  end

  test "is a no-op when PRISMATIC_MCP_RATE_LIMIT=false" do
    System.put_env("PRISMATIC_MCP_RATE_LIMIT", "false")
    conn = %{conn(:get, "/api/mcp/describe") | remote_ip: {127, 0, 0, 1}}
    out = McpRateLimit.call(conn, [])
    refute out.halted
  end

  test "fail-open when RateLimiter GenServer is unavailable" do
    conn = %{conn(:get, "/api/mcp/describe") | remote_ip: {127, 0, 0, 1}}
    out = McpRateLimit.call(conn, [])
    refute out.halted
  end
end
