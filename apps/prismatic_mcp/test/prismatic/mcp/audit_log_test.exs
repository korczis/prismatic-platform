defmodule Prismatic.MCP.AuditLogTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.AuditLog

  test "module loaded" do
    assert Code.ensure_loaded?(AuditLog)
  end

  test "log_execution/1 returns :ok" do
    entry = %{
      tool: "test.tool",
      params: %{},
      result: {:ok, %{}},
      duration_ms: 10,
      source: :test
    }

    assert :ok = AuditLog.log_execution(entry)
  end

  test "get_stats/0 returns stats map" do
    stats = AuditLog.get_stats()
    assert is_map(stats)
    assert Map.has_key?(stats, :total)
  end
end
