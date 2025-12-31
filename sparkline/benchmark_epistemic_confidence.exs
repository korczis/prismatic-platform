#!/usr/bin/env elixir

# Benchmark script for Epistemic Confidence Split
# Run with: elixir benchmark_epistemic_confidence.exs

Mix.install([
  {:benchee, "~> 1.0"}
])

# Start the app to load modules
Application.ensure_all_started(:sparkline)

defmodule EpistemicConfidenceBenchmark do
  alias Sparkline.Core.EpistemicConfidence

  def run do
    # Sample features for testing
    simple_features = %{
      content: "Check out our new product!",
      length: 27,
      hashtags: ["newproduct"],
      has_call_to_action: true
    }

    complex_features = %{
      content:
        String.duplicate(
          "This is a comprehensive guide to social media marketing strategies. ",
          20
        ),
      length: 1400,
      hashtags: ["marketing", "socialmedia", "growth", "strategy", "business"],
      has_call_to_action: true,
      has_numbered_list: true,
      contains_how_to: true,
      emotion_words: 5,
      has_question: true,
      numbers_count: 10,
      link_count: 3,
      has_paragraphs: true,
      avg_sentence_length: 15,
      contains_specific_claims: true,
      contains_imperatives: true,
      strong_opening: true
    }

    edge_case_features = %{
      content: String.duplicate("🔥", 100) <> String.duplicate("A", 5000),
      length: 5100,
      hashtags: Enum.map(1..30, fn i -> "tag#{i}" end),
      platform: "unknown_platform"
    }

    context = %{
      platform: "instagram",
      target_audience: "general",
      content_goal: "engagement"
    }

    IO.puts("\n=== Epistemic Confidence Split Benchmark ===\n")
    IO.puts("Target: < 25ms per analysis\n")

    Benchee.run(
      %{
        "simple_content" => fn ->
          EpistemicConfidence.split_confidence(simple_features, context)
        end,
        "complex_content" => fn ->
          EpistemicConfidence.split_confidence(complex_features, context)
        end,
        "edge_case_content" => fn ->
          EpistemicConfidence.split_confidence(edge_case_features, context)
        end,
        "batch_10_items" => fn ->
          features_list =
            Enum.map(1..10, fn i ->
              %{
                content: "Batch content item #{i}",
                length: 50 * i,
                hashtags: ["batch#{i}"]
              }
            end)

          EpistemicConfidence.batch_split_confidence(features_list, context)
        end
      },
      time: 5,
      memory_time: 2,
      warmup: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )

    # Run single analysis to show output structure
    IO.puts("\n=== Sample Output Structure ===\n")
    result = EpistemicConfidence.split_confidence(complex_features, context)

    IO.puts("Content Confidence: #{Float.round(result.content_confidence, 3)}")
    IO.puts("Model Confidence: #{Float.round(result.model_confidence, 3)}")
    IO.puts("Total Confidence: #{Float.round(result.total_confidence, 3)}")
    IO.puts("Processing Time: #{result.processing_time_ms}ms")

    IO.puts("\nConfidence Factors (Content):")

    for {key, value} <- result.confidence_factors.content do
      IO.puts("  #{key}: #{Float.round(value, 3)}")
    end

    IO.puts("\nConfidence Factors (Model):")

    for {key, value} <- result.confidence_factors.model do
      IO.puts("  #{key}: #{Float.round(value, 3)}")
    end

    if length(result.epistemic_warnings) > 0 do
      IO.puts("\nEpistemic Warnings:")

      for warning <- result.epistemic_warnings do
        IO.puts("  - #{warning}")
      end
    end

    if length(result.recommendations) > 0 do
      IO.puts("\nRecommendations:")

      for rec <- result.recommendations do
        IO.puts("  - #{rec}")
      end
    end

    # Test epistemic honesty with low confidence scenario
    IO.puts("\n=== Epistemic Honesty Test (Low Model Confidence) ===\n")

    unknown_domain_features = %{
      content:
        "Обсуждение квантовой хромодинамики и кварк-глюонной плазмы при сверхвысоких энергиях в контексте экспериментов на БАК",
      length: 120,
      hashtags: ["physics", "quantum"],
      platform: "academic_journal"
    }

    unknown_context = %{platform: "academic_journal"}

    low_conf_result =
      EpistemicConfidence.split_confidence(unknown_domain_features, unknown_context)

    IO.puts("Content Confidence: #{Float.round(low_conf_result.content_confidence, 3)}")
    IO.puts("Model Confidence: #{Float.round(low_conf_result.model_confidence, 3)} (LOW)")
    IO.puts("Total Confidence: #{Float.round(low_conf_result.total_confidence, 3)}")

    if length(low_conf_result.epistemic_warnings) > 0 do
      IO.puts("\nEpistemic Honesty Warnings:")

      for warning <- low_conf_result.epistemic_warnings do
        IO.puts("  ⚠️  #{warning}")
      end
    end

    IO.puts("\n=== Performance Summary ===")
    IO.puts("✅ All analyses should complete in < 25ms")
    IO.puts("✅ Batch processing should show linear scaling with parallelization")
    IO.puts("✅ Edge cases should still meet performance targets")
  end
end

# Run the benchmark
EpistemicConfidenceBenchmark.run()
