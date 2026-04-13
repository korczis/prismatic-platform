defmodule Mix.Tasks.Mcp.ExecTest do
  use ExUnit.Case, async: true

  test "module is loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Mcp.Exec)
  end

  test "task uses Executor for execution" do
    # Verify the task references the canonical Executor, not the old Exec
    source = File.read!("lib/mix/tasks/mcp.exec.ex")
    assert source =~ "Prismatic.MCP.Executor.execute"
    assert source =~ "Prismatic.MCP.Executor.list_tools"
  end
end
