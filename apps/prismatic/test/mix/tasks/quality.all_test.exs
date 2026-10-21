defmodule Mix.Tasks.Quality.AllTest do
  @moduledoc """
  `mix quality.all` reads each environment's compile verdict from
  `mix compile.strict` (#2141). The root compile it used before exited 0 with
  an umbrella app's warning (#2070) and printed nothing on a warm build, so the
  check passed any tree. These tests drive `compilation_check/2` with an
  injected runner instead of a real child `mix`, and check that the task's
  `run/1` entry point is unchanged.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Quality.All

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
    test "a clean run passes and runs compile.strict in the given env" do
      assert %{status: :pass, name: "Compilation (prod)", count: 0, violations: []} =
               All.compilation_check(:prod, runner: runner({@success, 0}))

      assert_received {:ran, "mix", ["compile.strict"], opts}
      assert opts[:env] == [{"MIX_ENV", "prod"}]
    end

    test "listed warnings fail with their lines and count" do
      assert %{status: :fail, count: 2, violations: [first, _second]} =
               All.compilation_check(:dev, runner: runner({@warnings, 1}))

      assert first == "warning: variable \"x\" is unused"
    end

    test "a compile error fails and counts" do
      assert %{status: :fail, count: 1, violations: ["error: undefined function f/0"]} =
               All.compilation_check(:test, runner: runner({@error, 1}))
    end

    test "the silent exit 0 of a warm root compile is an error, never a pass" do
      assert %{status: :error, count: -1, violations: [reason]} =
               All.compilation_check(:dev, runner: runner({"", 0}))

      assert reason == "mix compile.strict exited 0 without its verdict line"
    end

    test "a child that cannot start is an error, never a pass" do
      failing = fn _command, _args, _opts -> raise ErlangError, original: :enoent end

      assert %{status: :error, count: -1} = All.compilation_check(:dev, runner: failing)
    end
  end

  test "the task module still exposes run/1" do
    assert {:module, All} = Code.ensure_loaded(All)
    assert function_exported?(All, :run, 1)
  end
end
