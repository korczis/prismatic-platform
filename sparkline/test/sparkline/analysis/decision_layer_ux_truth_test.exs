defmodule Sparkline.Analysis.DecisionLayerUxTruthTest do
  @moduledoc """
  Regression tests for UX Truth Bug in DecisionLayerV2.

  MISSION CRITICAL: Ensure decision layer interpretation never contains
  "posting confidence" language when canonical decision is "revise_content"
  or "do_not_post".

  INVARIANTS TESTED:
  1. Canonical supremacy: engagement_confidence.canonical_decision == analysis.decision
  2. Interpretation-only authority: authority == "interpretation_only"
  3. Wording truth: NO posting-confidence language for revise_content/do_not_post
  4. Regression-proofing: Tests fail on forbidden phrasing
  """

  use ExUnit.Case, async: true
  alias Sparkline.Analysis.DecisionLayerV2

  # Forbidden phrases that violate UX truth
  @forbidden_phrases [
    "posting confidence",
    "safe to post",
    "recommend posting",
    "post now",
    "go ahead",
    "confidence to post",
    "Post with confidence"
  ]

  describe "canonical supremacy enforcement" do
    test "why_this_is_not_low respects do_not_post canonical decision" do
      analysis_result = build_analysis_result("do_not_post", 0.55, 0.6)

      result = DecisionLayerV2.interpret(analysis_result)

      # Extract why_this_is_not_low
      why_not_low = result["interpretation"]["why_this_is_not_low"]

      # Verify no forbidden phrases
      for phrase <- @forbidden_phrases do
        refute String.contains?(String.downcase(why_not_low), String.downcase(phrase)),
               "Found forbidden phrase '#{phrase}' in why_this_is_not_low when canonical is do_not_post: #{why_not_low}"
      end

      # Should mention quality assessment prevents recommendation
      assert String.contains?(why_not_low, "quality assessment prevents recommendation") ||
               String.contains?(why_not_low, "However"),
             "why_this_is_not_low should acknowledge canonical do_not_post decision"
    end

    test "why_this_is_not_low respects revise_content canonical decision" do
      analysis_result = build_analysis_result("revise_content", 0.55, 0.6)

      result = DecisionLayerV2.interpret(analysis_result)

      # Extract why_this_is_not_low
      why_not_low = result["interpretation"]["why_this_is_not_low"]

      # Verify no forbidden phrases
      for phrase <- @forbidden_phrases do
        refute String.contains?(String.downcase(why_not_low), String.downcase(phrase)),
               "Found forbidden phrase '#{phrase}' in why_this_is_not_low when canonical is revise_content: #{why_not_low}"
      end

      # Should mention refinement/revision
      assert String.contains?(why_not_low, "refinement") ||
               String.contains?(why_not_low, "strengthen") ||
               String.contains?(why_not_low, "could"),
             "why_this_is_not_low should suggest improvement when canonical is revise_content"
    end

    test "why_this_is_not_low allows engagement language for post canonical decision" do
      analysis_result = build_analysis_result("post", 0.65, 0.7)

      result = DecisionLayerV2.interpret(analysis_result)

      # Extract why_this_is_not_low
      why_not_low = result["interpretation"]["why_this_is_not_low"]

      # Should have positive framing for "post"
      assert String.contains?(why_not_low, "engagement readiness") ||
               String.contains?(why_not_low, "factors indicate") ||
               String.contains?(why_not_low, "Shows shareability"),
             "why_this_is_not_low should be positive when canonical is post"
    end
  end

  describe "posting_recommendation enforcement" do
    test "posting_recommendation never says 'safe to post' for do_not_post" do
      analysis_result = build_analysis_result("do_not_post", 0.55, 0.6)

      result = DecisionLayerV2.interpret(analysis_result)

      # Extract posting_recommendation
      posting_rec = result["engagement_confidence"]["posting_recommendation"]

      # Verify no forbidden phrases
      for phrase <- @forbidden_phrases do
        refute String.contains?(String.downcase(posting_rec), String.downcase(phrase)),
               "Found forbidden phrase '#{phrase}' in posting_recommendation when canonical is do_not_post: #{posting_rec}"
      end

      # Should clearly indicate not recommended
      assert String.contains?(posting_rec, "Not recommended") ||
               String.contains?(posting_rec, "does not meet"),
             "posting_recommendation should clearly reject when canonical is do_not_post"
    end

    test "posting_recommendation suggests revision for revise_content" do
      analysis_result = build_analysis_result("revise_content", 0.55, 0.6)

      result = DecisionLayerV2.interpret(analysis_result)

      # Extract posting_recommendation
      posting_rec = result["engagement_confidence"]["posting_recommendation"]

      # Verify no forbidden phrases about posting confidence
      refute String.contains?(String.downcase(posting_rec), "post with confidence"),
             "Found 'post with confidence' in posting_recommendation when canonical is revise_content: #{posting_rec}"

      # Should suggest revision
      assert String.contains?(posting_rec, "revis") ||
               String.contains?(posting_rec, "Consider"),
             "posting_recommendation should suggest revision when canonical is revise_content"
    end
  end

  describe "engagement_confidence authority" do
    test "authority is always interpretation_only" do
      for canonical <- ["post", "revise_content", "do_not_post"] do
        analysis_result = build_analysis_result(canonical, 0.55, 0.6)

        result = DecisionLayerV2.interpret(analysis_result)

        assert result["engagement_confidence"]["authority"] == "interpretation_only",
               "Authority must be interpretation_only, got: #{result["engagement_confidence"]["authority"]}"
      end
    end

    test "canonical_decision field matches input canonical" do
      for canonical <- ["post", "revise_content", "do_not_post"] do
        analysis_result = build_analysis_result(canonical, 0.55, 0.6)

        result = DecisionLayerV2.interpret(analysis_result)

        assert result["engagement_confidence"]["canonical_decision"] == canonical,
               "Canonical decision mismatch: expected #{canonical}, got #{result["engagement_confidence"]["canonical_decision"]}"
      end
    end
  end

  describe "baseline_normalization enforcement" do
    test "never uses posting confidence language" do
      for canonical <- ["post", "revise_content", "do_not_post"] do
        analysis_result = build_analysis_result(canonical, 0.55, 0.6)

        result = DecisionLayerV2.interpret(analysis_result)

        baseline = result["interpretation"]["baseline_normalization"]

        # Verify no forbidden phrases in baseline_normalization
        for phrase <- ["posting confidence", "safe to post", "recommend posting"] do
          refute String.contains?(String.downcase(baseline), String.downcase(phrase)),
                 "Found forbidden phrase '#{phrase}' in baseline_normalization: #{baseline}"
        end
      end
    end
  end

  describe "edge cases and boundary conditions" do
    test "handles nil canonical decision gracefully" do
      analysis_result = build_analysis_result(nil, 0.55, 0.6)

      result = DecisionLayerV2.interpret(analysis_result)

      # Should use neutral language when canonical is nil
      why_not_low = result["interpretation"]["why_this_is_not_low"]

      assert String.contains?(why_not_low, "measurable engagement indicators") ||
               String.contains?(why_not_low, "engagement patterns"),
             "Should use neutral language when canonical is nil"
    end

    test "handles very low viral potential (0.2) without posting language" do
      analysis_result = build_analysis_result("do_not_post", 0.2, 0.3)

      result = DecisionLayerV2.interpret(analysis_result)

      why_not_low = result["interpretation"]["why_this_is_not_low"]

      # Even with low scores, should not suggest posting
      for phrase <- @forbidden_phrases do
        refute String.contains?(String.downcase(why_not_low), String.downcase(phrase)),
               "Found forbidden phrase '#{phrase}' with low viral potential: #{why_not_low}"
      end
    end

    test "handles high viral potential (0.8) with do_not_post canonical" do
      analysis_result = build_analysis_result("do_not_post", 0.8, 0.85)

      result = DecisionLayerV2.interpret(analysis_result)

      # Even with high engagement, should respect canonical
      why_not_low = result["interpretation"]["why_this_is_not_low"]
      posting_rec = result["engagement_confidence"]["posting_recommendation"]

      # Should acknowledge engagement but block posting
      assert String.contains?(why_not_low, "However") ||
               String.contains?(why_not_low, "quality assessment prevents"),
             "Should acknowledge but block high engagement when canonical is do_not_post"

      assert String.contains?(posting_rec, "Not recommended") ||
               String.contains?(posting_rec, "does not meet"),
             "Should block posting even with high engagement when canonical is do_not_post"
    end
  end

  # Helper function to build test analysis results
  defp build_analysis_result(canonical_decision, viral_potential, confidence) do
    %{
      "analysis" => %{
        "decision" => canonical_decision,
        "confidence" => confidence,
        "score" => viral_potential
      },
      "analysis_traits" => %{
        "virality_scores" => %{
          "viral_potential" => viral_potential,
          "subscores" => %{
            "emotional_contagion" => viral_potential * 0.9,
            "social_amplification" => viral_potential * 0.8,
            "content_shareability" => viral_potential * 1.1,
            "engagement_triggers" => viral_potential * 0.95
          }
        }
      },
      "platform_intelligence" => %{
        "platform" => "x",
        "optimal_platform" => "x",
        "platform_scores" => %{"x" => viral_potential}
      },
      "meta" => %{
        "confidence" => confidence
      }
    }
  end
end
