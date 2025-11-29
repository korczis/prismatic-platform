defmodule Prismatic.Evolution do
  @moduledoc """
  Living AIAD Ecosystem Evolution Engine.

  This module provides REAL evolution capabilities for the platform:

  1. **Analyze** - Scan codebase for quality metrics
  2. **Plan** - Generate improvement recommendations
  3. **Execute** - Apply automatable improvements
  4. **Report** - Document changes and progress

  ## Usage

      # Full evolution cycle
      Prismatic.Evolution.evolve()

      # Analysis only
      Prismatic.Evolution.analyze()

      # Quick check
      Prismatic.Evolution.quick_check()

  ## CLI

      mix evolve           # Full evolution
      mix evolve --analyze # Analysis only
      mix evolve --quick   # Quick check
  """

  alias Prismatic.Evolution.{Analyzer, Executor}

  require Logger

  @type evolve_result :: %{
          analysis: map(),
          execution: [map()] | nil,
          summary: map()
        }

  @doc """
  Run full evolution cycle: analyze → plan → execute → report.
  """
  @spec evolve(keyword()) :: {:ok, evolve_result()} | {:error, term()}
  def evolve(opts \\ []) do
    Logger.info("🧬 Prismatic Evolution: Starting full evolution cycle...")
    start_time = System.monotonic_time(:millisecond)

    with {:ok, analysis} <- Analyzer.analyze(opts),
         {:ok, execution} <- Executor.execute(analysis, opts) do
      duration = System.monotonic_time(:millisecond) - start_time

      summary = %{
        health_before: analysis.overall_health,
        phases_executed: length(execution),
        successful_phases: Enum.count(execution, &(&1.status == :success)),
        duration_ms: duration,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      result = %{
        analysis: analysis,
        execution: execution,
        summary: summary
      }

      print_summary(result)

      {:ok, result}
    end
  end

  @doc """
  Run analysis only, without executing changes.
  """
  @spec analyze(keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(opts \\ []) do
    Analyzer.analyze(opts)
  end

  @doc """
  Quick health check - compilation and TODOs only.
  """
  @spec quick_check(keyword()) :: {:ok, map()} | {:error, term()}
  def quick_check(opts \\ []) do
    Analyzer.quick_analyze(opts)
  end

  @doc """
  Get current ecosystem health score (0.0 - 1.0).
  """
  @spec health_score(keyword()) :: {:ok, float()} | {:error, term()}
  def health_score(opts \\ []) do
    case Analyzer.quick_analyze(opts) do
      {:ok, results} ->
        # Simple health based on warnings
        warning_count = Map.get(results.compilation, :warning_count, 0)
        score = max(0.0, 1.0 - warning_count * 0.02)
        {:ok, score}

      error ->
        error
    end
  end

  # ===========================================================================
  # Summary Display
  # ===========================================================================

  defp print_summary(result) do
    IO.puts("")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    IO.puts("🧬 EVOLUTION COMPLETE")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    IO.puts("")

    health_pct = Float.round(result.analysis.overall_health * 100, 1)

    health_emoji =
      cond do
        health_pct >= 90 -> "🟢"
        health_pct >= 70 -> "🟡"
        health_pct >= 50 -> "🟠"
        true -> "🔴"
      end

    IO.puts("#{health_emoji} Health Score: #{health_pct}%")
    IO.puts("")

    IO.puts("📊 Analysis Results:")
    IO.puts("   Compilation: #{result.analysis.compilation.warning_count} warnings")
    IO.puts("   Credo: #{result.analysis.credo.total_issues} issues")

    IO.puts(
      "   TODOs: #{result.analysis.todos.total} (#{result.analysis.todos.without_ticket} without ticket)"
    )

    IO.puts("   Tests: #{result.analysis.tests.status}")
    IO.puts("")

    IO.puts("⚡ Execution:")

    Enum.each(result.execution, fn phase ->
      status_emoji =
        case phase.status do
          :success -> "✅"
          :partial -> "⚠️"
          :failed -> "❌"
          :skipped -> "⏭️"
        end

      IO.puts("   #{status_emoji} #{phase.phase} (#{phase.duration_ms}ms)")
    end)

    IO.puts("")

    if length(result.analysis.recommendations) > 0 do
      IO.puts("💡 Recommendations:")

      Enum.each(Enum.take(result.analysis.recommendations, 3), fn rec ->
        priority_emoji =
          case rec.priority do
            :high -> "🔴"
            :medium -> "🟡"
            :low -> "🟢"
          end

        IO.puts("   #{priority_emoji} #{rec.message}")
      end)

      IO.puts("")
    end

    IO.puts("⏱️  Duration: #{result.summary.duration_ms}ms")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    IO.puts("")
  end
end
