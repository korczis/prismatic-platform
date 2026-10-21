defmodule Mix.Tasks.Dx.QuickTest do
  @moduledoc """
  `mix dx.quick` runs its checks under one time budget. Its compilation check
  now runs a full `mix compile.strict` (#2141), so a check that outlives the
  budget must be reported under its own name, not crash the task.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Dx.Quick

  @success "compile.strict: 97 umbrella apps compiled with no warnings\n"

  defp runner(reply), do: fn _command, _args, _opts -> reply end

  describe "compilation_check/1 (#2141)" do
    test "a clean compile.strict run is clean" do
      assert {:ok, %{warnings: 0, status: :clean}} =
               Quick.compilation_check(runner: runner({@success, 0}))
    end

    test "listed warnings are a warning with their count" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: unused alias Foo
          apps/a/lib/a.ex:1:3
      """

      assert {:warn, %{warnings: 1, status: :warnings}} =
               Quick.compilation_check(runner: runner({output, 1}))
    end

    test "a compile error is an error" do
      output = """
      compile.strict: 0 warnings and 1 errors in 97 umbrella apps. Fix every one listed below.
        error: undefined function f/0
          apps/a/lib/a.ex:9:5
      """

      assert {:error, %{reason: :compilation_failed, errors: 1}} =
               Quick.compilation_check(runner: runner({output, 1}))
    end

    test "the silent exit 0 of a warm root compile is an error, never clean" do
      assert {:error, %{reason: :compilation_unread}} =
               Quick.compilation_check(runner: runner({"", 0}))
    end
  end

  describe "run_checks/3" do
    test "every check's result is keyed by its name" do
      checks = [
        {:compilation, fn _opts -> {:ok, %{warnings: 0}} end},
        {:git_status, fn _opts -> {:info, %{changes: 2}} end}
      ]

      assert Quick.run_checks(checks, [], 1_000) == %{
               compilation: {:ok, %{warnings: 0}},
               git_status: {:info, %{changes: 2}}
             }
    end

    test "a check that outlives its budget is a timeout error under its own name" do
      checks = [
        {:compilation, &never_returns/1, 100},
        {:git_status, fn _opts -> {:ok, %{clean: true}} end}
      ]

      assert Quick.run_checks(checks, [], 5_000) == %{
               compilation: {:error, %{reason: :timeout}},
               git_status: {:ok, %{clean: true}}
             }
    end

    test "a check's own budget outlasts the default one" do
      checks = [
        {:compilation, fn _opts -> slow_ok(200) end, 5_000},
        {:git_status, &never_returns/1}
      ]

      assert Quick.run_checks(checks, [], 100) == %{
               compilation: {:ok, :done},
               git_status: {:error, %{reason: :timeout}}
             }
    end
  end

  defp never_returns(_opts) do
    receive do
      :never_sent -> :ok
    end
  end

  defp slow_ok(ms) do
    receive do
      :never_sent -> :ok
    after
      ms -> {:ok, :done}
    end
  end
end
