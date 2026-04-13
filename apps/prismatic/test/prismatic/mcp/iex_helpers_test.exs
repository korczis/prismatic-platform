defmodule Prismatic.MCP.IExHelpersTest do
  use ExUnit.Case, async: true

  test "module is loaded and accessible" do
    assert Code.ensure_loaded?(Prismatic.MCP.IExHelpers)
  end

  test "defines mcp_exec/2 function" do
    functions = Prismatic.MCP.IExHelpers.__info__(:functions)
    assert {:mcp_exec, 2} in functions
  end
end
