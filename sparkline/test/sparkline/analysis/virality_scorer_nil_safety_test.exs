defmodule Sparkline.Analysis.ViralityScorerNilSafetyTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.ViralityScorer

  describe "generate_insights nil handling" do
    test "generate_insights handles nil input gracefully" do
      # This should not crash
      result = ViralityScorer.generate_insights(nil)

      assert is_list(result)
      assert length(result) > 0
      assert hd(result) == "Unable to generate virality insights"
    end

    test "generate_insights handles map with missing fields" do
      # Pass a map without expected fields
      result = ViralityScorer.generate_insights(%{})

      assert is_list(result)
      # Should still return some insights even with defaults
      assert Enum.all?(result, &is_binary/1)
    end

    test "generate_insights handles partial virality result" do
      partial_result = %{
        viral_potential: 0.7,
        # Missing dominant_category, subscores, modality_scores
      }

      result = ViralityScorer.generate_insights(partial_result)

      assert is_list(result)
      assert Enum.all?(result, &is_binary/1)
      # Should have at least the overall insight
      assert Enum.any?(result, &String.contains?(&1, "potential"))
    end

    test "generate_insights handles non-map input" do
      # Pass a string instead of map
      result = ViralityScorer.generate_insights("not a map")

      assert is_list(result)
      assert hd(result) == "Unable to generate virality insights"
    end
  end

  describe "score_from_traits operation" do
    test "score_from_traits handles empty trait profile" do
      result = ViralityScorer.score_from_traits(%{})

      assert is_map(result)
      assert Map.has_key?(result, :viral_potential)
      assert Map.has_key?(result, :subscores)
    end

    test "score_from_traits processes valid trait profile" do
      trait_profile = %{
        openness: 0.8,
        extraversion: 0.7,
        authenticity: 0.9,
        humor: 0.6,
        controversy: 0.3
      }

      result = ViralityScorer.score_from_traits(trait_profile)

      assert is_map(result)
      assert is_float(result.viral_potential)
      assert result.viral_potential >= 0 and result.viral_potential <= 1
      assert is_map(result.subscores)
    end
  end
end