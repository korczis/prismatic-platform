defmodule Mix.Tasks.Quality.GatesCiTest do
  @moduledoc """
  `mix quality.gates_ci` reads its compile verdict from `mix compile.strict`
  in `MIX_ENV=test` (#2141). The root compile it used before printed nothing
  on a warm build (#2070) and its exit status was ignored, so the gate read 0
  warnings for any tree. These tests drive `compilation_check/1` with an
  injected runner and check that the task's `run/1` entry point is unchanged.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Quality.GatesCi

  @success "compile.strict: 97 umbrella apps compiled with no warnings\n"

  @warnings """
  compile.strict: 2 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
    warning: variable "x" is unused
      apps/a/lib/a.ex:3:7
    warning: unused alias Foo
      apps/a/lib/a.ex:1:3
  """

  defp runner(reply) do
    parent = self()

    fn command, args, opts ->
      send(parent, {:ran, command, args, opts})
      reply
    end
  end

  describe "compilation_check/1" do
    test "a clean run is 0 and always runs in MIX_ENV=test" do
      assert {:ok, 0} = GatesCi.compilation_check(env: :prod, runner: runner({@success, 0}))
      assert_received {:ran, "mix", ["compile.strict"], opts}
      assert opts[:env] == [{"MIX_ENV", "test"}]
    end

    test "listed warnings are the count" do
      assert {:ok, 2} = GatesCi.compilation_check(runner: runner({@warnings, 1}))
    end

    test "a compile error with no warning line is an error, not 0" do
      output = """
      compile.strict: 0 warnings and 1 errors in 4 umbrella apps. Fix every one listed below.
        error: undefined function f/0
          apps/a/lib/a.ex:9:5
      """

      assert {:error, "mix compile.strict: 1 compile error(s): error: undefined function f/0"} =
               GatesCi.compilation_check(runner: runner({output, 1}))
    end

    test "the silent exit 0 of a warm root compile is an error, not 0" do
      assert {:error, "mix compile.strict exited 0 without its verdict line"} =
               GatesCi.compilation_check(runner: runner({"", 0}))
    end
  end

  test "the task module still exposes run/1" do
    assert {:module, GatesCi} = Code.ensure_loaded(GatesCi)
    assert function_exported?(GatesCi, :run, 1)
  end
end
