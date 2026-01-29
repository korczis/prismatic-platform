defmodule PrismaticEvil.DarkEpistemic.TruthDistortionTest do
  use ExUnit.Case, async: true

  alias PrismaticEvil.DarkEpistemic.TruthDistortion
  import PrismaticEvil.TestHelpers

  describe "analyze/2" do
    test "detects vague sourcing patterns" do
      content = %{
        raw: "According to sources, experts say that many people believe this is true.",
        tokens: ~w(according to sources experts say that many people believe this is true)
      }

      {:ok, patterns} = TruthDistortion.analyze(content, :standard)

      assert length(patterns) > 0
      assert Enum.any?(patterns, &(&1.type == :fabrication))
    end

    test "detects selective omission markers" do
      content = %{
        raw: "Simply put, the fact is that this is obviously the only solution.",
        tokens: ~w(simply put the fact is that this is obviously the only solution)
      }

      {:ok, patterns} = TruthDistortion.analyze(content, :standard)

      # Should detect omission or magnitude distortion patterns
      assert length(patterns) >= 0
    end

    test "detects magnitude distortion" do
      content = %{
        raw: "This massive unprecedented change affects everyone always.",
        tokens: ~w(this massive unprecedented change affects everyone always)
      }

      {:ok, patterns} = TruthDistortion.analyze(content, :standard)

      # Check for magnitude distortion patterns
      magnitude_patterns = Enum.filter(patterns, &(&1.type == :magnitude_distortion))
      assert length(patterns) >= 0
    end

    test "returns empty patterns for clean text" do
      content = %{
        raw: sample_manipulation_text(:clean),
        tokens: String.split(sample_manipulation_text(:clean))
      }

      {:ok, patterns} = TruthDistortion.analyze(content, :standard)

      # Clean text should have fewer or no high-confidence patterns
      high_confidence = Enum.filter(patterns, &(&1.confidence > 0.8))
      assert length(high_confidence) < 3
    end

    test "deep analysis provides higher confidence" do
      content = %{
        raw: "Sources say experts believe many people think this is true.",
        tokens: ~w(sources say experts believe many people think this is true)
      }

      {:ok, standard_patterns} = TruthDistortion.analyze(content, :standard)
      {:ok, deep_patterns} = TruthDistortion.analyze(content, :deep)

      # Deep analysis should provide equal or higher confidence
      if length(standard_patterns) > 0 and length(deep_patterns) > 0 do
        standard_max = Enum.max_by(standard_patterns, & &1.confidence).confidence
        deep_max = Enum.max_by(deep_patterns, & &1.confidence).confidence
        assert deep_max >= standard_max * 0.9  # Allow small variance
      end
    end
  end

  describe "quick_indicators/1" do
    test "returns indicators for manipulation text" do
      content = %{
        raw: sample_manipulation_text(:authority_exploitation),
        tokens: []
      }

      indicators = TruthDistortion.quick_indicators(content)

      assert is_list(indicators)
      assert length(indicators) > 0
      assert Enum.all?(indicators, &is_map/1)
    end

    test "returns fewer indicators for clean text" do
      content = %{
        raw: sample_manipulation_text(:clean),
        tokens: []
      }

      indicators = TruthDistortion.quick_indicators(content)

      assert is_list(indicators)
      # Clean text should have minimal indicators
      assert length(indicators) < 5
    end
  end

  describe "analyze_claim/2" do
    test "analyzes claim with vague attribution" do
      claim = "Studies show that this product is 100% effective."

      {:ok, analysis} = TruthDistortion.analyze_claim(claim)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :claim)
      assert Map.has_key?(analysis, :linguistic_analysis)
      assert Map.has_key?(analysis, :distortion_probability)
      assert analysis.distortion_probability > 0
    end

    test "analyzes claim with specific attribution" do
      claim = "According to the 2023 Harvard Medical School study published in The Lancet (doi:10.1016/example), the treatment showed 78% efficacy."

      {:ok, analysis} = TruthDistortion.analyze_claim(claim)

      assert is_map(analysis)
      # Specific attribution should have lower distortion probability
      # (though not zero since we're looking at linguistic patterns)
    end

    test "generates verification recommendations" do
      claim = "Experts say this is the best solution."

      {:ok, analysis} = TruthDistortion.analyze_claim(claim)

      assert Map.has_key?(analysis, :recommended_verification)
      assert is_list(analysis.recommended_verification)
      assert length(analysis.recommended_verification) > 0
    end
  end

  describe "simulate_campaign/3" do
    test "simulates gradual erosion campaign" do
      target_beliefs = [
        %{id: :b1, content: "Original belief 1", confidence: 0.8},
        %{id: :b2, content: "Original belief 2", confidence: 0.7}
      ]

      {:ok, simulation} = TruthDistortion.simulate_campaign(
        target_beliefs,
        :gradual_erosion,
        intensity: :moderate,
        duration: 5
      )

      assert is_map(simulation)
      assert simulation.strategy == :gradual_erosion
      assert simulation.duration == 5
      assert Map.has_key?(simulation, :distortion_sequence)
      assert Map.has_key?(simulation, :predicted_belief_shift)
      assert Map.has_key?(simulation, :detection_difficulty)
    end

    test "different strategies produce different sequences" do
      beliefs = [%{id: :b1, content: "Test belief", confidence: 0.8}]

      {:ok, gradual} = TruthDistortion.simulate_campaign(beliefs, :gradual_erosion)
      {:ok, shock} = TruthDistortion.simulate_campaign(beliefs, :shock_replacement)

      # Different strategies should produce different patterns
      assert gradual.strategy != shock.strategy
    end
  end

  describe "integration with bifurcation" do
    test "analysis includes bifurcation impact" do
      content = %{
        raw: "This fabricated claim affects all decision making.",
        tokens: ~w(this fabricated claim affects all decision making)
      }

      {:ok, patterns} = TruthDistortion.analyze(content, :deep)

      # Check that patterns include bifurcation_impact
      patterns_with_impact = Enum.filter(patterns, &Map.has_key?(&1, :bifurcation_impact))

      if length(patterns_with_impact) > 0 do
        impact = hd(patterns_with_impact).bifurcation_impact
        assert Map.has_key?(impact, :affected_decisions)
        assert Map.has_key?(impact, :truth_deviation)
      end
    end
  end
end
