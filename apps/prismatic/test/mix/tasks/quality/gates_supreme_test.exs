defmodule Mix.Tasks.Quality.GatesSupremeTest do
  @moduledoc """
  `mix quality.gates_supreme` reads its compile verdict from
  `mix compile.strict` (#2141). The root compile it used before printed
  nothing on a warm build (#2070) and its exit status was ignored, so the
  check read 0 warnings for any tree. These tests drive `compilation_check/1`
  with an injected runner, start the orchestrator without running a check,
  and check that the task's `run/1` entry point is unchanged.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Quality.GatesSupreme

  @success "compile.strict: 97 umbrella apps compiled with no warnings\n"

  defp runner(reply) do
    parent = self()

    fn command, args, opts ->
      send(parent, {:ran, command, args, opts})
      reply
    end
  end

  describe "compilation_check/1" do
    test "a clean run is 0 and runs compile.strict in the current Mix env" do
      assert {:ok, 0} = GatesSupreme.compilation_check(runner: runner({@success, 0}))
      assert_received {:ran, "mix", ["compile.strict"], opts}
      assert opts[:env] == [{"MIX_ENV", to_string(Mix.env())}]
    end

    test "an explicit env reaches the child" do
      assert {:ok, 0} = GatesSupreme.compilation_check(env: :prod, runner: runner({@success, 0}))
      assert_received {:ran, "mix", ["compile.strict"], opts}
      assert opts[:env] == [{"MIX_ENV", "prod"}]
    end

    test "listed warnings are the count" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: KuzuNif.load/1 is undefined
          apps/a/lib/a.ex:3:7
      """

      # The KuzuNif text was waived before; compile.strict waives nothing.
      assert {:ok, 1} = GatesSupreme.compilation_check(runner: runner({output, 1}))
    end

    test "the silent exit 0 of a warm root compile is an error, not 0" do
      assert {:error, "mix compile.strict exited 0 without its verdict line"} =
               GatesSupreme.compilation_check(runner: runner({"", 0}))
    end

    test "a killed child is an error, not 0" do
      assert {:error, "mix compile.strict exited 137: no output"} =
               GatesSupreme.compilation_check(runner: runner({"", 137}))
    end
  end

  describe "start_orchestrator/1" do
    test "starts with nothing completed and every critical check pending" do
      {:ok, pid} = GatesSupreme.start_orchestrator(%{mode: :critical, json: true})

      assert %{completed: 0, failures: 0, total: total} = GenServer.call(pid, :get_stats)
      assert total > 0
      assert GenServer.call(pid, :get_results) == %{}

      GenServer.stop(pid)
    end
  end

  test "the task module still exposes run/1" do
    assert {:module, GatesSupreme} = Code.ensure_loaded(GatesSupreme)
    assert function_exported?(GatesSupreme, :run, 1)
  end
end
