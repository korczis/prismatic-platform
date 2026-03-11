defmodule Mix.Tasks.Sparkline.Benchmark do
  @moduledoc """
  Benchmarking task for Sparkline LITE ↔ CORE Orchestration

  Verifies that orchestration overhead is under 10ms as required.

  ## Usage

      mix sparkline.benchmark             # Run standard benchmark
      mix sparkline.benchmark --lite      # Benchmark LITE mode only
      mix sparkline.benchmark --core      # Benchmark CORE mode only
      mix sparkline.benchmark --verbose   # Show detailed results
  """

  use Mix.Task
  require Logger

  # Note: This module references Sparkline.Core.Orchestrator which should exist
  # in the sparkline app (sparkline/lib/sparkline/core/orchestrator.ex)
  # If compilation fails, ensure sparkline is properly configured as a dependency
  alias Sparkline.Core.Orchestrator

  @shortdoc "Benchmark Sparkline orchestration performance"

  @sample_texts [
    "AI will transform healthcare in 5 years",
    "Bitcoin price prediction for 2025 is bullish based on technical analysis",
    "Climate change requires immediate action according to latest IPCC report",
    "Quantum computing breakthrough achieved by IBM research team",
    "SpaceX successfully launches new Starship prototype"
  ]

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:prismatic)

    opts = parse_args(args)

    IO.puts(
      "\n" <>
        IO.ANSI.cyan() <> "═══════════════════════════════════════════════" <> IO.ANSI.reset()
    )

    IO.puts(IO.ANSI.bright() <> "  SPARKLINE ORCHESTRATION BENCHMARK" <> IO.ANSI.reset())

    IO.puts(
      IO.ANSI.cyan() <> "═══════════════════════════════════════════════" <> IO.ANSI.reset()
    )

    modes = determine_modes(opts)

    Enum.each(modes, fn mode ->
      benchmark_mode(mode, opts)
    end)

    IO.puts("\n" <> IO.ANSI.green() <> "✅ Benchmark complete!" <> IO.ANSI.reset())
  end

  defp parse_args(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          lite: :boolean,
          core: :boolean,
          verbose: :boolean,
          iterations: :integer
        ]
      )

    Map.new(opts)
  end

  defp determine_modes(opts) do
    cond do
      Map.get(opts, :lite) -> [:lite]
      Map.get(opts, :core) -> [:core]
      true -> [:lite, :core]
    end
  end

  defp benchmark_mode(mode, opts) do
    iterations = Map.get(opts, :iterations, 100)
    verbose = Map.get(opts, :verbose, false)

    IO.puts(
      "\n" <>
        IO.ANSI.yellow() <>
        "▶ Benchmarking #{String.upcase(to_string(mode))} mode (#{iterations} iterations)..." <>
        IO.ANSI.reset()
    )

    # Warmup
    IO.puts("  Warming up...")

    Enum.each(1..10, fn _ ->
      text = Enum.random(@sample_texts)
      Orchestrator.analyze(%{text: text, mode: mode})
    end)

    # Actual benchmark
    IO.puts("  Running benchmark...")

    results =
      Enum.map(1..iterations, fn i ->
        text = Enum.random(@sample_texts)

        start = System.monotonic_time(:microsecond)
        {:ok, result} = Orchestrator.analyze(%{text: text, mode: mode})
        total_time = System.monotonic_time(:microsecond) - start

        orchestration_time = result.orchestration_time_ms

        if verbose and rem(i, 10) == 0 do
          IO.write(".")
        end

        %{
          total_time_us: total_time,
          orchestration_time_ms: orchestration_time,
          has_errors: match?([_ | _], result.errors || [])
        }
      end)

    if verbose, do: IO.puts("")

    # Calculate statistics
    orchestration_times = Enum.map(results, & &1.orchestration_time_ms)
    total_times_ms = Enum.map(results, fn r -> r.total_time_us / 1000 end)
    error_count = Enum.count(results, & &1.has_errors)

    stats = %{
      orchestration: calculate_stats(orchestration_times),
      total: calculate_stats(total_times_ms),
      error_rate: error_count / iterations * 100
    }

    # Display results
    display_results(mode, stats, iterations)

    # Verify requirements
    verify_requirements(mode, stats)
  end

  defp calculate_stats(times) do
    sorted = Enum.sort(times)
    count = length(sorted)

    %{
      min: Enum.min(sorted),
      max: Enum.max(sorted),
      mean: Enum.sum(sorted) / count,
      median: Enum.at(sorted, div(count, 2)),
      p95: Enum.at(sorted, round(count * 0.95)),
      p99: Enum.at(sorted, round(count * 0.99))
    }
  end

  defp display_results(mode, stats, _iterations) do
    IO.puts(
      "\n  " <>
        IO.ANSI.bright() <>
        "Results for #{String.upcase(to_string(mode))} mode:" <> IO.ANSI.reset()
    )

    IO.puts("  ─────────────────────────────────────")

    IO.puts("  " <> IO.ANSI.cyan() <> "Orchestration Time (ms):" <> IO.ANSI.reset())
    IO.puts("    Min:    #{format_time(stats.orchestration.min)}")
    IO.puts("    Mean:   #{format_time(stats.orchestration.mean)}")
    IO.puts("    Median: #{format_time(stats.orchestration.median)}")
    IO.puts("    P95:    #{format_time(stats.orchestration.p95)}")
    IO.puts("    P99:    #{format_time(stats.orchestration.p99)}")
    IO.puts("    Max:    #{format_time(stats.orchestration.max)}")

    IO.puts("\n  " <> IO.ANSI.cyan() <> "Total Time (ms):" <> IO.ANSI.reset())
    IO.puts("    Mean:   #{format_time(stats.total.mean)}")
    IO.puts("    P95:    #{format_time(stats.total.p95)}")

    if stats.error_rate > 0 do
      IO.puts(
        "\n  " <>
          IO.ANSI.red() <> "Error Rate: #{Float.round(stats.error_rate, 2)}%" <> IO.ANSI.reset()
      )
    end
  end

  defp verify_requirements(mode, stats) do
    IO.puts("\n  " <> IO.ANSI.bright() <> "Requirement Verification:" <> IO.ANSI.reset())
    IO.puts("  ─────────────────────────────────────")

    # Check orchestration overhead requirement (<10ms)
    orchestration_ok = stats.orchestration.p95 < 10

    if orchestration_ok do
      IO.puts(
        "  " <>
          IO.ANSI.green() <>
          "✅ Orchestration overhead: P95 = #{format_time(stats.orchestration.p95)} ms (< 10ms requirement)" <>
          IO.ANSI.reset()
      )
    else
      IO.puts(
        "  " <>
          IO.ANSI.red() <>
          "❌ Orchestration overhead: P95 = #{format_time(stats.orchestration.p95)} ms (EXCEEDS 10ms requirement)" <>
          IO.ANSI.reset()
      )
    end

    # Check mode-specific requirements
    case mode do
      :lite ->
        # 2 seconds
        lite_ok = stats.total.p95 < 2000

        if lite_ok do
          IO.puts(
            "  " <>
              IO.ANSI.green() <>
              "✅ LITE mode total: P95 = #{format_time(stats.total.p95)} ms (< 2000ms requirement)" <>
              IO.ANSI.reset()
          )
        else
          IO.puts(
            "  " <>
              IO.ANSI.yellow() <>
              "⚠️  LITE mode total: P95 = #{format_time(stats.total.p95)} ms (target < 2000ms)" <>
              IO.ANSI.reset()
          )
        end

      :core ->
        # CORE mode doesn't have strict time requirement, just report
        IO.puts(
          "  " <>
            IO.ANSI.blue() <>
            "ℹ️  CORE mode total: P95 = #{format_time(stats.total.p95)} ms" <> IO.ANSI.reset()
        )
    end

    # Check error rate
    if stats.error_rate == 0 do
      IO.puts("  " <> IO.ANSI.green() <> "✅ No errors detected" <> IO.ANSI.reset())
    else
      IO.puts(
        "  " <>
          IO.ANSI.yellow() <>
          "⚠️  Error rate: #{Float.round(stats.error_rate, 2)}%" <> IO.ANSI.reset()
      )
    end
  end

  defp format_time(time) when is_float(time), do: Float.round(time, 2)
  defp format_time(time), do: time
end
