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

  describe "compilation_result/3 — a failed compile is never 0 violations" do
    alias Mix.Tasks.Quality.GatesFast

    test "a clean compile is 0" do
      assert GatesFast.compilation_result(0, "Compiling 3 files (.ex)\n", true) == {:ok, 0}
    end

    test "counted warnings are the violation count" do
      output = "warning: variable \"x\" is unused\nwarning: unused alias Foo\n"
      assert GatesFast.compilation_result(1, output, true) == {:ok, 2}
    end

    test "a hard compile error with no warning line is a crash, not 0" do
      # Before the fix: status 1, zero `warning:` lines -> {:ok, 0}, and the
      # report said "Compilation: 0 violations" for code that does not compile.
      output = """
      Compiling 1 file (.ex)
          error: undefined variable "y"
          │
        3 │   def f, do: y
          │              ^
      == Compilation error in file lib/x.ex ==
      ** (CompileError) lib/x.ex: cannot compile module X (errors have been logged)
      """

      assert {:error, "compile exited 1: error: undefined variable \"y\""} =
               GatesFast.compilation_result(1, output, true)
    end

    test "a syntax error is a crash" do
      output = "** (SyntaxError) invalid syntax found on lib/x.ex:2:1:\n"

      assert {:error, "compile exited 1: ** (SyntaxError)" <> _} =
               GatesFast.compilation_result(1, output, true)
    end

    test "--warnings-as-errors tripping only on exempted warnings stays 0" do
      output = """
      warning: redefining module Foo (current version loaded from _build/x)
      Compilation failed due to warnings while using the --warnings-as-errors option
      """

      assert GatesFast.compilation_result(1, output, true) == {:ok, 0}
    end

    test "a non-zero exit with nothing to explain it is a crash" do
      assert {:error, "compile exited 137 without a counted warning or error line"} =
               GatesFast.compilation_result(137, "", true)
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

  describe "real_warning?/1" do
    alias Mix.Tasks.Quality.GatesFast

    test "counts a genuine compiler warning" do
      assert GatesFast.real_warning?("warning: variable \"x\" is unused")
    end

    test "ignores the KuzuNif false positive" do
      refute GatesFast.real_warning?("warning: KuzuNif.load/1 is undefined")
    end

    test "ignores the redefining-module umbrella false positive" do
      # Stale BEAM re-loaded then recompiled; tolerated by the pre-push hook and
      # the Dockerfile, so this gate must tolerate it too.
      refute GatesFast.real_warning?(
               "warning: redefining module PrismaticWeb.DevTools.Coverage.AppLive"
             )
    end

    test "ignores non-warning output lines" do
      refute GatesFast.real_warning?("Compiling 12 files (.ex)")
    end

    # This is the exact line `mix compile --force` emits, seven times, across
    # five apps. It is a compiler-visibility artefact: the module is loadable
    # and the function exported (see the safety-net test below).
    @plug_crypto_line "warning: Plug.Crypto.secure_compare/2 is undefined " <>
                        "(module Plug.Crypto is not available or is yet to be defined)"

    test "ignores the Plug.Crypto.secure_compare/2 visibility false positive" do
      refute GatesFast.real_warning?(@plug_crypto_line)
    end

    test "still counts a different function on the same module" do
      assert GatesFast.real_warning?(
               "warning: Plug.Crypto.encrypt/3 is undefined " <>
                 "(module Plug.Crypto is not available or is yet to be defined)"
             )
    end

    test "still counts the same function on a different module" do
      assert GatesFast.real_warning?(
               "warning: Foo.Crypto.secure_compare/2 is undefined " <>
                 "(module Foo.Crypto is not available or is yet to be defined)"
             )
    end

    test "still counts an ordinary undefined-function warning" do
      assert GatesFast.real_warning?(
               "warning: Plug.Crypto.secure_compare/2 is undefined or private"
             )
    end
  end

  describe "Plug.Crypto availability (guards the gate exemption)" do
    alias Mix.Tasks.Quality.GatesFast

    # real_warning?/1 cannot distinguish the visibility artefact from a genuine
    # removal of :plug_crypto — both emit the identical line. The gate therefore
    # resolves the module itself before exempting anything, so the guard runs as
    # part of `mix quality.gates_fast` and not only when this suite happens to.
    test "the gate's own availability probe agrees with the runtime" do
      assert GatesFast.plug_crypto_secure_compare_available?() ==
               (Code.ensure_loaded?(Plug.Crypto) and
                  function_exported?(Plug.Crypto, :secure_compare, 2))
    end

    test "the exemption applies while the probe holds" do
      refute GatesFast.real_warning?(@plug_crypto_line, true)
    end

    test "the identical line counts again once the probe goes false" do
      # This is the branch the self-verifying probe exists for: :plug_crypto
      # genuinely removed, or secure_compare/2 renamed. The compiler emits the
      # very same text, so only the probe can tell the two apart.
      assert GatesFast.real_warning?(@plug_crypto_line, false)
    end

    test "a false probe does not resurrect the other exemptions" do
      # KuzuNif and redefining-module stay filtered regardless — the probe
      # governs the Plug.Crypto case only.
      refute GatesFast.real_warning?("warning: KuzuNif.load/1 is undefined", false)
      refute GatesFast.real_warning?("warning: redefining module Foo", false)
    end

    test "the zero-arity entry point delegates to the live probe" do
      assert GatesFast.real_warning?(@plug_crypto_line) ==
               GatesFast.real_warning?(
                 @plug_crypto_line,
                 GatesFast.plug_crypto_secure_compare_available?()
               )
    end

    test "secure_compare/2 is actually exported" do
      assert Code.ensure_loaded?(Plug.Crypto)
      assert function_exported?(Plug.Crypto, :secure_compare, 2)
    end

    test "secure_compare/2 behaves as the call sites expect" do
      assert Plug.Crypto.secure_compare("abc", "abc")
      refute Plug.Crypto.secure_compare("abc", "abd")
      # Different lengths must return false, not raise — several call sites
      # compare user-supplied tokens of arbitrary length.
      refute Plug.Crypto.secure_compare("abc", "abcd")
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
