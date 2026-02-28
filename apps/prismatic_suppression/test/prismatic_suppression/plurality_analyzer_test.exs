defmodule PrismaticSuppression.PluralityAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticSuppression.PluralityAnalyzer

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp empty_system, do: %{interpretations: []}

  defp single_interpretation_system do
    %{interpretations: [%{id: "only", weight: 1.0}]}
  end

  defp balanced_system do
    %{
      interpretations: [
        %{id: "i1", weight: 1.0},
        %{id: "i2", weight: 1.0},
        %{id: "i3", weight: 1.0},
        %{id: "i4", weight: 1.0}
      ]
    }
  end

  defp monopoly_system do
    %{
      interpretations: [
        %{id: "dominant", weight: 9.0},
        %{id: "minor1", weight: 0.5},
        %{id: "minor2", weight: 0.5}
      ]
    }
  end

  defp historical_system do
    now = DateTime.utc_now()
    past = DateTime.add(now, -86400, :second)

    %{
      interpretations: [
        %{id: "i1", weight: 1.0},
        %{id: "i2", weight: 1.0}
      ],
      historical_data: [
        %{timestamp: past, diversity_index: 0.8, monopoly_risk: 0.2},
        %{timestamp: now, diversity_index: 0.5, monopoly_risk: 0.5}
      ]
    }
  end

  # ---------------------------------------------------------------------------
  # analyze/2
  # ---------------------------------------------------------------------------

  describe "analyze/2" do
    test "returns {:ok, health} for balanced system" do
      assert {:ok, health} = PluralityAnalyzer.analyze(balanced_system())
      assert is_float(health.score)
      assert health.score > 0.5
      assert is_float(health.diversity_index)
      assert is_float(health.monopoly_risk)
      assert is_list(health.plurality_trends)
      assert is_list(health.recommendations)
    end

    test "returns low score for monopoly system" do
      assert {:ok, health} = PluralityAnalyzer.analyze(monopoly_system())
      assert health.monopoly_risk > 0.5
    end

    test "returns zero diversity for empty system" do
      assert {:ok, health} = PluralityAnalyzer.analyze(empty_system())
      assert health.diversity_index == 0.0
      assert health.monopoly_risk == 0.0
      # Score formula: diversity(0.0)*0.6 + (1.0 - monopoly_risk(0.0))*0.4 = 0.4
      assert_in_delta health.score, 0.4, 0.01
    end

    test "determines health status correctly" do
      assert {:ok, healthy} = PluralityAnalyzer.analyze(balanced_system())
      assert healthy.status in [:excellent, :healthy]

      assert {:ok, mono} = PluralityAnalyzer.analyze(monopoly_system())
      assert mono.status in [:concerning, :unhealthy, :critical]
    end

    test "includes diversity and monopoly sub-metrics" do
      assert {:ok, health} = PluralityAnalyzer.analyze(balanced_system())
      assert Map.has_key?(health.metrics, :diversity)
      assert Map.has_key?(health.metrics, :monopoly)
    end

    test "can disable historical trends" do
      assert {:ok, health} = PluralityAnalyzer.analyze(balanced_system(), historical: false)
      assert health.plurality_trends == []
    end

    test "can disable recommendations" do
      assert {:ok, health} = PluralityAnalyzer.analyze(balanced_system(), recommendations: false)
      assert health.recommendations == []
    end

    test "computes historical trends when data is present" do
      assert {:ok, health} = PluralityAnalyzer.analyze(historical_system())
      assert length(health.plurality_trends) > 0
    end

    test "includes analyzed_at timestamp" do
      assert {:ok, health} = PluralityAnalyzer.analyze(balanced_system())
      assert %DateTime{} = health.analyzed_at
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_system} = PluralityAnalyzer.analyze("not a system")
    end
  end

  # ---------------------------------------------------------------------------
  # compute_diversity_metrics/1
  # ---------------------------------------------------------------------------

  describe "compute_diversity_metrics/1" do
    test "returns zero metrics for empty interpretations" do
      assert {:ok, m} = PluralityAnalyzer.compute_diversity_metrics(%{interpretations: []})
      assert m.simpson_index == 0.0
      assert m.shannon_entropy == 0.0
      assert m.richness == 0
      assert m.evenness == 0.0
    end

    test "simpson index is high for balanced system" do
      assert {:ok, m} = PluralityAnalyzer.compute_diversity_metrics(balanced_system())
      # 4 equal items: 1 - 4*(1/4)^2 = 1 - 0.25 = 0.75
      assert_in_delta m.simpson_index, 0.75, 0.01
    end

    test "simpson index is low for single interpretation" do
      assert {:ok, m} = PluralityAnalyzer.compute_diversity_metrics(single_interpretation_system())
      assert m.simpson_index == 0.0
    end

    test "shannon entropy is positive for multiple interpretations" do
      assert {:ok, m} = PluralityAnalyzer.compute_diversity_metrics(balanced_system())
      assert m.shannon_entropy > 0.0
    end

    test "evenness is high for balanced system" do
      assert {:ok, m} = PluralityAnalyzer.compute_diversity_metrics(balanced_system())
      assert_in_delta m.evenness, 1.0, 0.01
    end

    test "richness equals count of interpretations" do
      assert {:ok, m} = PluralityAnalyzer.compute_diversity_metrics(balanced_system())
      assert m.richness == 4
    end

    test "effective diversity is computed from shannon entropy" do
      assert {:ok, m} = PluralityAnalyzer.compute_diversity_metrics(balanced_system())
      expected = :math.exp(m.shannon_entropy)
      assert_in_delta m.effective_diversity, expected, 0.01
    end
  end

  # ---------------------------------------------------------------------------
  # compute_monopoly_metrics/1
  # ---------------------------------------------------------------------------

  describe "compute_monopoly_metrics/1" do
    test "returns zero metrics for empty system" do
      assert {:ok, m} = PluralityAnalyzer.compute_monopoly_metrics(%{interpretations: []})
      assert m.monopoly_risk == 0.0
      assert m.hhi == 0.0
      assert m.dominance_ratio == 0.0
      assert m.concentration_ratio_3 == 0.0
    end

    test "high monopoly risk for single dominant interpretation" do
      assert {:ok, m} = PluralityAnalyzer.compute_monopoly_metrics(monopoly_system())
      assert m.monopoly_risk > 0.5
      assert m.dominance_ratio > 0.7
    end

    test "low monopoly risk for balanced system" do
      assert {:ok, m} = PluralityAnalyzer.compute_monopoly_metrics(balanced_system())
      assert m.dominance_ratio == 0.25
      # HHI for 4 equal = 4*(0.25)^2 = 0.25
      assert_in_delta m.hhi, 0.25, 0.01
    end

    test "concentration_ratio_3 sums top 3 proportions" do
      system = %{
        interpretations: [
          %{id: "a", weight: 4.0},
          %{id: "b", weight: 3.0},
          %{id: "c", weight: 2.0},
          %{id: "d", weight: 1.0}
        ]
      }

      assert {:ok, m} = PluralityAnalyzer.compute_monopoly_metrics(system)
      # Total = 10. Top 3 proportions: 0.4, 0.3, 0.2 = 0.9
      assert_in_delta m.concentration_ratio_3, 0.9, 0.01
    end
  end

  # ---------------------------------------------------------------------------
  # detect_plurality_loss/2
  # ---------------------------------------------------------------------------

  describe "detect_plurality_loss/2" do
    test "returns empty patterns for healthy system" do
      assert {:ok, patterns} = PluralityAnalyzer.detect_plurality_loss(balanced_system())
      # Balanced system should have no critical patterns
      critical = Enum.filter(patterns, fn p -> p.severity == :critical end)
      assert critical == []
    end

    test "detects critical diversity loss" do
      system = single_interpretation_system()
      assert {:ok, patterns} = PluralityAnalyzer.detect_plurality_loss(system)
      types = Enum.map(patterns, & &1.type)
      assert :critical_diversity_loss in types
    end

    test "detects high monopoly risk" do
      assert {:ok, patterns} = PluralityAnalyzer.detect_plurality_loss(monopoly_system())
      types = Enum.map(patterns, & &1.type)
      assert :high_monopoly_risk in types
    end

    test "each pattern includes required fields" do
      assert {:ok, patterns} = PluralityAnalyzer.detect_plurality_loss(single_interpretation_system())

      for pattern <- patterns do
        assert Map.has_key?(pattern, :type)
        assert Map.has_key?(pattern, :severity)
        assert Map.has_key?(pattern, :metric)
        assert Map.has_key?(pattern, :value)
        assert Map.has_key?(pattern, :threshold)
        assert Map.has_key?(pattern, :description)
      end
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_system} = PluralityAnalyzer.detect_plurality_loss(nil)
    end
  end

  # ---------------------------------------------------------------------------
  # identify_monopoly/2
  # ---------------------------------------------------------------------------

  describe "identify_monopoly/2" do
    test "detects monopoly in system with dominant interpretation" do
      assert {:ok, result} = PluralityAnalyzer.identify_monopoly(monopoly_system())
      assert result.monopoly_detected == true
      assert is_number(result.monopoly_risk)
      assert result.monopoly_risk > 0.7
    end

    test "no monopoly detected in balanced system" do
      assert {:ok, result} = PluralityAnalyzer.identify_monopoly(balanced_system())
      assert result.monopoly_detected == false
    end

    test "identifies dominant interpretation" do
      assert {:ok, result} = PluralityAnalyzer.identify_monopoly(monopoly_system())
      assert result.dominant_interpretation != nil
      assert result.dominant_interpretation.id == "dominant"
    end

    test "lists suppressed alternatives" do
      assert {:ok, result} = PluralityAnalyzer.identify_monopoly(monopoly_system())
      assert is_list(result.suppressed_alternatives)
    end

    test "generates recommendations when monopoly is detected" do
      assert {:ok, result} = PluralityAnalyzer.identify_monopoly(monopoly_system())
      assert length(result.recommendations) > 0
      actions = Enum.map(result.recommendations, & &1.action)
      assert :diversify_interpretations in actions
    end

    test "no recommendations when no monopoly" do
      assert {:ok, result} = PluralityAnalyzer.identify_monopoly(balanced_system())
      assert result.recommendations == []
    end

    test "respects custom threshold" do
      assert {:ok, low} = PluralityAnalyzer.identify_monopoly(monopoly_system(), threshold: 0.1)
      assert {:ok, high} = PluralityAnalyzer.identify_monopoly(monopoly_system(), threshold: 0.99)
      # Low threshold more likely to detect
      assert low.monopoly_detected == true
      assert high.monopoly_detected == false
    end

    test "includes hhi metric" do
      assert {:ok, result} = PluralityAnalyzer.identify_monopoly(monopoly_system())
      assert is_number(result.hhi)
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_system} = PluralityAnalyzer.identify_monopoly("string")
    end
  end
end
