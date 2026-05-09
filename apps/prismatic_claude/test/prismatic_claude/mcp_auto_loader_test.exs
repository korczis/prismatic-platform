defmodule PrismaticClaude.McpAutoLoaderTest do
  @moduledoc """
  Smoke tests for PrismaticClaude.McpAutoLoader.

  Auto-loader is a GenServer that periodically health-checks MCP servers.
  Crashes here previously cascaded Task.Supervisor terminations every
  30s, starving the BEAM scheduler — see B5 commit body for full
  diagnosis. The fix added nil-handling to check_server_health/1.
  """

  use ExUnit.Case, async: true

  doctest PrismaticClaude.McpAutoLoader

  test "module loads successfully" do
    assert Code.ensure_loaded?(PrismaticClaude.McpAutoLoader)
  end

  test "module exposes start_link/1 callback" do
    assert function_exported?(PrismaticClaude.McpAutoLoader, :start_link, 1)
  end
end
