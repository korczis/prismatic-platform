defmodule Mix.Tasks.Mcp.ServeTest do
  @moduledoc "Smoke contract test for mix mcp.serve."
  use ExUnit.Case, async: true

  test "task module exists and exposes run/1" do
    assert Code.ensure_loaded?(Mix.Tasks.Mcp.Serve)
    assert function_exported?(Mix.Tasks.Mcp.Serve, :run, 1)
  end
end
