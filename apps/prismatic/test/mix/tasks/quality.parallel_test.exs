defmodule Mix.Tasks.Quality.ParallelTest do
  @moduledoc """
  `mix quality.parallel` reads its compile verdict from `mix compile.strict`
  (#2141). The root compile it used before exited 0 with an umbrella app's
  warning (#2070) and reported "No warnings". `--fix` stays lenient for
  warnings only; a compile error or an unread run fails in both modes. These
  tests drive `compilation_check/2` with an injected runner and check that
  the task's `run/1` entry point is unchanged.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Quality.Parallel

  @success "compile.strict: 97 umbrella apps compiled with no warnings\n"

  @warnings """
  compile.strict: 2 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
    warning: variable "x" is unused
      apps/a/lib/a.ex:3:7
    warning: unused alias Foo
      apps/a/lib/a.ex:1:3
  """

  @error """
  compile.strict: 0 warnings and 1 errors in 97 umbrella apps. Fix every one listed below.
    error: undefined function f/0
      apps/a/lib/a.ex:9:5
  """

  defp runner(reply) do
    parent = self()

    fn command, args, opts ->
      send(parent, {:ran, command, args, opts})
      reply
    end
  end

  describe "compilation_check/2" do
    test "a clean run is ok in both modes" do
      assert {:ok, "No warnings"} =
               Parallel.compilation_check(false, runner: runner({@success, 0}))

      assert_received {:ran, "mix", ["compile.strict"], _opts}

      assert {:ok, "No warnings"} =
               Parallel.compilation_check(true, runner: runner({@success, 0}))
    end

    test "warnings fail without --fix" do
      assert {:error, "compile.strict: 2 warning(s) and 0 error(s)"} =
               Parallel.compilation_check(false, runner: runner({@warnings, 1}))
    end

    test "--fix is lenient for warnings and says how many" do
      assert {:ok, "2 warnings (not failing in --fix mode)"} =
               Parallel.compilation_check(true, runner: runner({@warnings, 1}))
    end

    test "a compile error fails even with --fix" do
      assert {:error, "compile.strict: 0 warning(s) and 1 error(s)"} =
               Parallel.compilation_check(true, runner: runner({@error, 1}))
    end

    test "the silent exit 0 of a warm root compile fails even with --fix" do
      assert {:error, "compile.strict: no verdict (" <> _} =
               Parallel.compilation_check(true, runner: runner({"", 0}))
    end
  end

  test "the task module still exposes run/1" do
    assert {:module, Parallel} = Code.ensure_loaded(Parallel)
    assert function_exported?(Parallel, :run, 1)
  end
end
