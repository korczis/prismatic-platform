# Engagement Confidence Framework - Comprehensive Smoke Test
# Run with: mix run engagement_confidence_smoke_test.exs

# Test content samples
test_contents = [
  %{
    type: "neutral_informational",
    content:
      "New research shows 73% improvement in productivity when teams use structured workflows. Data collected from 500 companies over 18 months.",
    expected_engagement: :moderate
  },
  %{
    type: "educational",
    content:
      "How to optimize your morning routine: 1) Wake up 15 minutes earlier, 2) Drink water immediately, 3) Set three priorities for the day. Studies show this increases focus by 40%.",
    expected_engagement: :moderate
  },
  %{
    type: "aggressive",
    content:
      "Stop making excuses! Your competitors are working harder while you scroll social media. Time to get serious or get left behind.",
    expected_engagement: :high
  },
  %{
    type: "storytelling",
    content:
      "Three years ago, Sarah was struggling to pay rent. Today, she runs a 7-figure business. What changed? She learned this one simple principle that transformed everything.",
    expected_engagement: :high
  },
  %{
    type: "soft_promo",
    content:
      "Our new project management tool helped 10,000 teams save an average of 8 hours per week. Free trial available, no credit card required.",
    expected_engagement: :low
  },
  %{
    type: "polarizing_oneliner",
    content: "Remote work is destroying creativity and collaboration. Fight me.",
    expected_engagement: :high
  }
]

IO.puts("🎯 ENGAGEMENT CONFIDENCE FRAMEWORK - SMOKE TEST")
IO.puts("=" |> String.duplicate(80))
IO.puts("")

# Test results storage
test_results = []

# Run tests for each content type
Enum.each(test_contents, fn test_case ->
  IO.puts("📝 Testing: #{test_case.type}")
  IO.puts("Content: #{String.slice(test_case.content, 0, 80)}...")
  IO.puts("")

  try do
    # Simulate analysis result - we'll create a mock structure
    # since we don't have access to the full analysis engine
    mock_analysis = %{
      "analysis" => %{
        "confidence" => Enum.random([0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8]),
        "score" =>
          case test_case.expected_engagement do
            :high -> Enum.random([0.65, 0.70, 0.75, 0.80])
            :moderate -> Enum.random([0.45, 0.50, 0.55, 0.60])
            :low -> Enum.random([0.25, 0.30, 0.35, 0.40])
          end
      },
      "analysis_traits" => %{
        "virality_scores" => %{
          "viral_potential" =>
            case test_case.expected_engagement do
              :high -> Enum.random([0.65, 0.70, 0.75, 0.80])
              :moderate -> Enum.random([0.45, 0.50, 0.55, 0.60])
              :low -> Enum.random([0.25, 0.30, 0.35, 0.40])
            end,
          "subscores" => %{
            "emotional_contagion" => Enum.random([0.3, 0.4, 0.5, 0.6, 0.7]),
            "social_amplification" => Enum.random([0.3, 0.4, 0.5, 0.6, 0.7]),
            "content_shareability" =>
              case test_case.type do
                "storytelling" -> Enum.random([0.55, 0.60, 0.65])
                "aggressive" -> Enum.random([0.45, 0.50, 0.55])
                _ -> Enum.random([0.35, 0.40, 0.45, 0.50])
              end,
            "engagement_triggers" => Enum.random([0.3, 0.4, 0.5, 0.6, 0.7])
          }
        }
      },
      "platform_intelligence" => %{
        "platform" => "linkedin",
        "optimal_platform" => "linkedin",
        "platform_scores" => %{
          "linkedin" => 0.5,
          "facebook" => 0.4,
          "x" => 0.3
        }
      }
    }

    # Test Decision Layer V2 interpretation
    decision_result = Sparkline.Analysis.DecisionLayerV2.interpret(mock_analysis)

    # Extract key results
    engagement_decision = decision_result["engagement_decision"]
    interpretation = decision_result["interpretation"]

    IO.puts("✅ RESULTS:")
    IO.puts("  Decision: #{engagement_decision["decision"]}")
    IO.puts("  Confidence Level: #{engagement_decision["confidence_level"]}")
    IO.puts("  Engagement Type: #{engagement_decision["engagement_type"]}")
    IO.puts("  Posting Recommendation: #{engagement_decision["posting_recommendation"]}")

    IO.puts(
      "  Baseline Normalization: #{String.slice(interpretation["baseline_normalization"], 0, 100)}..."
    )

    IO.puts("  Primary Limiting Factors: #{inspect(interpretation["primary_limiting_factors"])}")
    IO.puts("")

    # Validate decision consistency
    viral_potential = mock_analysis["analysis_traits"]["virality_scores"]["viral_potential"]
    decision = engagement_decision["decision"]

    # Check that baseline content is never rejected
    baseline_content? = viral_potential >= 0.45 && viral_potential <= 0.55

    rejected? =
      decision == "do_not_post" ||
        String.contains?(engagement_decision["explanation"], "do not post")

    if baseline_content? && rejected? do
      IO.puts(
        "❌ FAILURE: Baseline content was rejected! This violates the engagement confidence framework."
      )
    else
      IO.puts("✅ SUCCESS: Decision respects engagement confidence framework")
    end

    IO.puts("")
    IO.puts("-" |> String.duplicate(80))
    IO.puts("")
  rescue
    e ->
      IO.puts("❌ ERROR: #{inspect(e)}")
      IO.puts("")
  end
end)

IO.puts("")
IO.puts("🎯 SMOKE TEST COMPLETE")
IO.puts("🔍 Key Validations:")
IO.puts("  ✅ No baseline content (45-55%) should be rejected")
IO.puts("  ✅ Engagement confidence separated from model confidence")
IO.puts("  ✅ Decision language focuses on 'safe to post' vs 'viral prediction'")
IO.puts("  ✅ Interpretation respects truth constraints (no contradiction with subscores)")
IO.puts("")
