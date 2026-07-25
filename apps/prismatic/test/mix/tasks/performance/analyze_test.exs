defmodule Mix.Tasks.Performance.AnalyzeTest do
  @moduledoc """
  Behavioral coverage for `mix performance.analyze` (`Mix.Tasks.Performance.Analyze.run/1`).

  `run/1` is the task's only public function; every collector/formatter is a
  private `defp`, so all behavior is driven end-to-end through `run/1`.

  ## Why `Prismatic.Performance.Config` is started manually

  `collect_metrics/3` unconditionally calls `collect_config_metrics/0` ->
  `Prismatic.Performance.Config.all()` -> `GenServer.call(__MODULE__, :all, ...)`
  for *every* `run/1` invocation, regardless of `--domain`.
  `Prismatic.Performance.Config` is a real GenServer
  (`apps/prismatic/lib/prismatic/performance/config.ex`), but the supervisor
  that starts it — `Prismatic.Performance.PerformanceSupervisor` — is never
  attached to `Prismatic.Application`'s supervision tree (confirmed: no
  reference to `PerformanceSupervisor` exists anywhere under
  `apps/prismatic/lib/prismatic/application.ex`). So under a stock test boot,
  `Prismatic.Performance.Config` is *never running*, and
  `GenServer.call/3` against an unregistered name exits with
  `{:noproc, ...}`. `rescue` cannot intercept an `:exit` signal (only
  `catch :exit` can) — this is exactly why `collect_config_metrics/0`'s
  rescue clause is annotated `ZERO:BARE_RESCUE_OK` rather than typed.

  The "happy path" describe block below starts a real, unsupervised
  `Prismatic.Performance.Config` via `start_supervised!/1` so `run/1` can be
  exercised end-to-end for real (real ETS introspection, real report
  formatting). The second describe block documents the current, real crash
  behavior when `Config` is *not* running (the common case in this app).
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Performance.Analyze
  alias Prismatic.Performance.Config

  describe "run/1 with Prismatic.Performance.Config running (--domain memory)" do
    setup do
      start_supervised!(Config)
      :ok
    end

    test "collects real ETS/memory metrics and prints a text report" do
      output =
        capture_io(fn ->
          exit_code = Analyze.run(["--domain", "memory", "--quick"])
          assert exit_code in [0, 1, 2]
        end)

      assert output =~ "PRISMATIC PERFORMANCE ANALYSIS"
      assert output =~ "Domain: memory"
      assert output =~ "PERFORMANCE ANALYSIS REPORT"
      assert output =~ "MEMORY METRICS"
      assert output =~ "ETS Tables:"
      assert output =~ "SYSTEM METRICS"
      assert output =~ "Performance analysis complete" or output =~ "Performance issues detected"
    end

    test "writes a JSON report (with real memory metrics) to --output instead of stdout" do
      path =
        Path.join(
          System.tmp_dir!(),
          "analyze_test_report_#{System.unique_integer([:positive])}.json"
        )

      on_exit(fn -> File.rm(path) end)

      output =
        capture_io(fn ->
          Analyze.run(["--domain", "memory", "--quick", "--format", "json", "--output", path])
        end)

      assert output =~ "Report written to: #{path}"
      assert File.exists?(path)

      decoded = path |> File.read!() |> Jason.decode!()

      assert Map.has_key?(decoded, "metrics")
      assert Map.has_key?(decoded["metrics"], "memory")
      assert is_integer(decoded["metrics"]["memory"]["ets_table_count"])
      assert decoded["metrics"]["memory"]["ets_table_count"] >= 0
      assert is_number(decoded["metrics"]["memory"]["total_mb"])
    end

    test "writes a Markdown report to --output when --format markdown is given" do
      path =
        Path.join(
          System.tmp_dir!(),
          "analyze_test_report_#{System.unique_integer([:positive])}.md"
        )

      on_exit(fn -> File.rm(path) end)

      capture_io(fn ->
        Analyze.run([
          "--domain",
          "memory",
          "--quick",
          "--format",
          "markdown",
          "--output",
          path
        ])
      end)

      content = File.read!(path)
      assert content =~ "# Performance Analysis Report"
      assert content =~ "## Memory Metrics"
      assert content =~ "| Total Memory |"
    end

    test "with --verbose, real memory metrics can drive recommendation generation" do
      # generate_recommendations/1 is deterministic given the collected
      # metrics: it only emits an ETS-table-count recommendation once
      # metrics.memory.ets_table_count > 50. We don't control how many ETS
      # tables exist process-wide, but --verbose must not change whether the
      # run completes cleanly, regardless of which branch fires.
      output =
        capture_io(fn ->
          Analyze.run(["--domain", "memory", "--quick", "--verbose"])
        end)

      assert output =~ "MEMORY METRICS"

      if :ets.all() |> length() > 50 do
        assert output =~ "RECOMMENDATIONS"
      end
    end

    test "unrecognized flags do not crash run/1 (strict switches are not declared)" do
      output =
        capture_io(fn ->
          Analyze.run(["--domain", "memory", "--quick", "--bogus-flag"])
        end)

      assert output =~ "Performance analysis complete" or output =~ "Performance issues detected"
    end
  end

  describe "run/1 without Prismatic.Performance.Config running (documented crash path)" do
    test "collect_config_metrics/0's GenServer.call exits :noproc — uncatchable by its own rescue" do
      # No setup starts Config here, matching the real supervision tree
      # (Config is not started anywhere in this app). Every run/1 call
      # reaches collect_config_metrics/0 before any --domain branching, so
      # this crashes identically regardless of --domain/--quick.
      reason =
        catch_exit(capture_io(fn -> Analyze.run(["--domain", "memory", "--quick"]) end))

      assert match?(
               {:noproc, {GenServer, :call, [Prismatic.Performance.Config, :all, 30_000]}},
               reason
             )
    end

    test "the default (--domain all) invocation crashes the same way" do
      reason = catch_exit(capture_io(fn -> Analyze.run([]) end))

      assert match?(
               {:noproc, {GenServer, :call, [Prismatic.Performance.Config, :all, 30_000]}},
               reason
             )
    end
  end
end
