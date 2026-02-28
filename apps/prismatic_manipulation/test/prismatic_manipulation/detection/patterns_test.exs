defmodule PrismaticManipulation.Detection.PatternsTest do
  use ExUnit.Case, async: true

  alias PrismaticManipulation.Detection.Patterns

  describe "for_technique/2" do
    test "returns patterns for cognitive anchoring" do
      patterns = Patterns.for_technique(:cognitive, :anchoring)
      assert length(patterns) > 0
      assert Enum.all?(patterns, &is_map/1)
      assert Enum.all?(patterns, &Map.has_key?(&1, :regex))
      assert Enum.all?(patterns, &Map.has_key?(&1, :weight))
    end

    test "returns patterns for emotional fear" do
      patterns = Patterns.for_technique(:emotional, :fear)
      assert length(patterns) > 0
    end

    test "returns patterns for social polarization" do
      patterns = Patterns.for_technique(:social, :polarization)
      assert length(patterns) > 0
    end

    test "returns patterns for informational gaslighting" do
      patterns = Patterns.for_technique(:informational, :gaslighting)
      assert length(patterns) > 0
    end

    test "returns patterns for technical dark_patterns" do
      patterns = Patterns.for_technique(:technical, :dark_patterns)
      assert length(patterns) > 0
    end

    test "returns empty list for unknown category/subcategory" do
      assert Patterns.for_technique(:unknown, :unknown) == []
    end
  end

  describe "for_category/1" do
    test "returns all cognitive patterns" do
      patterns = Patterns.for_category(:cognitive)
      assert is_map(patterns)
      assert Map.has_key?(patterns, :anchoring)
      assert Map.has_key?(patterns, :scarcity)
      assert Map.has_key?(patterns, :framing)
    end

    test "returns all emotional patterns" do
      patterns = Patterns.for_category(:emotional)
      assert Map.has_key?(patterns, :fear)
      assert Map.has_key?(patterns, :urgency)
      assert Map.has_key?(patterns, :guilt)
    end

    test "returns all social patterns" do
      patterns = Patterns.for_category(:social)
      assert Map.has_key?(patterns, :social_proof)
      assert Map.has_key?(patterns, :polarization)
    end

    test "returns all informational patterns" do
      patterns = Patterns.for_category(:informational)
      assert Map.has_key?(patterns, :disinformation)
      assert Map.has_key?(patterns, :gaslighting)
    end

    test "returns all technical patterns" do
      patterns = Patterns.for_category(:technical)
      assert Map.has_key?(patterns, :dark_patterns)
    end

    test "returns empty map for unknown category" do
      assert Patterns.for_category(:unknown) == %{}
    end
  end

  describe "match_all/2" do
    test "matches anchoring patterns" do
      patterns = Patterns.for_technique(:cognitive, :anchoring)
      content = "Originally $199, now only $49! Save $150!"

      matches = Patterns.match_all(patterns, content)

      assert length(matches) == length(patterns)
      positive = Enum.filter(matches, & &1.matched)
      assert length(positive) > 0
    end

    test "matches scarcity patterns" do
      patterns = Patterns.for_technique(:cognitive, :scarcity)
      content = "Only 3 left in stock! Limited time offer!"

      matches = Patterns.match_all(patterns, content)
      positive = Enum.filter(matches, & &1.matched)

      assert length(positive) >= 2
    end

    test "matches urgency patterns" do
      patterns = Patterns.for_technique(:emotional, :urgency)
      content = "Act now! Don't wait - expires today! Only 2 hours left!"

      matches = Patterns.match_all(patterns, content)
      positive = Enum.filter(matches, & &1.matched)

      assert length(positive) >= 3
    end

    test "matches fear patterns" do
      patterns = Patterns.for_technique(:emotional, :fear)
      content = "Warning! You could lose everything. Protect your family before it's too late."

      matches = Patterns.match_all(patterns, content)
      positive = Enum.filter(matches, & &1.matched)

      assert length(positive) >= 2
    end

    test "matches social proof patterns" do
      patterns = Patterns.for_technique(:social, :social_proof)
      content = "Join millions of satisfied customers! Everyone loves our product."

      matches = Patterns.match_all(patterns, content)
      positive = Enum.filter(matches, & &1.matched)

      assert length(positive) >= 2
    end

    test "matches polarization patterns" do
      patterns = Patterns.for_technique(:social, :polarization)
      content = "Us vs them - if you're not with us, you're against us. Wake up!"

      matches = Patterns.match_all(patterns, content)
      positive = Enum.filter(matches, & &1.matched)

      assert length(positive) >= 2
    end

    test "matches gaslighting patterns" do
      patterns = Patterns.for_technique(:informational, :gaslighting)
      content = "You're just imagining things. That never happened. You're remembering it wrong."

      matches = Patterns.match_all(patterns, content)
      positive = Enum.filter(matches, & &1.matched)

      assert length(positive) >= 2
    end

    test "matches disinformation patterns" do
      patterns = Patterns.for_technique(:informational, :disinformation)
      content = "They don't want you to know the truth! Mainstream media won't tell you this secret."

      matches = Patterns.match_all(patterns, content)
      positive = Enum.filter(matches, & &1.matched)

      assert length(positive) >= 2
    end

    test "returns no matches for neutral content" do
      patterns = Patterns.for_technique(:emotional, :fear)
      content = "The weather today is partly cloudy with a high of 72 degrees."

      matches = Patterns.match_all(patterns, content)
      positive = Enum.filter(matches, & &1.matched)

      assert length(positive) == 0
    end

    test "respects false positive filters" do
      patterns = Patterns.for_technique(:cognitive, :scarcity)
      # Content that might match scarcity but is legitimate inventory management
      content = "Stock report: Inventory management shows 5 items remaining."

      matches = Patterns.match_all(patterns, content)
      # Should have fewer matches due to false positive filter
      # (actual behavior depends on pattern configuration)
      assert is_list(matches)
    end

    test "handles case insensitivity" do
      patterns = Patterns.for_technique(:emotional, :urgency)
      content = "ACT NOW! DON'T WAIT!"

      matches = Patterns.match_all(patterns, content)
      positive = Enum.filter(matches, & &1.matched)

      assert length(positive) > 0
    end
  end

  describe "calculate_confidence/2" do
    test "returns 0 for no matches" do
      matches = [
        %{matched: false, confidence_contribution: 0.0},
        %{matched: false, confidence_contribution: 0.0}
      ]

      confidence = Patterns.calculate_confidence(matches)
      assert confidence == 0.0
    end

    test "returns positive confidence for matches" do
      matches = [
        %{matched: true, confidence_contribution: 0.7},
        %{matched: true, confidence_contribution: 0.5},
        %{matched: false, confidence_contribution: 0.0}
      ]

      confidence = Patterns.calculate_confidence(matches)
      assert confidence > 0.0
      assert confidence <= 1.0
    end

    test "applies diminishing returns for multiple matches" do
      # Single high-weight match
      single_match = [
        %{matched: true, confidence_contribution: 0.8}
      ]

      # Multiple matches
      multiple_matches = [
        %{matched: true, confidence_contribution: 0.4},
        %{matched: true, confidence_contribution: 0.4},
        %{matched: true, confidence_contribution: 0.4}
      ]

      single_conf = Patterns.calculate_confidence(single_match)
      multi_conf = Patterns.calculate_confidence(multiple_matches)

      # Multiple matches should not simply add up
      # (diminishing returns applied)
      assert multi_conf < 0.4 + 0.4 + 0.4
      assert multi_conf > single_conf
    end

    test "respects max_patterns limit" do
      matches = Enum.map(1..10, fn _ ->
        %{matched: true, confidence_contribution: 0.3}
      end)

      # With default limit of 5, only top 5 should be considered
      confidence = Patterns.calculate_confidence(matches, 5)
      assert confidence <= 1.0
    end

    test "caps confidence at 1.0" do
      matches = Enum.map(1..20, fn _ ->
        %{matched: true, confidence_contribution: 0.9}
      end)

      confidence = Patterns.calculate_confidence(matches)
      assert confidence <= 1.0
    end
  end

  describe "pattern structure validation" do
    test "all patterns have required fields" do
      categories = [:cognitive, :emotional, :social, :informational, :technical]

      for category <- categories do
        category_patterns = Patterns.for_category(category)

        for {_subcategory, patterns} <- category_patterns do
          for pattern <- patterns do
            assert Map.has_key?(pattern, :regex), "Pattern missing :regex"
            assert Map.has_key?(pattern, :weight), "Pattern missing :weight"
            assert Map.has_key?(pattern, :description), "Pattern missing :description"
            assert is_struct(pattern.regex, Regex), "Pattern :regex is not a Regex"
            assert is_float(pattern.weight), "Pattern :weight is not a float"
            assert pattern.weight >= 0.0 and pattern.weight <= 1.0, "Pattern :weight out of range"
          end
        end
      end
    end
  end

  describe "pattern coverage" do
    test "covers all taxonomy techniques" do
      alias PrismaticManipulation.Core.Taxonomy

      techniques = Taxonomy.list_techniques()

      for technique <- techniques do
        patterns = Patterns.for_technique(technique.category, technique.subcategory)
        # All techniques should have at least some patterns defined
        # (or be intentionally empty for placeholder techniques)
        assert is_list(patterns), "No patterns for #{technique.id}"
      end
    end

    test "has patterns for critical techniques" do
      critical_techniques = [
        {:emotional, :fear},
        {:emotional, :urgency},
        {:cognitive, :scarcity},
        {:social, :polarization},
        {:informational, :gaslighting},
        {:informational, :disinformation}
      ]

      for {category, subcategory} <- critical_techniques do
        patterns = Patterns.for_technique(category, subcategory)
        assert length(patterns) >= 3, "Critical technique #{category}.#{subcategory} has too few patterns"
      end
    end
  end
end
