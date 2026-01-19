#!/usr/bin/env elixir

# Load the module directly with iex
Code.append_path("_build/dev/lib/sparkline/ebin")
Code.append_path("lib")

# Simple direct test
defmodule DirectUxTruthTest do
  def run do
    IO.puts("\n🚀 Direct UX Truth Test\n")

    # Test case: do_not_post with baseline engagement
    input = %{
      "analysis" => %{
        "decision" => "do_not_post",
        "confidence" => 0.45,
        "score" => 0.52
      },
      "analysis_traits" => %{
        "virality_scores" => %{
          "viral_potential" => 0.52,
          "subscores" => %{
            "emotional_contagion" => 0.48,
            "social_amplification" => 0.50,
            "content_shareability" => 0.55,
            "engagement_triggers" => 0.53
          }
        }
      },
      "platform_intelligence" => %{"platform" => "x", "optimal_platform" => "x"},
      "meta" => %{"confidence" => 0.45}
    }

    # Run through DecisionLayerV2
    result = Sparkline.Analysis.DecisionLayerV2.interpret(input)

    # Extract key fields
    why_not_low = result["interpretation"]["why_this_is_not_low"]
    posting_rec = result["engagement_confidence"]["posting_recommendation"]
    canonical = result["engagement_confidence"]["canonical_decision"]

    IO.puts("Input canonical: #{input["analysis"]["decision"]}")
    IO.puts("Output canonical: #{canonical}")
    IO.puts("\nwhy_this_is_not_low: #{why_not_low}")
    IO.puts("\nposting_recommendation: #{posting_rec}")

    # Check for forbidden phrases
    forbidden = ["posting confidence", "safe to post", "post with confidence"]
    found_forbidden = Enum.any?(forbidden, fn phrase ->
      String.contains?(String.downcase(why_not_low), phrase) ||
      String.contains?(String.downcase(posting_rec), phrase)
    end)

    if found_forbidden do
      IO.puts("\n❌ FAILED: Found forbidden phrases!")
    else
      IO.puts("\n✅ PASSED: No forbidden phrases found")
    end

    # Check for proper handling
    has_quality_mention = String.contains?(why_not_low, "quality assessment") ||
                          String.contains?(why_not_low, "However")
    has_not_recommended = String.contains?(posting_rec, "Not recommended") ||
                          String.contains?(posting_rec, "does not meet")

    IO.puts("\nQuality mention in why_not_low: #{has_quality_mention}")
    IO.puts("Not recommended in posting_rec: #{has_not_recommended}")

    if has_quality_mention && has_not_recommended && !found_forbidden do
      IO.puts("\n🎉 SUCCESS: UX Truth bug is fixed!")
    else
      IO.puts("\n⚠️ WARNING: Some issues remain")
    end
  end
end

DirectUxTruthTest.run()