# Distribution Simulator Benchmark
#
# Run with: mix run benchmark/distribution_simulator_bench.exs
#
# This benchmark verifies that the Monte Carlo simulation
# completes within the 100ms performance budget.

alias Sparkline.Core.DistributionSimulator

defmodule DistributionSimulatorBenchmark do
  def run do
    IO.puts("\n🎯 Distribution Simulator Performance Benchmark\n")
    IO.puts("=" |> String.duplicate(60))

    # Test configurations
    configs = [
      {"Default (1000 iterations)", 0.75, "instagram", 12345, []},
      {"Minimum (100 iterations)", 0.75, "instagram", 12345, [iterations: 100]},
      {"Medium (500 iterations)", 0.75, "instagram", 12345, [iterations: 500]},
      {"High (5000 iterations)", 0.75, "instagram", 12345, [iterations: 5000]},
      {"TikTok + Creative", 0.8, "tiktok", 99999, [target_audience: "creative"]},
      {"LinkedIn + Professional", 0.6, "linkedin", 55555, [target_audience: "professional"]},
      {"X + Engagement Goal", 0.7, "x", 77777, [content_goal: "engagement"]},
      {"Education Content", 0.65, "instagram", 88888, [content_goal: "education"]}
    ]

    results = Enum.map(configs, fn {name, confidence, platform, seed, options} ->
      # Warm-up run
      _ = DistributionSimulator.simulate(confidence, platform, seed, options)

      # Measure multiple runs
      times = for _ <- 1..10 do
        {time_micros, _result} = :timer.tc(fn ->
          DistributionSimulator.simulate(confidence, platform, seed, options)
        end)
        time_micros / 1000  # Convert to milliseconds
      end

      avg_time = Enum.sum(times) / length(times)
      min_time = Enum.min(times)
      max_time = Enum.max(times)

      {name, avg_time, min_time, max_time}
    end)

    # Print results
    IO.puts("\n📊 Results (times in milliseconds):\n")
    IO.puts("Configuration                    | Avg     | Min     | Max     | Status")
    IO.puts("-" |> String.duplicate(75))

    Enum.each(results, fn {name, avg, min, max} ->
      status = if avg < 100, do: "✅ PASS", else: "❌ FAIL"

      IO.puts(
        :io_lib.format("~-32s | ~7.2f | ~7.2f | ~7.2f | ~s",
          [name, avg, min, max, status])
      )
    end)

    # Summary
    IO.puts("\n" <> ("=" |> String.duplicate(60)))

    failed_count = Enum.count(results, fn {_name, avg, _min, _max} -> avg >= 100 end)

    if failed_count == 0 do
      IO.puts("✅ All configurations meet the <100ms performance target!")
    else
      IO.puts("⚠️  #{failed_count} configuration(s) exceeded the 100ms budget")
    end

    # Detailed analysis of default configuration
    IO.puts("\n🔬 Detailed Analysis (Default Configuration):\n")

    result = DistributionSimulator.simulate(0.75, "instagram", 12345, [])

    IO.puts("• Iterations run: #{result.iterations_run}")
    IO.puts("• Processing time: #{result.processing_time_ms}ms")
    IO.puts("• Convergence achieved: #{result.convergence_achieved}")
    IO.puts("• Viral probability: #{Float.round(result.viral_probability * 100, 2)}%")
    IO.puts("• P50 engagement: #{Float.round(result.engagement_distribution.p50, 0)}")
    IO.puts("• P90 engagement: #{Float.round(result.engagement_distribution.p90, 0)}")
    IO.puts("• Early hours (0-6h): #{Float.round(result.early_hours_performance.cumulative_6h, 0)} engagements")
    IO.puts("• Peak window: Hours #{result.peak_performance_window.start_hour}-#{result.peak_performance_window.end_hour}")
  end

  def determinism_test do
    IO.puts("\n🔒 Determinism Verification:\n")

    # Run same configuration multiple times
    confidence = 0.7
    platform = "tiktok"
    seed = 54321
    options = [iterations: 1000]

    results = for run <- 1..5 do
      result = DistributionSimulator.simulate(confidence, platform, seed, options)
      {run, result.engagement_distribution.p50, result.viral_probability}
    end

    IO.puts("Run | P50 Engagement | Viral Probability")
    IO.puts("-" |> String.duplicate(40))

    Enum.each(results, fn {run, p50, viral} ->
      IO.puts(:io_lib.format("~2w  | ~14.2f | ~.4f", [run, p50, viral]))
    end)

    # Check if all results are identical
    [{_first_run, first_p50, first_viral} | rest] = results
    all_identical = Enum.all?(rest, fn {_run, p50, viral} ->
      p50 == first_p50 && viral == first_viral
    end)

    if all_identical do
      IO.puts("\n✅ Determinism verified: Same seed produces identical results")
    else
      IO.puts("\n❌ Determinism check failed: Results vary with same seed")
    end
  end

  def platform_comparison do
    IO.puts("\n📱 Platform Comparison (same content):\n")

    confidence = 0.75
    seed = 11111
    options = [iterations: 500]

    platforms = ["tiktok", "instagram", "x", "linkedin", "threads", "facebook"]

    results = Enum.map(platforms, fn platform ->
      result = DistributionSimulator.simulate(confidence, platform, seed, options)
      {
        platform,
        result.engagement_distribution.p50,
        result.viral_probability,
        result.confidence_factors.platform_amplifier
      }
    end)

    # Sort by P50 engagement
    sorted = Enum.sort_by(results, fn {_p, p50, _v, _a} -> p50 end, :desc)

    IO.puts("Platform   | P50 Engagement | Viral Prob | Amplifier")
    IO.puts("-" |> String.duplicate(55))

    Enum.each(sorted, fn {platform, p50, viral, amp} ->
      IO.puts(
        :io_lib.format("~-10s | ~14.1f | ~9.2f% | ~.1f",
          [platform, p50, viral * 100, amp])
      )
    end)
  end
end

# Run all benchmarks
DistributionSimulatorBenchmark.run()
DistributionSimulatorBenchmark.determinism_test()
DistributionSimulatorBenchmark.platform_comparison()