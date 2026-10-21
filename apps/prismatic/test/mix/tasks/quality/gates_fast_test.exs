# TACH:EXEMPT - Regression test for quality gates bugfix
defmodule Mix.Tasks.Quality.GatesFastTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Regression tests for Mix.Tasks.Quality.GatesFast.

  Covers the BadMapError fix where Map.get was called on a keyword list
  returned by OptionParser.parse.
  """

  @all_clean %{
    memory_safety: {:ok, 0},
    compilation: {:ok, 0},
    regression_prevention: {:ok, 0},
    forbidden_patterns: {:ok, 0}
  }

  # .githooks/pre-push treats a line of this form, N > 0, as a real finding.
  @hook_real_violation ~r/: [1-9][0-9]* violations?/

  describe "summarize/2 — a timeout is no verdict, never a violation (#2048)" do
    alias Mix.Tasks.Quality.GatesFast

    test "one timed-out check beside three clean ones gives no verdict, not a violation" do
      # Before #2048's follow-up this was 1 violation and exit 1: a check that
      # never finished was reported as a finding in the code.
      assert %{violations: 0, timed_out: 1, crashed: 0, verdict: :no_verdict} =
               GatesFast.summarize(%{@all_clean | memory_safety: {:error, "timeout"}})
    end

    test "every check timed out: no verdict" do
      all_timeout = Map.new(@all_clean, fn {name, _} -> {name, {:error, "timeout"}} end)

      assert %{violations: 0, timed_out: 4, verdict: :no_verdict} =
               GatesFast.summarize(all_timeout)
    end

    test "a real violation beside a timed-out check still fails" do
      assert %{violations: 3, timed_out: 1, verdict: :failed} =
               GatesFast.summarize(%{
                 @all_clean
                 | memory_safety: {:ok, 3},
                   compilation: {:error, "timeout"}
               })
    end

    test "a crashed check fails; it does not become no verdict" do
      crashed = %{@all_clean | compilation: {:error, "check crashed: :killed"}}

      assert %{crashed: 1, timed_out: 0, verdict: :failed} = GatesFast.summarize(crashed)
    end

    test "a crash beside a timeout fails" do
      assert %{crashed: 1, timed_out: 1, verdict: :failed} =
               GatesFast.summarize(%{
                 @all_clean
                 | compilation: {:error, "check crashed: :killed"},
                   memory_safety: {:error, "timeout"}
               })
    end

    test "an unexpected result counts as a crash" do
      unexpected = %{@all_clean | forbidden_patterns: {:error, "Unexpected result: :x"}}
      assert %{crashed: 1, verdict: :failed} = GatesFast.summarize(unexpected)

      assert %{crashed: 1, verdict: :failed} =
               GatesFast.summarize(%{@all_clean | forbidden_patterns: {:ok, -1}})
    end

    test "a check missing from the results counts as a crash" do
      assert %{crashed: 1, verdict: :failed} =
               GatesFast.summarize(Map.delete(@all_clean, :compilation))
    end

    test "four clean checks pass" do
      assert %{violations: 0, timed_out: 0, crashed: 0, verdict: :passed} =
               GatesFast.summarize(@all_clean)
    end
  end

  describe "exit_code/3" do
    alias Mix.Tasks.Quality.GatesFast

    test "no verdict exits 3, and takes precedence over a budget overrun" do
      summary = GatesFast.summarize(%{@all_clean | compilation: {:error, "timeout"}})
      assert GatesFast.exit_code(summary, 10_000, 30_000) == 3
      assert GatesFast.exit_code(summary, 45_000, 30_000) == 3
    end

    test "a failure exits 1, whatever the time" do
      summary = GatesFast.summarize(%{@all_clean | compilation: {:ok, 2}})
      assert GatesFast.exit_code(summary, 10_000, 30_000) == 1
      assert GatesFast.exit_code(summary, 45_000, 30_000) == 1
    end

    test "a crash exits 1, never 3 — a broken check must keep blocking the push" do
      summary =
        GatesFast.summarize(%{
          @all_clean
          | compilation: {:error, "check crashed: :killed"},
            memory_safety: {:error, "timeout"}
        })

      assert GatesFast.exit_code(summary, 10_000, 30_000) == 1
    end

    test "a pass exits 0 within budget and 2 over it" do
      summary = GatesFast.summarize(@all_clean)
      assert GatesFast.exit_code(summary, 10_000, 30_000) == 0
      assert GatesFast.exit_code(summary, 45_000, 30_000) == 2
    end
  end

  describe "count_only_output/1" do
    alias Mix.Tasks.Quality.GatesFast

    test "no verdict prints a non-numeric marker, never 0" do
      summary = GatesFast.summarize(%{@all_clean | compilation: {:error, "timeout"}})
      assert GatesFast.count_only_output(summary) == "no_verdict"
    end

    test "crashed checks are part of the count" do
      summary = GatesFast.summarize(%{@all_clean | compilation: {:error, "check crashed: x"}})
      assert GatesFast.count_only_output(summary) == "1"
    end

    test "a clean run prints 0" do
      assert GatesFast.count_only_output(GatesFast.summarize(@all_clean)) == "0"
    end
  end

  describe "result_line/1 and performance_status/3 — report only what was measured" do
    alias Mix.Tasks.Quality.GatesFast

    test "the no-verdict summary says so" do
      summary = GatesFast.summarize(%{@all_clean | compilation: {:error, "timeout"}})
      line = GatesFast.result_line(summary)

      assert line =~ "RESULT: NO VERDICT"
      assert line =~ "1 of 4 checks did not complete"
    end

    test "no summary line can be mistaken for a per-check finding by the pre-push hook" do
      summaries = [
        @all_clean,
        %{@all_clean | compilation: {:error, "timeout"}},
        %{@all_clean | memory_safety: {:ok, 7}, compilation: {:error, "timeout"}},
        %{@all_clean | memory_safety: {:ok, 1}},
        %{@all_clean | compilation: {:error, "check crashed: :killed"}}
      ]

      for results <- summaries do
        line = GatesFast.result_line(GatesFast.summarize(results))
        refute Regex.match?(@hook_real_violation, line), "matches the hook regex: #{line}"
      end
    end

    test "a failed summary names crashes and timeouts beside the violation count" do
      line =
        GatesFast.result_line(
          GatesFast.summarize(%{
            @all_clean
            | memory_safety: {:ok, 2},
              compilation: {:error, "check crashed: :killed"},
              forbidden_patterns: {:error, "timeout"}
          })
        )

      assert line == "❌ RESULT: FAILED (2 violations, 1 check(s) crashed, 1 check(s) timed out)"
    end

    test "a run with an unfinished check claims no speed win" do
      # The old line computed this from the clock alone: an all-timeout run
      # printed "50% under target", a win obtained by not doing the work.
      refute GatesFast.performance_status(11_000, 30_000, 1) =~ "under target"
      assert GatesFast.performance_status(11_000, 30_000, 1) =~ "did not complete"
    end

    test "a complete run still reports its margin" do
      assert GatesFast.performance_status(15_000, 30_000, 0) == "🚀 50% under target"
      assert GatesFast.performance_status(45_000, 30_000, 0) == "⚠️  50% over target"
    end
  end

  describe "parse_args/1 (the BadMapError regression)" do
    # Regression: Map.get on the keyword list from OptionParser.parse raised
    # BadMapError. These tests used to call run/1 itself, which runs the real
    # gate: --count-only printed a count instead of raising, and --json reached
    # System.halt/1 and killed the ExUnit VM with no summary. The parsing is
    # now a pure function and is asserted directly.
    alias Mix.Tasks.Quality.GatesFast

    test "empty args give the defaults" do
      assert GatesFast.parse_args([]) == %{timeout: 30_000, count_only: false, json: false}
    end

    test "--count-only and --json are parsed from the keyword list" do
      assert %{count_only: true, json: false} = GatesFast.parse_args(["--count-only"])
      assert %{count_only: false, json: true} = GatesFast.parse_args(["--json"])
    end

    test "--timeout overrides the budget" do
      assert %{timeout: 60_000} = GatesFast.parse_args(["--timeout", "60000"])
    end
  end

  describe "run_checks/2 — real tasks: a crash is reported, it does not kill the caller" do
    alias Mix.Tasks.Quality.GatesFast
    import ExUnit.CaptureLog

    # Before the fix every check ran in a LINKED Task.async/1: a raise or an
    # abnormal exit killed the caller (the Mix VM), so a crash never reached
    # summarize/2 and these assertions never ran.
    test "a raising check and an exiting check come back as crashes" do
      log =
        capture_log(fn ->
          results =
            GatesFast.run_checks(
              [
                memory_safety: fn -> {:ok, 0} end,
                compilation: fn -> raise ArgumentError, "boom" end,
                regression_prevention: fn -> exit({:timeout, {GenServer, :call, [:x]}}) end,
                forbidden_patterns: fn -> {:ok, 0} end
              ],
              3_000
            )

          send(self(), {:results, results})
        end)

      assert_received {:results, results}
      assert results.memory_safety == {:ok, 0}
      assert {:error, "check crashed: ArgumentError: boom"} = results.compilation
      assert {:error, "check crashed: " <> reason} = results.regression_prevention
      assert reason =~ "GenServer"
      assert %{crashed: 2, verdict: :failed} = GatesFast.summarize(results)
      assert GatesFast.exit_code(GatesFast.summarize(results), 100, 30_000) == 1
      assert log =~ "boom"
    end

    test "a check that outlives its budget is a timeout beside a finished one" do
      results =
        GatesFast.run_checks(
          [memory_safety: fn -> Process.sleep(:infinity) end, compilation: fn -> {:ok, 2} end],
          1_000
        )

      assert results == %{memory_safety: {:error, "timeout"}, compilation: {:ok, 2}}
    end

    test "a crash beside a timeout blocks; it never becomes no verdict" do
      capture_log(fn ->
        results =
          GatesFast.run_checks(
            [
              memory_safety: fn -> Process.sleep(:infinity) end,
              compilation: fn -> raise "crash" end,
              regression_prevention: fn -> {:ok, 0} end,
              forbidden_patterns: fn -> {:ok, 0} end
            ],
            1_000
          )

        send(self(), {:results, results})
      end)

      assert_received {:results, results}

      assert %{timed_out: 1, crashed: 1, verdict: :failed} = GatesFast.summarize(results)
    end
  end

  describe "json_report/4 — the --json contract reports only what was measured" do
    alias Mix.Tasks.Quality.GatesFast

    test "a timeout is a check without a verdict, not a violation, and meets no target" do
      results = %{@all_clean | compilation: {:error, "timeout"}}
      report = GatesFast.json_report(results, GatesFast.summarize(results), 5_000, 30_000)

      assert report.status == "no_verdict"
      assert report.total_violations == 0
      assert report.checks_without_verdict == 1
      assert report.checks_crashed == 0
      assert report.performance_target_met == false

      assert %{name: :compilation, status: "timeout"} =
               Enum.find(report.checks, &(&1.name == :compilation))

      assert {:ok, _} = Jason.encode(report)
    end

    test "a crash counts in total_violations and fails the run" do
      results = %{@all_clean | compilation: {:error, "check crashed: :killed"}}
      report = GatesFast.json_report(results, GatesFast.summarize(results), 5_000, 30_000)

      assert report.status == "failed"
      assert report.total_violations == 1
      assert report.checks_crashed == 1
      assert report.performance_target_met == false
    end

    test "a clean run within budget meets the target" do
      report = GatesFast.json_report(@all_clean, GatesFast.summarize(@all_clean), 5_000, 30_000)

      assert %{status: "passed", total_violations: 0, performance_target_met: true} = report
    end
  end

  describe "compilation_result/1 — the verdict comes from mix compile.strict (#2141)" do
    alias Mix.Tasks.Quality.GatesFast
    alias PrismaticCore.Utils.CompileStrict

    test "a clean compile.strict run is 0" do
      verdict =
        CompileStrict.interpret(0, "compile.strict: 97 umbrella apps compiled with no warnings\n")

      assert GatesFast.compilation_result(verdict) == {:ok, 0}
    end

    test "the empty output of a warm root compile is a crash, not 0 violations" do
      # Before #2141 the check ran a root `mix compile --warnings-as-errors
      # --force`; on a warm build it printed nothing, exited 0 and the check
      # reported `Compilation: 0 violations`.
      assert {:error, "mix compile.strict exited 0 without its verdict line"} =
               GatesFast.compilation_result(CompileStrict.interpret(0, ""))
    end

    test "listed warnings are the violation count" do
      output = """
      compile.strict: 2 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: variable "x" is unused
          apps/a/lib/a.ex:3:7
        warning: unused alias Foo
          apps/a/lib/a.ex:1:3
      """

      assert GatesFast.compilation_result(CompileStrict.interpret(1, output)) == {:ok, 2}
    end

    test "redefining-module notices are not counted, as in the pre-push compile arm" do
      output = """
      compile.strict: 2 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: redefining module Foo (current version loaded from _build/dev/lib/a/ebin)
          apps/a/lib/foo.ex:1
        warning: variable "x" is unused
          apps/a/lib/a.ex:3:7
      """

      assert GatesFast.compilation_result(CompileStrict.interpret(1, output)) == {:ok, 1}
    end

    test "only redefining-module notices is 0" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: redefining module Foo (current version loaded from _build/dev/lib/a/ebin)
          apps/a/lib/foo.ex:1
      """

      assert GatesFast.compilation_result(CompileStrict.interpret(1, output)) == {:ok, 0}
    end

    # The compiler prints every diagnostic itself before compile.strict lists it
    # (format of elixirc 1.19.0). Counting those prints too waived a doubled
    # redefining-module notice twice: a real warning read as 0, and a tree with
    # only the notice crashed the check.
    @compiler_prints """
        warning: redefining module Foo (current version loaded from _build/dev/lib/a/ebin)
        │
      1 │ defmodule Foo do
        │ ~~~~~~~~~~~~~~~~
        │
        └─ apps/a/lib/foo.ex:1: Foo (module)

        warning: variable "x" is unused
        │
      3 │   def f(x), do: 1
        │         ~
        │
        └─ apps/a/lib/a.ex:3:7: A.f/1

    """

    test "a real warning beside a printed redefining notice is still counted" do
      output =
        @compiler_prints <>
          """
          compile.strict: 2 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
            warning: redefining module Foo (current version loaded from _build/dev/lib/a/ebin)
              apps/a/lib/foo.ex:1
            warning: variable "x" is unused
              apps/a/lib/a.ex:3:7
          """

      assert GatesFast.compilation_result(CompileStrict.interpret(1, output)) == {:ok, 1}
    end

    test "a printed redefining notice alone is 0, not a crash" do
      output =
        String.replace(@compiler_prints, ~r/\n    warning: variable.*\z/s, "\n") <>
          """
          compile.strict: 1 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
            warning: redefining module Foo (current version loaded from _build/dev/lib/a/ebin)
              apps/a/lib/foo.ex:1
          """

      assert GatesFast.compilation_result(CompileStrict.interpret(1, output)) == {:ok, 0}
    end

    test "the KuzuNif and Plug.Crypto texts are counted like any other warning" do
      output = """
      compile.strict: 2 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: KuzuNif.load/1 is undefined
          apps/a/lib/a.ex:3:7
        warning: Plug.Crypto.secure_compare/2 is undefined (module Plug.Crypto is not available)
          apps/a/lib/b.ex:9:5
      """

      assert GatesFast.compilation_result(CompileStrict.interpret(1, output)) == {:ok, 2}
    end

    test "more waived notices than warnings is a crash, not a negative count" do
      verdict =
        {:violations,
         %{
           warnings: 0,
           errors: 0,
           apps: 1,
           lines: ["warning: redefining module Foo (current version loaded from x)"]
         }}

      assert {:error, "compile.strict listed 1 redefining-module notices but counted 0 warnings"} =
               GatesFast.compilation_result(verdict)
    end

    test "a compile error is a crash, not a count" do
      output = """
      compile.strict: 0 warnings and 1 errors in 4 umbrella apps. Fix every one listed below.
        error: undefined function f/0
          apps/a/lib/a.ex:9:5
      """

      assert {:error, "mix compile.strict: 1 compile error(s): error: undefined function f/0"} =
               GatesFast.compilation_result(CompileStrict.interpret(1, output))
    end

    test "a compile error raised before any diagnostic was read is a crash" do
      output = """
      Compiling 1 file (.ex)
          error: undefined variable "y"
      ** (CompileError) lib/x.ex: cannot compile module X (errors have been logged)
      """

      assert {:error, "mix compile.strict exited 1: error: undefined variable \"y\""} =
               GatesFast.compilation_result(CompileStrict.interpret(1, output))
    end

    test "a killed compile is a crash" do
      assert {:error, "mix compile.strict exited 137: no output"} =
               GatesFast.compilation_result(CompileStrict.interpret(137, ""))
    end
  end

  describe "encode_result/1 (--json tuple-encoder regression)" do
    # Regression: When a sub-check timed out, output_json/3 shoved raw
    # tuples like {:error, "timeout"} into the report and crashed with
    # Protocol.UndefinedError (Jason.Encoder not implemented for Tuple).
    # Fix: encode_result/1 converts tuples → JSON-encodable maps.

    alias Mix.Tasks.Quality.GatesFast

    test "wraps {:ok, count} into a map" do
      assert %{ok: 0} = GatesFast.encode_result({:ok, 0})
      assert %{ok: 42} = GatesFast.encode_result({:ok, 42})
    end

    test "wraps {:error, reason} into a map with stringified reason" do
      assert %{error: "timeout"} = GatesFast.encode_result({:error, "timeout"})
      assert %{error: "timeout"} = GatesFast.encode_result({:error, :timeout})
      assert %{error: "exception: boom"} = GatesFast.encode_result({:error, "exception: boom"})
    end

    test "encoded results survive Jason.encode/1 (the original crash)" do
      assert {:ok, _} = Jason.encode(GatesFast.encode_result({:ok, 5}))
      assert {:ok, _} = Jason.encode(GatesFast.encode_result({:error, "timeout"}))
      assert {:ok, _} = Jason.encode(GatesFast.encode_result({:error, :timeout}))
    end

    test "falls back to inspect/1 for unexpected shapes" do
      assert %{unknown: ":weird"} = GatesFast.encode_result(:weird)
      assert {:ok, _} = Jason.encode(GatesFast.encode_result(:weird))
    end
  end

  describe "normalize_results/2 — the branches #2048 left unexercised" do
    alias Mix.Tasks.Quality.GatesFast

    # Every one of the four critical checks used to report ERROR (timeout), so
    # nothing ever asserted what a timed-out check SHOULD report. Two defects
    # caused it: each check got div(timeout, 2) despite running concurrently,
    # and Task.await_many/2 EXITS on timeout rather than raising, so the
    # try/rescue around it could never fire.
    defp fake_task,
      do: %Task{pid: self(), ref: make_ref(), owner: self(), mfa: {__MODULE__, :f, 0}}

    test "a finished check keeps its own result" do
      yielded = [{fake_task(), {:ok, {:memory_safety, {:ok, 0}}}}]
      assert %{memory_safety: {:ok, 0}} = GatesFast.normalize_results(yielded, [:memory_safety])
    end

    test "an unfinished check reports its own timeout, not success" do
      slow = Task.async(fn -> Process.sleep(:infinity) end)

      assert %{memory_safety: {:error, "timeout"}} =
               GatesFast.normalize_results([{slow, nil}], [:memory_safety])
    end

    test "a crashed check is reported as crashed, not as passing" do
      yielded = [{fake_task(), {:exit, :killed}}]
      assert %{compilation: {:error, msg}} = GatesFast.normalize_results(yielded, [:compilation])
      assert msg =~ "crashed"
    end

    test "each verdict stays attached to its own check" do
      slow = Task.async(fn -> Process.sleep(:infinity) end)
      yielded = [{slow, nil}, {fake_task(), {:ok, {:compilation, {:ok, 0}}}}]

      assert %{memory_safety: {:error, "timeout"}, compilation: {:ok, 0}} =
               GatesFast.normalize_results(yielded, [:memory_safety, :compilation])
    end
  end
end
