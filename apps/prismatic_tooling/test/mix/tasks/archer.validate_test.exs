defmodule Mix.Tasks.Archer.ValidateTest do
  @moduledoc """
  Regression tests for the compilation gate of `mix archer.validate` (#2070).

  The gate ran a root `mix compile --warnings-as-errors --force` and passed on
  exit 0. At the umbrella root that compile exits 0 while a child app prints a
  warning, so the gate reported "Compilation succeeded" on a tree with
  warnings. It now runs `mix compile.strict --force`. The command runner is
  injected, so no compile runs here; the task's `run/1` entry point is not
  exercised, because it compiles and tests the whole umbrella.
  """

  # Mix.shell/1 is global, so these tests do not run concurrently.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Archer.Validate

  setup do
    previous = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous) end)
    :ok
  end

  defp recording_cmd(output, status) do
    test_pid = self()

    fn command, args, opts ->
      send(test_pid, {:cmd, command, args, opts})
      {output, status}
    end
  end

  describe "validate_compilation/2" do
    test "runs mix compile.strict --force in the requested env" do
      assert {:passed, "Compilation succeeded"} =
               Validate.validate_compilation("test", recording_cmd("", 0))

      assert_received {:cmd, "mix", ["compile.strict", "--force"], opts}
      assert {"MIX_ENV", "test"} in Keyword.fetch!(opts, :env)
      assert Keyword.fetch!(opts, :stderr_to_stdout)
    end

    test "never runs a root compile --warnings-as-errors" do
      Validate.validate_compilation("dev", recording_cmd("", 0))

      assert_received {:cmd, "mix", args, _opts}
      refute "--warnings-as-errors" in args
      refute "compile" in args
    end

    test "a warning reported by compile.strict fails the gate and is listed" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps.
        warning: function probe/1 is unused
          apps/prismatic_lean/lib/prismatic_lean.ex:18:8
      """

      assert {:failed, "Compilation failed", %{exit_code: 1, errors: errors}} =
               Validate.validate_compilation("dev", recording_cmd(output, 1))

      assert Enum.any?(errors, &(&1 =~ "warning: function probe/1 is unused"))
    end
  end
end
