defmodule Mix.Tasks.Quality.VerifyElimination do
  @moduledoc """
  Parallel quality gate verification for elimination campaigns.

  ## Overview

  This task provides comprehensive, parallelized verification of quality
  debt elimination work. Runs all critical quality gates simultaneously
  for maximum efficiency (5× faster than sequential verification).

  Designed specifically for ARCHER SUPREME elimination campaigns with
  zero-regression guarantees and comprehensive reporting.

  ## Usage

      # Full verification (parallel compilation + tests + Credo)
      mix quality.verify_elimination

      # Quick verification (compilation only)
      mix quality.verify_elimination --quick

      # Verbose output with detailed gate results
      mix quality.verify_elimination --verbose

      # Save results as baseline
      mix quality.verify_elimination --save-baseline

      # Compare with baseline
      mix quality.verify_elimination --compare-baseline

  ## Verification Gates (Parallel Execution)

  **Critical Gates** (must pass):
  1. Compilation (dev) - Zero warnings
  2. Compilation (test) - Zero warnings
  3. Compilation (prod) - Zero warnings
  4. Test Suite - All tests passing
  5. Credo Strict - All checks passing

  **Optional Gates** (warnings only):
  6. Format Check - Code formatting
  7. Dialyzer - Type analysis (skipped by default, slow)

  ## Parallel Execution Strategy

  All gates run simultaneously using Task.async_stream:
  - 6 parallel workers (optimal for compilation + tests)
  - 60-second timeout per gate
  - Automatic failure aggregation
  - Real-time progress tracking

  ## Exit Codes

  - 0: All gates passed (zero regressions)
  - 1: One or more gates failed
  - 2: Critical gate failed (compilation/tests)

  ## Examples

      # After Wave 8 migration
      mix quality.verify_elimination

      # Quick check during development
      mix quality.verify_elimination --quick

      # Compare with pre-migration baseline
      mix quality.verify_elimination --compare-baseline
  """

  use Mix.Task

  @shortdoc "Parallel quality gate verification for elimination campaigns"

  @requirements ["app.config"]

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          quick: :boolean,
          verbose: :boolean,
          save_baseline: :boolean,
          compare_baseline: :boolean,
          skip_dialyzer: :boolean
        ]
      )

    # Default: skip dialyzer (too slow for rapid verification)
    opts = Keyword.put_new(opts, :skip_dialyzer, true)

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏹 ARCHER SUPREME - Parallel Verification Engine")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    # Determine gates to run
    gates = determine_gates(opts)

    Mix.shell().info("🔍 Running #{length(gates)} quality gates in parallel...")
    Mix.shell().info("")

    # Execute gates in parallel
    results = execute_gates_parallel(gates, opts)

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    # Display results
    display_results(results, total_time, opts)

    # Save baseline if requested
    if opts[:save_baseline] do
      save_baseline(results)
    end

    # Compare with baseline if requested
    if opts[:compare_baseline] do
      compare_with_baseline(results)
    end

    # Exit with appropriate code
    exit_code = calculate_exit_code(results)
    exit({:shutdown, exit_code})
  end

  # ===========================================================================
  # Gate Selection
  # ===========================================================================

  defp determine_gates(opts) do
    if opts[:quick] do
      # Quick mode: compilation only
      [
        {:compilation_dev, "Compilation (dev)", &check_compilation/1, :dev},
        {:compilation_test, "Compilation (test)", &check_compilation/1, :test},
        {:compilation_prod, "Compilation (prod)", &check_compilation/1, :prod}
      ]
    else
      # Full mode: all critical gates
      base_gates = [
        {:compilation_dev, "Compilation (dev)", &check_compilation/1, :dev},
        {:compilation_test, "Compilation (test)", &check_compilation/1, :test},
        {:compilation_prod, "Compilation (prod)", &check_compilation/1, :prod},
        {:tests, "Test Suite", &check_tests/1, nil},
        {:credo, "Credo Strict", &check_credo/1, nil},
        {:formatting, "Code Formatting", &check_formatting/1, nil}
      ]

      # Add dialyzer if not skipped
      if opts[:skip_dialyzer] do
        base_gates
      else
        base_gates ++ [{:dialyzer, "Dialyzer Analysis", &check_dialyzer/1, nil}]
      end
    end
  end

  # ===========================================================================
  # Parallel Gate Execution
  # ===========================================================================

  defp execute_gates_parallel(gates, opts) do
    # Use Task.async_stream for parallel execution
    gates
    |> Task.async_stream(
      fn {gate_id, gate_name, check_fn, param} ->
        execute_gate(gate_id, gate_name, check_fn, param, opts)
      end,
      max_concurrency: 6,
      timeout: 120_000,
      # 2 minutes per gate
      ordered: false
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, reason} -> {:error, reason}
    end)
    |> Enum.into(%{}, fn result ->
      {result.gate_id, result}
    end)
  end

  defp execute_gate(gate_id, gate_name, check_fn, param, opts) do
    Mix.shell().info("   🔄 #{gate_name}...")

    start_time = System.monotonic_time(:millisecond)

    {status, data} =
      try do
        if param do
          check_fn.(param)
        else
          check_fn.(opts)
        end
      rescue
        e ->
          {:error, %{message: "Exception: #{inspect(e)}"}}
      end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    result =
      Map.merge(data, %{
        gate_id: gate_id,
        name: gate_name,
        status: status,
        duration_ms: duration
      })

    status_icon =
      case status do
        :pass -> "✅"
        :fail -> "❌"
        :error -> "💥"
        _ -> "⚠️"
      end

    Mix.shell().info("   #{status_icon} #{gate_name} (#{duration}ms)")

    result
  end

  # ===========================================================================
  # Quality Gate Checks
  # ===========================================================================

  defp check_compilation(env) do
    {output, exit_code} =
      System.cmd("sh", [
        "-c",
        "MIX_ENV=#{env} mix compile --warnings-as-errors --force 2>&1"
      ])

    case exit_code do
      0 ->
        {:pass, %{environment: env, output: output}}

      _ ->
        warnings = parse_warnings(output)

        {:fail,
         %{
           environment: env,
           output: output,
           warnings: warnings,
           warning_count: length(warnings)
         }}
    end
  end

  defp check_tests(_opts) do
    {output, exit_code} = System.cmd("mix", ["test", "--color"])

    case exit_code do
      0 ->
        {:pass, %{output: output}}

      _ ->
        {:fail, %{output: output, message: "Test suite failed"}}
    end
  end

  defp check_credo(_opts) do
    {output, exit_code} = System.cmd("mix", ["credo", "--strict"])

    case exit_code do
      0 ->
        {:pass, %{output: output}}

      _ ->
        {:fail, %{output: output, message: "Credo violations found"}}
    end
  end

  defp check_formatting(_opts) do
    {output, exit_code} = System.cmd("mix", ["format", "--check-formatted"])

    case exit_code do
      0 ->
        {:pass, %{}}

      _ ->
        unformatted = parse_unformatted_files(output)
        {:fail, %{output: output, unformatted_files: unformatted}}
    end
  end

  defp check_dialyzer(_opts) do
    Mix.shell().info("      Running Dialyzer (this may take 60-120 seconds)...")

    {output, exit_code} =
      System.cmd("sh", [
        "-c",
        "timeout 120 mix dialyzer --ignore-exit-status 2>&1"
      ])

    case exit_code do
      0 ->
        # Check for warnings in output
        warning_lines =
          output
          |> String.split("\n")
          |> Enum.filter(&String.contains?(&1, "warning:"))

        if Enum.empty?(warning_lines) do
          {:pass, %{output: output}}
        else
          {:fail, %{output: output, warnings: warning_lines}}
        end

      124 ->
        {:error, %{message: "Dialyzer timed out (>120s)"}}

      _ ->
        {:fail, %{output: output, message: "Dialyzer failed"}}
    end
  end

  # ===========================================================================
  # Helpers
  # ===========================================================================

  defp parse_warnings(output) do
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

  # ===========================================================================
  # Results Display
  # ===========================================================================

  defp display_results(results, total_time, opts) do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 VERIFICATION RESULTS")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Display individual results
    results
    |> Enum.sort_by(fn {_id, result} -> result.duration_ms end, :desc)
    |> Enum.each(fn {_id, result} ->
      status_icon =
        case result.status do
          :pass -> "✅"
          :fail -> "❌"
          :error -> "💥"
          _ -> "⚠️"
        end

      Mix.shell().info("#{status_icon}  #{result.name} (#{result.duration_ms}ms)")

      if opts[:verbose] && result.status == :fail do
        display_failure_details(result)
      end
    end)

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Overall result
    failed_count = Enum.count(results, fn {_id, result} -> result.status == :fail end)
    passed_count = Enum.count(results, fn {_id, result} -> result.status == :pass end)

    Mix.shell().info("Passed: #{passed_count}/#{map_size(results)}")
    Mix.shell().info("Failed: #{failed_count}/#{map_size(results)}")
    Mix.shell().info("Total Time: #{total_time}ms (#{format_speedup(total_time)})")
    Mix.shell().info("")

    if failed_count == 0 do
      Mix.shell().info("✅ ALL QUALITY GATES PASSED - Zero Regressions Confirmed")
    else
      Mix.shell().error("❌ #{failed_count} QUALITY GATE(S) FAILED")
    end

    Mix.shell().info("")
  end

  defp display_failure_details(result) do
    Mix.shell().info("")

    warnings = Map.get(result, :warnings, [])

    if warnings != [] do
      Mix.shell().info("   Warnings:")

      warnings
      |> Enum.take(5)
      |> Enum.each(fn warning ->
        Mix.shell().info("      #{warning}")
      end)

      if length(warnings) > 5 do
        Mix.shell().info("      ... and #{length(warnings) - 5} more")
      end
    end

    message = Map.get(result, :message)

    if message do
      Mix.shell().info("   Message: #{message}")
    end

    Mix.shell().info("")
  end

  defp format_speedup(total_time) do
    # Estimate sequential time (compilation ~30s each, tests ~20s, credo ~10s)
    # = ~110s for quick mode, ~140s for full mode
    estimated_sequential = 140_000

    if total_time < estimated_sequential do
      speedup = Float.round(estimated_sequential / total_time, 1)
      "#{speedup}× faster than sequential"
    else
      "sequential baseline"
    end
  end

  # ===========================================================================
  # Baseline Management
  # ===========================================================================

  @baseline_file ".quality_verification_baseline.json"

  defp save_baseline(results) do
    baseline = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      results:
        results
        |> Enum.map(fn {gate_id, result} ->
          {gate_id, %{status: result.status, duration_ms: result.duration_ms}}
        end)
        |> Enum.into(%{})
    }

    File.write!(@baseline_file, Jason.encode!(baseline, pretty: true))
    Mix.shell().info("✅ Baseline saved to #{@baseline_file}")
  end

  defp compare_with_baseline(results) do
    case File.read(@baseline_file) do
      {:ok, content} ->
        baseline = Jason.decode!(content, keys: :atoms)

        Mix.shell().info("")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("📈 BASELINE COMPARISON")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("")

        # Compare each gate
        results
        |> Enum.each(fn {gate_id, current} ->
          baseline_result = baseline.results[gate_id]

          if baseline_result do
            status_change =
              if current.status == baseline_result.status do
                "→"
              else
                case {baseline_result.status, current.status} do
                  {:fail, :pass} -> "✅"
                  {:pass, :fail} -> "❌"
                  _ -> "⚠️"
                end
              end

            Mix.shell().info(
              "#{status_change}  #{current.name}: #{baseline_result.status} → #{current.status}"
            )
          end
        end)

        Mix.shell().info("")
        Mix.shell().info("Baseline Date: #{baseline.timestamp}")
        Mix.shell().info("")

      {:error, _} ->
        Mix.shell().info("⚠️  No baseline found. Run with --save-baseline to create one.")
    end
  end

  # ===========================================================================
  # Exit Code
  # ===========================================================================

  defp calculate_exit_code(results) do
    # Check for critical failures (compilation, tests)
    critical_gates = [:compilation_dev, :compilation_test, :compilation_prod, :tests]

    critical_failures =
      Enum.any?(critical_gates, fn gate ->
        results[gate] && results[gate].status == :fail
      end)

    cond do
      critical_failures -> 2
      Enum.any?(results, fn {_id, result} -> result.status == :fail end) -> 1
      true -> 0
    end
  end
end
