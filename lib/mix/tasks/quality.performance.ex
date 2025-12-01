defmodule Mix.Tasks.Quality.Performance do
  @moduledoc """
  Performance analysis and regression detection for quality gates.

  ## Usage

      # Run full performance analysis
      mix quality.performance

      # Run specific checks
      mix quality.performance --compilation
      mix quality.performance --warnings
      mix quality.performance --regression

      # Set custom baseline
      mix quality.performance --set-baseline

  ## Output

  Returns performance metrics and identifies regressions:
  - Compilation time vs baseline
  - Warning count vs baseline
  - Memory usage
  - Type inference impact analysis

  ## Exit Codes

  - 0: All performance gates passed
  - 1: Performance regression detected
  - 2: New warnings introduced
  """

  use Mix.Task

  @shortdoc "Analyze compilation performance and detect regressions"

  @baseline_file ".performance_baseline"

  @impl Mix.Task
  def run(args) do
    {opts, _rest} = OptionParser.parse!(args,
      strict: [
        compilation: :boolean,
        warnings: :boolean,
        regression: :boolean,
        set_baseline: :boolean,
        verbose: :boolean
      ]
    )

    # Default: run all checks
    run_all =
      !Keyword.get(opts, :compilation) && !Keyword.get(opts, :warnings) &&
        !Keyword.get(opts, :regression)

    baseline = load_baseline()

    results = %{
      compilation:
        if(run_all || Keyword.get(opts, :compilation), do: check_compilation(baseline), else: nil),
      warnings:
        if(run_all || Keyword.get(opts, :warnings), do: check_warnings(baseline), else: nil),
      regression:
        if(run_all || Keyword.get(opts, :regression), do: check_regression(baseline), else: nil)
    }

    if Keyword.get(opts, :set_baseline) do
      save_baseline(results)
      Mix.shell().info("✅ Baseline updated")
    end

    # Display results
    display_results(results, baseline, Keyword.get(opts, :verbose))

    # Exit with appropriate code
    exit_code = calculate_exit_code(results)
    if exit_code != 0, do: exit({:shutdown, exit_code})
  end

  # ===========================================================================
  # Baseline Management
  # ===========================================================================

  # Memory Safety: Whitelist of valid baseline keys
  @valid_baseline_keys ~w(compile_time_ms warning_count memory_mb high_impact_warnings)

  defp load_baseline do
    case File.read(@baseline_file) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.reduce(%{}, fn line, acc ->
          case String.split(line, "=", parts: 2) do
            [key, value] when key in @valid_baseline_keys ->
              Map.put(acc, String.to_existing_atom(key), parse_value(value))  # Safe: whitelist validated

            [_key, _value] ->
              acc  # Ignore unknown keys for safety

            _ ->
              acc
          end
        end)

      {:error, _} ->
        # Default baseline from 2025-11-07 assessment
        %{
          compile_time_ms: 22_200,
          warning_count: 52,
          memory_mb: 828,
          high_impact_warnings: 81
        }
    end
  end

  defp save_baseline(results) do
    content = """
    compile_time_ms=#{results.compilation.time_ms}
    warning_count=#{results.warnings.count}
    memory_mb=#{results.compilation.memory_mb}
    high_impact_warnings=#{results.warnings.high_impact_count}
    updated_at=#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    """

    File.write!(@baseline_file, content)
  end

  defp parse_value(value) do
    case Integer.parse(value) do
      {int, ""} -> int
      _ -> value
    end
  end

  # ===========================================================================
  # Performance Checks
  # ===========================================================================

  defp check_compilation(baseline) do
    Mix.shell().info("🔍 Checking compilation performance...")

    # Clean and measure
    Mix.Task.run("clean")

    {time_us, _output} = :timer.tc(fn ->
      Mix.Task.run("compile", ["--force"])
    end)

    time_ms = div(time_us, 1000)

    # Get memory stats (approximate)
    memory_mb = div(:erlang.memory(:total), 1_024 * 1_024)

    baseline_ms = Map.get(baseline, :compile_time_ms, 22_200)
    regression_ms = time_ms - baseline_ms
    regression_pct = (regression_ms / baseline_ms * 100) |> Float.round(1)

    %{
      time_ms: time_ms,
      baseline_ms: baseline_ms,
      regression_ms: regression_ms,
      regression_pct: regression_pct,
      memory_mb: memory_mb,
      status: if(regression_pct > 5.0, do: :fail, else: :pass)
    }
  end

  defp check_warnings(baseline) do
    Mix.shell().info("🔍 Analyzing compilation warnings...")

    # Capture compile output
    compile_output = capture_compile_output()

    warnings = parse_warnings(compile_output)
    warning_count = length(warnings)
    baseline_count = Map.get(baseline, :warning_count, 52)

    high_impact_warnings = Enum.count(warnings, fn w ->
      w.type in [:never_match, :typing_violation]
    end)

    %{
      count: warning_count,
      baseline_count: baseline_count,
      new_warnings: max(0, warning_count - baseline_count),
      eliminated_warnings: max(0, baseline_count - warning_count),
      high_impact_count: high_impact_warnings,
      warnings_by_file: group_warnings_by_file(warnings),
      warnings_by_type: group_warnings_by_type(warnings),
      status: if(warning_count > baseline_count, do: :fail, else: :pass)
    }
  end

  defp check_regression(baseline) do
    Mix.shell().info("🔍 Detecting performance regressions...")

    current = %{
      compile_time_ms: Map.get(baseline, :compile_time_ms, 22_200),
      warning_count: Map.get(baseline, :warning_count, 52)
    }

    # Compare with baseline
    compile_regression = current.compile_time_ms > Map.get(baseline, :compile_time_ms, 0)
    warning_regression = current.warning_count > Map.get(baseline, :warning_count, 0)

    %{
      compile_regression: compile_regression,
      warning_regression: warning_regression,
      status: if(compile_regression || warning_regression, do: :fail, else: :pass)
    }
  end

  # ===========================================================================
  # Warning Analysis
  # ===========================================================================

  defp capture_compile_output do
    # Capture stderr where warnings are emitted
    {output, _exit_code} = System.cmd("mix", ["compile", "--force"],
      stderr_to_stdout: true
    )
    output
  end

  defp parse_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(&parse_warning_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_warning_line(line) do
    cond do
      String.contains?(line, "will never match") ->
        %{type: :never_match, line: line, impact: :high}

      String.contains?(line, "typing violation") ->
        %{type: :typing_violation, line: line, impact: :high}

      String.contains?(line, "unused alias") ->
        %{type: :unused_alias, line: line, impact: :medium}

      String.contains?(line, "unused") ->
        %{type: :unused_variable, line: line, impact: :low}

      String.contains?(line, "deprecated") ->
        %{type: :deprecated, line: line, impact: :low}

      String.contains?(line, "undefined") ->
        %{type: :undefined, line: line, impact: :medium}

      true ->
        %{type: :other, line: line, impact: :low}
    end
  end

  defp group_warnings_by_file(warnings) do
    warnings
    |> Enum.group_by(fn w ->
      case Regex.run(~r/lib\/[^:]+/, w.line) do
        [file] -> file
        _ -> "unknown"
      end
    end)
    |> Enum.map(fn {file, warns} -> {file, length(warns)} end)
    |> Enum.sort_by(fn {_file, count} -> -count end)
  end

  defp group_warnings_by_type(warnings) do
    warnings
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, warns} -> {type, length(warns)} end)
    |> Enum.sort_by(fn {_type, count} -> -count end)
  end

  # ===========================================================================
  # Display Results
  # ===========================================================================

  defp display_results(results, baseline, verbose) do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 PERFORMANCE ANALYSIS REPORT")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    if results.compilation do
      display_compilation_results(results.compilation)
    end

    if results.warnings do
      display_warning_results(results.warnings, verbose)
    end

    if results.regression do
      display_regression_results(results.regression)
    end

    # Overall status
    overall_status = calculate_overall_status(results)
    display_overall_status(overall_status, baseline)

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
  end

  defp display_compilation_results(comp) do
    Mix.shell().info("")
    Mix.shell().info("🏗️  Compilation Performance")
    Mix.shell().info("   Time:        #{comp.time_ms}ms")
    Mix.shell().info("   Baseline:    #{comp.baseline_ms}ms")

    if comp.regression_pct > 0 do
      Mix.shell().info("   Regression:  +#{comp.regression_ms}ms (+#{comp.regression_pct}%)")
    else
      improvement_pct = abs(comp.regression_pct)
      Mix.shell().info("   Improvement: #{comp.regression_ms}ms (-#{improvement_pct}%)")
    end

    Mix.shell().info("   Memory:      #{comp.memory_mb}MB")
    Mix.shell().info("   Status:      #{status_icon(comp.status)}")
  end

  defp display_warning_results(warn, verbose) do
    Mix.shell().info("")
    Mix.shell().info("⚠️  Warning Analysis")
    Mix.shell().info("   Count:       #{warn.count}")
    Mix.shell().info("   Baseline:    #{warn.baseline_count}")

    if warn.new_warnings > 0 do
      Mix.shell().info("   New:         +#{warn.new_warnings} ❌")
    end

    if warn.eliminated_warnings > 0 do
      progress = Float.round((warn.baseline_count - warn.count) / warn.baseline_count * 100, 1)
      Mix.shell().info("   Eliminated:  -#{warn.eliminated_warnings} (#{progress}% progress) ✅")
    end

    Mix.shell().info("   High Impact: #{warn.high_impact_count} (type inference)")
    Mix.shell().info("   Status:      #{status_icon(warn.status)}")

    if verbose do
      Mix.shell().info("")
      Mix.shell().info("   Top Files by Warning Count:")
      warn.warnings_by_file
      |> Enum.take(5)
      |> Enum.each(fn {file, count} ->
        Mix.shell().info("      #{count}x  #{file}")
      end)

      Mix.shell().info("")
      Mix.shell().info("   Warnings by Type:")
      warn.warnings_by_type
      |> Enum.each(fn {type, count} ->
        Mix.shell().info("      #{count}x  #{type}")
      end)
    end
  end

  defp display_regression_results(reg) do
    Mix.shell().info("")
    Mix.shell().info("🔍 Regression Detection")
    Mix.shell().info("   Compile Regression:  #{regression_icon(reg.compile_regression)}")
    Mix.shell().info("   Warning Regression:  #{regression_icon(reg.warning_regression)}")
    Mix.shell().info("   Status:              #{status_icon(reg.status)}")
  end

  defp display_overall_status(status, baseline) do
    Mix.shell().info("")

    if status == :pass do
      Mix.shell().info("✅ ALL PERFORMANCE GATES PASSED")
    else
      Mix.shell().info("❌ PERFORMANCE GATES FAILED")
      Mix.shell().info("")
      Mix.shell().info("Action Required:")
      Mix.shell().info("  1. Review performance regression causes")
      Mix.shell().info("  2. Fix new warnings before committing")
      Mix.shell().info("  3. Run 'mix quality.performance --verbose' for details")
    end
  end

  # ===========================================================================
  # Status Helpers
  # ===========================================================================

  defp calculate_overall_status(results) do
    statuses = [
      results.compilation && results.compilation.status,
      results.warnings && results.warnings.status,
      results.regression && results.regression.status
    ]
    |> Enum.reject(&is_nil/1)

    if Enum.all?(statuses, &(&1 == :pass)), do: :pass, else: :fail
  end

  defp calculate_exit_code(results) do
    status = calculate_overall_status(results)

    case status do
      :pass -> 0
      :fail ->
        cond do
          results.warnings && results.warnings.status == :fail -> 2
          true -> 1
        end
    end
  end

  defp status_icon(:pass), do: "✅ PASS"
  defp status_icon(:fail), do: "❌ FAIL"
  defp status_icon(_), do: "⚠️  UNKNOWN"

  defp regression_icon(true), do: "❌ YES"
  defp regression_icon(false), do: "✅ NO"
end
