defmodule Mix.Tasks.Quality.GatesParallelTest do
  @moduledoc """
  `mix quality.gates_parallel` reads each environment's compile verdict from
  `mix compile.strict` (#2141). The root compile it used before exited 0 with
  an umbrella app's warning (#2070), so the gate passed any tree. These tests
  drive `compilation_check/2` with an injected runner and check that the
  task's `run/1` entry point is unchanged.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Quality.GatesParallel

  @success "compile.strict: 97 umbrella apps compiled with no warnings\n"

  @mixed """
  compile.strict: 1 warnings and 1 errors in 97 umbrella apps. Fix every one listed below.
    error: undefined function f/0
      apps/a/lib/a.ex:9:5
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

  describe "compilation_check/2" do
    test "a clean run passes and runs compile.strict in the given env" do
      assert {:pass, %{environment: :test, warnings: 0}} =
               GatesParallel.compilation_check(:test, runner: runner({@success, 0}))

      assert_received {:ran, "mix", ["compile.strict"], opts}
      assert opts[:env] == [{"MIX_ENV", "test"}]
    end

    test "warnings and errors fail with both counts" do
      assert {:fail, %{environment: :dev, warnings: 1, errors: 1}} =
               GatesParallel.compilation_check(:dev, runner: runner({@mixed, 1}))
    end

    test "the silent exit 0 of a warm root compile fails with the reason" do
      assert {:fail, %{environment: :prod, error: reason}} =
               GatesParallel.compilation_check(:prod, runner: runner({"", 0}))

      assert reason == "mix compile.strict exited 0 without its verdict line"
    end

    test "a missing compile.strict task fails, never passes" do
      output = "** (Mix) The task \"compile.strict\" could not be found\n"

      assert {:fail, %{error: "mix compile.strict exited 1: ** (Mix) The task" <> _}} =
               GatesParallel.compilation_check(:dev, runner: runner({output, 1}))
    end
  end

  test "the task module still exposes run/1" do
    assert {:module, GatesParallel} = Code.ensure_loaded(GatesParallel)
    assert function_exported?(GatesParallel, :run, 1)
  end
end
