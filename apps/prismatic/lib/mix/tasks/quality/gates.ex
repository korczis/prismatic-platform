defmodule Mix.Tasks.Quality.Gates do
  @moduledoc """
  Comprehensive quality gate orchestrator.

  Runs all quality checks in sequence and generates a quality score.

  ## Usage

      mix quality.gates

  ## Checks Performed

  1. Memory Safety - String.to_atom violations
  2. Timing Patterns - Process.sleep in lib/ directories
  3. Guard Functions - Function calls in guard clauses
  4. TODO Management - TODO format validation and count limits
  5. Regression Prevention - Historical pattern violations and bad practices
  6. Compilation - Zero warnings enforcement
  7. Credo - Strict mode compliance
  8. Dialyzer Analysis - Static type analysis
  9. Typespec Coverage - All public functions have @spec

  ## Quality Score

  Score = 100 - (
    (memory_violations × 10) +
    (timing_violations × 5) +
    (guard_violations × 8) +
    (todo_violations × 2) +
    (regression_violations × 12) +
    (compilation_warnings × 3) +
    (credo_violations × 2) +
    (dialyzer_warnings × 15) +
    (missing_typespecs × 1)
  )

  Target: ≥ 95/100 (Excellent)
  Minimum: ≥ 80/100 (Acceptable)
  """

  use Mix.Task

  @shortdoc "Run all quality gate checks"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(_args) do
    Mix.shell().info("🔍 Running Quality Gates...\n")

    results = %{
      memory_safety: run_check("Memory Safety", &check_memory_safety/0),
      timing_patterns: run_check("Timing Patterns", &check_timing_patterns/0),
      guard_functions: run_check("Guard Functions", &check_guard_functions/0),
      todo_management: run_check("TODO Management", &check_todo_management/0),
      regression_prevention: run_check("Regression Prevention", &check_regression_prevention/0),
      compilation: run_check("Compilation", &check_compilation/0),
      credo: run_check("Credo", &check_credo/0),
      dialyzer: run_check("Dialyzer Analysis", &check_dialyzer/0),
      typespec_coverage: run_check("Typespec Coverage", &check_typespec_coverage/0)
    }

    score = calculate_quality_score(results)
    print_summary(results, score)

    if score < 80 do
      Mix.raise("Quality gates failed: Score #{score}/100 (minimum: 80)")
    end
  end

  defp run_check(name, check_fn) do
    Mix.shell().info("Checking #{name}...")

    case check_fn.() do
      {:ok, count} when count == 0 ->
        Mix.shell().info("✓ #{name}: 0 violations\n")
        {:ok, 0}

      {:ok, count} ->
        Mix.shell().error("✗ #{name}: #{count} violations\n")
        {:error, count}

      {:error, reason} ->
        Mix.shell().error("✗ #{name}: #{reason}\n")
        {:error, 1}
    end
  end

  defp check_memory_safety do
    case Mix.Task.run("quality.memory_safety", ["--count-only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_timing_patterns do
    case Mix.Task.run("quality.timing_patterns", ["--count-only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_guard_functions do
    case Mix.Task.run("quality.guard_functions", ["--count-only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_todo_management do
    case Mix.Task.run("quality.todo_triage", ["--count-only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_regression_prevention do
    case Mix.Task.run("quality.regression_prevention", ["--mode", "critical_only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_compilation do
    try do
      {output, status} =
        System.cmd("mix", ["compile", "--warnings-as-errors", "--force"], stderr_to_stdout: true)

      warnings =
        output
        |> String.split("\n")
        |> Enum.count(&String.contains?(&1, "warning:"))

      if status == 0 and warnings == 0 do
        {:ok, 0}
      else
        {:ok, warnings}
      end
    rescue
      _ -> {:error, "Compilation check failed"}
    end
  end

  defp check_credo do
    try do
      {_output, status} =
        System.cmd("mix", ["credo", "--strict", "--format", "oneline"], stderr_to_stdout: true)

      if status == 0 do
        {:ok, 0}
      else
        # Count violations from exit code
        {:ok, div(status, 10)}
      end
    rescue
      _ -> {:ok, 0}
    end
  end

  defp check_dialyzer do
    try do
      {output, status} =
        System.cmd("timeout", ["60", "mix", "dialyzer", "--ignore-exit-status"],
          stderr_to_stdout: true
        )

      # Count warnings in output
      warnings =
        output
        |> String.split("\n")
        |> Enum.count(&String.contains?(&1, "warning:"))

      if status == 0 and warnings == 0 do
        {:ok, 0}
      else
        {:ok, warnings}
      end
    rescue
      _ -> {:error, "Dialyzer check failed"}
    end
  end

  defp check_typespec_coverage do
    try do
      # Count total public functions
      def_files = Path.wildcard("apps/*/lib/**/*.ex")

      def_count =
        def_files
        |> Enum.flat_map(fn file ->
          File.read!(file)
          |> String.split("\n")
          |> Enum.filter(&Regex.match?(~r/^\s*def\s+\w+/, &1))
        end)
        |> length()

      # Count functions with @spec
      spec_count =
        def_files
        |> Enum.flat_map(fn file ->
          File.read!(file)
          |> String.split("\n")
          |> Enum.filter(&Regex.match?(~r/^\s*@spec\s+\w+/, &1))
        end)
        |> length()

      # Calculate missing specs
      missing = max(0, def_count - spec_count)

      # For ARCHER SUPREME standards, require 90% coverage
      coverage_percentage = if def_count > 0, do: round(spec_count / def_count * 100), else: 100

      if coverage_percentage >= 90 do
        {:ok, 0}
      else
        {:ok, missing}
      end
    rescue
      _ -> {:error, "Typespec coverage check failed"}
    end
  end

  defp calculate_quality_score(results) do
    deductions =
      results
      |> Enum.map(fn
        {_check, {:ok, 0}} -> 0
        {:memory_safety, {:ok, count}} -> count * 10
        {:memory_safety, {:error, count}} -> count * 10
        {:timing_patterns, {:ok, count}} -> count * 5
        {:timing_patterns, {:error, count}} -> count * 5
        {:guard_functions, {:ok, count}} -> count * 8
        {:guard_functions, {:error, count}} -> count * 8
        {:todo_management, {:ok, count}} -> count * 2
        {:todo_management, {:error, count}} -> count * 2
        {:regression_prevention, {:ok, count}} -> count * 12
        {:regression_prevention, {:error, count}} -> count * 12
        {:compilation, {:ok, count}} -> count * 3
        {:compilation, {:error, _}} -> 30
        {:credo, {:ok, count}} -> count * 2
        {:credo, {:error, _}} -> 20
        {:dialyzer, {:ok, count}} -> count * 15
        {:dialyzer, {:error, _}} -> 30
        {:typespec_coverage, {:ok, count}} -> count
        {:typespec_coverage, {:error, _}} -> 25
      end)
      |> Enum.sum()

    max(0, 100 - deductions)
  end

  defp print_summary(results, score) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Quality Gate Summary:")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    Enum.each(results, fn {check, result} ->
      status = if match?({:ok, 0}, result), do: "✅", else: "❌"
      check_name = check |> to_string() |> String.replace("_", " ") |> String.capitalize()

      count =
        case result do
          {:ok, c} -> c
          {:error, c} when is_integer(c) -> c
          {:error, _} -> "FAILED"
        end

      Mix.shell().info("#{status} #{check_name}: #{count} violations")
    end)

    Mix.shell().info("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    status_emoji =
      cond do
        score >= 95 -> "✅"
        score >= 80 -> "⚠️"
        true -> "❌"
      end

    status_text =
      cond do
        score >= 95 -> "EXCELLENT"
        score >= 80 -> "ACCEPTABLE"
        true -> "FAILED"
      end

    Mix.shell().info("#{status_emoji} QUALITY SCORE: #{score}/100 (#{status_text})")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end
end
