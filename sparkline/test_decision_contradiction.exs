#!/usr/bin/env elixir

# Test script to reproduce decision layer contradictions
# Run: elixir test_decision_contradiction.exs

Mix.install([
  {:req, "~> 0.4.0"},
  {:jason, "~> 1.4"}
])

defmodule DecisionContradictionTest do
  def test_local do
    base_url = System.get_env("BASE_URL") || "http://localhost:4003"

    # Test case that should produce "do_not_post" but might have safe_* decision_layer
    test_cases = [
      %{
        content:
          "This is low quality spam content. Buy now! Click here! Amazing offer!!! Best price guaranteed!!!!",
        platform: "x"
      },
      %{
        content: "Just woke up. Coffee time.",
        platform: "linkedin"
      },
      %{
        content: ".",
        platform: "x"
      }
    ]

    IO.puts("\n=== TESTING FOR DECISION CONTRADICTIONS ===\n")

    Enum.each(test_cases, fn test_case ->
      IO.puts("Testing: #{String.slice(test_case.content, 0, 50)}...")

      response =
        Req.post!(
          "#{base_url}/api/v1/analyze",
          json: test_case,
          headers: [
            {"Content-Type", "application/json"},
            {"X-Decision-Layer", "v2"}
          ]
        )

      body = response.body

      # Extract key fields
      canonical_decision = get_in(body, ["analysis", "decision"])
      engagement_decision = get_in(body, ["extensions", "decision_layer", "engagement_decision"])

      posting_recommendation =
        get_in(body, [
          "extensions",
          "decision_layer",
          "engagement_confidence",
          "posting_recommendation"
        ])

      IO.puts("  Canonical decision: #{canonical_decision}")
      IO.puts("  Engagement decision: #{engagement_decision}")
      IO.puts("  Posting recommendation: #{posting_recommendation}")

      # Check for contradictions
      contradiction? =
        canonical_decision in ["do_not_post", "revise_content"] and
          engagement_decision in ["safe_to_post", "high_engagement_potential"]

      if contradiction? do
        IO.puts("  ❌ CONTRADICTION DETECTED!")

        IO.puts(
          "     Canonical says '#{canonical_decision}' but decision_layer says '#{engagement_decision}'"
        )
      else
        IO.puts("  ✅ No contradiction")
      end

      # Check for "Safe to post" in recommendation when canonical is restrictive
      if (canonical_decision in ["do_not_post", "revise_content"] and
            posting_recommendation) && String.contains?(posting_recommendation, "Safe to post") do
        IO.puts(
          "  ⚠️  WARNING: Recommendation says 'Safe to post' but canonical decision is '#{canonical_decision}'"
        )
      end

      IO.puts("")
    end)
  end
end

DecisionContradictionTest.test_local()
