defmodule Mix.Tasks.Mcp.CleanupTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Mcp.Cleanup

  @moduletag :mcp_cleanup

  # Regression guard for the compilation bug fixed alongside this test:
  # `print_diagnostics_table/2` used a JavaScript-style `return` (not valid
  # Elixir), which broke `mix compile` for the whole umbrella. If the module
  # fails to compile, every test in this file fails — pinning the fix.

  setup do
    Mix.Task.clear()
    :ok
  end

  describe "run/1 --help" do
    test "prints usage banner without touching the GenServer" do
      output = capture_io(fn -> Cleanup.run(["--help"]) end)

      assert output =~ "MCP Duplicate Process Cleanup"
      assert output =~ "USAGE:"
      assert output =~ "mix mcp.cleanup"
    end

    test "supports the -h alias" do
      assert capture_io(fn -> Cleanup.run(["-h"]) end) =~ "MCP Duplicate Process Cleanup"
    end

    test "documents all three flags" do
      output = capture_io(fn -> Cleanup.run(["--help"]) end)

      assert output =~ "--diagnose"
      assert output =~ "--verbose"
      assert output =~ "--help"
    end
  end
end
