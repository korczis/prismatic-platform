defmodule Mix.Tasks.Systematic.IntegrateTest do
  @moduledoc """
  `mix systematic.integrate` compiles each environment through
  `mix compile.strict` (#2141). The root compile it used before exited 0 with
  an umbrella app's warning (#2070), so it reported "PASSED (0 warnings)".
  These tests drive `compile_environment/2` with an injected runner and check
  that the task's `run/1` entry point is unchanged.
  """

  # Mix.shell/1 is global, so the tests that swap it do not run async.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Systematic.Integrate

  setup do
    previous = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous) end)
  end

  defp runner(reply) do
    parent = self()

    fn command, args, opts ->
      send(parent, {:ran, command, args, opts})
      reply
    end
  end

  describe "compile_environment/2" do
    test "a clean run is :ok and MIX_ENV reaches the child, not this VM" do
      output = "compile.strict: 97 umbrella apps compiled with no warnings\n"
      before = System.get_env("MIX_ENV")

      assert :ok = Integrate.compile_environment(:prod, runner: runner({output, 0}))
      assert_received {:ran, "mix", ["compile.strict"], opts}
      assert opts[:env] == [{"MIX_ENV", "prod"}]
      assert System.get_env("MIX_ENV") == before
    end

    test "listed warnings are an error and are shown" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: unused alias Foo
          apps/a/lib/a.ex:1:3
      """

      assert {:error, "compile.strict: 1 warning(s) and 0 error(s)"} =
               Integrate.compile_environment(:dev, runner: runner({output, 1}))

      assert_received {:mix_shell, :info, ["      warning: unused alias Foo"]}
    end

    test "the silent exit 0 of a warm root compile is an error, never PASSED" do
      assert {:error, "compile.strict: no verdict (" <> _} =
               Integrate.compile_environment(:test, runner: runner({"", 0}))
    end
  end

  test "the task module still exposes run/1" do
    assert {:module, Integrate} = Code.ensure_loaded(Integrate)
    assert function_exported?(Integrate, :run, 1)
  end
end
