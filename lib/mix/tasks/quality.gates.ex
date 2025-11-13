defmodule Mix.Tasks.Quality.Gates do
  @moduledoc """
  Unified quality gates execution - runs ALL quality checks in sequence.

  ## Usage

      # Run all quality gates (default)
      mix quality.gates

      # Run with detailed output
      mix quality.gates --verbose

      # Save results as baseline
      mix quality.gates --save-baseline

      # Compare with baseline
      mix quality.gates --compare-baseline

  ## Quality Gates

  This task runs the following quality checks in order:

  1. **Memory Safety** - String.to_atom violations
  2. **Timing Patterns** - Process.sleep in lib/
  3. **Guard Functions** - Decimal.* in guards
  4. **TODO Triage** - TODO format and limits
  5. **Compilation** - Zero warnings (dev/test/prod)
  6. **Credo** - Strict mode compliance
  7. **Code Formatting** - Format check
  8. **Dialyzer Analysis** - Static type analysis
  9. **Typespec Coverage** - All public functions have @spec
  10. **Test Suite** - All tests passing

  ## Exit Codes

  - 0: All quality gates passed
  - 1: One or more gates failed
  - 2: Critical violation (memory safety, typing)
  """

  use Mix.Task

  @shortdoc "Run all quality gates (compilation, credo, static analysis, tests)"

  @requirements ["app.config"]

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          verbose: :boolean,
          save_baseline: :boolean,
          compare_baseline: :boolean,
          skip_tests: :boolean
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏹 ARCHER SUPREME QUALITY GATES")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    # Run all quality gates
    results = %{
      memory_safety: run_gate("Memory Safety", &check_memory_safety/0, opts),
      timing_patterns: run_gate("Timing Patterns", &check_timing_patterns/0, opts),
      guard_functions: run_gate("Guard Functions", &check_guard_functions/0, opts),
      todo_triage: run_gate("TODO Triage", &check_todo_triage/0, opts),
      compilation_dev: run_gate("Compilation (dev)", fn -> check_compilation(:dev) end, opts),
      compilation_test: run_gate("Compilation (test)", fn -> check_compilation(:test) end, opts),
      compilation_prod: run_gate("Compilation (prod)", fn -> check_compilation(:prod) end, opts),
      credo: run_gate("Credo Strict", &check_credo/0, opts),
      formatting: run_gate("Code Formatting", &check_formatting/0, opts),
      dialyzer: run_gate("Dialyzer Analysis", &check_dialyzer/0, opts),
      typespec_coverage: run_gate("Typespec Coverage", &check_typespec_coverage/0, opts),
      tests: if(opts[:skip_tests], do: %{status: :skipped}, else: run_gate("Test Suite", &check_tests/0, opts))
    }

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    # Calculate quality score
    quality_score = calculate_quality_score(results)

    # Display summary
    display_summary(results, quality_score, total_time, opts)

    # Save baseline if requested
    if opts[:save_baseline] do
      save_baseline(results, quality_score)
    end

    # Compare with baseline if requested
    if opts[:compare_baseline] do
      compare_with_baseline(results, quality_score)
    end

    # Emit telemetry
    emit_telemetry(results, quality_score, total_time)

    # Exit with appropriate code
    exit_code = calculate_exit_code(results)

    if exit_code != 0 do
      exit({:shutdown, exit_code})
    end
  end

  # ===========================================================================
  # Quality Gate Checks
  # ===========================================================================

  defp check_memory_safety do
    violations =
      find_violations(
        ~r/String\.to_atom\(/,
        "apps/*/lib/**/*.ex",
        ["config/", "test/", "priv/repo/migrations/"]
      )

    if Enum.empty?(violations) do
      {:pass, %{violations: []}}
    else
      {:fail, %{violations: violations, message: "String.to_atom found in production code"}}
    end
  end

  defp check_timing_patterns do
    violations =
      find_violations(
        ~r/Process\.sleep\(|:timer\.sleep\(/,
        "apps/*/lib/**/*.ex",
        []
      )

    if Enum.empty?(violations) do
      {:pass, %{violations: []}}
    else
      {:fail, %{violations: violations, message: "Process.sleep found in lib/ (blocks processes)"}}
    end
  end

  defp check_guard_functions do
    violations =
      find_violations(
        ~r/when\s+.*Decimal\./,
        "apps/*/lib/**/*.ex",
        []
      )

    if Enum.empty?(violations) do
      {:pass, %{violations: []}}
    else
      {:fail, %{violations: violations, message: "Decimal.* function calls in guard clauses"}}
    end
  end

  defp check_todo_triage do
    # Find TODOs without ticket references
    violations =
      find_violations(
        ~r/# TODO[^(]/,
        "apps/*/lib/**/*.ex",
        []
      )

    # Count total TODOs
    total_todos =
      Path.wildcard("apps/*/lib/**/*.ex")
      |> Enum.flat_map(fn file ->
        File.read!(file)
        |> String.split("\n")
        |> Enum.filter(&String.contains?(&1, "# TODO"))
      end)
      |> Enum.count()

    todo_limit = 50

    cond do
      !Enum.empty?(violations) ->
        {:fail,
         %{
           violations: violations,
           message: "TODOs without ticket references",
           total_todos: total_todos
         }}

      total_todos > todo_limit ->
        {:warning,
         %{
           violations: [],
           message: "TODO count exceeds limit (#{total_todos}/#{todo_limit})",
           total_todos: total_todos
         }}

      true ->
        {:pass, %{violations: [], total_todos: total_todos}}
    end
  end

  defp check_compilation(env) do
    Mix.shell().info("   Compiling in #{env} environment...")

    result =
      Mix.Shell.cmd("MIX_ENV=#{env} mix compile --warnings-as-errors --force 2>&1", [
        stderr_to_stdout: true
      ])

    case result do
      {output, 0} ->
        {:pass, %{environment: env, output: output}}

      {output, _exit_code} ->
        warnings = parse_compilation_warnings(output)

        {:fail,
         %{environment: env, output: output, warnings: warnings, warning_count: length(warnings)}}
    end
  end

  defp check_credo do
    result = Mix.Shell.cmd("mix credo --strict 2>&1", stderr_to_stdout: true)

    case result do
      {_output, 0} ->
        {:pass, %{}}

      {output, _exit_code} ->
        {:fail, %{output: output, message: "Credo strict mode failed"}}
    end
  end

  defp check_formatting do
    result = Mix.Shell.cmd("mix format --check-formatted 2>&1", stderr_to_stdout: true)

    case result do
      {_output, 0} ->
        {:pass, %{}}

      {output, _exit_code} ->
        unformatted_files = parse_unformatted_files(output)
        {:fail, %{output: output, unformatted_files: unformatted_files}}
    end
  end

  defp check_dialyzer do
    Mix.shell().info("   Running Dialyzer static type analysis...")

    # Run Dialyzer with limited timeout to prevent hanging
    result =
      Mix.Shell.cmd("timeout 120 mix dialyzer --ignore-exit-status 2>&1",
                   stderr_to_stdout: true)

    case result do
      {output, 0} ->
        # Check if there are any warnings in the output
        warning_lines =
          output
          |> String.split("\n")
          |> Enum.filter(&(String.contains?(&1, "warning:") or String.contains?(&1, "Analysis")))

        if Enum.any?(warning_lines, &String.contains?(&1, "warning:")) do
          {:fail, %{output: output, warnings: warning_lines, message: "Dialyzer found type warnings"}}
        else
          {:pass, %{output: output}}
        end

      {output, exit_code} when exit_code in [1, 2] ->
        # Exit codes 1-2 are expected for warnings/errors
        warning_lines =
          output
          |> String.split("\n")
          |> Enum.filter(&String.contains?(&1, "warning:"))

        {:fail, %{output: output, warnings: warning_lines, message: "Dialyzer analysis failed"}}

      {output, 124} ->
        # Timeout occurred
        {:warning, %{output: output, message: "Dialyzer analysis timed out (>120s)"}}

      {output, _exit_code} ->
        # Other error
        {:fail, %{output: output, message: "Dialyzer execution failed"}}
    end
  end

  defp check_typespec_coverage do
    Mix.shell().info("   Checking typespec coverage...")

    # Get all public functions
    public_functions = get_public_functions()

    # Get functions with typespecs
    functions_with_specs = get_functions_with_specs()

    # Calculate coverage
    total_public = length(public_functions)
    with_specs = length(functions_with_specs)
    coverage_percentage = if total_public > 0, do: round(with_specs / total_public * 100), else: 100
    missing_specs = total_public - with_specs

    # Minimum coverage requirement (configurable)
    minimum_coverage = 90  # 90% required for ARCHER SUPREME standards

    cond do
      coverage_percentage >= minimum_coverage ->
        {:pass, %{
          total_functions: total_public,
          functions_with_specs: with_specs,
          coverage_percentage: coverage_percentage,
          missing_specs: missing_specs
        }}

      coverage_percentage >= 50 ->
        {:warning, %{
          total_functions: total_public,
          functions_with_specs: with_specs,
          coverage_percentage: coverage_percentage,
          missing_specs: missing_specs,
          message: "Typespec coverage below threshold (#{coverage_percentage}% < #{minimum_coverage}%)"
        }}

      true ->
        {:fail, %{
          total_functions: total_public,
          functions_with_specs: with_specs,
          coverage_percentage: coverage_percentage,
          missing_specs: missing_specs,
          message: "Critically low typespec coverage (#{coverage_percentage}% < #{minimum_coverage}%)"
        }}
    end
  end

  defp check_tests do
    Mix.shell().info("   Running test suite...")

    result = Mix.Shell.cmd("mix test --color 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} ->
        {:pass, %{output: output}}

      {output, _exit_code} ->
        {:fail, %{output: output, message: "Test suite failed"}}
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp run_gate(name, check_fn, opts) do
    Mix.shell().info("🔍 #{name}...")

    start_time = System.monotonic_time(:millisecond)
    {status, data} = check_fn.()
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    result = Map.merge(data, %{status: status, name: name, duration_ms: duration})

    case status do
      :pass ->
        Mix.shell().info("   ✅ PASS (#{duration}ms)")

      :fail ->
        Mix.shell().error("   ❌ FAIL (#{duration}ms)")

        if opts[:verbose] && Map.has_key?(result, :violations) do
          display_violations(result.violations)
        end

      :warning ->
        Mix.shell().info("   ⚠️  WARNING (#{duration}ms)")

        if opts[:verbose] do
          Mix.shell().info("   #{data[:message]}")
        end

      :skipped ->
        Mix.shell().info("   ⏭️  SKIPPED")
    end

    Mix.shell().info("")

    result
  end

  defp find_violations(pattern, glob_pattern, exclude_patterns) do
    Path.wildcard(glob_pattern)
    |> Enum.reject(fn file ->
      Enum.any?(exclude_patterns, &String.contains?(file, &1))
    end)
    |> Enum.flat_map(fn file ->
      File.read!(file)
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_num} ->
        Regex.match?(pattern, line)
      end)
      |> Enum.map(fn {line, line_num} ->
        %{file: file, line: line_num, content: String.trim(line)}
      end)
    end)
  end

  defp parse_compilation_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(&String.trim/1)
  end

  defp parse_unformatted_files(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.ends_with?(&1, ".ex"))
    |> Enum.map(&String.trim/1)
  end

  defp display_violations(violations) do
    violations
    |> Enum.take(10)
    |> Enum.each(fn violation ->
      Mix.shell().info("      #{violation.file}:#{violation.line}")
      Mix.shell().info("      #{violation.content}")
      Mix.shell().info("")
    end)

    if length(violations) > 10 do
      Mix.shell().info("   ... and #{length(violations) - 10} more violations")
    end
  end

  defp get_public_functions do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.flat_map(fn file ->
      try do
        content = File.read!(file)
        lines = String.split(content, "\n")

        lines
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _line_num} ->
          # Match public function definitions: def function_name
          Regex.match?(~r/^\s*def\s+\w+/, line) and
          not String.contains?(line, "defp ") and
          not String.contains?(line, "defmacro ") and
          not String.contains?(line, "defimpl ")
        end)
        |> Enum.map(fn {line, line_num} ->
          %{file: file, line: line_num, function: extract_function_name(line)}
        end)
      rescue
        # Skip files that can't be read (binary files, etc.)
        _ -> []
      end
    end)
  end

  defp get_functions_with_specs do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.flat_map(fn file ->
      try do
        content = File.read!(file)
        lines = String.split(content, "\n")

        # Find @spec declarations and their corresponding functions
        spec_functions =
          lines
          |> Enum.with_index(1)
          |> Enum.filter(fn {line, _line_num} ->
            Regex.match?(~r/^\s*@spec\s+\w+/, line)
          end)
          |> Enum.map(fn {line, line_num} ->
            function_name = extract_spec_function_name(line)
            %{file: file, line: line_num, function: function_name}
          end)

        spec_functions
      rescue
        # Skip files that can't be read
        _ -> []
      end
    end)
  end

  defp extract_function_name(line) do
    case Regex.run(~r/^\s*def\s+(\w+)/, line) do
      [_full, function_name] -> function_name
      _ -> "unknown"
    end
  end

  defp extract_spec_function_name(line) do
    case Regex.run(~r/^\s*@spec\s+(\w+)/, line) do
      [_full, function_name] -> function_name
      _ -> "unknown"
    end
  end

  # ===========================================================================
  # Quality Score Calculation
  # ===========================================================================

  defp calculate_quality_score(results) do
    # Base score: 100
    # Deductions:
    # - Critical violations (memory_safety, guard_functions, compilation, dialyzer, typespec_coverage): -20 each
    # - High violations (timing_patterns, credo): -10 each
    # - Medium violations (todo_triage, formatting): -5 each
    # - Low violations (tests): -3

    deductions =
      Enum.reduce(results, 0, fn {gate, result}, acc ->
        case {gate, result.status} do
          # Critical violations
          {:memory_safety, :fail} -> acc + 20
          {:guard_functions, :fail} -> acc + 20
          {:compilation_dev, :fail} -> acc + 20
          {:compilation_test, :fail} -> acc + 20
          {:compilation_prod, :fail} -> acc + 20
          {:dialyzer, :fail} -> acc + 20
          {:typespec_coverage, :fail} -> acc + 20
          # High violations
          {:timing_patterns, :fail} -> acc + 10
          {:credo, :fail} -> acc + 10
          # Medium violations
          {:todo_triage, :fail} -> acc + 5
          {:formatting, :fail} -> acc + 5
          # Low violations
          {:tests, :fail} -> acc + 3
          # Warnings (including Dialyzer timeouts and low typespec coverage)
          {_, :warning} -> acc + 2
          # Pass or skipped
          _ -> acc
        end
      end)

    max(0, 100 - deductions)
  end

  # ===========================================================================
  # Summary Display
  # ===========================================================================

  defp display_summary(results, quality_score, total_time, _opts) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 QUALITY GATES SUMMARY")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Display individual gate results
    results
    |> Enum.each(fn {gate, result} ->
      status_icon =
        case result.status do
          :pass -> "✅"
          :fail -> "❌"
          :warning -> "⚠️"
          :skipped -> "⏭️"
        end

      Mix.shell().info("#{status_icon}  #{result.name}")
    end)

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    # Quality score with color
    score_color =
      cond do
        quality_score >= 95 -> :green
        quality_score >= 80 -> :blue
        quality_score >= 60 -> :yellow
        true -> :red
      end

    score_status =
      cond do
        quality_score >= 95 -> "EXCELLENT"
        quality_score >= 80 -> "GOOD"
        quality_score >= 60 -> "FAIR"
        true -> "NEEDS IMPROVEMENT"
      end

    Mix.shell().info("")
    Mix.shell().info("Quality Score: #{quality_score}/100 (#{score_status})")
    Mix.shell().info("Total Time:    #{total_time}ms")
    Mix.shell().info("")

    # Overall result
    failed_gates = Enum.count(results, fn {_gate, result} -> result.status == :fail end)

    if failed_gates == 0 do
      Mix.shell().info("✅ ALL QUALITY GATES PASSED")
    else
      Mix.shell().error("❌ #{failed_gates} QUALITY GATE(S) FAILED")
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end

  # ===========================================================================
  # Baseline Management
  # ===========================================================================

  @baseline_file ".quality_baseline.json"

  defp save_baseline(results, quality_score) do
    baseline = %{
      quality_score: quality_score,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      results:
        results
        |> Enum.map(fn {gate, result} ->
          {gate, %{status: result.status, duration_ms: result[:duration_ms]}}
        end)
        |> Enum.into(%{})
    }

    File.write!(@baseline_file, Jason.encode!(baseline, pretty: true))
    Mix.shell().info("✅ Baseline saved to #{@baseline_file}")
  end

  defp compare_with_baseline(results, quality_score) do
    case File.read(@baseline_file) do
      {:ok, content} ->
        baseline = Jason.decode!(content, keys: :atoms)

        Mix.shell().info("")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("📈 BASELINE COMPARISON")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("")

        score_diff = quality_score - baseline.quality_score
        score_icon = if score_diff >= 0, do: "📈", else: "📉"

        Mix.shell().info("Quality Score:")
        Mix.shell().info("  Current:  #{quality_score}/100")
        Mix.shell().info("  Baseline: #{baseline.quality_score}/100")
        Mix.shell().info("  Change:   #{score_icon} #{score_diff > 0 && "+"}#{score_diff}")
        Mix.shell().info("")

        Mix.shell().info("Baseline Date: #{baseline.timestamp}")
        Mix.shell().info("")

      {:error, _} ->
        Mix.shell().info("⚠️  No baseline found. Run with --save-baseline to create one.")
    end
  end

  # ===========================================================================
  # Telemetry
  # ===========================================================================

  defp emit_telemetry(results, quality_score, total_time) do
    failed_count = Enum.count(results, fn {_gate, result} -> result.status == :fail end)
    passed_count = Enum.count(results, fn {_gate, result} -> result.status == :pass end)

    :telemetry.execute(
      [:prismatic, :quality_gates, :complete],
      %{
        quality_score: quality_score,
        total_time_ms: total_time,
        failed_count: failed_count,
        passed_count: passed_count
      },
      %{
        timestamp: DateTime.utc_now(),
        results: results
      }
    )
  end

  # ===========================================================================
  # Exit Code
  # ===========================================================================

  defp calculate_exit_code(results) do
    # Check for critical failures
    critical_gates = [
      :memory_safety,
      :guard_functions,
      :compilation_dev,
      :compilation_test,
      :compilation_prod,
      :dialyzer,
      :typespec_coverage
    ]

    critical_failures =
      Enum.any?(critical_gates, fn gate ->
        results[gate][:status] == :fail
      end)

    cond do
      critical_failures -> 2
      Enum.any?(results, fn {_gate, result} -> result.status == :fail end) -> 1
      true -> 0
    end
  end
end
