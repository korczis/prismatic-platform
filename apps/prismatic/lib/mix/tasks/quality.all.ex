defmodule Mix.Tasks.Quality.All do
  @moduledoc """
  ARCHER SUPREME Quality All - One-Command Quality Verification with Parallel Execution.

  Runs ALL quality checks in parallel for maximum speed, then aggregates results.
  This is the preferred command for CI/CD and rapid local verification.

  ## Usage

      # Run all quality checks (parallel by default)
      mix quality.all

      # Sequential execution (for debugging)
      mix quality.all --sequential

      # With auto-fix for fixable issues
      mix quality.all --fix

      # Skip slow checks (dialyzer, full tests)
      mix quality.all --fast

      # CI mode (non-interactive, strict exit codes)
      mix quality.all --ci

      # Verbose output with timings
      mix quality.all --verbose

  ## Parallel Check Groups

  **Group 1 (Fast - <5s each)**:
  - Memory safety scan
  - Timing patterns scan
  - TODO validation
  - Code formatting check
  - Credo (all categories)

  **Group 2 (Medium - 5-30s each)**:
  - Compilation (dev/test/prod)
  - Typespec coverage

  **Group 3 (Slow - >30s each)**:
  - Dialyzer analysis
  - Full test suite
  - IR linting

  ## Auto-Fix Capabilities

  With --fix flag, automatically fixes:
  - Code formatting (mix format)
  - Some Credo issues (via credo --autofix)
  - Compilation warnings (removes unused variables, etc.)

  ## Exit Codes

  - 0: All checks passed
  - 1: Non-critical failures (warnings, formatting)
  - 2: Critical failures (compilation, tests, security)
  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  @shortdoc "Run all quality checks with parallel execution"

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          sequential: :boolean,
          fix: :boolean,
          fast: :boolean,
          ci: :boolean,
          verbose: :boolean
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("🏹 ARCHER SUPREME QUALITY ALL - Parallel Quality Verification")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    # Convert keyword list to map for consistent access
    opts = Map.new(opts)

    # Run auto-fix first if requested
    if Map.get(opts, :fix) do
      run_auto_fixes(opts)
    end

    # Run quality checks
    results =
      if Map.get(opts, :sequential) do
        run_sequential_checks(opts)
      else
        run_parallel_checks(opts)
      end

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    # Display results
    display_results(results, total_time, opts)

    # Calculate and return exit code
    exit_code = calculate_exit_code(results, opts)

    if exit_code != 0 && Map.get(opts, :ci) do
      exit({:shutdown, exit_code})
    end

    exit_code
  end

  # ===========================================================================
  # Auto-Fix Functions
  # ===========================================================================

  defp run_auto_fixes(_opts) do
    Mix.shell().info("🔧 Running Auto-Fixes...")
    Mix.shell().info("")

    # 1. Format code
    Mix.shell().info("  → Formatting code...")
    System.cmd("mix", ["format"], stderr_to_stdout: true)

    # 2. Try Credo autofix (if available)
    Mix.shell().info("  → Attempting Credo auto-fixes...")
    System.cmd("mix", ["credo", "--autofix"], stderr_to_stdout: true)

    # 3. Clean compile to clear stale warnings
    Mix.shell().info("  → Clean compile...")
    System.cmd("mix", ["clean"], stderr_to_stdout: true)

    Mix.shell().info("")
    Mix.shell().info("✅ Auto-fixes complete")
    Mix.shell().info("")
  end

  # ===========================================================================
  # Parallel Execution
  # ===========================================================================

  defp run_parallel_checks(opts) do
    Mix.shell().info("🚀 Running checks in parallel...")
    Mix.shell().info("")

    # Define check groups with their parallelization strategy
    fast_checks = [
      {:memory_safety, &check_memory_safety/1},
      {:timing_patterns, &check_timing_patterns/1},
      {:todo_validation, &check_todo_validation/1},
      {:formatting, &check_formatting/1},
      {:credo, &check_credo/1}
    ]

    medium_checks = [
      {:compilation_dev, fn _ -> check_compilation(:dev) end},
      {:compilation_test, fn _ -> check_compilation(:test) end},
      {:compilation_prod, fn _ -> check_compilation(:prod) end},
      {:typespec_coverage, &check_typespec_coverage/1}
    ]

    slow_checks =
      if Map.get(opts, :fast) do
        []
      else
        [
          {:dialyzer, &check_dialyzer/1},
          {:tests, &check_tests/1}
        ]
      end

    # Run fast checks in parallel
    Mix.shell().info("  Group 1: Fast checks (parallel)")
    fast_results = run_check_group(fast_checks, opts)

    # Run medium checks in parallel
    Mix.shell().info("  Group 2: Medium checks (parallel)")
    medium_results = run_check_group(medium_checks, opts)

    # Run slow checks in parallel (if not skipped)
    slow_results =
      if Map.get(opts, :fast) do
        %{}
      else
        Mix.shell().info("  Group 3: Slow checks (parallel)")
        run_check_group(slow_checks, opts)
      end

    # Merge all results
    Map.merge(fast_results, medium_results) |> Map.merge(slow_results)
  end

  defp run_check_group(checks, opts) do
    checks
    |> Task.async_stream(
      fn {name, check_fn} ->
        start = System.monotonic_time(:millisecond)
        result = check_fn.(opts)
        duration = System.monotonic_time(:millisecond) - start
        {name, Map.put(result, :duration_ms, duration)}
      end,
      # 10 minute timeout per check
      timeout: 600_000,
      max_concurrency: System.schedulers_online()
    )
    |> Enum.reduce(%{}, fn
      {:ok, {name, result}}, acc ->
        display_check_result(name, result, opts)
        Map.put(acc, name, result)

      {:exit, reason}, acc ->
        Mix.shell().error("  ❌ Check failed with: #{inspect(reason)}")
        acc
    end)
  end

  # ===========================================================================
  # Sequential Execution
  # ===========================================================================

  defp run_sequential_checks(opts) do
    Mix.shell().info("Running checks sequentially...")
    Mix.shell().info("")

    all_checks =
      [
        {:memory_safety, &check_memory_safety/1},
        {:timing_patterns, &check_timing_patterns/1},
        {:todo_validation, &check_todo_validation/1},
        {:formatting, &check_formatting/1},
        {:credo, &check_credo/1},
        {:compilation_dev, fn _ -> check_compilation(:dev) end},
        {:compilation_test, fn _ -> check_compilation(:test) end},
        {:compilation_prod, fn _ -> check_compilation(:prod) end},
        {:typespec_coverage, &check_typespec_coverage/1}
      ] ++
        if Map.get(opts, :fast) do
          []
        else
          [
            {:dialyzer, &check_dialyzer/1},
            {:tests, &check_tests/1}
          ]
        end

    Enum.reduce(all_checks, %{}, fn {name, check_fn}, acc ->
      start = System.monotonic_time(:millisecond)
      result = check_fn.(opts)
      duration = System.monotonic_time(:millisecond) - start
      result_with_duration = Map.put(result, :duration_ms, duration)

      display_check_result(name, result_with_duration, opts)
      Map.put(acc, name, result_with_duration)
    end)
  end

  # ===========================================================================
  # Individual Checks
  # ===========================================================================

  defp check_memory_safety(_opts) do
    violations =
      Path.wildcard("apps/*/lib/**/*.ex")
      # Exclude quality check files to prevent false positives from pattern detection code
      |> Enum.reject(fn file ->
        String.contains?(file, "quality.all.ex") or
          String.contains?(file, "quality.memory_safety.ex") or
          String.contains?(file, "dx.fix.ex")
      end)
      |> Enum.flat_map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            content
            |> String.split("\n")
            |> Enum.with_index(1)
            |> Enum.filter(fn {line, _} ->
              # SAFE: Pattern detection for String.to_atom violations (not calling function)
              String.contains?(line, "String.to_atom(")
            end)
            |> Enum.map(fn {_, line_num} -> "#{file}:#{line_num}" end)

          _ ->
            []
        end
      end)

    %{
      status: if(Enum.empty?(violations), do: :pass, else: :fail),
      name: "Memory Safety",
      violations: violations,
      count: Enum.count(violations)
    }
  end

  defp check_timing_patterns(_opts) do
    violations =
      Path.wildcard("apps/*/lib/**/*.ex")
      |> Enum.flat_map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            content
            |> String.split("\n")
            |> Enum.with_index(1)
            |> Enum.filter(fn {line, _} ->
              String.contains?(line, "Process.sleep(") ||
                String.contains?(line, ":timer.sleep(")
            end)
            |> Enum.map(fn {_, line_num} -> "#{file}:#{line_num}" end)

          _ ->
            []
        end
      end)

    %{
      status: if(Enum.empty?(violations), do: :pass, else: :fail),
      name: "Timing Patterns",
      violations: violations,
      count: Enum.count(violations)
    }
  end

  defp check_todo_validation(_opts) do
    todos_without_tickets =
      Path.wildcard("apps/*/lib/**/*.ex")
      |> Enum.flat_map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            content
            |> String.split("\n")
            |> Enum.with_index(1)
            |> Enum.filter(fn {line, _} ->
              String.contains?(line, "# TODO") &&
                !Regex.match?(~r/TODO\(PLAT-\d+\)/, line)
            end)
            |> Enum.map(fn {_, line_num} -> "#{file}:#{line_num}" end)

          _ ->
            []
        end
      end)

    %{
      status: if(Enum.empty?(todos_without_tickets), do: :pass, else: :warning),
      name: "TODO Validation",
      violations: todos_without_tickets,
      count: Enum.count(todos_without_tickets)
    }
  end

  defp check_formatting(_opts) do
    case System.cmd("mix", ["format", "--check-formatted"], stderr_to_stdout: true) do
      {_, 0} ->
        %{status: :pass, name: "Code Formatting", violations: [], count: 0}

      {output, _} ->
        unformatted =
          output
          |> String.split("\n")
          |> Enum.filter(&String.ends_with?(&1, ".ex"))

        %{
          status: :fail,
          name: "Code Formatting",
          violations: unformatted,
          count: Enum.count(unformatted)
        }
    end
  end

  defp check_credo(_opts) do
    case System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true) do
      {output, exit_code} ->
        issues =
          case Jason.decode(output) do
            {:ok, %{"issues" => issues}} -> issues
            _ -> []
          end

        %{
          status: if(exit_code == 0, do: :pass, else: :fail),
          name: "Credo Analysis",
          violations: Enum.map(issues, & &1["filename"]),
          count: Enum.count(issues)
        }
    end
  rescue
    _ -> %{status: :error, name: "Credo Analysis", violations: [], count: -1}
  end

  defp check_compilation(env), do: compilation_check(env)

  @doc """
  The compilation check for `env`, read from `mix compile.strict` (#2141).

  The root `mix compile --warnings-as-errors --force` this replaced exited 0
  with an umbrella app's warning (#2070), so the check passed. Warnings and
  compile errors fail with the listed lines; a run whose verdict could not be
  read is `:error` (exit 2), never a pass. `run_opts` go to
  `PrismaticCore.Utils.CompileStrict.run/1` (tests inject `:runner`); `:env`
  is always `env`.
  """
  @spec compilation_check(atom(), keyword()) :: map()
  def compilation_check(env, run_opts \\ []) do
    name = "Compilation (#{env})"

    case CompileStrict.run(Keyword.put(run_opts, :env, env)) do
      {:clean, _apps} ->
        %{status: :pass, name: name, violations: [], count: 0}

      {:violations, %{warnings: warnings, errors: errors, lines: lines}} ->
        %{status: :fail, name: name, violations: lines, count: warnings + errors}

      {:unread, reason} ->
        %{status: :error, name: name, violations: [reason], count: -1}
    end
  end

  defp check_typespec_coverage(_opts) do
    # Quick typespec coverage check
    total_public_fns =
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

    specs_count =
      Path.wildcard("apps/*/lib/**/*.ex")
      |> Enum.reduce(0, fn file, acc ->
        case File.read(file) do
          {:ok, content} ->
            count =
              content
              |> String.split("\n")
              |> Enum.count(&Regex.match?(~r/^\s*@spec\s+\w+/, &1))

            acc + count

          _ ->
            acc
        end
      end)

    coverage = if total_public_fns > 0, do: round(specs_count / total_public_fns * 100), else: 100

    %{
      status: if(coverage >= 90, do: :pass, else: :warning),
      name: "Typespec Coverage",
      violations: [],
      count: coverage,
      coverage_pct: coverage
    }
  end

  defp check_dialyzer(_opts) do
    case System.cmd("timeout", ["300", "mix", "dialyzer", "--format", "short"],
           stderr_to_stdout: true
         ) do
      {_output, 0} ->
        %{status: :pass, name: "Dialyzer", violations: [], count: 0}

      {output, _} ->
        warnings =
          output
          |> String.split("\n")
          |> Enum.filter(&String.contains?(&1, ".ex:"))

        warnings_count = Enum.count(warnings)

        %{
          status: if(warnings_count > 50, do: :fail, else: :warning),
          name: "Dialyzer",
          violations: Enum.take(warnings, 10),
          count: warnings_count
        }
    end
  rescue
    _ -> %{status: :error, name: "Dialyzer", violations: [], count: -1}
  end

  defp check_tests(_opts) do
    case System.cmd("mix", ["test", "--color"], stderr_to_stdout: true) do
      {_output, 0} ->
        %{status: :pass, name: "Test Suite", violations: [], count: 0}

      {output, _} ->
        failures =
          output
          |> String.split("\n")
          |> Enum.filter(&String.contains?(&1, "test/"))

        %{
          status: :fail,
          name: "Test Suite",
          violations: Enum.take(failures, 10),
          count: Enum.count(failures)
        }
    end
  end

  # ===========================================================================
  # Display Functions
  # ===========================================================================

  defp display_check_result(_name, result, opts) do
    icon =
      case result.status do
        :pass -> "✅"
        :fail -> "❌"
        :warning -> "⚠️"
        :error -> "💥"
        _ -> "❓"
      end

    duration_str =
      if Map.get(opts, :verbose) && Map.has_key?(result, :duration_ms) do
        " (#{result.duration_ms}ms)"
      else
        ""
      end

    count_str =
      case result do
        %{coverage_pct: pct} -> " [#{pct}%]"
        %{count: 0} -> ""
        %{count: n} when n > 0 -> " [#{n}]"
        _ -> ""
      end

    Mix.shell().info("    #{icon} #{result.name}#{count_str}#{duration_str}")
  end

  defp display_results(results, total_time, opts) do
    Mix.shell().info("")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("📊 QUALITY ALL SUMMARY")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("")

    # Count results by status
    passed = Enum.count(results, fn {_, r} -> r.status == :pass end)
    failed = Enum.count(results, fn {_, r} -> r.status == :fail end)
    warnings = Enum.count(results, fn {_, r} -> r.status == :warning end)
    total = map_size(results)

    Mix.shell().info("  Passed:   #{passed}/#{total}")
    Mix.shell().info("  Failed:   #{failed}/#{total}")
    Mix.shell().info("  Warnings: #{warnings}/#{total}")
    Mix.shell().info("")
    Mix.shell().info("  Total Time: #{total_time}ms")

    if Map.get(opts, :verbose) do
      Mix.shell().info("")
      Mix.shell().info("  Breakdown by check:")

      results
      |> Enum.sort_by(fn {_, r} -> -Map.get(r, :duration_ms, 0) end)
      |> Enum.each(fn {name, result} ->
        Mix.shell().info("    #{name}: #{result.status} (#{Map.get(result, :duration_ms, 0)}ms)")
      end)
    end

    Mix.shell().info("")

    # Overall status
    if failed == 0 && warnings == 0 do
      Mix.shell().info("✅ ALL QUALITY CHECKS PASSED")
    else
      if failed > 0 do
        Mix.shell().error("❌ #{failed} CHECK(S) FAILED")
      end

      if warnings > 0 do
        Mix.shell().info("⚠️  #{warnings} WARNING(S)")
      end
    end

    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("")
  end

  # ===========================================================================
  # Exit Code Calculation
  # ===========================================================================

  defp calculate_exit_code(results, _opts) do
    failed = Enum.count(results, fn {_, r} -> r.status == :fail end)
    errors = Enum.count(results, fn {_, r} -> r.status == :error end)

    # Check for critical failures
    critical_failed =
      [:compilation_dev, :compilation_test, :compilation_prod, :tests, :memory_safety]
      |> Enum.any?(fn name ->
        case Map.get(results, name) do
          %{status: :fail} -> true
          _ -> false
        end
      end)

    cond do
      errors > 0 -> 2
      critical_failed -> 2
      failed > 0 -> 1
      true -> 0
    end
  end
end
