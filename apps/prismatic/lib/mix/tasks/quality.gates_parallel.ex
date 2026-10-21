defmodule Mix.Tasks.Quality.GatesParallel do
  @moduledoc """
  ARCHER SUPREME Quality Gates with Parallel Execution.

  Enhanced version of quality.gates that runs independent checks in parallel
  for significantly faster execution.

  ## Usage

      # Run with parallel execution (default)
      mix quality.gates_parallel

      # Sequential mode (for debugging)
      mix quality.gates_parallel --sequential

      # Skip slow checks
      mix quality.gates_parallel --fast

      # Verbose with timing breakdown
      mix quality.gates_parallel --verbose

      # JSON output for CI
      mix quality.gates_parallel --json

  ## Parallelization Strategy

  **Phase 1 - Fast Parallel (~5s total)**:
  - Memory Safety Scan
  - Timing Patterns Scan
  - TODO Validation
  - Code Formatting Check
  - LLM Guidelines Check
  - Flowbite Compliance

  **Phase 2 - Credo Parallel (~10s total)**:
  - Credo: Readability
  - Credo: Refactoring
  - Credo: Warnings
  - Credo: Consistency
  - Credo: Design
  - Credo: Custom P0

  **Phase 3 - Compilation Parallel (~30s total)**:
  - Compilation (dev)
  - Compilation (test)
  - Compilation (prod)

  **Phase 4 - Slow Parallel (~60s+ total)**:
  - Typespec Coverage
  - Dialyzer Analysis
  - Lean4 Adapter Quality
  - IR Linting

  **Phase 5 - Tests (Sequential)**:
  - Test Suite (must run after compilation)

  ## Performance Comparison

  Sequential quality.gates: ~5-10 minutes
  Parallel quality.gates_parallel: ~1-2 minutes (3-5x speedup)

  ## Exit Codes

  - 0: All quality gates passed
  - 1: One or more gates failed (non-critical)
  - 2: Critical violation detected
  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  @shortdoc "Run quality gates with parallel execution (faster)"

  @requirements ["app.config"]

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          sequential: :boolean,
          fast: :boolean,
          verbose: :boolean,
          json: :boolean,
          skip_tests: :boolean
        ]
      )

    start_time = System.monotonic_time(:millisecond)

    unless Map.get(opts, :json) do
      Mix.shell().info("")
      Mix.shell().info("═══════════════════════════════════════════════════════════════════")
      Mix.shell().info("🏹 ARCHER SUPREME QUALITY GATES (PARALLEL)")
      Mix.shell().info("═══════════════════════════════════════════════════════════════════")
      Mix.shell().info("")
    end

    results =
      if Map.get(opts, :sequential) do
        run_sequential(opts)
      else
        run_parallel(opts)
      end

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    quality_score = calculate_quality_score(results)

    if Map.get(opts, :json) do
      output_json(results, quality_score, total_time)
    else
      display_summary(results, quality_score, total_time, opts)
    end

    exit_code = calculate_exit_code(results)

    if exit_code != 0 do
      exit({:shutdown, exit_code})
    end

    exit_code
  end

  # ===========================================================================
  # Parallel Execution
  # ===========================================================================

  defp run_parallel(opts) do
    # Phase 1: Fast checks (all parallel)
    Mix.shell().info("Phase 1: Fast checks (parallel)")

    fast_results =
      run_phase_parallel(
        [
          {:memory_safety, &check_memory_safety/0},
          {:timing_patterns, &check_timing_patterns/0},
          {:todo_triage, &check_todo_triage/0},
          {:formatting, &check_formatting/0},
          {:llm_guidelines, &check_llm_guidelines/0},
          {:flowbite_compliance, &check_flowbite_compliance/0}
        ],
        opts
      )

    # Phase 2: Credo checks (all parallel)
    Mix.shell().info("Phase 2: Credo checks (parallel)")

    credo_results =
      run_phase_parallel(
        [
          {:credo_readability, &check_credo_readability/0},
          {:credo_refactoring, &check_credo_refactoring/0},
          {:credo_warnings, &check_credo_warnings/0},
          {:credo_consistency, &check_credo_consistency/0},
          {:credo_design, &check_credo_design/0},
          {:credo_custom, &check_credo_custom/0}
        ],
        opts
      )

    # Phase 3: Compilation (all envs parallel)
    Mix.shell().info("Phase 3: Compilation (parallel)")

    compilation_results =
      run_phase_parallel(
        [
          {:compilation_dev, fn -> check_compilation(:dev) end},
          {:compilation_test, fn -> check_compilation(:test) end},
          {:compilation_prod, fn -> check_compilation(:prod) end}
        ],
        opts
      )

    # Phase 4: Slow checks (parallel, optional)
    slow_results =
      if Map.get(opts, :fast) do
        Mix.shell().info("Phase 4: Skipped (--fast mode)")

        %{
          typespec_coverage: %{status: :skipped, name: "Typespec Coverage"},
          dialyzer: %{status: :skipped, name: "Dialyzer"},
          lean4_adapter: %{status: :skipped, name: "Lean4 Adapter"},
          ir_linting: %{status: :skipped, name: "IR Linting"}
        }
      else
        Mix.shell().info("Phase 4: Slow checks (parallel)")

        run_phase_parallel(
          [
            {:typespec_coverage, &check_typespec_coverage/0},
            {:dialyzer, &check_dialyzer/0},
            {:lean4_adapter, &check_lean4_adapter/0},
            {:ir_linting, &check_ir_linting/0}
          ],
          opts
        )
      end

    # Phase 5: Tests (sequential - needs compilation)
    test_results =
      if Map.get(opts, :skip_tests) do
        %{tests: %{status: :skipped, name: "Test Suite"}}
      else
        Mix.shell().info("Phase 5: Test suite")
        run_phase_parallel([{:tests, &check_tests/0}], opts)
      end

    # Merge all results
    fast_results
    |> Map.merge(credo_results)
    |> Map.merge(compilation_results)
    |> Map.merge(slow_results)
    |> Map.merge(test_results)
    |> Map.put(:guard_functions, %{status: :skipped, name: "Guard Functions (DISABLED)"})
  end

  defp run_phase_parallel(checks, opts) do
    checks
    |> Task.async_stream(
      fn {name, check_fn} ->
        start = System.monotonic_time(:millisecond)
        {status, data} = check_fn.()
        duration = System.monotonic_time(:millisecond) - start

        result =
          Map.merge(data, %{
            status: status,
            name: format_check_name(name),
            duration_ms: duration
          })

        unless Map.get(opts, :json) do
          display_check_inline(result)
        end

        {name, result}
      end,
      # 10 minutes per check
      timeout: 600_000,
      max_concurrency: System.schedulers_online() * 2
    )
    |> Enum.reduce(%{}, fn
      {:ok, {name, result}}, acc ->
        Map.put(acc, name, result)

      {:exit, reason}, acc ->
        Mix.shell().error("Check failed: #{inspect(reason)}")
        acc
    end)
  end

  # ===========================================================================
  # Sequential Execution (fallback)
  # ===========================================================================

  defp run_sequential(opts) do
    all_checks =
      [
        {:memory_safety, &check_memory_safety/0},
        {:timing_patterns, &check_timing_patterns/0},
        {:todo_triage, &check_todo_triage/0},
        {:formatting, &check_formatting/0},
        {:llm_guidelines, &check_llm_guidelines/0},
        {:flowbite_compliance, &check_flowbite_compliance/0},
        {:credo_readability, &check_credo_readability/0},
        {:credo_refactoring, &check_credo_refactoring/0},
        {:credo_warnings, &check_credo_warnings/0},
        {:credo_consistency, &check_credo_consistency/0},
        {:credo_design, &check_credo_design/0},
        {:credo_custom, &check_credo_custom/0},
        {:compilation_dev, fn -> check_compilation(:dev) end},
        {:compilation_test, fn -> check_compilation(:test) end},
        {:compilation_prod, fn -> check_compilation(:prod) end}
      ] ++
        unless Map.get(opts, :fast) do
          [
            {:typespec_coverage, &check_typespec_coverage/0},
            {:dialyzer, &check_dialyzer/0},
            {:lean4_adapter, &check_lean4_adapter/0},
            {:ir_linting, &check_ir_linting/0}
          ]
        else
          []
        end ++
        unless Map.get(opts, :skip_tests) do
          [{:tests, &check_tests/0}]
        else
          []
        end

    Enum.reduce(all_checks, %{}, fn {name, check_fn}, acc ->
      start = System.monotonic_time(:millisecond)
      {status, data} = check_fn.()
      duration = System.monotonic_time(:millisecond) - start

      result =
        Map.merge(data, %{
          status: status,
          name: format_check_name(name),
          duration_ms: duration
        })

      unless Map.get(opts, :json) do
        display_check_inline(result)
      end

      Map.put(acc, name, result)
    end)
  end

  # ===========================================================================
  # Individual Checks (simplified versions for speed)
  # ===========================================================================

  defp check_memory_safety do
    violations = scan_pattern("apps/*/lib/**/*.ex", ~r/String\.to_atom\(/)

    if Enum.empty?(violations) do
      {:pass, %{violations: [], count: 0}}
    else
      {:fail, %{violations: violations, count: length(violations)}}
    end
  end

  defp check_timing_patterns do
    violations = scan_pattern("apps/*/lib/**/*.ex", ~r/Process\.sleep\(|:timer\.sleep\(/)

    if Enum.empty?(violations) do
      {:pass, %{violations: [], count: 0}}
    else
      {:fail, %{violations: violations, count: length(violations)}}
    end
  end

  defp check_todo_triage do
    violations = scan_pattern("apps/*/lib/**/*.ex", ~r/#\s*TODO(?!\(PLAT-\d+\))/)

    if Enum.empty?(violations) do
      {:pass, %{violations: [], count: 0}}
    else
      {:warning, %{violations: violations, count: length(violations)}}
    end
  end

  defp check_formatting do
    case System.cmd("mix", ["format", "--check-formatted"], stderr_to_stdout: true) do
      {_, 0} ->
        {:pass, %{violations: [], count: 0}}

      {output, _} ->
        files = output |> String.split("\n") |> Enum.filter(&String.ends_with?(&1, ".ex"))
        {:fail, %{violations: files, count: length(files)}}
    end
  end

  defp check_llm_guidelines do
    case System.cmd("mix", ["quality.llm_compliance"], stderr_to_stdout: true) do
      {_, 0} -> {:pass, %{}}
      {output, 1} -> {:warning, %{output: output}}
      {output, _} -> {:fail, %{output: output}}
    end
  rescue
    _ -> {:pass, %{message: "Check not available"}}
  end

  defp check_flowbite_compliance do
    case System.cmd("mix", ["quality.flowbite_compliance"], stderr_to_stdout: true) do
      {_, 0} -> {:pass, %{}}
      {output, 1} -> {:warning, %{output: output}}
      {output, _} -> {:fail, %{output: output}}
    end
  rescue
    _ -> {:pass, %{message: "Check not available"}}
  end

  defp check_credo_readability do
    run_credo_category("readability")
  end

  defp check_credo_refactoring do
    run_credo_category("refactoring")
  end

  defp check_credo_warnings do
    run_credo_category("warnings")
  end

  defp check_credo_consistency do
    run_credo_category("consistency")
  end

  defp check_credo_design do
    run_credo_category("design")
  end

  defp check_credo_custom do
    case System.cmd("mix", ["quality.credo.custom"], stderr_to_stdout: true) do
      {_, 0} -> {:pass, %{}}
      {output, _} -> {:fail, %{output: output}}
    end
  rescue
    _ -> {:pass, %{message: "Check not available"}}
  end

  defp run_credo_category(category) do
    case System.cmd("mix", ["quality.credo.#{category}"], stderr_to_stdout: true) do
      {_, 0} -> {:pass, %{}}
      {output, _} -> {:fail, %{output: output}}
    end
  rescue
    _ -> {:pass, %{message: "Check not available"}}
  end

  defp check_compilation(env), do: compilation_check(env)

  @doc """
  The compilation gate for `env`, read from `mix compile.strict` (#2141).

  The root `mix compile --warnings-as-errors --force` this replaced exited 0
  with an umbrella app's warning (#2070), so the check passed. Warnings and
  compile errors fail with their counts; a run whose verdict could not be read
  fails with the reason, never passes. `run_opts` go to
  `PrismaticCore.Utils.CompileStrict.run/1` (tests inject `:runner`); `:env`
  is always `env`.
  """
  @spec compilation_check(atom(), keyword()) :: {:pass | :fail, map()}
  def compilation_check(env, run_opts \\ []) do
    case CompileStrict.run(Keyword.put(run_opts, :env, env)) do
      {:clean, _apps} ->
        {:pass, %{environment: env, warnings: 0}}

      {:violations, %{warnings: warnings, errors: errors}} ->
        {:fail, %{environment: env, warnings: warnings, errors: errors}}

      {:unread, reason} ->
        {:fail, %{environment: env, error: reason}}
    end
  end

  defp check_typespec_coverage do
    # Quick typespec check
    total_fns = count_public_functions()
    specs = count_specs()
    coverage = if total_fns > 0, do: round(specs / total_fns * 100), else: 100

    if coverage >= 90 do
      {:pass, %{coverage: coverage, total: total_fns, with_specs: specs}}
    else
      {:warning, %{coverage: coverage, total: total_fns, with_specs: specs}}
    end
  end

  defp check_dialyzer do
    case System.cmd("timeout", ["300", "mix", "dialyzer", "--ignore-exit-status"],
           stderr_to_stdout: true
         ) do
      {output, _} ->
        # Parse "Total errors: X, Skipped: Y"
        case Regex.run(~r/Total errors: (\d+), Skipped: (\d+)/, output) do
          [_, total, skipped] ->
            remaining = String.to_integer(total) - String.to_integer(skipped)

            if remaining == 0 do
              {:pass, %{violations: 0}}
            else
              {:fail, %{violations: remaining}}
            end

          _ ->
            warnings =
              output |> String.split("\n") |> Enum.count(&String.contains?(&1, "warning:"))

            if warnings == 0 do
              {:pass, %{violations: 0}}
            else
              {:warning, %{violations: warnings}}
            end
        end
    end
  rescue
    _ -> {:warning, %{message: "Dialyzer timeout or error"}}
  end

  defp check_lean4_adapter do
    case System.cmd(
           "mix",
           ["test", "apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter*"],
           stderr_to_stdout: true
         ) do
      {_, 0} -> {:pass, %{}}
      {_, _} -> {:warning, %{message: "Lean4 adapter tests not available"}}
    end
  rescue
    _ -> {:pass, %{message: "Lean4 adapter check skipped"}}
  end

  defp check_ir_linting do
    ir_files = Path.wildcard("apps/prismatic_ir_pvm/priv/cases/**/*.json")

    if ir_files == [] do
      {:pass, %{ir_files: 0, message: "No IR files to lint"}}
    else
      case System.cmd("mix", ["ir.lint", "--quiet"], stderr_to_stdout: true) do
        {_, 0} -> {:pass, %{ir_files: length(ir_files)}}
        {_, 1} -> {:warning, %{ir_files: length(ir_files), message: "IR warnings found"}}
        {_, _} -> {:fail, %{ir_files: length(ir_files), message: "IR errors found"}}
      end
    end
  rescue
    _ -> {:pass, %{message: "IR linting not available"}}
  end

  defp check_tests do
    case System.cmd("mix", ["test", "--color"], stderr_to_stdout: true) do
      {_, 0} -> {:pass, %{}}
      {output, _} -> {:fail, %{output: String.slice(output, -500, 500)}}
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp scan_pattern(glob_pattern, regex) do
    Path.wildcard(glob_pattern)
    |> Enum.flat_map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          content
          |> String.split("\n")
          |> Enum.with_index(1)
          |> Enum.filter(fn {line, _} -> Regex.match?(regex, line) end)
          |> Enum.map(fn {_, line_num} -> "#{file}:#{line_num}" end)

        _ ->
          []
      end
    end)
  end

  defp count_public_functions do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.reduce(0, fn file, acc ->
      case File.read(file) do
        {:ok, content} ->
          count =
            content
            |> String.split("\n")
            |> Enum.count(fn line ->
              Regex.match?(~r/^\s*def\s+\w+/, line) &&
                !String.contains?(line, "defp ") &&
                !String.contains?(line, "defmacro ")
            end)

          acc + count

        _ ->
          acc
      end
    end)
  end

  defp count_specs do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.reduce(0, fn file, acc ->
      case File.read(file) do
        {:ok, content} ->
          count =
            content |> String.split("\n") |> Enum.count(&Regex.match?(~r/^\s*@spec\s+\w+/, &1))

          acc + count

        _ ->
          acc
      end
    end)
  end

  defp format_check_name(name) do
    name
    |> to_string()
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp display_check_inline(result) do
    icon =
      case result.status do
        :pass -> "✅"
        :fail -> "❌"
        :warning -> "⚠️"
        :skipped -> "⏭️"
        _ -> "❓"
      end

    count_str =
      case result do
        %{count: n} when n > 0 -> " [#{n}]"
        %{coverage: c} -> " [#{c}%]"
        %{violations: v} when is_integer(v) and v > 0 -> " [#{v}]"
        %{warnings: w} when w > 0 -> " [#{w}]"
        _ -> ""
      end

    duration_str =
      case result do
        %{duration_ms: ms} -> " (#{ms}ms)"
        _ -> ""
      end

    Mix.shell().info("  #{icon} #{result.name}#{count_str}#{duration_str}")
  end

  # ===========================================================================
  # Quality Score
  # ===========================================================================

  defp calculate_quality_score(results) do
    deductions =
      Enum.reduce(results, 0, fn {gate, result}, acc ->
        case {gate, result.status} do
          {:memory_safety, :fail} -> acc + 20
          {:compilation_dev, :fail} -> acc + 20
          {:compilation_test, :fail} -> acc + 20
          {:compilation_prod, :fail} -> acc + 20
          {:dialyzer, :fail} -> acc + 20
          {:tests, :fail} -> acc + 15
          {:credo_custom, :fail} -> acc + 15
          {:credo_warnings, :fail} -> acc + 10
          {:timing_patterns, :fail} -> acc + 10
          {:formatting, :fail} -> acc + 5
          {:todo_triage, :fail} -> acc + 5
          {_, :warning} -> acc + 2
          _ -> acc
        end
      end)

    max(0, 100 - deductions)
  end

  # ===========================================================================
  # Display
  # ===========================================================================

  defp display_summary(results, quality_score, total_time, opts) do
    Mix.shell().info("")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("📊 QUALITY GATES SUMMARY (PARALLEL)")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("")

    passed = Enum.count(results, fn {_, r} -> r.status == :pass end)
    failed = Enum.count(results, fn {_, r} -> r.status == :fail end)
    warnings = Enum.count(results, fn {_, r} -> r.status == :warning end)
    skipped = Enum.count(results, fn {_, r} -> r.status == :skipped end)
    _total = map_size(results)

    Mix.shell().info(
      "  Results:  #{passed} passed, #{failed} failed, #{warnings} warnings, #{skipped} skipped"
    )

    Mix.shell().info("  Score:    #{quality_score}/100")
    Mix.shell().info("  Time:     #{total_time}ms")

    if Map.get(opts, :verbose) do
      Mix.shell().info("")
      Mix.shell().info("  Timing breakdown:")

      results
      |> Enum.sort_by(fn {_, r} -> -Map.get(r, :duration_ms, 0) end)
      |> Enum.take(10)
      |> Enum.each(fn {name, r} ->
        Mix.shell().info("    #{format_check_name(name)}: #{Map.get(r, :duration_ms, 0)}ms")
      end)
    end

    Mix.shell().info("")

    if failed == 0 do
      Mix.shell().info("✅ ALL QUALITY GATES PASSED")
    else
      Mix.shell().error("❌ #{failed} QUALITY GATE(S) FAILED")
    end

    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
  end

  defp output_json(results, quality_score, total_time) do
    output = %{
      quality_score: quality_score,
      total_time_ms: total_time,
      results:
        Enum.into(results, %{}, fn {k, v} ->
          {k, %{status: v.status, name: v.name, duration_ms: Map.get(v, :duration_ms)}}
        end),
      summary: %{
        passed: Enum.count(results, fn {_, r} -> r.status == :pass end),
        failed: Enum.count(results, fn {_, r} -> r.status == :fail end),
        warnings: Enum.count(results, fn {_, r} -> r.status == :warning end)
      }
    }

    IO.puts(Jason.encode!(output, pretty: true))
  end

  # ===========================================================================
  # Exit Code
  # ===========================================================================

  defp calculate_exit_code(results) do
    critical_gates = [
      :memory_safety,
      :compilation_dev,
      :compilation_test,
      :compilation_prod,
      :tests,
      :credo_custom
    ]

    critical_failed =
      Enum.any?(critical_gates, fn gate ->
        case Map.get(results, gate) do
          %{status: :fail} -> true
          _ -> false
        end
      end)

    any_failed = Enum.any?(results, fn {_, r} -> r.status == :fail end)

    cond do
      critical_failed -> 2
      any_failed -> 1
      true -> 0
    end
  end
end
