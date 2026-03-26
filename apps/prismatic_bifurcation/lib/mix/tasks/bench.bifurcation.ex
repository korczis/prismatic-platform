defmodule Mix.Tasks.Bench.Bifurcation do
  @moduledoc """
  Runs comprehensive Benchee benchmarks for all bifurcation detection functions.

  This task benchmarks EVERY public function in the bifurcation detection system:

  ## Detection Module (10 functions)
  - `default_config/0` - Default detection configuration
  - `adaptive_thresholds/3` - Adaptive threshold computation
  - `validate_result/1` - Result validation
  - `infrastructure_health/0` - Infrastructure health check
  - `analyze/3` - Single detector analysis
  - `multi_detect/3` - Multi-detector analysis
  - `weak_signals/2` - Weak signal detection
  - `analyze_validated/3` - Validated analysis
  - `multi_detect_validated/3` - Validated multi-detection
  - `stream_detect/3` - Stream-based detection

  ## State Module (9 functions)
  - `new/1` - State creation
  - `validate/1` - State validation
  - `analyze_stability/1` - Stability analysis
  - `compute_gradients/2` - Gradient computation
  - `near_bifurcation?/2` - Bifurcation proximity check
  - `analyze_stability_dil/2` - DIL-wrapped stability analysis
  - `compute_gradients_dil/3` - DIL-wrapped gradient computation
  - `near_bifurcation_dil?/2` - DIL-wrapped proximity check
  - `Complex` module functions

  ## Types Module (12 functions)
  - `supported?/1` - Type support check
  - `properties/1` - Type properties
  - `all_types/0` - All supported types
  - `by_codimension/1` - Types by codimension
  - `classify/1` - Eigenvalue classification
  - `validate_detection/2` - Detection validation
  - `normal_form/1` - Normal form retrieval
  - `detection_criteria/1` - Detection criteria
  - `verify_mathematically/2` - Mathematical verification
  - `get_normal_form/1` - Full normal form
  - `topological_invariants/1` - Topological invariants
  - `requires_codimension2_analysis?/1` - Codimension check

  ## UnifiedEngine (8 functions)
  - `analyze/3` - Full platform analysis
  - `quick_analyze/3` - Quick analysis
  - `platform_status/1` - Platform status
  - `evaluate_veto/2` - VETO evaluation
  - `evaluate_halt/2` - HALT evaluation
  - `trinity_gate_validate/2` - Trinity Gate validation
  - `check_hard_stop/2` - Hard stop check

  ## Usage

      # Run all benchmarks
      mix bench.bifurcation

      # Run with HTML output
      mix bench.bifurcation --html

      # Run specific suite only
      mix bench.bifurcation --suite detection

      # Run with extended time (10 seconds per benchmark)
      mix bench.bifurcation --time 10

  ## Options

  - `--html` - Generate HTML report in bench/output/
  - `--suite SUITE` - Run specific suite (detection, state, types, unified, e2e)
  - `--time SECONDS` - Benchmark time per scenario (default: 5)
  - `--warmup SECONDS` - Warmup time (default: 2)
  - `--memory` - Include memory benchmarks (default: true)
  - `--save` - Save baseline for regression comparison
  - `--compare` - Compare against saved baseline

  ## Examples

      # Full benchmark run with HTML report
      mix bench.bifurcation --html

      # Quick run for CI/CD
      mix bench.bifurcation --time 2 --warmup 1

      # Detection module only
      mix bench.bifurcation --suite detection

      # Save baseline and compare
      mix bench.bifurcation --save
      mix bench.bifurcation --compare

  ## Output

  Results are printed to console and optionally saved to:
  - `apps/prismatic_bifurcation/bench/output/bifurcation_bench.html`
  - `apps/prismatic_bifurcation/bench/output/bifurcation_bench.md`
  - `apps/prismatic_bifurcation/bench/baselines/` (for regression comparison)

  """

  use Mix.Task

  @shortdoc "Run comprehensive Benchee benchmarks for bifurcation detection"

  @impl Mix.Task
  def run(args) do
    # Start required applications
    Application.ensure_all_started(:prismatic_bifurcation)

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          html: :boolean,
          suite: :string,
          time: :integer,
          warmup: :integer,
          memory: :boolean,
          save: :boolean,
          compare: :boolean,
          help: :boolean
        ],
        aliases: [h: :help, s: :suite, t: :time]
      )

    if Map.get(opts, :help) do
      print_help()
    else
      run_benchmarks(opts)
    end
  end

  defp run_benchmarks(opts) do
    Mix.shell().info("""

    ================================================================================
    PRISMATIC BIFURCATION COMPREHENSIVE BENCHMARK SUITE
    ================================================================================

    Running benchmarks for ALL public bifurcation functions...

    Configuration:
      - Time per benchmark: #{opts[:time] || 5} seconds
      - Warmup: #{opts[:warmup] || 2} seconds
      - Memory profiling: #{if opts[:memory] != false, do: "enabled", else: "disabled"}
      - HTML output: #{if opts[:html], do: "enabled", else: "disabled"}
      - Suite filter: #{opts[:suite] || "all"}

    """)

    # Set environment variables for the benchmark script
    if Map.get(opts, :time), do: System.put_env("BENCH_TIME", to_string(Map.get(opts, :time)))
    if Map.get(opts, :warmup), do: System.put_env("BENCH_WARMUP", to_string(Map.get(opts, :warmup)))
    if Map.get(opts, :suite), do: System.put_env("BENCH_SUITE", Map.get(opts, :suite))
    if Map.get(opts, :html), do: System.put_env("BENCH_HTML", "true")

    # Run the benchmark script
    bench_path = Path.join([
      File.cwd!(),
      "apps",
      "prismatic_bifurcation",
      "bench",
      "comprehensive_bifurcation_bench.exs"
    ])

    if File.exists?(bench_path) do
      Code.eval_file(bench_path) # SEAL:CODE_EVAL_OK — loading hardcoded benchmark script

      Mix.shell().info("""

      ================================================================================
      BENCHMARK COMPLETE
      ================================================================================

      #{if opts[:html], do: "HTML report: apps/prismatic_bifurcation/bench/output/bifurcation_bench.html", else: ""}
      """)
    else
      Mix.shell().error("""
      Benchmark file not found at: #{bench_path}

      Please ensure the benchmark file exists.
      """)
    end
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
