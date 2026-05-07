defmodule Sparkline.Analysis.AlgorithmicLensResilienceTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.AlgorithmicLens
  alias Sparkline.Core.PlatformLimits

  describe "nil platform_gates handling" do
    test "handles nil platform_gates gracefully" do
      result =
        AlgorithmicLens.analyze(%{
          content: "Test content",
          # This was causing crashes
          platform_scores: nil,
          uncertainty: %{total: 0.1}
        })

      assert is_map(result)
      assert Map.has_key?(result, :platforms)
      refute match?({:error, _}, result)
    end

    test "handles missing platform_scores key gracefully" do
      result =
        AlgorithmicLens.analyze(%{
          content: "Test content",
          uncertainty: %{total: 0.1}
          # platform_scores completely missing
        })

      assert is_map(result)
      assert Map.has_key?(result, :platforms)
    end

    test "returns default recommendations when platform_scores nil" do
      result =
        AlgorithmicLens.analyze(%{
          content: "Test content",
          platform_scores: nil
        })

      # Should still provide basic platform analysis
      assert is_map(result.platforms)
      # Has platform recommendations
      assert map_size(result.platforms) > 0

      # Each platform should have basic structure
      for {_platform, analysis} <- result.platforms do
        assert Map.has_key?(analysis, :verdict)
        assert Map.has_key?(analysis, :adjustments)
        assert Map.has_key?(analysis, :confidence_impact)
      end
    end
  end

  describe "malformed platform_scores handling" do
    test "handles platform_scores as list instead of map" do
      # This was a real production crash scenario
      result =
        AlgorithmicLens.analyze(%{
          content: "Test content",
          # Wrong type!
          platform_scores: [%{reason: "invalid data structure"}]
        })

      assert is_map(result)
      assert Map.has_key?(result, :platforms)
      # Should not crash, returns safe defaults
    end

    test "handles platform_scores with non-numeric values" do
      result =
        AlgorithmicLens.analyze(%{
          content: "Test content",
          platform_scores: %{
            "x" => "not a number",
            "linkedin" => nil,
            "instagram" => %{nested: "map"}
          }
        })

      assert is_map(result)
      # Should handle gracefully, using defaults
      assert result.platforms.x.confidence_impact <= 0
    end

    test "handles platform_scores with unknown platforms" do
      result =
        AlgorithmicLens.analyze(%{
          content: "Test content",
          platform_scores: %{
            "unknown_platform" => 0.8,
            "x" => 0.7
          }
        })

      assert is_map(result)
      assert Map.has_key?(result.platforms, :x)
      # Unknown platform might be included or ignored, but shouldn't crash
    end
  end

  describe "error list handling" do
    test "handles error lists in platform_scores" do
      # Another production crash scenario
      result =
        AlgorithmicLens.analyze(%{
          content: "Test content",
          platform_scores: [
            %{error: "API failure", reason: "timeout"},
            %{error: "Invalid response"}
          ]
        })

      assert is_map(result)
      assert Map.has_key?(result, :platforms)
      # Should degrade gracefully
    end

    test "handles mixed valid and error data" do
      result =
        AlgorithmicLens.analyze(%{
          content: "Test content",
          platform_scores: %{
            "x" => 0.8,
            "error" => %{reason: "partial failure"},
            "linkedin" => nil
          }
        })

      assert is_map(result)
      # Should use valid data where available
      assert Map.has_key?(result.platforms, :x)
    end
  end

  describe "partial results preservation" do
    test "returns partial results on processing errors" do
      result =
        AlgorithmicLens.analyze(%{
          # Very long content
          content: String.duplicate("a", 10_000),
          platform_scores: %{"x" => 0.5},
          invalid_key: :crashes_somewhere
        })

      # Should still return structured result
      assert is_map(result)
      assert Map.has_key?(result, :platforms)
      assert Map.has_key?(result, :overall_confidence)

      # Platform-specific analysis should exist
      assert Map.has_key?(result.platforms, :x)
      # Too long for X
      assert result.platforms.x.verdict.within_limit == false
    end

    test "preserves successful platform analysis even with failures" do
      result =
        AlgorithmicLens.analyze(%{
          content: "Great content for social media!",
          platform_scores: %{
            "x" => 0.9,
            # This one fails
            "linkedin" => "invalid",
            "instagram" => 0.7
          }
        })

      # X and Instagram should work
      assert result.platforms.x.base_confidence == 0.9
      assert result.platforms.instagram.base_confidence == 0.7

      # LinkedIn should have safe defaults
      assert Map.has_key?(result.platforms, :linkedin)
      # Default/degraded
      assert result.platforms.linkedin.base_confidence <= 0.5
    end
  end

  describe "platform verdict consolidation" do
    test "produces exactly one verdict per platform" do
      content = String.duplicate("a", 250)

      result =
        AlgorithmicLens.analyze(%{
          content: content,
          # Aliases
          platform_scores: %{"x" => 0.8, "twitter" => 0.8}
        })

      # Should consolidate twitter -> x
      assert Map.has_key?(result.platforms, :x)
      # Normalized to :x
      refute Map.has_key?(result.platforms, :twitter)

      # Single verdict for the platform
      x_verdict = result.platforms.x.verdict
      assert x_verdict.platform == :x
      assert x_verdict.character_limit == 280
      assert x_verdict.within_limit == true
      assert x_verdict.character_count == 250
    end

    test "no contradictory platform messages" do
      # Over X limit, under LinkedIn
      test_content = String.duplicate("a", 300)

      result =
        AlgorithmicLens.analyze(%{
          content: test_content,
          platform_scores: %{"x" => 0.7, "linkedin" => 0.8}
        })

      # X should consistently show over limit
      x_analysis = result.platforms.x
      assert x_analysis.verdict.within_limit == false
      assert "Reduce content by 20 characters" in x_analysis.verdict.recommendations

      # LinkedIn should consistently show under limit
      linkedin_analysis = result.platforms.linkedin
      assert linkedin_analysis.verdict.within_limit == true
      refute Enum.any?(linkedin_analysis.verdict.recommendations, &String.contains?(&1, "Reduce"))
    end
  end

  describe "character limit consistency" do
    test "uses PlatformLimits as single source of truth" do
      result =
        AlgorithmicLens.analyze(%{
          content: "Test",
          platform_scores: %{"x" => 0.5, "linkedin" => 0.5}
        })

      # Verify limits match PlatformLimits module
      assert result.platforms.x.verdict.character_limit == PlatformLimits.get_character_limit(:x)

      assert result.platforms.linkedin.verdict.character_limit ==
               PlatformLimits.get_character_limit(:linkedin)
    end

    test "platform aliases have identical limits" do
      result =
        AlgorithmicLens.analyze(%{
          content: "Test content",
          platform_scores: %{"twitter" => 0.6}
        })

      # Twitter should resolve to X with same limits
      assert result.platforms.x.verdict.character_limit == 280
      assert result.platforms.x.verdict.platform == :x
    end
  end

  describe "comprehensive crash scenarios" do
    test "survives all known production crash patterns" do
      crash_scenarios = [
        # Nil platform_scores
        %{content: "Test", platform_scores: nil},

        # Wrong data type
        %{content: "Test", platform_scores: [1, 2, 3]},

        # Error structure
        %{content: "Test", platform_scores: %{error: "API failed"}},

        # Mixed valid/invalid
        %{content: "Test", platform_scores: %{"x" => nil, "error" => true}},

        # Empty map
        %{content: "Test", platform_scores: %{}},

        # String instead of map
        %{content: "Test", platform_scores: "invalid"},

        # Nested errors
        %{content: "Test", platform_scores: %{"platforms" => %{"error" => "nested"}}},

        # List of errors
        %{content: "Test", platform_scores: [%{error: "1"}, %{error: "2"}]}
      ]

      for scenario <- crash_scenarios do
        # None of these should crash
        result = AlgorithmicLens.analyze(scenario)
        assert is_map(result), "Failed for scenario: #{inspect(scenario)}"
        assert Map.has_key?(result, :platforms)
        assert Map.has_key?(result, :overall_confidence)
      end
    end

    test "maintains minimum viable output on any failure" do
      # Even in worst case, should return usable structure
      result =
        AlgorithmicLens.analyze(%{
          # Minimal valid input
          content: "Hello"
          # Everything else missing or invalid
        })

      # Must have essential structure
      assert is_map(result)
      assert is_map(result.platforms)
      assert is_float(result.overall_confidence) or is_integer(result.overall_confidence)
      assert result.overall_confidence >= 0.0
      assert result.overall_confidence <= 1.0

      # Should have at least default platform analysis
      assert map_size(result.platforms) > 0
    end
  end
end
