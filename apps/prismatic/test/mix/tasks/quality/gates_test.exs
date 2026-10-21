defmodule Mix.Tasks.Quality.GatesTest do
  use ExUnit.Case, async: false

  @moduledoc """
  Tests for Mix.Tasks.Quality.Gates — the comprehensive quality gate orchestrator.

  `run/1` is the task's entry point. `compilation_check/1` is public so that
  its reading of `mix compile.strict` (#2141) can be tested with an injected
  runner; every other function (`check_credo/0`, `check_dialyzer/0`,
  `calculate_quality_score/1`, etc.) is a private orchestration step. We
  therefore validate the task through its public surface:

    * Mix.Task registration/metadata (fast, no subprocesses spawned).
    * `compilation_check/1` with an injected runner (no subprocess).
    * `run/1`'s end-to-end behavior, which genuinely shells out to
      `mix compile`, `mix credo`, `mix dialyzer`, and `mix benchee.verify`.

  The end-to-end run is tagged `:integration` because — unlike a normal unit
  test — it depends on a from-scratch Dialyzer PLT build (no `priv/plts/dialyzer.plt`
  is checked in) plus a full strict Credo sweep across the umbrella. That is
  the moral equivalent of "requires a live external service": it can take
  many minutes on a cold cache, so it is excluded from the fast test loop
  the same way the project already excludes `:integration` in
  `mix.exs`'s quality alias (`test --exclude integration --exclude e2e ...`).
  """

  alias Mix.Tasks.Quality.Gates

  describe "compilation_check/1 (#2141)" do
    defp runner(reply), do: fn _command, _args, _opts -> reply end

    test "a clean compile.strict run is 0" do
      output = "compile.strict: 97 umbrella apps compiled with no warnings\n"
      assert {:ok, 0} = Gates.compilation_check(runner: runner({output, 0}))
    end

    test "every listed warning counts, a redefining-module notice included" do
      output = """
      compile.strict: 2 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: redefining module Foo (current version loaded from _build/dev/lib/a/ebin)
          apps/a/lib/foo.ex:1
        warning: unused alias Foo
          apps/a/lib/a.ex:1:3
      """

      assert {:ok, 2} = Gates.compilation_check(runner: runner({output, 1}))
    end

    test "a compile error with no warning line is an error, not 0" do
      output = """
      compile.strict: 0 warnings and 1 errors in 4 umbrella apps. Fix every one listed below.
        error: undefined function f/0
          apps/a/lib/a.ex:9:5
      """

      assert {:error, "mix compile.strict: 1 compile error(s): error: undefined function f/0"} =
               Gates.compilation_check(runner: runner({output, 1}))
    end

    test "the silent exit 0 of a warm root compile is an error, not 0" do
      assert {:error, "mix compile.strict exited 0 without its verdict line"} =
               Gates.compilation_check(runner: runner({"", 0}))
    end
  end

  describe "Mix.Task registration" do
    test "quality.gates is registered as a runnable Mix task" do
      assert Mix.Task.get("quality.gates") == Gates
    end

    test "run/1 is exported as the task's public entry point" do
      Code.ensure_loaded!(Gates)
      assert function_exported?(Gates, :run, 1)
    end

    test "shortdoc describes the task's purpose" do
      assert Mix.Task.shortdoc(Gates) =~ "quality gate"
    end

    test "moduledoc documents every check performed and the scoring formula" do
      {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} = Code.fetch_docs(Gates)

      for expected <-
            [
              "Memory Safety",
              "Timing Patterns",
              "Guard Functions",
              "Regression Prevention",
              "Compilation",
              "Credo",
              "Dialyzer",
              "Typespec Coverage",
              "mix quality.gates"
            ] do
        assert moduledoc =~ expected,
               "Expected moduledoc to mention #{inspect(expected)}"
      end
    end
  end

  describe "run/1 (end-to-end quality gate pipeline)" do
    @describetag :integration
    @tag timeout: 1_800_000

    test "runs every check, prints a summary, and either passes or raises on low score" do
      output =
        ExUnit.CaptureIO.capture_io(fn ->
          try do
            # Success path: `if score < 80 do Mix.raise(...) end` has no else
            # branch, so run/1 returns `nil` (not `:ok`) when the score clears
            # the bar.
            assert Gates.run(nil) == nil
          rescue
            e in Mix.Error ->
              # Real behavior for score < 80: `Mix.raise/1` — asserted here
              # rather than treated as a failure.
              assert Exception.message(e) =~ "Quality gates failed"
          end
        end)

      assert output =~ "Running Quality Gates"
      assert output =~ "Quality Gate Summary"
      assert output =~ "QUALITY SCORE"

      for check_label <- [
            "Memory safety",
            "Compilation",
            "Credo",
            "Dialyzer",
            "Typespec coverage"
          ] do
        assert output =~ check_label,
               "Expected quality gate summary to report on #{inspect(check_label)}"
      end
    end
  end
end
