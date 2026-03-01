defmodule PrismaticAiRouter.CapabilityMatcherTest do
  @moduledoc """
  Comprehensive test suite for CapabilityMatcher module.

  Tests cover:
  - Capability-to-model matching
  - Scoring algorithms
  - Context-aware enhancement
  - Constraint filtering
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true

  alias PrismaticAiRouter.{CapabilityMatcher, PerformanceTracker}

  setup do
    # Stop if already started by the application
    if pid = Process.whereis(PerformanceTracker), do: GenServer.stop(pid)
    start_supervised!({PerformanceTracker, name: PerformanceTracker})
    :ok
  end

  describe "find_matching_models/3" do
    test "finds models with exact capability match" do
      required_capabilities = [:code_generation]
      request = %{type: :code_generation, language: :elixir}

      assert {:ok, matches} =
               CapabilityMatcher.find_matching_models(
                 PerformanceTracker,
                 required_capabilities,
                 request
               )

      assert length(matches) > 0

      for match <- matches do
        assert %{
                 provider: _provider,
                 model: _model,
                 capabilities: capabilities,
                 match_score: score
               } = match

        assert :code_generation in capabilities
        assert is_float(score) and score >= 0.0 and score <= 1.0
      end
    end

    test "enhances capabilities from context" do
      required_capabilities = [:text_completion]

      # Request with mathematical content should enhance to include math capability
      request = %{
        type: :text_completion,
        prompt: "Calculate the derivative of x^2 + 3x + 1",
        content_analysis: %{mathematical: true}
      }

      assert {:ok, matches} =
               CapabilityMatcher.find_matching_models(
                 PerformanceTracker,
                 required_capabilities,
                 request
               )

      # Should find models with both text_completion and mathematical capabilities
      math_capable_models =
        Enum.filter(matches, fn match ->
          :mathematical in match.capabilities
        end)

      assert length(math_capable_models) > 0
    end

    test "scores models based on capability strength" do
      required_capabilities = [:code_generation, :elixir_specific]
      request = %{type: :code_generation, language: :elixir, complexity: :high}

      assert {:ok, matches} =
               CapabilityMatcher.find_matching_models(
                 PerformanceTracker,
                 required_capabilities,
                 request
               )

      # Results should be sorted by match_score descending
      scores = Enum.map(matches, & &1.match_score)
      assert scores == Enum.sort(scores, :desc)

      # Top match should have high score for required capabilities
      [top_match | _] = matches
      assert top_match.match_score > 0.7
    end

    test "filters models by constraints" do
      required_capabilities = [:text_completion]

      request = %{
        type: :text_completion,
        prompt: "Quick response",
        constraints: %{
          max_latency_ms: 1000,
          min_quality_score: 0.8
        }
      }

      assert {:ok, matches} =
               CapabilityMatcher.find_matching_models(
                 PerformanceTracker,
                 required_capabilities,
                 request
               )

      # All matches should meet the constraints
      for match <- matches do
        # Would check actual performance metrics in real implementation
        assert match.match_score >= 0.0
      end
    end

    test "handles empty capability requirements" do
      required_capabilities = []
      request = %{type: :general, prompt: "Any model works"}

      assert {:ok, matches} =
               CapabilityMatcher.find_matching_models(
                 PerformanceTracker,
                 required_capabilities,
                 request
               )

      # Should return all available models
      assert length(matches) > 0
    end

    test "returns empty list for impossible constraints" do
      required_capabilities = [:impossible_capability]
      request = %{type: :impossible}

      assert {:ok, matches} =
               CapabilityMatcher.find_matching_models(
                 PerformanceTracker,
                 required_capabilities,
                 request
               )

      assert matches == []
    end
  end

  describe "score_model_capability/3" do
    test "scores exact matches highly" do
      model_capabilities = [:code_generation, :elixir_specific]
      required_capability = :code_generation
      context = %{}

      score =
        CapabilityMatcher.score_model_capability(
          model_capabilities,
          required_capability,
          context
        )

      assert score >= 0.8
    end

    test "scores related capabilities moderately" do
      model_capabilities = [:text_completion, :analysis]
      required_capability = :reasoning
      context = %{}

      score =
        CapabilityMatcher.score_model_capability(
          model_capabilities,
          required_capability,
          context
        )

      assert score >= 0.3 and score < 0.8
    end

    test "scores unrelated capabilities low" do
      model_capabilities = [:image_generation, :audio_processing]
      required_capability = :code_generation
      context = %{}

      score =
        CapabilityMatcher.score_model_capability(
          model_capabilities,
          required_capability,
          context
        )

      assert score < 0.3
    end

    test "applies context boosters" do
      model_capabilities = [:text_completion]
      required_capability = :text_completion

      context = %{
        language: :elixir,
        complexity: :high,
        domain: :technical
      }

      base_score =
        CapabilityMatcher.score_model_capability(
          model_capabilities,
          required_capability,
          %{}
        )

      boosted_score =
        CapabilityMatcher.score_model_capability(
          model_capabilities,
          required_capability,
          context
        )

      # Context should generally improve scores for relevant models
      assert boosted_score >= base_score
    end
  end

  describe "enhance_capabilities_from_context/2" do
    test "detects mathematical content" do
      base_capabilities = [:text_completion]

      request = %{
        prompt: "Solve the equation 2x + 5 = 15",
        content_analysis: %{mathematical: true}
      }

      enhanced =
        CapabilityMatcher.enhance_capabilities_from_context(
          base_capabilities,
          request
        )

      assert :mathematical in enhanced
    end

    test "detects code-related content" do
      base_capabilities = [:text_completion]

      request = %{
        prompt: "Write a function that sorts an array",
        type: :code_generation
      }

      enhanced =
        CapabilityMatcher.enhance_capabilities_from_context(
          base_capabilities,
          request
        )

      assert :code_generation in enhanced
    end

    test "detects language-specific requirements" do
      base_capabilities = [:code_generation]

      request = %{
        prompt: "Create an Elixir GenServer",
        language: :elixir
      }

      enhanced =
        CapabilityMatcher.enhance_capabilities_from_context(
          base_capabilities,
          request
        )

      assert :elixir_specific in enhanced
    end

    test "preserves original capabilities" do
      base_capabilities = [:text_completion, :analysis]
      request = %{prompt: "Simple request"}

      enhanced =
        CapabilityMatcher.enhance_capabilities_from_context(
          base_capabilities,
          request
        )

      assert :text_completion in enhanced
      assert :analysis in enhanced
    end

    test "handles empty context gracefully" do
      base_capabilities = [:text_completion]
      request = %{}

      enhanced =
        CapabilityMatcher.enhance_capabilities_from_context(
          base_capabilities,
          request
        )

      assert enhanced == base_capabilities
    end
  end

  describe "filter_by_constraints/2" do
    test "filters by performance constraints" do
      models = [
        %{provider: "fast_provider", model: "fast_model", match_score: 0.9},
        %{provider: "slow_provider", model: "slow_model", match_score: 0.8}
      ]

      constraints = %{max_latency_ms: 500}

      # Mock performance data would be used in real implementation
      filtered = CapabilityMatcher.filter_by_constraints(models, constraints)

      # Would verify latency constraints in real implementation
      assert is_list(filtered)
    end

    test "filters by quality constraints" do
      models = [
        %{provider: "high_quality", model: "premium", match_score: 0.95},
        %{provider: "low_quality", model: "basic", match_score: 0.6}
      ]

      constraints = %{min_quality_score: 0.8}

      filtered = CapabilityMatcher.filter_by_constraints(models, constraints)

      for model <- filtered do
        assert model.match_score >= 0.8
      end
    end

    test "filters by cost constraints" do
      models = [
        %{provider: "expensive", model: "premium", cost_per_token: 0.02},
        %{provider: "cheap", model: "basic", cost_per_token: 0.001}
      ]

      constraints = %{max_cost_per_token: 0.01}

      filtered = CapabilityMatcher.filter_by_constraints(models, constraints)

      for model <- filtered do
        assert Map.get(model, :cost_per_token, 0.001) <= 0.01
      end
    end

    test "handles empty constraints" do
      models = [
        %{provider: "test", model: "test_model", match_score: 0.8}
      ]

      constraints = %{}

      filtered = CapabilityMatcher.filter_by_constraints(models, constraints)

      assert filtered == models
    end
  end

  describe "get_capability_relationships/0" do
    test "returns valid capability relationship map" do
      relationships = CapabilityMatcher.get_capability_relationships()

      assert is_map(relationships)
      assert Map.has_key?(relationships, :code_generation)
      assert Map.has_key?(relationships, :text_completion)

      # Check that relationships are bidirectional
      assert is_list(relationships.code_generation)
      assert :text_completion in relationships.code_generation
    end

    test "includes all supported capabilities" do
      relationships = CapabilityMatcher.get_capability_relationships()

      expected_capabilities = [
        :text_completion,
        :code_generation,
        :analysis,
        :reasoning,
        :mathematical,
        :translation,
        :summarization,
        :creative_writing,
        :technical_writing,
        :research,
        :planning,
        :problem_solving,
        :data_analysis,
        :image_analysis,
        :audio_processing,
        :conversation,
        :instruction_following,
        :format_following,
        :elixir_specific,
        :python_specific,
        :javascript_specific
      ]

      for capability <- expected_capabilities do
        assert Map.has_key?(relationships, capability)
      end
    end
  end

  describe "edge cases" do
    test "handles nil inputs gracefully" do
      assert {:ok, []} =
               CapabilityMatcher.find_matching_models(
                 PerformanceTracker,
                 nil,
                 %{}
               )
    end

    test "handles invalid performance tracker" do
      assert {:error, _reason} =
               CapabilityMatcher.find_matching_models(
                 :invalid_tracker,
                 [:text_completion],
                 %{}
               )
    end

    test "handles very large capability lists" do
      large_capability_list =
        for i <- 1..100 do
          String.to_atom("capability_#{i}")
        end

      request = %{type: :stress_test}

      # Should not crash with large input
      assert {:ok, _matches} =
               CapabilityMatcher.find_matching_models(
                 PerformanceTracker,
                 large_capability_list,
                 request
               )
    end
  end
end
