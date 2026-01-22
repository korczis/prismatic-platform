defmodule Sparkline.Analysis.DecisionNormalizationTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.Decision

  describe "normalize_decision/1 - contaminated to canonical mapping" do
    test "normalizes engagement confidence values to canonical decisions" do
      # These are the contaminated values that must be normalized
      assert Decision.normalize_decision("safe_to_post") == "post"
      assert Decision.normalize_decision("safe_but_weak_signal") == "revise_content"
      assert Decision.normalize_decision("high_engagement_potential") == "post"
    end

    test "preserves canonical values unchanged" do
      assert Decision.normalize_decision("post") == "post"
      assert Decision.normalize_decision("revise_content") == "revise_content"
      assert Decision.normalize_decision("do_not_post") == "do_not_post"
    end

    test "handles nil and unknown values" do
      assert Decision.normalize_decision(nil) == nil
      # Empty string returns nil
      assert Decision.normalize_decision("") == nil
      # Unknown returns nil
      assert Decision.normalize_decision("unknown_value") == nil
    end

    test "is case-insensitive due to downcase in fallback" do
      # The implementation has case-insensitive fallback
      assert Decision.normalize_decision("SAFE_TO_POST") == "post"
      assert Decision.normalize_decision("Safe_To_Post") == "post"
    end

    test "handles atom inputs" do
      # Atoms are not strings, so they return nil
      assert Decision.normalize_decision(:safe_to_post) == nil
      assert Decision.normalize_decision(:post) == nil
    end
  end

  # Note: is_canonical?, validate_canonical, and make_decision are not in the current Decision module
  # These would need to be implemented if required

  describe "normalization in data flow" do
    test "normalizes decisions in stored data during retrieval" do
      # Simulate data that might have been stored with old values
      stored_decision = %{
        "decision" => "safe_to_post",
        "confidence" => 0.6
      }

      # When retrieved and normalized
      normalized = Decision.normalize_decision(stored_decision["decision"])
      assert normalized == "post"
    end

    test "handles mixed canonical and non-canonical in batch processing" do
      decisions = [
        "post",
        "safe_to_post",
        "revise_content",
        "high_engagement_potential",
        "do_not_post",
        "safe_but_weak_signal"
      ]

      normalized = Enum.map(decisions, &Decision.normalize_decision/1)

      # All canonical values should stay canonical, others should map properly
      canonical_values = ["post", "revise_content", "do_not_post"]

      for value <- normalized do
        assert value in canonical_values,
               "Non-canonical value after normalization: #{value}"
      end

      # Check specific mappings
      expected = ["post", "post", "revise_content", "post", "do_not_post", "revise_content"]
      assert normalized == expected
    end
  end

  describe "error handling and edge cases" do
    test "handles malformed input gracefully" do
      inputs = [
        123,
        %{},
        [],
        true,
        false
      ]

      for input <- inputs do
        # Should not crash - returns nil for non-string input
        result = Decision.normalize_decision(input)
        # Non-strings return nil
        assert result == nil
      end
    end

    test "normalization is idempotent" do
      # Normalizing twice gives same result
      decisions = ["safe_to_post", "post", "high_engagement_potential"]

      for decision <- decisions do
        once = Decision.normalize_decision(decision)
        twice = Decision.normalize_decision(once)
        thrice = Decision.normalize_decision(twice)

        assert once == twice
        assert twice == thrice
      end
    end
  end
end
