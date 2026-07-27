defmodule Mix.Tasks.Performance.OptimizeTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Performance.Optimize

  @moduletag capture_log: true

  # ---------------------------------------------------------------------
  # Root-cause regression: :ets.info/1 shape
  #
  # `Mix.Tasks.Performance.Optimize` has three private helpers —
  # `calculate_ets_memory/1` (used by `collect_baseline_metrics/0`, which
  # runs on every `run/1` invocation), the size-check inside
  # `cleanup_application_ets_caches/0`, and `optimize_ets_tables/0` — that
  # all call `Map.get(info, :memory | :size | :type, default)` on the
  # result of `:ets.info/1`. `:ets.info/1` returns a **keyword list**
  # (never a map), so every one of those `Map.get/3` calls raises
  # `BadMapError`. Each call site wraps this in `rescue _ in [BadMapError]`,
  # so the "optimization" silently no-ops instead of doing real work. This
  # test documents/pins that real, current (buggy) behavior so it isn't
  # accidentally "fixed" into a silent behavior change without a
  # conscious decision.
  # ---------------------------------------------------------------------
  describe "root cause: :ets.info/1 return shape" do
    test "returns a keyword list, not a map, so Map.get/3 raises BadMapError" do
      table = :ets.new(:tach_optimize_probe, [:set, :public])

      try do
        info = :ets.info(table)

        assert is_list(info)
        refute is_map(info)

        assert_raise BadMapError, fn ->
          Map.get(info, :memory, 0)
        end

        assert_raise BadMapError, fn ->
          Map.get(info, :size, 0)
        end
      after
        :ets.delete(table)
      end
    end
  end

  # ---------------------------------------------------------------------
  # run/1 is the only public function in this mix task (everything else
  # is `defp`), so all behavior is exercised end-to-end through it.
  # ---------------------------------------------------------------------
  describe "run/1 with --help" do
    test "prints usage help and does not attempt any optimization work" do
      output =
        capture_io(fn ->
          Optimize.run(["--help"])
        end)

      assert output =~ "Performance Optimizer"
      assert output =~ "USAGE:"
      assert output =~ "mix performance.optimize"
      refute output =~ "BASELINE METRICS"
    end
  end

  describe "run/1 with --check" do
    test "collects baseline metrics and prints them without crashing" do
      output =
        capture_io(fn ->
          Optimize.run(["--check"])
        end)

      assert output =~ "Running performance check"
      assert output =~ "BASELINE METRICS"
      assert output =~ "Memory Total:"
      assert output =~ "ETS Tables:"
      assert output =~ "Performance check complete"
    end

    test "survives the BadMapError raised internally by calculate_ets_memory/1" do
      # collect_baseline_metrics/0 (called by the --check path) always
      # calls calculate_ets_memory/1 over every live ETS table. Given the
      # root-cause finding above, every iteration raises BadMapError
      # internally and is rescued to `acc` (i.e. contributes 0 bytes).
      # The task must still complete and print a final ETS memory value
      # instead of crashing.
      output =
        capture_io(fn ->
          Optimize.run(["--check"])
        end)

      assert output =~ "Memory ETS:"
      assert output =~ "Performance check complete"
    end

    test "does not require a --database/--emergency flag to run standalone" do
      output =
        capture_io(fn ->
          Optimize.run(["--check"])
        end)

      refute output =~ "Starting Performance Optimization"
    end
  end

  describe "run/1 with unrecognized flags" do
    test "ignores unknown long options instead of raising" do
      # OptionParser.parse/2 here is given `:switches` but not `:strict`,
      # so unrecognized flags (e.g. --bogus, and even the --dry-run flag
      # documented in show_help/0, which is NOT declared in `switches:`)
      # are silently dropped rather than raised or added to opts.
      output =
        capture_io(fn ->
          Optimize.run(["--bogus", "--check"])
        end)

      assert output =~ "Performance check complete"
    end
  end

  describe "run/1 default full optimization pipeline" do
    test "runs end-to-end (cache + ETS optimization included) and completes" do
      # No flags -> run_full_optimization/1 -> run_optimization/1. Because
      # `:dry_run` is never a declared switch, OptionParser.parse/2 always
      # drops it, so `Map.get(options, :dry_run, false)` is always false
      # here — the pipeline always executes for real (with real sleeps),
      # exercising clean_application_caches/0 (which calls
      # cleanup_application_ets_caches/0) and, when applicable,
      # optimize_ets_tables/0. Both hit the BadMapError root cause above
      # internally and rescue it, so the run must still finish cleanly.
      output =
        capture_io(fn ->
          Optimize.run([])
        end)

      assert output =~ "Starting Performance Optimization"
      assert output =~ "Mode: EXECUTION"
      assert output =~ "BASELINE METRICS"
      assert output =~ "PLANNED OPTIMIZATIONS"
      assert output =~ "Application caches cleaned"
      assert output =~ "Performance optimization completed"
    end
  end

  describe "run/1 with --database" do
    test "routes through the database optimization banner and completes" do
      output =
        capture_io(fn ->
          Optimize.run(["--database"])
        end)

      assert output =~ "Running database optimization"
      assert output =~ "Performance optimization completed"
    end
  end
end
