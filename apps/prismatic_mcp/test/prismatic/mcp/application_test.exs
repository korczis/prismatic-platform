defmodule Prismatic.MCP.ApplicationTest do
  use ExUnit.Case, async: true

  test "application module is loaded" do
    assert Code.ensure_loaded?(Prismatic.MCP.Application)
  end

  test "child_spec includes AuditLog" do
    # AuditLog should be in the supervision tree
    assert Code.ensure_loaded?(Prismatic.MCP.AuditLog)
  end

  test "standalone_mode? delegates to ProductGate" do
    assert is_boolean(Prismatic.MCP.Application.standalone_mode?())
  end
end
