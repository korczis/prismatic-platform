defmodule Prismatic.Dev.Bench.Scenarios.TestOnly do
  @moduledoc """
  Scenario E — test-only edit.

  Fixture: a no-op comment appended to
  `apps/prismatic_resilience/test/prismatic_resilience_test.exs`. Phase
  `"compile"` must compile zero modules (test files are not compiled in
  `:dev`); phase `"tests_affected"` runs that one test file inside the app
  and must pass with at most the 3 tests the file contains.
  """

  @behaviour Prismatic.Dev.Bench.Scenario

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Scenarios.Edit

  @app_dir "apps/prismatic_resilience"
  @test_file "test/prismatic_resilience_test.exs"
  @fixture Path.join(@app_dir, @test_file)
  @max_tests 3

  @impl true
  def name, do: "E"

  @impl true
  def description, do: "test-only edit: zero modules compiled, one test file selected"

  @impl true
  def fixture_path, do: @fixture

  @impl true
  def expectation,
    do: "compile: modules_compiled == 0; tests_affected: exit 0, <= #{@max_tests} tests"

  @impl true
  def setup(%Context{} = ctx), do: Edit.setup(ctx, name(), @fixture)

  @impl true
  def run(%Context{} = ctx) do
    ctx
    |> Edit.run_compile()
    |> Context.exec("tests_affected", ["test", @test_file],
      cwd: Path.join(ctx.repo_root, @app_dir),
      env: %{"MIX_ENV" => "test"}
    )
  end

  @impl true
  def assert(ctx, phases) do
    with :ok <- Edit.assert_compile(phases, &(&1 == 0), "== 0") do
      assert_tests(
        Context.phase(ctx, "tests_affected"),
        Map.get(ctx.outputs, "tests_affected", "")
      )
    end
  end

  @impl true
  def cleanup(%Context{} = ctx), do: Edit.cleanup(ctx)

  @doc """
  Parse the ExUnit summary (`N tests, M failures`) test count; `nil` when absent.

  ## Examples

      iex> Prismatic.Dev.Bench.Scenarios.TestOnly.tests_run("Finished in 0.1 seconds\\n3 tests, 0 failures\\n")
      3
      iex> Prismatic.Dev.Bench.Scenarios.TestOnly.tests_run("1 test, 0 failures")
      1
      iex> Prismatic.Dev.Bench.Scenarios.TestOnly.tests_run("")
      nil
  """
  @spec tests_run(String.t()) :: non_neg_integer() | nil
  def tests_run(output) do
    case Regex.run(~r/(\d+) tests?, \d+ failures?/, output, capture: :all_but_first) do
      [n] -> String.to_integer(n)
      nil -> nil
    end
  end

  defp assert_tests(nil, _output), do: {:violation, "no tests_affected phase recorded"}
  defp assert_tests(%{exit_status: nil}, _output), do: {:violation, "tests_affected timed out"}

  defp assert_tests(%{exit_status: code}, _output) when code != 0,
    do: {:violation, "tests_affected exited #{code}"}

  defp assert_tests(_phase, output) do
    case tests_run(output) do
      nil -> {:violation, "tests_affected: no ExUnit summary in output"}
      n when n <= @max_tests -> :ok
      n -> {:violation, "tests_affected ran #{n} tests, expected <= #{@max_tests}"}
    end
  end
end
