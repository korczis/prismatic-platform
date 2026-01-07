#!/usr/bin/env elixir

# Quick test script for Wave 4 microfixes
# Run with: cd sparkline && elixir test_wave4_fixes.exs

Mix.install([
  {:sparkline, path: ".", env: :dev}
])

Application.ensure_all_started(:sparkline)

alias Sparkline.Analysis.{Analyzer, Analysis}

defmodule Wave4FixTests do
  def run_all do
    IO.puts("\n🔬 Testing Wave 4 Microfixes...\n")

    test_content_length_thresholds()
    test_question_detection()
    test_platform_fit_labeling()
    test_instagram_hashtags()

    IO.puts("\n✅ All Wave 4 fixes verified!\n")
  end

  defp test_content_length_thresholds do
    IO.puts("1️⃣  Testing platform-specific content length thresholds...")

    # Instagram - very short content (35 chars)
    analysis = %Analysis{
      input_content: "Quick coffee break ☕ #monday",
      input_metadata: %{"platform" => "instagram"},
      analysis_type: "core"
    }

    {:ok, result} = Analyzer.analyze(analysis)

    # Check for mild penalty
    limitations = result.decision_brief.limitations || []
    instagram_brief = Enum.find(limitations, &String.contains?(&1, "brief"))

    if instagram_brief do
      unless String.contains?(instagram_brief, "quite brief") or
               String.contains?(instagram_brief, "Instagram") do
        raise "Instagram should have mild penalty for short content"
      end
    end

    # LinkedIn - strict penalty for short content
    analysis = %Analysis{
      input_content: "Excited to announce our new product! #AI",
      input_metadata: %{"platform" => "linkedin"},
      analysis_type: "core"
    }

    {:ok, result} = Analyzer.analyze(analysis)

    limitations = result.decision_brief.limitations || []
    linkedin_brief = Enum.find(limitations, &String.contains?(&1, "brief"))

    unless linkedin_brief && String.contains?(linkedin_brief, "professional") do
      raise "LinkedIn should flag short content as too brief for professional platform"
    end

    IO.puts("   ✓ Platform-specific content thresholds working correctly")
  end

  defp test_question_detection do
    IO.puts("2️⃣  Testing question trigger detection...")

    # Test without '?'
    analysis = %Analysis{
      input_content: "You know what makes this amazing",
      input_metadata: %{"platform" => "x"},
      analysis_type: "core"
    }

    {:ok, result} = Analyzer.analyze(analysis)

    triggers = result.features[:engagement_triggers] || []

    if :question in triggers do
      raise "Should NOT detect question without literal '?'"
    end

    # Test with '?'
    analysis = %Analysis{
      input_content: "What do you think about this?",
      input_metadata: %{"platform" => "x"},
      analysis_type: "core"
    }

    {:ok, result} = Analyzer.analyze(analysis)

    triggers = result.features[:engagement_triggers] || []

    unless :question in triggers do
      raise "Should detect question with literal '?'"
    end

    IO.puts("   ✓ Question detection only triggers on '?'")
  end

  defp test_platform_fit_labeling do
    IO.puts("3️⃣  Testing platform fit coherence (0.35 threshold)...")

    analysis = %Analysis{
      input_content: "Hello world! Just sharing a quick thought today.",
      input_metadata: %{"platform" => "instagram"},
      analysis_type: "core"
    }

    {:ok, result} = Analyzer.analyze(analysis)

    # Check platform reasoning
    instagram_analysis = result.platform_gates.platform_analyses["instagram"]

    if instagram_analysis.total_score >= 0.35 do
      if String.contains?(instagram_analysis.reasoning, "Weak fit") do
        raise "Platform with score >= 0.35 should NOT be labeled as 'Weak fit'"
      end

      unless String.contains?(instagram_analysis.reasoning, "Reasonable fit") or
               String.contains?(instagram_analysis.reasoning, "Moderate fit") or
               String.contains?(instagram_analysis.reasoning, "Strong fit") do
        raise "Platform with score >= 0.35 should have positive fit description"
      end
    end

    # Check decision brief doesn't say "Poor fit"
    limitations = result.decision_brief.limitations || []

    if Enum.any?(limitations, &String.contains?(&1, "Poor fit")) do
      score = result.platform_gates.platform_scores["instagram"]

      if score >= 0.35 do
        raise "Should not label as 'Poor fit' when score >= 0.35"
      end
    end

    IO.puts("   ✓ Platform fit coherence maintained at 0.35 threshold")
  end

  defp test_instagram_hashtags do
    IO.puts("4️⃣  Testing Instagram hashtag recommendations...")

    analysis = %Analysis{
      input_content: "Beautiful sunset vibes tonight",
      input_metadata: %{"platform" => "instagram"},
      analysis_type: "core"
    }

    {:ok, result} = Analyzer.analyze(analysis)

    # Check platform-specific edits
    edits = result.platform_gates.platform_specific_edits["instagram"] || []
    hashtag_rec = Enum.find(edits, &String.contains?(&1, "hashtag"))

    if hashtag_rec do
      unless String.contains?(hashtag_rec, "5-8") do
        raise "Should recommend 5-8 hashtags, got: #{hashtag_rec}"
      end

      if String.contains?(hashtag_rec, "10") or String.contains?(hashtag_rec, "12") do
        raise "Should NOT recommend 10 or 12 hashtags"
      end
    end

    IO.puts("   ✓ Instagram recommendations suggest 5-8 hashtags")
  end
end

# Run the tests
Wave4FixTests.run_all()
