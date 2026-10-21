defmodule Mix.Tasks.Mission.StatusTest do
  @moduledoc """
  `mix mission.status` reports compilation from `mix compile.strict` (#2141).
  The root compile it used before exited 0 with an umbrella app's warning
  (#2070), so the status read :success. These tests drive
  `compilation_status/1` with an injected runner and check that the task's
  `run/1` entry point is unchanged.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Mission.Status

  defp runner(reply), do: fn _command, _args, _opts -> reply end

  describe "compilation_status/1" do
    test "a clean run is success with zero counts" do
      output = "compile.strict: 97 umbrella apps compiled with no warnings\n"

      assert %{status: :success, warnings: 0, errors: 0} =
               Status.compilation_status(runner: runner({output, 0}))
    end

    test "listed warnings without an error are warnings" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: unused alias Foo
          apps/a/lib/a.ex:1:3
      """

      assert %{status: :warnings, warnings: 1, errors: 0} =
               Status.compilation_status(runner: runner({output, 1}))
    end

    test "a compile error is errors with both counts" do
      output = """
      compile.strict: 1 warnings and 1 errors in 97 umbrella apps. Fix every one listed below.
        error: undefined function f/0
          apps/a/lib/a.ex:9:5
        warning: unused alias Foo
          apps/a/lib/a.ex:1:3
      """

      assert %{status: :errors, warnings: 1, errors: 1} =
               Status.compilation_status(runner: runner({output, 1}))
    end

    test "an unread run is unknown with nil counts, never 0/0" do
      assert %{status: :unknown, warnings: nil, errors: nil, reason: reason} =
               Status.compilation_status(runner: runner({"", 0}))

      assert reason == "mix compile.strict exited 0 without its verdict line"
    end
  end

  test "the task module still exposes run/1" do
    assert {:module, Status} = Code.ensure_loaded(Status)
    assert function_exported?(Status, :run, 1)
  end
end
