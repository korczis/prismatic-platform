defmodule Mix.Tasks.Mcp.StdioTest do
  @moduledoc """
  Smoke tests for `mix mcp.stdio` task.

  This task launches an MCP stdio child server. ParentWatchdog is wired
  in B6 so the child self-terminates if parent BEAM disappears.
  """

  use ExUnit.Case, async: true

  test "task module loads and exposes run/1 callback" do
    assert Code.ensure_loaded?(Mix.Tasks.Mcp.Stdio)
    assert function_exported?(Mix.Tasks.Mcp.Stdio, :run, 1)
  end

  test "task module declares Mix.Task behaviour" do
    behaviours =
      :attributes
      |> Mix.Tasks.Mcp.Stdio.__info__()
      |> Keyword.get_values(:behaviour)
      |> List.flatten()

    assert Mix.Task in behaviours
  end
end
