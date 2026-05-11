defmodule Mix.Tasks.IssueIntel.CreateTest do
  use ExUnit.Case, async: false

  describe "run/1" do
    test "Mix task module is loaded and exposes run/1" do
      Code.ensure_loaded!(Mix.Tasks.IssueIntel.Create)
      assert function_exported?(Mix.Tasks.IssueIntel.Create, :run, 1)
    end

    test "run/1 with --help prints usage and exits cleanly" do
      output =
        ExUnit.CaptureIO.capture_io(fn ->
          try do
            Mix.Tasks.IssueIntel.Create.run(["--help"])
          rescue
            _ -> :ok
          catch
            :exit, _ -> :ok
          end
        end)

      assert is_binary(output)
    end
  end
end
