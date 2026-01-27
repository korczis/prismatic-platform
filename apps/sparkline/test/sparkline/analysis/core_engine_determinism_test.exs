defmodule Sparkline.Analysis.CoreEngineDeterminismTest do
  use ExUnit.Case, async: false

  alias Sparkline.Analysis.CoreEngine
  alias Sparkline.Analysis.CoreContract
  alias Sparkline.Core.EpistemicSafety

  @test_content "This is a test post about #technology and #innovation with great potential for engagement!"
  @test_metadata %{
    "platform" => "x",
    "target_audience" => "general",
    "content_goal" => "engagement"
  }

  describe "deterministic behavior" do
    test "produces identical results for identical inputs" do
      input = build_test_input()
      features = extract_test_features()
      weak_signals = generate_test_weak_signals()

      # Run analysis twice with same input
      result1 = CoreEngine.analyze(input, features, weak_signals)
      result2 = CoreEngine.analyze(input, features, weak_signals)

      # Remove non-deterministic fields
      cleaned1 = clean_result(result1)
      cleaned2 = clean_result(result2)

      assert cleaned1 == cleaned2
    end

    test "produces different results for different content" do
      features = extract_test_features()
      weak_signals = generate_test_weak_signals()

      input1 = build_test_input(content: "Content A about #tech")
      input2 = build_test_input(content: "Content B about #marketing")

      result1 = CoreEngine.analyze(input1, features, weak_signals)
      result2 = CoreEngine.analyze(input2, features, weak_signals)

      # Seeds should be different
      refute result1.deterministic_seed == result2.deterministic_seed
      # Confidence scores should differ
      refute result1.confidence_score == result2.confidence_score
    end

    test "Monte Carlo simulations are deterministic with same seed" do
      input = build_test_input()
      features = extract_test_features()

      # Run distribution simulation multiple times
      dist1 = CoreEngine.run_distribution_simulation(input, features)
      dist2 = CoreEngine.run_distribution_simulation(input, features)

      # Should produce identical distributions
      assert dist1.engagement_distribution == dist2.engagement_distribution
      assert dist1.viral_probability == dist2.viral_probability
      assert dist1.early_hours_performance == dist2.early_hours_performance
    end

    test "platform gates evaluation is deterministic" do
      input = build_test_input()
      features = extract_test_features()
      weak_signals = generate_test_weak_signals()

      gates1 = CoreEngine.evaluate_platform_gates(input, features, weak_signals)
      gates2 = CoreEngine.evaluate_platform_gates(input, features, weak_signals)

      assert gates1 == gates2
    end

    test "counterfactual generation is deterministic" do
      input = build_test_input()
      features = extract_test_features()

      cf1 = CoreEngine.generate_counterfactuals(input, features)
      cf2 = CoreEngine.generate_counterfactuals(input, features)

      # Same scenarios should be generated in same order
      assert cf1.scenario_count == cf2.scenario_count
      assert cf1.scenarios == cf2.scenarios
      assert cf1.combined_impact == cf2.combined_impact
    end
  end

  describe "epistemic safety integration" do
    test "returns insufficient signal result for minimal input" do
      input = build_test_input(content: "hi")
      features = %{content: "hi", word_count: 1}
      weak_signals = []

      result = CoreEngine.analyze(input, features, weak_signals)

      # Minimum floor
      assert result.confidence_score == 0.2
      assert "INSUFFICIENT SIGNAL" in Enum.join(result.epistemic_warnings, " ")
      assert result.epistemic_metadata.epistemic_status == :insufficient_signal
    end

    test "tracks assumptions in analysis" do
      input = build_test_input()
      features = extract_test_features()
      weak_signals = generate_test_weak_signals()

      result = CoreEngine.analyze(input, features, weak_signals)

      # Should have epistemic metadata
      assert Map.has_key?(result, :epistemic_metadata)
      assert result.epistemic_metadata.assumption_count > 0
      assert is_list(result.epistemic_metadata.traceable_path)
    end

    test "degrades confidence with conflicting signals" do
      input = build_test_input()
      features = extract_test_features()

      # Create conflicting weak signals
      conflicting_signals = [
        %{type: :trending, impact: :positive, confidence: 0.9, description: "Trending up"},
        %{type: :trending, impact: :negative, confidence: 0.8, description: "Trending down"}
      ]

      result = CoreEngine.analyze(input, features, conflicting_signals)

      # Should detect and report conflict
      assert result.epistemic_metadata.conflict_count > 0
      # Confidence should be affected
      assert result.confidence_score < 0.9
    end

    test "epistemic warnings are generated appropriately" do
      input = build_test_input()
      features = %{content: @test_content, word_count: 20, platform: "unknown_platform"}
      weak_signals = []

      result = CoreEngine.analyze(input, features, weak_signals)

      # Should have warnings about platform and weak signals
      assert is_list(result.epistemic_warnings)
      assert length(result.epistemic_warnings) > 0
    end

    test "confidence never exceeds 0.95 cap" do
      # Even with perfect input
      input = build_test_input()
      features = extract_perfect_features()
      strong_signals = generate_strong_signals()

      result = CoreEngine.analyze(input, features, strong_signals)

      assert result.confidence_score <= 0.95
    end
  end

  describe "seed generation consistency" do
    test "uses EpistemicSafety module for seed generation" do
      input = build_test_input()

      expected_seed =
        EpistemicSafety.generate_deterministic_seed(
          input.content,
          input.input_metadata
        )

      # The analyze function should use the same seed
      features = extract_test_features()
      weak_signals = generate_test_weak_signals()
      result = CoreEngine.analyze(input, features, weak_signals)

      assert result.deterministic_seed == expected_seed
    end

    test "different metadata produces different seeds" do
      features = extract_test_features()
      weak_signals = generate_test_weak_signals()

      input1 = build_test_input(metadata: %{"platform" => "x"})
      input2 = build_test_input(metadata: %{"platform" => "linkedin"})

      result1 = CoreEngine.analyze(input1, features, weak_signals)
      result2 = CoreEngine.analyze(input2, features, weak_signals)

      refute result1.deterministic_seed == result2.deterministic_seed
    end
  end

  describe "parallel processing determinism" do
    test "parallel tasks produce consistent results" do
      input = build_test_input()
      features = extract_test_features()
      weak_signals = generate_test_weak_signals()

      # Run multiple times to check for race conditions
      results =
        for _ <- 1..5 do
          result = CoreEngine.analyze(input, features, weak_signals)
          clean_result(result)
        end

      # All results should be identical
      first = hd(results)

      Enum.each(results, fn result ->
        assert result == first
      end)
    end
  end

  # Helper functions

  defp build_test_input(opts \\ []) do
    content = Keyword.get(opts, :content, @test_content)
    metadata = Keyword.get(opts, :metadata, @test_metadata)

    %CoreContract.CoreAnalysisInput{
      content: content,
      platform: metadata["platform"] || "x",
      analysis_type: "core",
      # Will be overridden by safety module
      deterministic_seed: 12345,
      target_audience: metadata["target_audience"] || "general",
      content_goal: metadata["content_goal"] || "engagement",
      # Reduced for testing
      simulation_iterations: 100,
      counterfactual_depth: 2,
      audience_archetypes: [],
      platform_priorities: %{},
      time_constraints: %{},
      workspace_id: "test-workspace",
      input_metadata: metadata
    }
  end

  defp extract_test_features do
    %{
      content: @test_content,
      length: String.length(@test_content),
      word_count: 14,
      sentences: 1,
      hashtags: ["#technology", "#innovation"],
      mentions: [],
      urls: [],
      emojis: [],
      sentiment_indicators: %{positive_count: 2, negative_count: 0},
      engagement_triggers: [:hashtag, :positive_sentiment],
      platform: "x"
    }
  end

  defp extract_perfect_features do
    %{
      content: @test_content,
      length: 200,
      word_count: 35,
      sentences: 3,
      hashtags: ["#technology", "#innovation", "#AI", "#future"],
      mentions: ["@techleader", "@innovator"],
      urls: ["https://example.com"],
      emojis: ["🚀", "💡", "🔥"],
      sentiment_indicators: %{positive_count: 5, negative_count: 0},
      engagement_triggers: [:hashtag, :mention, :url, :emoji, :positive_sentiment],
      platform: "x",
      has_call_to_action: true,
      strong_opening: true
    }
  end

  defp generate_test_weak_signals do
    [
      %{type: :timing, impact: :positive, confidence: 0.7, description: "Good posting time"},
      %{
        type: :trending,
        impact: :positive,
        confidence: 0.6,
        description: "Related to trending topic"
      }
    ]
  end

  defp generate_strong_signals do
    [
      %{type: :timing, impact: :positive, confidence: 0.9, description: "Peak engagement hour"},
      %{
        type: :trending,
        impact: :positive,
        confidence: 0.95,
        description: "Highly trending topic"
      },
      %{
        type: :audience,
        impact: :positive,
        confidence: 0.85,
        description: "Perfect audience match"
      },
      %{type: :platform, impact: :positive, confidence: 0.9, description: "Optimal for platform"}
    ]
  end

  defp clean_result(result) do
    result
    |> Map.delete(:timestamp)
    |> Map.delete(:processing_time_ms)
    |> Map.delete(:api_version)
    |> deep_clean_timestamps()
  end

  defp deep_clean_timestamps(value) when is_map(value) do
    value
    |> Enum.map(fn
      {:timestamp, _} -> {:timestamp, nil}
      {:processing_time_ms, _} -> {:processing_time_ms, nil}
      {k, v} -> {k, deep_clean_timestamps(v)}
    end)
    |> Map.new()
  end

  defp deep_clean_timestamps(value) when is_list(value) do
    Enum.map(value, &deep_clean_timestamps/1)
  end

  defp deep_clean_timestamps(value), do: value
end
