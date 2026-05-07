defmodule Prismatic.Credo.Evolution.Benchmarks do
  @moduledoc """
  Benchee performance benchmarks for Credo Evolution system.

  Run with:
      mix run test/benchmarks/credo_evolution_benchmarks.exs

  ## Benchmark Categories

  1. Pattern Analysis - Session file parsing and pattern extraction
  2. Check Generation - Credo check code generation
  3. Full Evolution Cycle - End-to-end evolution performance
  """

  alias Prismatic.Credo.Evolution.AutoEvolve
  alias Prismatic.Credo.Evolution.CheckGenerator
  alias Prismatic.Credo.Evolution.SessionPatternAnalyzer

  # ============================================================================
  # Setup - Create test data
  # ============================================================================

  def setup do
    IO.puts("\n🔧 Setting up benchmark test data...")

    # Create temp session files
    session_dir = Path.join(System.tmp_dir!(), "bench_sessions_#{System.unique_integer([:positive])}")
    File.mkdir_p!(session_dir)

    # Generate test session files of varying sizes
    small_content = generate_session_content(5)
    medium_content = generate_session_content(20)
    large_content = generate_session_content(100)

    small_file = Path.join(session_dir, "small_session.md")
    medium_file = Path.join(session_dir, "medium_session.md")
    large_file = Path.join(session_dir, "large_session.md")

    File.write!(small_file, small_content)
    File.write!(medium_file, medium_content)
    File.write!(large_file, large_content)

    # Generate multiple sessions for batch analysis
    for i <- 1..50 do
      content = generate_session_content(:rand.uniform(30))
      File.write!(Path.join(session_dir, "session_#{i}.md"), content)
    end

    IO.puts("✅ Created #{50 + 3} test session files in #{session_dir}")

    %{
      session_dir: session_dir,
      small_file: small_file,
      medium_file: medium_file,
      large_file: large_file,
      patterns_sample: generate_patterns_sample(),
      check_config_sample: generate_check_config()
    }
  end

  def cleanup(context) do
    File.rm_rf!(context.session_dir)
    IO.puts("\n🧹 Cleaned up benchmark test data")
  end

  # ============================================================================
  # Benchmarks
  # ============================================================================

  def run_benchmarks do
    IO.puts("""
    \n#{String.duplicate("=", 60)}
    🧬 CREDO EVOLUTION BENCHMARKS
    #{String.duplicate("=", 60)}
    """)

    context = setup()

    try do
      run_pattern_analysis_benchmarks(context)
      run_check_generation_benchmarks(context)
      run_evolution_cycle_benchmarks(context)
      run_report_generation_benchmarks(context)
    after
      cleanup(context)
    end
  end

  defp run_pattern_analysis_benchmarks(context) do
    IO.puts("\n📊 Pattern Analysis Benchmarks\n")

    Benchee.run(
      %{
        "analyze_small_file" => fn ->
          SessionPatternAnalyzer.analyze_file(context.small_file)
        end,
        "analyze_medium_file" => fn ->
          SessionPatternAnalyzer.analyze_file(context.medium_file)
        end,
        "analyze_large_file" => fn ->
          SessionPatternAnalyzer.analyze_file(context.large_file)
        end,
        "top_patterns_10" => fn ->
          SessionPatternAnalyzer.top_patterns(context.patterns_sample, 10)
        end,
        "top_patterns_50" => fn ->
          SessionPatternAnalyzer.top_patterns(context.patterns_sample, 50)
        end,
        "patterns_needing_checks" => fn ->
          SessionPatternAnalyzer.patterns_needing_checks(context.patterns_sample)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  defp run_check_generation_benchmarks(context) do
    IO.puts("\n🔧 Check Generation Benchmarks\n")

    Benchee.run(
      %{
        "generate_check_code" => fn ->
          CheckGenerator.generate_check_code(:bench_check, context.check_config_sample)
        end,
        "generate_test_code" => fn ->
          CheckGenerator.generate_test_code(:bench_check, context.check_config_sample)
        end,
        "generate_check_code_with_examples" => fn ->
          config = Map.put(context.check_config_sample, :examples, [
            {:bad, "bad_code()"},
            {:good, "good_code()"},
            {:bad, "another_bad()"},
            {:good, "another_good()"}
          ])
          CheckGenerator.generate_check_code(:bench_examples, config)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  defp run_evolution_cycle_benchmarks(_context) do
    IO.puts("\n🧬 Evolution Cycle Benchmarks\n")

    Benchee.run(
      %{
        "status_check" => fn ->
          AutoEvolve.status()
        end,
        "analyze_sessions" => fn ->
          AutoEvolve.analyze()
        end,
        "dry_run_evolution" => fn ->
          AutoEvolve.run(dry_run: true, generate: false)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  defp run_report_generation_benchmarks(context) do
    IO.puts("\n📋 Report Generation Benchmarks\n")

    Benchee.run(
      %{
        "generate_small_report" => fn ->
          small_patterns = Map.take(context.patterns_sample, [:a, :b, :c])
          SessionPatternAnalyzer.generate_report(small_patterns)
        end,
        "generate_full_report" => fn ->
          SessionPatternAnalyzer.generate_report(context.patterns_sample)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Data Generators
  # ============================================================================

  defp generate_session_content(pattern_count) do
    patterns = [
      "Fixed unsafe map.key access",
      "Replaced Enum.empty?(list) with Enum.empty?",
      "Fixed GenServer.call with :infinity timeout",
      "Added @impl missing to callback",
      "Replaced Process.sleep with Process.send_after",
      "Fixed deprecated API usage",
      "Added missing @spec annotation"
    ]

    header = """
    # Session Context - #{DateTime.utc_now() |> DateTime.to_iso8601()}

    ## Summary
    Fixed #{pattern_count} quality issues.

    ## Issues Fixed
    """

    issues =
      1..pattern_count
      |> Enum.map(fn i ->
        pattern = Enum.random(patterns)
        "- Issue #{i}: #{pattern}"
      end)
      |> Enum.join("\n")

    footer = """

    ## Quality Score
    - Before: #{:rand.uniform(30) + 60}/100
    - After: 100/100
    """

    header <> issues <> footer
  end

  defp generate_patterns_sample do
    categories = [
      :unsafe_map_access,
      :empty_check,
      :infinity_timeout,
      :impl_missing,
      :process_sleep,
      :missing_spec,
      :deprecated_api,
      :rescue_without_reraise,
      :ignored_return,
      :path_wildcard
    ]

    categories
    |> Enum.with_index()
    |> Enum.map(fn {category, i} ->
      occurrences = :rand.uniform(100) + i * 10
      sessions = Enum.map(1..min(occurrences, 50), &"session_#{&1}.md")

      {category, %{
        occurrences: occurrences,
        sessions: sessions,
        sample_contexts: ["Sample context for #{category}"]
      }}
    end)
    |> Map.new()
  end

  defp generate_check_config do
    %{
      description: "Benchmark test check for performance testing",
      pattern: ~r/benchmark_pattern_\d+/,
      suggestion: "Use optimized pattern instead",
      category: :warning,
      priority: :normal,
      examples: [
        {:bad, "benchmark_pattern_1()"},
        {:good, "optimized_pattern()"}
      ]
    }
  end
end

# Run benchmarks
Prismatic.Credo.Evolution.Benchmarks.run_benchmarks()
