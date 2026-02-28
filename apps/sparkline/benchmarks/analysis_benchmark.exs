defmodule Sparkline.Benchmarks.AnalysisBenchmark do
  @moduledoc """
  Performance benchmarks for the Analysis engine.
  Tests both Lite and Pro modes against performance targets.

  Performance Targets:
  - Lite Mode: < 100ms p95, 1000+ req/s
  - Pro Mode: < 1500ms p95, 100+ req/s
  """

  alias Sparkline.Analysis
  alias Sparkline.Analysis.{Analyzer, EpistemicFramework}

  def run do
    setup_test_data()

    Benchee.run(
      %{
        "lite_analysis_small" => fn input ->
          Analyzer.analyze_lite(input.small_doc)
        end,
        "lite_analysis_medium" => fn input ->
          Analyzer.analyze_lite(input.medium_doc)
        end,
        "lite_analysis_large" => fn input ->
          Analyzer.analyze_lite(input.large_doc)
        end,
        "pro_analysis_small" => fn input ->
          Analyzer.analyze_pro(input.small_doc)
        end,
        "pro_analysis_medium" => fn input ->
          Analyzer.analyze_pro(input.medium_doc)
        end,
        "pro_analysis_large" => fn input ->
          Analyzer.analyze_pro(input.large_doc)
        end,
        "epistemic_evaluation" => fn input ->
          EpistemicFramework.evaluate_lite(input.features, input.signals)
        end,
        "weak_signal_detection" => fn input ->
          Sparkline.Analysis.WeakSignalDetector.detect(input.medium_doc.input_content, %{})
        end,
        "batch_analysis_lite" => fn input ->
          input.batch_docs
          |> Task.async_stream(&Analyzer.analyze_lite/1, max_concurrency: 10)
          |> Enum.to_list()
        end,
        "batch_analysis_pro" => fn input ->
          input.batch_docs
          |> Task.async_stream(&Analyzer.analyze_pro/1, max_concurrency: 5)
          |> Enum.to_list()
        end
      },
      inputs: %{
        "default" => setup_test_data()
      },
      time: 10,
      memory_time: 2,
      warmup: 2,
      parallel: 4,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmarks/output/analysis_benchmark.html"},
        {Benchee.Formatters.JSON, file: "benchmarks/output/analysis_benchmark.json"}
      ],
      save: [path: "benchmarks/saves/analysis_benchmark.benchee"],
      load: "benchmarks/saves/analysis_benchmark.benchee",
      print: [
        benchmarking: true,
        configuration: true
      ],
      after_each: fn _result ->
        # Clear any caches between runs
        :ok
      end,
      before_scenario: fn input ->
        # Warm up connections and caches
        _ = Analyzer.analyze_lite(input.small_doc)
        input
      end
    )

    check_performance_targets()
  end

  defp setup_test_data do
    %{
      small_doc: %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        input_type: "text",
        input_content: generate_content(50),
        analysis_type: "lite"
      },
      medium_doc: %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        input_type: "text",
        input_content: generate_content(500),
        analysis_type: "lite"
      },
      large_doc: %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        input_type: "text",
        input_content: generate_content(2000),
        analysis_type: "pro"
      },
      batch_docs: Enum.map(1..100, fn _ ->
        %Analysis{
          id: Ecto.UUID.generate(),
          workspace_id: Ecto.UUID.generate(),
          input_type: "text",
          input_content: generate_content(200),
          analysis_type: "lite"
        }
      end),
      features: %{
        word_count: 100,
        hashtags: ["#test", "#benchmark"],
        emojis: ["🚀", "💡"],
        urls: ["https://example.com"],
        mentions: ["@user1", "@user2"]
      },
      signals: [
        %{type: :timing, impact: :positive, confidence: 0.8, description: "Urgent"},
        %{type: :emotional, impact: :positive, confidence: 0.7, description: "Excited"},
        %{type: :social, impact: :neutral, confidence: 0.6, description: "Viral"}
      ]
    }
  end

  defp generate_content(word_count) do
    words = [
      "amazing", "product", "revolutionary", "AI", "technology",
      "breakthrough", "innovation", "discover", "transform", "future",
      "exclusive", "limited", "offer", "deal", "save",
      "new", "launch", "announcement", "update", "release"
    ]

    1..word_count
    |> Enum.map(fn _ -> Enum.random(words) end)
    |> Enum.join(" ")
  end

  defp check_performance_targets do
    IO.puts("\n" <> IO.ANSI.cyan() <> "=== Performance Target Validation ===" <> IO.ANSI.reset())

    # Load benchmark results
    case File.read("benchmarks/output/analysis_benchmark.json") do
      {:ok, content} ->
        results = Jason.decode!(content)
        validate_targets(results)
      {:error, _} ->
        IO.puts(IO.ANSI.yellow() <> "⚠ No benchmark results found to validate" <> IO.ANSI.reset())
    end
  end

  defp validate_targets(results) do
    scenarios = results["scenarios"]

    # Check Lite mode performance (< 100ms p95)
    lite_scenarios = Enum.filter(scenarios, fn s -> String.contains?(s["name"], "lite") end)
    Enum.each(lite_scenarios, fn scenario ->
      p95 = get_percentile(scenario["run_time_data"]["statistics"], 95)
      p95_ms = p95 / 1_000_000  # Convert nanoseconds to milliseconds

      if p95_ms < 100 do
        IO.puts(IO.ANSI.green() <> "✓ #{scenario["name"]}: #{Float.round(p95_ms, 2)}ms (< 100ms target)" <> IO.ANSI.reset())
      else
        IO.puts(IO.ANSI.red() <> "✗ #{scenario["name"]}: #{Float.round(p95_ms, 2)}ms (EXCEEDS 100ms target)" <> IO.ANSI.reset())
      end
    end)

    # Check Pro mode performance (< 1500ms p95)
    pro_scenarios = Enum.filter(scenarios, fn s -> String.contains?(s["name"], "pro") end)
    Enum.each(pro_scenarios, fn scenario ->
      p95 = get_percentile(scenario["run_time_data"]["statistics"], 95)
      p95_ms = p95 / 1_000_000

      if p95_ms < 1500 do
        IO.puts(IO.ANSI.green() <> "✓ #{scenario["name"]}: #{Float.round(p95_ms, 2)}ms (< 1500ms target)" <> IO.ANSI.reset())
      else
        IO.puts(IO.ANSI.red() <> "✗ #{scenario["name"]}: #{Float.round(p95_ms, 2)}ms (EXCEEDS 1500ms target)" <> IO.ANSI.reset())
      end
    end)

    # Calculate throughput
    lite_batch = Enum.find(scenarios, fn s -> s["name"] == "batch_analysis_lite" end)
    if lite_batch do
      ips = lite_batch["run_time_data"]["statistics"]["ips"]
      req_per_sec = ips * 100  # 100 docs per batch
      if req_per_sec > 1000 do
        IO.puts(IO.ANSI.green() <> "✓ Lite throughput: #{Float.round(req_per_sec, 0)} req/s (> 1000 req/s target)" <> IO.ANSI.reset())
      else
        IO.puts(IO.ANSI.red() <> "✗ Lite throughput: #{Float.round(req_per_sec, 0)} req/s (BELOW 1000 req/s target)" <> IO.ANSI.reset())
      end
    end

    pro_batch = Enum.find(scenarios, fn s -> s["name"] == "batch_analysis_pro" end)
    if pro_batch do
      ips = pro_batch["run_time_data"]["statistics"]["ips"]
      req_per_sec = ips * 100
      if req_per_sec > 100 do
        IO.puts(IO.ANSI.green() <> "✓ Pro throughput: #{Float.round(req_per_sec, 0)} req/s (> 100 req/s target)" <> IO.ANSI.reset())
      else
        IO.puts(IO.ANSI.red() <> "✗ Pro throughput: #{Float.round(req_per_sec, 0)} req/s (BELOW 100 req/s target)" <> IO.ANSI.reset())
      end
    end

    IO.puts(IO.ANSI.cyan() <> "=====================================" <> IO.ANSI.reset())
  end

  defp get_percentile(statistics, percentile) do
    Map.get(statistics, "percentiles", %{})
    |> Map.get(to_string(percentile), statistics["median"])
  end
end

# Run the benchmark when executed directly
if System.get_env("RUN_BENCHMARK") == "true" do
  Sparkline.Benchmarks.AnalysisBenchmark.run()
end
