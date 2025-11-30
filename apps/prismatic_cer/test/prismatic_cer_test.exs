defmodule PrismaticCerTest do
  use ExUnit.Case

  alias PrismaticCer.Risk.Calculator

  describe "Risk.Calculator" do
    test "score_to_level/1 returns correct levels" do
      assert Calculator.score_to_level(0.05) == :minimal
      assert Calculator.score_to_level(0.15) == :low
      assert Calculator.score_to_level(0.35) == :medium
      assert Calculator.score_to_level(0.55) == :high
      assert Calculator.score_to_level(0.85) == :critical
    end

    test "level_to_score/1 returns midpoint scores" do
      assert Calculator.level_to_score(:minimal) == 0.05
      assert Calculator.level_to_score(:low) == 0.2
      assert Calculator.level_to_score(:medium) == 0.4
      assert Calculator.level_to_score(:high) == 0.6
      assert Calculator.level_to_score(:critical) == 0.85
    end

    test "compliant?/1 returns correct compliance status" do
      assert Calculator.compliant?(:minimal) == true
      assert Calculator.compliant?(:low) == true
      assert Calculator.compliant?(:medium) == true
      assert Calculator.compliant?(:high) == false
      assert Calculator.compliant?(:critical) == false
    end

    test "weighted_score/1 calculates correctly" do
      factors = [
        %{name: :legal, score: 0.4, weight: 0.3},
        %{name: :financial, score: 0.2, weight: 0.2},
        %{name: :ownership, score: 0.1, weight: 0.5}
      ]

      # Expected: (0.4*0.3 + 0.2*0.2 + 0.1*0.5) / 1.0 = 0.21
      assert Calculator.weighted_score(factors) == 0.21
    end

    test "weighted_score/1 handles empty list" do
      assert Calculator.weighted_score([]) == 0.0
    end

    test "generate_recommendations/2 returns recommendations" do
      recommendations = Calculator.generate_recommendations(:high, [])
      assert is_list(recommendations)
      assert length(recommendations) > 0
    end

    test "aggregate_risk/1 calculates statistics" do
      entities = [
        %{risk_score: 0.1},
        %{risk_score: 0.3},
        %{risk_score: 0.5}
      ]

      result = Calculator.aggregate_risk(entities)

      assert result.min == 0.1
      assert result.max == 0.5
      assert_in_delta result.average, 0.3, 0.01
      assert is_map(result.distribution)
    end

    test "level_color/1 returns correct colors" do
      assert Calculator.level_color(:minimal) == "green"
      assert Calculator.level_color(:low) == "blue"
      assert Calculator.level_color(:medium) == "yellow"
      assert Calculator.level_color(:high) == "orange"
      assert Calculator.level_color(:critical) == "red"
    end
  end
end
