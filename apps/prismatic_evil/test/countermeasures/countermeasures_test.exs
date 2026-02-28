defmodule PrismaticEvil.Countermeasures.CountermeasuresTest do
  @moduledoc """
  Comprehensive tests for the Countermeasures domain module.
  """
  use ExUnit.Case, async: true

  alias PrismaticEvil.Countermeasures

  describe "recommend/1" do
    test "recommends countermeasures for truth distortion" do
      patterns = [%{type: :truth_distortion, severity: :high, confidence: 0.8}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert is_list(countermeasures)
      assert length(countermeasures) > 0
    end

    test "recommends countermeasures for manipulation" do
      patterns = [%{type: :manipulation, severity: :medium, confidence: 0.7}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert is_list(countermeasures)
    end

    test "recommends countermeasures for deception" do
      patterns = [%{type: :deception, severity: :high, confidence: 0.85}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert is_list(countermeasures)
    end

    test "recommends countermeasures for cognitive warfare" do
      patterns = [%{type: :cognitive_warfare, severity: :critical, confidence: 0.9}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert is_list(countermeasures)
    end

    test "recommends countermeasures for exploitation" do
      patterns = [%{type: :exploitation, severity: :high, confidence: 0.75}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert is_list(countermeasures)
    end

    test "handles empty patterns" do
      {:ok, countermeasures} = Countermeasures.recommend([])

      assert is_list(countermeasures)
      assert countermeasures == []
    end

    test "handles unknown pattern types" do
      patterns = [%{type: :unknown_type, severity: :low, confidence: 0.5}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert is_list(countermeasures)
      # Should return general vigilance countermeasure
      assert Enum.any?(countermeasures, &(&1.type == :general_vigilance))
    end

    test "deduplicates countermeasures by type" do
      patterns = [
        %{type: :truth_distortion, severity: :high, confidence: 0.8},
        %{type: :truth_distortion, severity: :medium, confidence: 0.6}
      ]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      types = Enum.map(countermeasures, & &1.type)
      assert types == Enum.uniq(types)
    end

    test "countermeasures have required fields" do
      patterns = [%{type: :manipulation, severity: :high, confidence: 0.8}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      for countermeasure <- countermeasures do
        assert Map.has_key?(countermeasure, :type)
        assert Map.has_key?(countermeasure, :description)
        assert Map.has_key?(countermeasure, :effectiveness)
        assert Map.has_key?(countermeasure, :implementation)
      end
    end

    test "effectiveness is between 0 and 1" do
      patterns = [
        %{type: :truth_distortion, severity: :high, confidence: 0.8},
        %{type: :manipulation, severity: :medium, confidence: 0.7},
        %{type: :deception, severity: :high, confidence: 0.85}
      ]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      for countermeasure <- countermeasures do
        assert countermeasure.effectiveness >= 0.0
        assert countermeasure.effectiveness <= 1.0
      end
    end
  end

  describe "generate_strategy/2" do
    test "generates defense strategy" do
      patterns = [
        %{type: :truth_distortion, severity: :high, confidence: 0.8},
        %{type: :manipulation, severity: :medium, confidence: 0.7}
      ]

      {:ok, strategy} = Countermeasures.generate_strategy(patterns)

      assert is_map(strategy)
      assert Map.has_key?(strategy, :priority_defenses)
      assert Map.has_key?(strategy, :long_term_recommendations)
      assert Map.has_key?(strategy, :confidence)
    end

    test "priority defenses are sorted by effectiveness" do
      patterns = [
        %{type: :truth_distortion, severity: :high, confidence: 0.8},
        %{type: :manipulation, severity: :medium, confidence: 0.7},
        %{type: :deception, severity: :high, confidence: 0.85}
      ]

      {:ok, strategy} = Countermeasures.generate_strategy(patterns)

      if length(strategy.priority_defenses) >= 2 do
        effectiveness_values = Enum.map(strategy.priority_defenses, & &1.effectiveness)
        assert effectiveness_values == Enum.sort(effectiveness_values, :desc)
      end
    end

    test "limits priority defenses to top 3" do
      patterns = [
        %{type: :truth_distortion, severity: :high, confidence: 0.8},
        %{type: :manipulation, severity: :medium, confidence: 0.7},
        %{type: :deception, severity: :high, confidence: 0.85},
        %{type: :cognitive_warfare, severity: :critical, confidence: 0.9},
        %{type: :exploitation, severity: :high, confidence: 0.75}
      ]

      {:ok, strategy} = Countermeasures.generate_strategy(patterns)

      assert length(strategy.priority_defenses) <= 3
    end

    test "includes long term recommendations" do
      patterns = [%{type: :truth_distortion, severity: :high, confidence: 0.8}]

      {:ok, strategy} = Countermeasures.generate_strategy(patterns)

      assert is_list(strategy.long_term_recommendations)
      assert length(strategy.long_term_recommendations) > 0
    end

    test "confidence reflects pattern presence" do
      {:ok, no_patterns} = Countermeasures.generate_strategy([])
      {:ok, with_patterns} = Countermeasures.generate_strategy([
        %{type: :manipulation, severity: :high, confidence: 0.8}
      ])

      # Higher confidence when no patterns (safer)
      assert no_patterns.confidence >= with_patterns.confidence
    end

    test "accepts context parameter" do
      patterns = [%{type: :cognitive_warfare, severity: :high, confidence: 0.8}]
      context = %{target_vulnerability: :high, urgency: :immediate}

      {:ok, strategy} = Countermeasures.generate_strategy(patterns, context)

      assert is_map(strategy)
    end

    test "handles empty patterns gracefully" do
      {:ok, strategy} = Countermeasures.generate_strategy([])

      assert is_map(strategy)
      assert strategy.priority_defenses == []
      assert strategy.confidence == 0.9  # High confidence when no patterns detected
    end
  end

  describe "countermeasure types" do
    test "fact_checking countermeasure exists" do
      patterns = [%{type: :truth_distortion, severity: :high, confidence: 0.8}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert Enum.any?(countermeasures, &(&1.type == :fact_checking))
    end

    test "source_verification countermeasure exists" do
      patterns = [%{type: :truth_distortion, severity: :high, confidence: 0.8}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert Enum.any?(countermeasures, &(&1.type == :source_verification))
    end

    test "manipulation_awareness countermeasure exists" do
      patterns = [%{type: :manipulation, severity: :high, confidence: 0.8}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert Enum.any?(countermeasures, &(&1.type == :manipulation_awareness))
    end

    test "deception_detection countermeasure exists" do
      patterns = [%{type: :deception, severity: :high, confidence: 0.8}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert Enum.any?(countermeasures, &(&1.type == :deception_detection))
    end

    test "cognitive_defense countermeasure exists" do
      patterns = [%{type: :cognitive_warfare, severity: :high, confidence: 0.8}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert Enum.any?(countermeasures, &(&1.type == :cognitive_defense))
    end

    test "boundary_setting countermeasure exists" do
      patterns = [%{type: :exploitation, severity: :high, confidence: 0.8}]

      {:ok, countermeasures} = Countermeasures.recommend(patterns)

      assert Enum.any?(countermeasures, &(&1.type == :boundary_setting))
    end
  end
end
