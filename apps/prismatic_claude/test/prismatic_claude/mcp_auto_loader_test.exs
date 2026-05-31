defmodule PrismaticClaude.McpAutoLoaderTest do
  @moduledoc """
  Smoke + behavioural tests for PrismaticClaude.McpAutoLoader.

  Auto-loader is a GenServer that periodically health-checks MCP servers.
  Crashes here previously cascaded Task.Supervisor terminations every
  30s, starving the BEAM scheduler — see B5 commit body for full
  diagnosis. The fix added nil-handling to check_server_health/1.

  The client-API `@doc` examples are illustrative (they require live MCP
  server processes and return non-deterministic values), so they are not run
  as doctests. The behavioural tests below exercise the duplicate-cleanup and
  diagnostics surface added for `mix mcp.cleanup` (issue #1787).
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.McpAutoLoader

  test "module loads successfully" do
    assert Code.ensure_loaded?(McpAutoLoader)
  end

  test "module exposes start_link/1 callback" do
    assert function_exported?(McpAutoLoader, :start_link, 1)
  end

  describe "diagnostics/0" do
    test "returns an {:ok, map} of per-server process diagnostics" do
      assert {:ok, diagnostics} = McpAutoLoader.diagnostics()
      assert is_map(diagnostics)

      # Every entry must carry the fields mix mcp.cleanup renders. Empty config
      # (no mcpServers) is a valid result and skips this assertion.
      Enum.each(diagnostics, fn {server_name, data} ->
        assert is_binary(server_name)
        assert is_integer(data.running_processes)
        assert is_list(data.config_sources)
        assert is_boolean(data.enabled)
      end)
    end
  end

  describe "cleanup_duplicates/1" do
    test "returns {:error, :server_not_found} for an unknown server" do
      # Safe: an unknown name never reaches pgrep/kill — it short-circuits on
      # config lookup, so no OS processes are touched.
      assert {:error, :server_not_found} =
               McpAutoLoader.cleanup_duplicates("nonexistent-server-#{System.unique_integer([:positive])}")
    end
  end
end
