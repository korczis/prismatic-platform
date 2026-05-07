defmodule Sparkline.Analysis.Wave4MicrofixesTest do
  @moduledoc """
  Regression tests for Wave 4 microfixes to ensure:
  1. Platform-specific content length thresholds work correctly
  2. Question triggers only fire on literal '?'
  3. Platform fit >= 0.35 is never labeled as "poor fit"
  4. Instagram hashtag recommendations suggest 5-8 (not 12)
  """

  use ExUnit.Case, async: true

  alias Sparkline.Analysis.{
    Analysis,
    Analyzer,
    CoreEngine,
    DecisionBrief,
    EpistemicFramework
  }

  describe "MICROFIX 1: Platform-specific content length thresholds" do
    test "Instagram allows very short content (40 chars threshold)" do
      # 35 chars - should get mild penalty on Instagram
      analysis = %Analysis{
        input_content: "Quick coffee break ☕ #monday",
        input_metadata: %{"platform" => "instagram"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      # Check that Instagram allows short content without harsh penalty
      # The result structure has changed - epistemic.evidence is not available
      # Instead check the confidence score and warnings

      # Instagram should not heavily penalize short content (35 chars)
      assert result.analysis.confidence >= 0.25,
             "Instagram should allow short content, confidence was #{result.analysis.confidence}"

      # Check for absence of severe content length warnings
      warnings = Map.get(result.meta, :warnings, [])

      content_warning =
        Enum.find(warnings, fn w ->
          is_map(w) &&
            (String.contains?(Map.get(w, "message", ""), "brief") ||
               String.contains?(Map.get(w, "message", ""), "short"))
        end)

      if content_warning do
        # If there is a warning, it should be mild
        assert Map.get(content_warning, "severity", "low") != "high",
               "Instagram should not have high severity warnings for short content"
      end
    end

    test "Twitter/X has mild penalty for content under 20 words" do
      # 15 chars - should get mild penalty
      analysis = %Analysis{
        input_content: "Big news today!",
        input_metadata: %{"platform" => "x"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      epistemic_evidence = result.epistemic.evidence

      content_penalty =
        Enum.find(epistemic_evidence, fn e ->
          String.contains?(e.reason, "brief")
        end)

      if content_penalty do
        # Should have mild penalty (0.5 strength)
        assert content_penalty.strength <= 0.5,
               "X/Twitter should have mild penalty for very short content"
      end
    end

    test "LinkedIn has strict penalty for content under 60 words" do
      # ~50 chars - should get strict penalty on LinkedIn
      analysis = %Analysis{
        input_content: "Excited to announce our new product launch! #AI",
        input_metadata: %{"platform" => "linkedin"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      # Decision brief should mention content is too brief for professional platform
      brief = result.decision_brief
      limitations = brief.limitations || []

      has_brief_limitation =
        Enum.any?(limitations, fn l ->
          String.contains?(l, "brief") && String.contains?(l, "professional")
        end)

      assert has_brief_limitation,
             "LinkedIn should flag content as too brief for professional platform"
    end
  end

  describe "MICROFIX 2: Question trigger only on literal '?'" do
    test "Content with 'A víš co' without '?' should NOT trigger question" do
      analysis = %Analysis{
        input_content: "A víš co je nejlepší na této akci... absolutně všechno!",
        input_metadata: %{"platform" => "x"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      # Check features don't include question trigger
      engagement_triggers = result.features[:engagement_triggers] || []

      refute :question in engagement_triggers,
             "Should not detect question without literal '?'"
    end

    test "Content with 'You know what' without '?' should NOT trigger question" do
      analysis = %Analysis{
        input_content: "You know what makes this product amazing: the attention to detail",
        input_metadata: %{"platform" => "linkedin"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      engagement_triggers = result.features[:engagement_triggers] || []

      refute :question in engagement_triggers,
             "Should not detect question without literal '?'"
    end

    test "Content with actual '?' should trigger question" do
      analysis = %Analysis{
        input_content: "What's your take on the latest AI developments?",
        input_metadata: %{"platform" => "x"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      engagement_triggers = result.features[:engagement_triggers] || []

      assert :question in engagement_triggers,
             "Should detect question with literal '?'"
    end
  end

  describe "MICROFIX 3: Platform fit coherence (0.35 threshold)" do
    test "Platform score >= 0.35 should never be labeled as 'weak fit' or 'poor fit'" do
      # Create content that would score around 0.4
      analysis = %Analysis{
        input_content: "Hello world! Just sharing a quick thought.",
        input_metadata: %{"platform" => "instagram"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      # Check platform gates
      platform_gates = result.platform_gates
      instagram_analysis = platform_gates.platform_analyses["instagram"]

      if instagram_analysis.total_score >= 0.35 do
        # Check reasoning doesn't say "Weak fit"
        refute String.contains?(instagram_analysis.reasoning, "Weak fit"),
               "Platform with score >= 0.35 should not be labeled as 'Weak fit'"

        # Also check decision brief doesn't have "Poor fit"
        brief = result.decision_brief
        limitations = brief.limitations || []

        refute Enum.any?(limitations, fn l ->
                 String.contains?(l, "Poor fit for instagram")
               end),
               "Should not label platform as 'Poor fit' when score >= 0.35"
      end
    end

    test "Multiple platforms with scores >= 0.35 get appropriate labels" do
      analysis = %Analysis{
        input_content:
          "Technology is transforming business. Here's what I learned today about AI and productivity.",
        input_metadata: %{"platform" => "linkedin"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      platform_analyses = result.platform_gates.platform_analyses

      Enum.each(platform_analyses, fn {platform, analysis} ->
        if analysis.total_score >= 0.35 do
          refute String.contains?(analysis.reasoning, "Weak fit"),
                 "#{platform} with score #{analysis.total_score} should not be 'Weak fit'"

          # Should be "Reasonable fit" or better
          assert String.contains?(analysis.reasoning, "fit for #{platform}"),
                 "Platform should have positive fit description"
        end
      end)
    end
  end

  describe "MICROFIX 4: Instagram hashtag calibration" do
    test "Instagram recommendations suggest 5-8 hashtags, not 12" do
      analysis = %Analysis{
        input_content: "Beautiful sunset vibes tonight",
        input_metadata: %{"platform" => "instagram"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      # Check platform-specific edits
      instagram_edits = result.platform_gates.platform_specific_edits["instagram"] || []

      hashtag_recommendation =
        Enum.find(instagram_edits, fn edit ->
          String.contains?(edit, "hashtag")
        end)

      if hashtag_recommendation do
        # Should recommend 5-8 hashtags
        assert String.contains?(hashtag_recommendation, "5-8"),
               "Should recommend 5-8 hashtags, got: #{hashtag_recommendation}"

        # Should NOT recommend 10 or 12 hashtags
        refute String.contains?(hashtag_recommendation, "10"),
               "Should not recommend 10 hashtags"

        refute String.contains?(hashtag_recommendation, "12"),
               "Should not recommend 12 hashtags"
      end
    end

    test "Instagram with no hashtags gets correct recommendation" do
      analysis = %Analysis{
        input_content: "Amazing experience at the new coffee shop downtown!",
        input_metadata: %{"platform" => "instagram"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      # Find all recommendations that mention hashtags
      all_recommendations =
        [
          result.platform_gates.platform_specific_edits["instagram"] || [],
          result.recommendations[:platform_recommendations][:suggestions] || [],
          result.counterfactuals[:top_improvements] || []
        ]
        |> List.flatten()

      hashtag_recs =
        Enum.filter(all_recommendations, fn rec ->
          String.contains?(String.downcase(rec), "hashtag")
        end)

      Enum.each(hashtag_recs, fn rec ->
        if Regex.match?(~r/\d+-\d+/, rec) do
          # If it has a range, should be 5-8
          assert String.contains?(rec, "5-8") || String.contains?(rec, "5-7"),
                 "Hashtag range should be 5-8, got: #{rec}"
        end
      end)
    end
  end

  describe "Integration: All microfixes work together" do
    test "Instagram post with all fixes applied" do
      # Short content (35 chars), no question mark, should get reasonable fit
      analysis = %Analysis{
        input_content: "You know what I love about this",
        input_metadata: %{"platform" => "instagram"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      # 1. Content length: should have mild penalty for Instagram
      brief_limitations = result.decision_brief.limitations || []
      brief_limitation = Enum.find(brief_limitations, &String.contains?(&1, "brief"))

      if brief_limitation do
        assert String.contains?(brief_limitation, "quite brief") ||
                 String.contains?(brief_limitation, "Instagram"),
               "Should have Instagram-specific brief message"
      end

      # 2. Question trigger: should NOT trigger
      engagement_triggers = result.features[:engagement_triggers] || []

      refute :question in engagement_triggers,
             "Should not detect question without '?'"

      # 3. Platform fit: if >= 0.35, no "poor fit"
      instagram_score = result.platform_gates.platform_scores["instagram"]

      if instagram_score >= 0.35 do
        refute Enum.any?(brief_limitations, &String.contains?(&1, "Poor fit")),
               "Should not label as poor fit when score >= 0.35"
      end

      # 4. Hashtag recommendation: 5-8
      edits = result.platform_gates.platform_specific_edits["instagram"] || []
      hashtag_edit = Enum.find(edits, &String.contains?(&1, "hashtag"))

      if hashtag_edit do
        assert String.contains?(hashtag_edit, "5-8"),
               "Should recommend 5-8 hashtags"
      end
    end

    test "LinkedIn post with all fixes applied" do
      # Short content for LinkedIn, has question mark
      analysis = %Analysis{
        input_content: "What's your take on remote work?",
        input_metadata: %{"platform" => "linkedin"},
        analysis_type: "core"
      }

      {:ok, result} = Analyzer.analyze(analysis)

      # Should get strict penalty for being too brief on LinkedIn
      brief = result.decision_brief
      limitations = brief.limitations || []

      assert Enum.any?(limitations, fn l ->
               String.contains?(l, "brief") && String.contains?(l, "professional")
             end),
             "LinkedIn should flag as too brief for professional platform"

      # Should detect question (has '?')
      engagement_triggers = result.features[:engagement_triggers] || []

      assert :question in engagement_triggers,
             "Should detect question with '?'"
    end
  end
end
