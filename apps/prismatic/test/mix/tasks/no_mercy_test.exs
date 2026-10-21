defmodule Mix.Tasks.NoMercyTest do
  @moduledoc """
  `mix no_mercy` phase 2 runs `mix compile.strict` in a child process (#2141).
  The in-process compile it used before returned :noop after
  `@requirements ["compile"]`, so the phase always failed. These tests drive
  `compilation_phase/2` with an injected runner and check that the task's
  `run/1` entry point is unchanged.
  """

  # Mix.shell/1 is global, so the tests that swap it do not run async.
  use ExUnit.Case, async: false

  alias Mix.Tasks.NoMercy

  @results %{quality_gates: :pass, compilation: :not_run}

  setup do
    previous = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous) end)
  end

  defp runner(reply), do: fn _command, _args, _opts -> reply end

  describe "compilation_phase/2" do
    test "a clean compile.strict run passes" do
      output = "compile.strict: 97 umbrella apps compiled with no warnings\n"

      assert %{compilation: :pass, quality_gates: :pass} =
               NoMercy.compilation_phase(@results, runner: runner({output, 0}))
    end

    test "a listed warning fails and names the counts" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: unused alias Foo
          apps/a/lib/a.ex:1:3
      """

      assert %{compilation: :fail} =
               NoMercy.compilation_phase(@results, runner: runner({output, 1}))

      assert_received {:mix_shell, :error, ["   compile.strict: 1 warning(s) and 0 error(s)"]}
    end

    test "an unread run fails" do
      assert %{compilation: :fail} = NoMercy.compilation_phase(@results, runner: runner({"", 0}))
      assert_received {:mix_shell, :error, ["   compile.strict: no verdict (" <> _]}
    end
  end

  test "the task module still exposes run/1" do
    assert {:module, NoMercy} = Code.ensure_loaded(NoMercy)
    assert function_exported?(NoMercy, :run, 1)
  end
end
