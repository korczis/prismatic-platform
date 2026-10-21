defmodule Mix.Tasks.Quality.OsintCompileCheckTest do
  @moduledoc """
  Layer 1 of `mix quality.osint` runs `mix compile.strict` (#2141). A root
  `mix compile --warnings-as-errors --force` exits 0 with an umbrella app's
  warning (#2070), so the layer passed whenever it ran from the umbrella root.
  These tests drive `compile_check/1` with an injected runner.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Quality.Osint

  defp runner(reply) do
    parent = self()

    fn command, args, opts ->
      send(parent, {:ran, command, args, opts})
      reply
    end
  end

  describe "compile_check/1" do
    test "runs mix compile.strict under a 300 s timeout, not a root compile" do
      output = "compile.strict: 97 umbrella apps compiled with no warnings\n"

      assert {:ok, ^output} = Osint.compile_check(runner({output, 0}))
      assert_received {:ran, "timeout", ["300s", "mix", "compile.strict"], opts}
      assert opts[:stderr_to_stdout] == true
    end

    test "a failing compile.strict fails the layer with its output" do
      output = "compile.strict: 1 warnings and 0 errors in 97 umbrella apps.\n"

      assert {:error, "exit code 1: " <> ^output} = Osint.compile_check(runner({output, 1}))
    end

    test "a missing compile.strict task fails the layer" do
      output = "** (Mix) The task \"compile.strict\" could not be found\n"

      assert {:error, "exit code 1: ** (Mix) The task" <> _} =
               Osint.compile_check(runner({output, 1}))
    end

    test "a timeout fails the layer" do
      assert {:error, "timeout after 300s"} = Osint.compile_check(runner({"", 124}))
    end

    test "a runner that cannot start fails the layer instead of raising" do
      failing = fn _command, _args, _opts -> raise ErlangError, original: :enoent end

      assert {:error, "execution failed: " <> _} = Osint.compile_check(failing)
    end
  end
end
