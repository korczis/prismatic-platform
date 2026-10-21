defmodule Mix.Tasks.Feature.VerifyTest do
  @moduledoc """
  `mix feature.verify` decides "Compiles cleanly" from `mix compile.strict`
  (#2141). The root compile it used before exited 0 with an umbrella app's
  warning (#2070). These tests drive `compilation_check/1` with an injected
  runner and check that the task's `run/1` entry point is unchanged.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Feature.Verify

  @success "compile.strict: 97 umbrella apps compiled with no warnings\n"

  defp runner(reply) do
    parent = self()

    fn command, args, opts ->
      send(parent, {:ran, command, args, opts})
      reply
    end
  end

  describe "compilation_check/1" do
    test "a clean run passes and runs compile.strict in the current directory" do
      assert :pass = Verify.compilation_check(runner: runner({@success, 0}))
      assert_received {:ran, "mix", ["compile.strict"], opts}
      assert opts[:cd] == File.cwd!()
    end

    test "a listed warning fails" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: unused alias Foo
          apps/a/lib/a.ex:1:3
      """

      assert :fail = Verify.compilation_check(runner: runner({output, 1}))
    end

    test "the silent exit 0 of a warm root compile fails" do
      assert :fail = Verify.compilation_check(runner: runner({"", 0}))
    end
  end

  test "the task module still exposes run/1" do
    assert {:module, Verify} = Code.ensure_loaded(Verify)
    assert function_exported?(Verify, :run, 1)
  end
end
