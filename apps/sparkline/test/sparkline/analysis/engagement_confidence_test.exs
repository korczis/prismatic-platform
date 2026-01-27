defmodule Sparkline.Analysis.EngagementConfidenceTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.EngagementConfidence

  describe "determine_level/4" do
    test "returns high_engagement_potential for strong viral potential with indicators" do
      viral_potential = 0.7
      model_confidence = 0.8

      subscores = %{
        format: 0.75,
        audience: 0.80,
        content: 0.65
      }

      platform_intel = %{
        optimized: true,
        decision_gates_summary: %{
          viral_potential_detected: true
        }
      }

      level =
        EngagementConfidence.determine_level(
          viral_potential,
          model_confidence,
          subscores,
          platform_intel
        )

      assert level == "high_engagement_potential"
    end

    test "returns safe_to_post for baseline content (45-55% range)" do
      # Test various baseline scenarios
      test_cases = [
        {0.45, 0.6, %{}, %{}},
        {0.50, 0.7, %{}, %{}},
        {0.55, 0.65, %{}, %{}},
        {0.48, 0.55, %{format: 0.5}, %{}}
      ]

      for {vp, conf, subscores, platform} <- test_cases do
        level = EngagementConfidence.determine_level(vp, conf, subscores, platform)

        assert level == "safe_to_post",
               "Expected safe_to_post for baseline content with VP=#{vp}"
      end
    end

    test "returns safe_but_weak_signal for low confidence" do
      test_cases = [
        # Low model confidence
        {0.45, 0.35, %{}, %{}},
        # Very low viral potential
        {0.25, 0.5, %{}, %{}},
        # Multiple weak subscores
        {0.4, 0.5,
         %{
           format: 0.25,
           audience: 0.30,
           content: 0.35
         }, %{}}
      ]

      for {vp, conf, subscores, platform} <- test_cases do
        level = EngagementConfidence.determine_level(vp, conf, subscores, platform)

        assert level == "safe_but_weak_signal",
               "Expected safe_but_weak_signal for VP=#{vp}, conf=#{conf}"
      end
    end

    test "edge case: exactly 65% viral potential requires strong indicators" do
      # Without strong indicators
      level1 = EngagementConfidence.determine_level(0.65, 0.7, %{}, %{})
      assert level1 == "safe_to_post"

      # With strong indicators (2+)
      subscores = %{
        format: 0.75,
        audience: 0.70
      }

      level2 = EngagementConfidence.determine_level(0.65, 0.7, subscores, %{})
      assert level2 == "high_engagement_potential"
    end

    test "respects weak indicator threshold" do
      subscores_with_weak = %{
        format: 0.25,
        # Only values < 0.4 count as weak, changed from 0.28 to 0.38
        audience: 0.38
      }

      level = EngagementConfidence.determine_level(0.5, 0.6, subscores_with_weak, %{})
      assert level == "safe_but_weak_signal"
    end

    test "platform intelligence can push to high engagement" do
      platform_intel = %{
        optimized: true,
        decision_gates_summary: %{
          viral_potential_detected: true
        }
      }

      level = EngagementConfidence.determine_level(0.68, 0.75, %{}, platform_intel)
      assert level == "high_engagement_potential"
    end
  end

  describe "to_canonical_decision/1" do
    test "maps engagement levels to canonical JWT decisions correctly" do
      assert EngagementConfidence.to_canonical_decision("high_engagement_potential") == "post"
      assert EngagementConfidence.to_canonical_decision("safe_to_post") == "post"

      assert EngagementConfidence.to_canonical_decision("safe_but_weak_signal") ==
               "revise_content"
    end

    test "defaults unknown engagement levels to revise_content for safety" do
      # The implementation defaults unknown levels to revise_content
      assert EngagementConfidence.to_canonical_decision("unknown_level") == "revise_content"
    end

    test "handles nil by defaulting to revise_content" do
      # The implementation defaults nil to revise_content
      assert EngagementConfidence.to_canonical_decision(nil) == "revise_content"
    end
  end

  describe "from_canonical_decision/1" do
    test "reverse maps canonical decisions to engagement confidence" do
      assert EngagementConfidence.from_canonical_decision("post") == "safe_to_post"

      assert EngagementConfidence.from_canonical_decision("revise_content") ==
               "safe_but_weak_signal"

      assert EngagementConfidence.from_canonical_decision("do_not_post") == "safe_but_weak_signal"
    end

    test "defaults unknown canonical decisions to safe_but_weak_signal" do
      # The implementation defaults unknown values to safe_but_weak_signal
      assert EngagementConfidence.from_canonical_decision("unknown") == "safe_but_weak_signal"
    end

    test "handles nil by defaulting to safe_but_weak_signal" do
      # The implementation defaults nil to safe_but_weak_signal
      assert EngagementConfidence.from_canonical_decision(nil) == "safe_but_weak_signal"
    end
  end

  describe "bidirectional mapping consistency" do
    test "canonical decisions map back and forth consistently" do
      canonical_decisions = ["post", "revise_content", "do_not_post"]

      for decision <- canonical_decisions do
        engagement = EngagementConfidence.from_canonical_decision(decision)
        mapped_back = EngagementConfidence.to_canonical_decision(engagement)

        # Note: multiple canonical decisions may map to same engagement level
        # So we check if it's a valid canonical decision
        assert mapped_back in canonical_decisions,
               "Decision #{decision} -> #{engagement} -> #{mapped_back} should be valid"
      end
    end

    test "engagement levels map to valid canonical decisions" do
      engagement_levels = [
        "high_engagement_potential",
        "safe_to_post",
        "safe_but_weak_signal"
      ]

      valid_decisions = ["post", "revise_content", "do_not_post"]

      for level <- engagement_levels do
        decision = EngagementConfidence.to_canonical_decision(level)

        assert decision in valid_decisions,
               "Engagement level #{level} should map to valid decision, got: #{decision}"
      end
    end
  end

  # Note: count_strong_indicators and count_weak_indicators are private functions
  # Testing them indirectly through determine_level/4

  describe "integration with Decision module" do
    test "engagement decisions normalize to canonical values" do
      # These are the contaminated values that need to normalize
      test_mappings = [
        {"safe_to_post", "post"},
        {"safe_but_weak_signal", "revise_content"},
        {"high_engagement_potential", "post"}
      ]

      for {engagement, expected_canonical} <- test_mappings do
        canonical = EngagementConfidence.to_canonical_decision(engagement)

        assert canonical == expected_canonical,
               "#{engagement} should map to #{expected_canonical}, got #{canonical}"
      end
    end

    test "never returns non-canonical values" do
      # Test all possible viral potential and confidence combinations
      for vp <- [0.1, 0.25, 0.35, 0.45, 0.55, 0.65, 0.75, 0.85],
          conf <- [0.2, 0.4, 0.6, 0.8] do
        level = EngagementConfidence.determine_level(vp, conf, %{}, %{})
        canonical = EngagementConfidence.to_canonical_decision(level)

        assert canonical in ["post", "revise_content", "do_not_post"],
               "VP=#{vp}, conf=#{conf} produced non-canonical: #{canonical}"
      end
    end
  end
end
