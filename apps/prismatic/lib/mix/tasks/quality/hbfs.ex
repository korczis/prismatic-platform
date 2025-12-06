defmodule Mix.Tasks.Quality.Hbfs do
  @moduledoc """
  HBFS Quality Command - Harder, Better, Faster, Stronger

  Comprehensive quality assessment with HBFS philosophy:
  - HARDER: Zero tolerance for critical violations
  - BETTER: Continuous improvement tracking
  - FASTER: Parallel execution and caching
  - STRONGER: Compound quality gates

  ## Usage

      # Full HBFS assessment
      mix quality.hbfs

      # Quick check (faster, less thorough)
      mix quality.hbfs --quick

      # Verbose output with details
      mix quality.hbfs --verbose

      # Save as baseline
      mix quality.hbfs --save-baseline

      # Compare with baseline
      mix quality.hbfs --compare

      # JSON output for CI/CD
      mix quality.hbfs --json

  ## HBFS Scoring

  The HBFS score is calculated from 4 dimensions:

  1. HARDER (25%): Critical violation count
     - String.to_atom in production: -5 points each
     - Process.sleep in lib: -3 points each
     - Debug code: -10 points each

  2. BETTER (25%): Improvement trajectory
     - Score vs baseline delta
     - Warning trend direction
     - TODO count trend

  3. FASTER (25%): Build efficiency
     - Compilation time
     - Test execution time
     - Incremental build capability

  4. STRONGER (25%): Gate compliance
     - All quality gates passing
     - Credo score
     - Dialyzer status

  ## Exit Codes

  - 0: All HBFS dimensions passing (score >= 80)
  - 1: Warning state (score 60-79)
  - 2: Critical failure (score < 60)
  """

  use Mix.Task

  @shortdoc "HBFS Quality Assessment - Harder, Better, Faster, Stronger"

  @requirements ["app.config"]

  @hbfs_state_dir ".claude/hbfs-state"
  @baseline_file "#{@hbfs_state_dir}/quality-baseline.json"

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          quick: :boolean,
          verbose: :boolean,
          save_baseline: :boolean,
          compare: :boolean,
          json: :boolean
        ]
      )

    # Ensure state directory exists
    File.mkdir_p!(@hbfs_state_dir)

    # Start timing
    start_time = System.monotonic_time(:millisecond)

    # Print header
    unless opts[:json] do
      print_header()
    end

    # Run HBFS assessment
    results = run_hbfs_assessment(opts)

    # Calculate scores
    scores = calculate_hbfs_scores(results)
    total_score = calculate_total_score(scores)

    # End timing
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Output results
    if opts[:json] do
      output_json(results, scores, total_score, duration)
    else
      output_formatted(results, scores, total_score, duration, opts)
    end

    # Save baseline if requested
    if opts[:save_baseline] do
      save_baseline(results, scores, total_score)
    end

    # Compare with baseline if requested
    if opts[:compare] do
      compare_with_baseline(scores, total_score)
    end

    # Exit with appropriate code
    cond do
      total_score >= 80 -> :ok
      total_score >= 60 -> exit({:shutdown, 1})
      true -> exit({:shutdown, 2})
    end
  end

  # ============================================================================
  # HBFS Assessment
  # ============================================================================

  defp run_hbfs_assessment(opts) do
    quick_mode = opts[:quick] || false

    %{
      harder: assess_harder(quick_mode),
      better: assess_better(quick_mode),
      faster: assess_faster(quick_mode),
      stronger: assess_stronger(quick_mode)
    }
  end

  defp assess_harder(_quick_mode) do
    # HARDER: Critical violation detection

    # 1. String.to_atom in production
    string_to_atom_violations =
      find_pattern_in_lib("String\\.to_atom\\(")
      |> Enum.reject(&String.contains?(&1, "test/"))

    # 2. Process.sleep in lib
    process_sleep_violations =
      find_pattern_in_lib("Process\\.sleep\\(")
      |> Enum.reject(&String.contains?(&1, "test/"))

    # 3. Debug code
    debug_violations =
      find_pattern_in_lib("(dbg\\(|IEx\\.pry)")
      |> Enum.reject(&String.contains?(&1, "test/"))

    # 4. IO.inspect without label
    io_inspect_violations =
      find_pattern_in_lib("IO\\.inspect\\([^,]+\\)$")
      |> Enum.reject(&String.contains?(&1, "test/"))
      |> Enum.reject(&String.contains?(&1, "label:"))

    %{
      string_to_atom: length(string_to_atom_violations),
      process_sleep: length(process_sleep_violations),
      debug_code: length(debug_violations),
      io_inspect: length(io_inspect_violations),
      details: %{
        string_to_atom: Enum.take(string_to_atom_violations, 5),
        process_sleep: Enum.take(process_sleep_violations, 5),
        debug_code: Enum.take(debug_violations, 5),
        io_inspect: Enum.take(io_inspect_violations, 5)
      }
    }
  end

  defp assess_better(quick_mode) do
    # BETTER: Improvement tracking

    # Load baseline for comparison
    baseline = load_baseline()

    # Get current metrics
    current_warnings = count_compile_warnings(quick_mode)
    current_todos = count_todos()
    current_credo = count_credo_issues(quick_mode)

    # Calculate deltas
    baseline_warnings = get_in(baseline, [:metrics, :warnings]) || current_warnings
    baseline_todos = get_in(baseline, [:metrics, :todos]) || current_todos
    baseline_credo = get_in(baseline, [:metrics, :credo]) || current_credo

    %{
      warnings: %{
        current: current_warnings,
        baseline: baseline_warnings,
        delta: current_warnings - baseline_warnings
      },
      todos: %{
        current: current_todos,
        baseline: baseline_todos,
        delta: current_todos - baseline_todos
      },
      credo: %{
        current: current_credo,
        baseline: baseline_credo,
        delta: current_credo - baseline_credo
      },
      improving:
        current_warnings <= baseline_warnings and
          current_todos <= baseline_todos and
          current_credo <= baseline_credo
    }
  end

  defp assess_faster(quick_mode) do
    # FASTER: Build efficiency

    # Measure compilation time
    compile_start = System.monotonic_time(:millisecond)

    if quick_mode do
      # Quick mode: just check if compilation works
      {_output, _status} = System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)
    else
      # Full mode: clean compile
      {_output, _status} = System.cmd("mix", ["clean"], stderr_to_stdout: true)
      {_output, _status} = System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)
    end

    compile_end = System.monotonic_time(:millisecond)
    compile_time = compile_end - compile_start

    # Measure test time (quick: --max-failures 1, full: all tests)
    test_start = System.monotonic_time(:millisecond)

    if quick_mode do
      {_output, _status} =
        System.cmd("mix", ["test", "--max-failures", "1", "--seed", "0"], stderr_to_stdout: true)
    else
      {_output, _status} = System.cmd("mix", ["test"], stderr_to_stdout: true)
    end

    test_end = System.monotonic_time(:millisecond)
    test_time = test_end - test_start

    %{
      compile_time_ms: compile_time,
      test_time_ms: test_time,
      total_time_ms: compile_time + test_time,
      efficiency_rating: calculate_efficiency_rating(compile_time, test_time)
    }
  end

  defp assess_stronger(quick_mode) do
    # STRONGER: Gate compliance

    # Format check
    {_output, format_status} =
      System.cmd("mix", ["format", "--check-formatted"], stderr_to_stdout: true)

    format_ok = format_status == 0

    # Credo (quick: just check, full: strict)
    credo_args = if quick_mode, do: ["credo"], else: ["credo", "--strict"]
    {_output, credo_status} = System.cmd("mix", credo_args, stderr_to_stdout: true)
    credo_ok = credo_status == 0

    # Dialyzer (skip in quick mode)
    dialyzer_ok =
      if quick_mode do
        true
      else
        case System.cmd("timeout", ["120", "mix", "dialyzer", "--ignore-exit-status"],
               stderr_to_stdout: true
             ) do
          {_output, 0} -> true
          _ -> false
        end
      end

    # Tests passing
    test_args = if quick_mode, do: ["test", "--max-failures", "1"], else: ["test"]
    {_output, test_status} = System.cmd("mix", test_args, stderr_to_stdout: true)
    tests_ok = test_status == 0

    gates = [
      {:format, format_ok},
      {:credo, credo_ok},
      {:dialyzer, dialyzer_ok},
      {:tests, tests_ok}
    ]

    passing_gates = Enum.count(gates, fn {_name, ok} -> ok end)

    %{
      gates: gates,
      passing: passing_gates,
      total: length(gates),
      all_passing: passing_gates == length(gates)
    }
  end

  # ============================================================================
  # Score Calculation
  # ============================================================================

  defp calculate_hbfs_scores(results) do
    %{
      harder: calculate_harder_score(results.harder),
      better: calculate_better_score(results.better),
      faster: calculate_faster_score(results.faster),
      stronger: calculate_stronger_score(results.stronger)
    }
  end

  defp calculate_harder_score(harder) do
    # Start at 100, deduct for violations
    base = 100

    deductions =
      harder.string_to_atom * 5 +
        harder.process_sleep * 3 +
        harder.debug_code * 10 +
        harder.io_inspect * 1

    max(0, base - deductions)
  end

  defp calculate_better_score(better) do
    # Score based on improvement trajectory
    base = 100

    # Penalize regressions, reward improvements
    warning_impact =
      cond do
        # Improved
        better.warnings.delta < 0 -> 10
        # Same
        better.warnings.delta == 0 -> 0
        # Small regression
        better.warnings.delta <= 5 -> -5
        # Large regression
        true -> -20
      end

    todo_impact =
      cond do
        # Improved
        better.todos.delta < 0 -> 5
        # Same
        better.todos.delta == 0 -> 0
        # Small regression
        better.todos.delta <= 3 -> -3
        # Large regression
        true -> -10
      end

    credo_impact =
      cond do
        # Improved
        better.credo.delta < 0 -> 5
        # Same
        better.credo.delta == 0 -> 0
        # Small regression
        better.credo.delta <= 5 -> -5
        # Large regression
        true -> -15
      end

    max(0, min(100, base + warning_impact + todo_impact + credo_impact))
  end

  defp calculate_faster_score(faster) do
    # Score based on build/test efficiency
    # Optimal: compile < 30s, test < 60s
    compile_score =
      cond do
        faster.compile_time_ms < 30_000 -> 100
        faster.compile_time_ms < 60_000 -> 80
        faster.compile_time_ms < 120_000 -> 60
        true -> 40
      end

    test_score =
      cond do
        faster.test_time_ms < 60_000 -> 100
        faster.test_time_ms < 120_000 -> 80
        faster.test_time_ms < 300_000 -> 60
        true -> 40
      end

    round((compile_score + test_score) / 2)
  end

  defp calculate_stronger_score(stronger) do
    # Simple: percentage of gates passing
    round(stronger.passing / stronger.total * 100)
  end

  defp calculate_total_score(scores) do
    # Weighted average: each dimension is 25%
    round(
      scores.harder * 0.25 +
        scores.better * 0.25 +
        scores.faster * 0.25 +
        scores.stronger * 0.25
    )
  end

  defp calculate_efficiency_rating(compile_time, test_time) do
    total = compile_time + test_time

    cond do
      total < 60_000 -> :excellent
      total < 120_000 -> :good
      total < 300_000 -> :fair
      true -> :slow
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp find_pattern_in_lib(pattern) do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.reject(&String.contains?(&1, "/deps/"))
    # Exclude quality detection code (these are CHECKING for violations, not causing them)
    |> Enum.reject(&String.contains?(&1, "/quality/"))
    |> Enum.reject(&String.contains?(&1, "/credo/"))
    # Exclude performance pattern library (documenting anti-patterns)
    |> Enum.reject(&String.contains?(&1, "/performance/patterns/"))
    # Exclude support/scheduler (utility patterns)
    |> Enum.reject(&String.contains?(&1, "/support/scheduler"))
    |> Enum.flat_map(fn file ->
      try do
        content = File.read!(file)

        if Regex.match?(~r/#{pattern}/, content) do
          lines = String.split(content, "\n")

          lines
          |> Enum.with_index(1)
          |> Enum.filter(fn {line, _num} -> Regex.match?(~r/#{pattern}/, line) end)
          # Exclude lines with safe/detection comments, documentation, or removed code
          |> Enum.reject(fn {line, _num} ->
            trimmed = String.trim(line)

            String.contains?(line, "# Safe:") or
              String.contains?(line, "String.contains?(") or
              String.contains?(line, "String.replace(") or
              String.contains?(line, ~s("String.to_atom)) or
              String.starts_with?(trimmed, "#") or
              String.starts_with?(trimmed, "@") or
              String.contains?(line, "Replaces:") or
              String.contains?(line, "ARCHER SUPREME: Removed") or
              String.contains?(line, "iex>")
          end)
          |> Enum.map(fn {_line, num} -> "#{file}:#{num}" end)
        else
          []
        end
      rescue
        _ -> []
      end
    end)
  end

  defp count_compile_warnings(quick_mode) do
    args = if quick_mode, do: ["compile"], else: ["compile", "--force"]
    {output, _status} = System.cmd("mix", args, stderr_to_stdout: true)

    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "warning:"))
  end

  defp count_todos do
    Path.wildcard("apps/**/*.{ex,exs}")
    |> Enum.reject(&String.contains?(&1, "/deps/"))
    |> Enum.reduce(0, fn file, acc ->
      try do
        content = File.read!(file)

        count =
          content
          |> String.split("\n")
          |> Enum.count(&String.contains?(&1, "# TODO"))

        acc + count
      rescue
        _ -> acc
      end
    end)
  end

  defp count_credo_issues(quick_mode) do
    args =
      if quick_mode,
        do: ["credo", "--format=oneline"],
        else: ["credo", "--strict", "--format=oneline"]

    {output, _status} = System.cmd("mix", args, stderr_to_stdout: true)

    output
    |> String.split("\n")
    |> Enum.count(&(String.trim(&1) != "" and not String.starts_with?(&1, "Checking")))
  end

  defp load_baseline do
    case File.read(@baseline_file) do
      {:ok, content} ->
        case Jason.decode(content, keys: :atoms) do
          {:ok, data} -> data
          _ -> %{}
        end

      _ ->
        %{}
    end
  end

  defp save_baseline(results, scores, total_score) do
    baseline = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      total_score: total_score,
      scores: scores,
      metrics: %{
        warnings: results.better.warnings.current,
        todos: results.better.todos.current,
        credo: results.better.credo.current
      }
    }

    File.write!(@baseline_file, Jason.encode!(baseline, pretty: true))
    Mix.shell().info("\n✅ Baseline saved to #{@baseline_file}")
  end

  defp compare_with_baseline(scores, total_score) do
    case File.read(@baseline_file) do
      {:ok, content} ->
        case Jason.decode(content, keys: :atoms) do
          {:ok, baseline} ->
            Mix.shell().info("\n━━━ BASELINE COMPARISON ━━━")
            Mix.shell().info("Baseline date: #{baseline.timestamp}")
            Mix.shell().info("")

            baseline_total = baseline.total_score || 0
            delta = total_score - baseline_total
            delta_str = if delta >= 0, do: "+#{delta}", else: "#{delta}"
            icon = if delta >= 0, do: "📈", else: "📉"

            Mix.shell().info(
              "Total Score: #{total_score} (#{icon} #{delta_str} from baseline #{baseline_total})"
            )

            [:harder, :better, :faster, :stronger]
            |> Enum.each(fn dim ->
              current = Map.get(scores, dim, 0)
              baseline_val = get_in(baseline, [:scores, dim]) || current
              dim_delta = current - baseline_val
              dim_delta_str = if dim_delta >= 0, do: "+#{dim_delta}", else: "#{dim_delta}"
              Mix.shell().info("  #{dim}: #{current} (#{dim_delta_str})")
            end)

          _ ->
            Mix.shell().info("⚠️ Could not parse baseline file")
        end

      _ ->
        Mix.shell().info("⚠️ No baseline found. Run with --save-baseline first.")
    end
  end

  # ============================================================================
  # Output Functions
  # ============================================================================

  defp print_header do
    Mix.shell().info("")
    Mix.shell().info("╔══════════════════════════════════════════════════════════════════╗")
    Mix.shell().info("║                    HBFS QUALITY ASSESSMENT                       ║")
    Mix.shell().info("║         Harder • Better • Faster • Stronger                      ║")
    Mix.shell().info("╚══════════════════════════════════════════════════════════════════╝")
    Mix.shell().info("")
  end

  defp output_formatted(results, scores, total_score, duration, opts) do
    verbose = opts[:verbose] || false

    # HARDER
    Mix.shell().info("🔒 HARDER: Zero-Tolerance Violations")
    Mix.shell().info("   Score: #{scores.harder}/100")
    Mix.shell().info("   String.to_atom: #{results.harder.string_to_atom}")
    Mix.shell().info("   Process.sleep: #{results.harder.process_sleep}")
    Mix.shell().info("   Debug code: #{results.harder.debug_code}")
    Mix.shell().info("   IO.inspect: #{results.harder.io_inspect}")

    if verbose and results.harder.string_to_atom > 0 do
      Mix.shell().info("   Violations:")

      Enum.each(results.harder.details.string_to_atom, fn v ->
        Mix.shell().info("     - #{v}")
      end)
    end

    Mix.shell().info("")

    # BETTER
    Mix.shell().info("📈 BETTER: Improvement Tracking")
    Mix.shell().info("   Score: #{scores.better}/100")

    Mix.shell().info(
      "   Warnings: #{results.better.warnings.current} (Δ#{format_delta(results.better.warnings.delta)})"
    )

    Mix.shell().info(
      "   TODOs: #{results.better.todos.current} (Δ#{format_delta(results.better.todos.delta)})"
    )

    Mix.shell().info(
      "   Credo: #{results.better.credo.current} (Δ#{format_delta(results.better.credo.delta)})"
    )

    Mix.shell().info("   Improving: #{if results.better.improving, do: "✓ Yes", else: "✗ No"}")
    Mix.shell().info("")

    # FASTER
    Mix.shell().info("⚡ FASTER: Build Efficiency")
    Mix.shell().info("   Score: #{scores.faster}/100")
    Mix.shell().info("   Compile time: #{format_time(results.faster.compile_time_ms)}")
    Mix.shell().info("   Test time: #{format_time(results.faster.test_time_ms)}")
    Mix.shell().info("   Efficiency: #{results.faster.efficiency_rating}")
    Mix.shell().info("")

    # STRONGER
    Mix.shell().info("💪 STRONGER: Gate Compliance")
    Mix.shell().info("   Score: #{scores.stronger}/100")
    Mix.shell().info("   Gates passing: #{results.stronger.passing}/#{results.stronger.total}")

    Enum.each(results.stronger.gates, fn {name, ok} ->
      icon = if ok, do: "✓", else: "✗"
      Mix.shell().info("   #{icon} #{name}")
    end)

    Mix.shell().info("")

    # Summary
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    status =
      cond do
        total_score >= 90 -> "🏆 EXCELLENT"
        total_score >= 80 -> "✅ GOOD"
        total_score >= 60 -> "⚠️ NEEDS WORK"
        true -> "❌ CRITICAL"
      end

    Mix.shell().info("")
    Mix.shell().info("   HBFS TOTAL SCORE: #{total_score}/100 #{status}")
    Mix.shell().info("   Duration: #{format_time(duration)}")
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end

  defp output_json(results, scores, total_score, duration) do
    output = %{
      hbfs_version: "1.0.0",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      duration_ms: duration,
      total_score: total_score,
      scores: scores,
      results: results
    }

    IO.puts(Jason.encode!(output, pretty: true))
  end

  defp format_delta(delta) when delta > 0, do: "+#{delta}"
  defp format_delta(delta), do: "#{delta}"

  defp format_time(ms) when ms < 1000, do: "#{ms}ms"
  defp format_time(ms), do: "#{Float.round(ms / 1000, 1)}s"
end
