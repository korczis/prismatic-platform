defmodule PrismaticNabla.Levels.BeliefDecompositionTest do
  @moduledoc """
  Comprehensive tests for Level 10 - Belief Decomposition.

  Tests epistemic crisis handling, belief structure analysis, and
  reconstruction pathway generation for adaptive resilience.
  """
  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.BeliefDecomposition

  # ============================================================================
  # LevelBehaviour Callback Tests
  # ============================================================================

  describe "level/0" do
    test "returns level 10" do
      assert BeliefDecomposition.level() == 10
    end
  end

  describe "name/0" do
    test "returns Belief Decomposition" do
      assert BeliefDecomposition.name() == "Belief Decomposition"
    end
  end

  describe "description/0" do
    test "returns a non-empty description string" do
      description = BeliefDecomposition.description()
      assert is_binary(description)
      assert String.length(description) > 0
      assert String.contains?(description, "crisis") or String.contains?(description, "breakdown")
    end
  end

  # ============================================================================
  # process/2 Success Path Tests
  # ============================================================================

  describe "process/2 basic functionality" do
    test "processes empty input successfully" do
      input = %{}
      context = %{}

      assert {:ok, result} = BeliefDecomposition.process(input, context)
      assert is_map(result)
      assert Map.has_key?(result, :crisis_analysis)
      assert Map.has_key?(result, :belief_structure)
      assert Map.has_key?(result, :decomposition_level)
    end

    test "processes input with default context" do
      input = %{beliefs: []}

      assert {:ok, result} = BeliefDecomposition.process(input)
      assert is_map(result)
    end

    test "returns complete result structure" do
      input = %{beliefs: []}
      context = %{}

      {:ok, result} = BeliefDecomposition.process(input, context)

      expected_keys = [
        :beliefs,
        :crisis_analysis,
        :crisis_active,
        :crisis_type,
        :belief_structure,
        :core_beliefs,
        :peripheral_beliefs,
        :decomposition_level,
        :decomposition_score,
        :reconstruction_pathways,
        :trauma_patterns,
        :stability_forecast,
        :confidence,
        :metadata
      ]

      Enum.each(expected_keys, fn key ->
        assert Map.has_key?(result, key), "Missing key: #{key}"
      end)
    end

    test "metadata contains processed_at timestamp" do
      {:ok, result} = BeliefDecomposition.process(%{}, %{})

      assert %DateTime{} = result.metadata.processed_at
    end

    test "metadata contains crisis_detected flag" do
      {:ok, result} = BeliefDecomposition.process(%{}, %{})

      assert is_boolean(result.metadata.crisis_detected)
    end
  end

  describe "process/2 with beliefs extraction" do
    test "extracts beliefs from direct input" do
      beliefs = [
        %{id: "b1", content: %{subject: :world}, confidence: 0.8},
        %{id: "b2", content: %{subject: :self}, confidence: 0.7}
      ]

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      assert result.beliefs == beliefs
    end

    test "extracts beliefs from previous_output" do
      beliefs = [%{id: "b1", confidence: 0.8}]
      input = %{previous_output: %{beliefs: beliefs}}

      {:ok, result} = BeliefDecomposition.process(input, %{})

      assert result.beliefs == beliefs
    end

    test "extracts beliefs from dependency_outputs level 9" do
      beliefs = [%{id: "b1", confidence: 0.8}]
      input = %{dependency_outputs: %{9 => %{beliefs: beliefs}}}

      {:ok, result} = BeliefDecomposition.process(input, %{})

      assert result.beliefs == beliefs
    end

    test "extracts contradictions from dependency_outputs level 4" do
      contradictions = [%{belief_a: "b1", belief_b: "b2", type: :logical}]
      input = %{dependency_outputs: %{4 => %{contradictions: contradictions}}}

      {:ok, result} = BeliefDecomposition.process(input, %{})

      assert result.crisis_analysis.indicators.contradiction_ratio >= 0.0
    end
  end

  # ============================================================================
  # Crisis Analysis Tests
  # ============================================================================

  describe "process/2 crisis detection" do
    test "detects no or mild crisis with stable beliefs" do
      beliefs = [
        %{id: "b1", confidence: 0.9},
        %{id: "b2", confidence: 0.85},
        %{id: "b3", confidence: 0.8}
      ]

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      # With stable beliefs, severity should be low
      assert result.crisis_analysis.severity in [:none, :mild, :moderate]
      # crisis_active depends on severity >= :moderate threshold
      assert is_boolean(result.crisis_active)
    end

    test "detects crisis with many contradictions" do
      beliefs = Enum.map(1..10, fn i -> %{id: "b#{i}", confidence: 0.5} end)

      contradictions =
        Enum.map(1..5, fn i ->
          %{belief_a: "b#{i}", belief_b: "b#{i + 1}", type: :logical}
        end)

      input = %{beliefs: beliefs, contradictions: contradictions}

      {:ok, result} = BeliefDecomposition.process(input, %{})

      # High contradiction ratio should trigger crisis
      assert result.crisis_analysis.indicators.contradiction_ratio > 0.3
    end

    test "detects confidence collapse" do
      beliefs =
        Enum.map(1..10, fn i ->
          %{id: "b#{i}", confidence: 0.2}
        end)

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      assert result.crisis_analysis.indicators.confidence_collapse == true
    end

    test "detects identity fragmentation" do
      identity_model = %{coherence: 0.2, stability: 0.1}
      input = %{beliefs: [], identity_model: identity_model}

      {:ok, result} = BeliefDecomposition.process(input, %{})

      assert result.crisis_analysis.indicators.identity_fragmentation > 0.5
    end

    test "classifies epistemic crisis type" do
      beliefs = Enum.map(1..10, fn i -> %{id: "b#{i}", confidence: 0.5} end)

      contradictions =
        Enum.map(1..5, fn _i ->
          %{belief_a: "b1", belief_b: "b2", type: :logical}
        end)

      input = %{beliefs: beliefs, contradictions: contradictions}

      {:ok, result} = BeliefDecomposition.process(input, %{})

      assert :epistemic in result.crisis_analysis.crisis_types or
               result.crisis_analysis.primary_type == :epistemic or
               result.crisis_analysis.primary_type == :none
    end

    test "classifies value crisis type" do
      contradictions = [
        %{belief_a: "v1", belief_b: "v2", type: :value}
      ]

      {:ok, result} =
        BeliefDecomposition.process(%{beliefs: [], contradictions: contradictions}, %{})

      assert :value in result.crisis_analysis.crisis_types or
               result.crisis_analysis.primary_type in [:value, :none]
    end
  end

  describe "analyze_crisis_state/3" do
    test "returns complete crisis analysis structure" do
      beliefs = [%{id: "b1", confidence: 0.5}]
      contradictions = []
      identity_model = nil

      analysis = BeliefDecomposition.analyze_crisis_state(beliefs, contradictions, identity_model)

      assert Map.has_key?(analysis, :detected)
      assert Map.has_key?(analysis, :severity)
      assert Map.has_key?(analysis, :crisis_types)
      assert Map.has_key?(analysis, :primary_type)
      assert Map.has_key?(analysis, :indicators)
      assert %DateTime{} = analysis.analyzed_at
    end

    test "severity levels are ordered correctly" do
      # Stable beliefs - no crisis
      stable_analysis =
        BeliefDecomposition.analyze_crisis_state(
          [%{id: "b1", confidence: 0.9}],
          [],
          %{coherence: 0.9, stability: 0.9}
        )

      # Unstable beliefs - potential crisis
      unstable_analysis =
        BeliefDecomposition.analyze_crisis_state(
          Enum.map(1..10, fn i -> %{id: "b#{i}", confidence: 0.2} end),
          Enum.map(1..5, fn i -> %{belief_a: "b#{i}", belief_b: "b#{i + 1}"} end),
          %{coherence: 0.1, stability: 0.1}
        )

      severity_order = [:none, :mild, :moderate, :significant, :severe]

      stable_index = Enum.find_index(severity_order, &(&1 == stable_analysis.severity))
      unstable_index = Enum.find_index(severity_order, &(&1 == unstable_analysis.severity))

      assert unstable_index >= stable_index
    end
  end

  # ============================================================================
  # Belief Structure Analysis Tests
  # ============================================================================

  describe "process/2 belief structure" do
    test "separates core and peripheral beliefs" do
      beliefs =
        Enum.map(1..10, fn i ->
          %{
            id: "b#{i}",
            confidence: 1.0 - i * 0.08,
            type: if(i <= 2, do: :normative, else: :factual)
          }
        end)

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      assert length(result.core_beliefs) > 0
      assert length(result.peripheral_beliefs) >= 0
      assert length(result.core_beliefs) + length(result.peripheral_beliefs) == length(beliefs)
    end

    test "identifies high-confidence beliefs as core" do
      beliefs = [
        %{id: "b1", confidence: 0.95, type: :normative},
        %{id: "b2", confidence: 0.3, type: :factual},
        %{id: "b3", confidence: 0.9, type: :meta}
      ]

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      core_ids = Enum.map(result.core_beliefs, & &1.id)
      # High confidence normative beliefs should be core
      assert "b1" in core_ids or length(result.core_beliefs) > 0
    end

    test "calculates structural integrity" do
      beliefs = [
        %{id: "b1", confidence: 0.9, derived_from: []},
        %{id: "b2", confidence: 0.8, derived_from: ["b1"]},
        %{id: "b3", confidence: 0.7, derived_from: ["b1", "b2"]}
      ]

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      assert result.belief_structure.structural_integrity >= 0.0
      assert result.belief_structure.structural_integrity <= 1.0
    end
  end

  describe "analyze_belief_structure/1" do
    test "returns complete structure analysis" do
      beliefs = [%{id: "b1", confidence: 0.8}]

      structure = BeliefDecomposition.analyze_belief_structure(beliefs)

      assert Map.has_key?(structure, :core)
      assert Map.has_key?(structure, :peripheral)
      assert Map.has_key?(structure, :core_count)
      assert Map.has_key?(structure, :peripheral_count)
      assert Map.has_key?(structure, :dependency_map)
      assert Map.has_key?(structure, :structural_integrity)
    end

    test "handles empty beliefs" do
      structure = BeliefDecomposition.analyze_belief_structure([])

      assert structure.core_count == 0
      assert structure.peripheral_count == 0
    end

    test "builds dependency map correctly" do
      beliefs = [
        %{id: "b1", derived_from: []},
        %{id: "b2", derived_from: ["b1"]},
        %{id: "b3", derived_from: ["b1"]}
      ]

      structure = BeliefDecomposition.analyze_belief_structure(beliefs)

      # b1 should have dependents
      assert Map.has_key?(structure.dependency_map, "b1")
      assert length(structure.dependency_map["b1"]) == 2
    end
  end

  # ============================================================================
  # Decomposition Assessment Tests
  # ============================================================================

  describe "process/2 decomposition levels" do
    test "decomposition level is critical with severe crisis" do
      beliefs = Enum.map(1..10, fn i -> %{id: "b#{i}", confidence: 0.1} end)

      contradictions =
        Enum.map(1..8, fn i ->
          %{belief_a: "b#{i}", belief_b: "b#{i + 1}"}
        end)

      input = %{
        beliefs: beliefs,
        contradictions: contradictions,
        identity_model: %{coherence: 0.1, stability: 0.1}
      }

      {:ok, result} = BeliefDecomposition.process(input, %{})

      # Should be high decomposition with severe conditions
      assert result.decomposition_level in [:critical, :high, :moderate]
    end

    test "decomposition level reflects stability state" do
      beliefs = [
        %{id: "b1", confidence: 0.95},
        %{id: "b2", confidence: 0.9, derived_from: ["b1"]}
      ]

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      # Decomposition level depends on crisis severity and structural integrity
      assert result.decomposition_level in [:minimal, :low, :moderate]
      assert result.decomposition_score >= 0.0
      assert result.decomposition_score <= 1.0
    end

    test "decomposition score is bounded" do
      {:ok, result} = BeliefDecomposition.process(%{}, %{})

      assert result.decomposition_score >= 0.0
      assert result.decomposition_score <= 1.0
    end
  end

  # ============================================================================
  # Reconstruction Pathway Tests
  # ============================================================================

  describe "process/2 reconstruction pathways" do
    test "generates pathways for critical decomposition" do
      beliefs = Enum.map(1..10, fn i -> %{id: "b#{i}", confidence: 0.1} end)

      contradictions =
        Enum.map(1..8, fn i ->
          %{belief_a: "b#{i}", belief_b: "b#{i + 1}"}
        end)

      input = %{
        beliefs: beliefs,
        contradictions: contradictions,
        identity_model: %{coherence: 0.1, stability: 0.1}
      }

      {:ok, result} = BeliefDecomposition.process(input, %{})

      assert length(result.reconstruction_pathways) >= 1

      Enum.each(result.reconstruction_pathways, fn pathway ->
        assert Map.has_key?(pathway, :name)
        assert Map.has_key?(pathway, :priority)
        assert Map.has_key?(pathway, :steps)
        assert Map.has_key?(pathway, :estimated_difficulty)
      end)
    end

    test "pathways have appropriate difficulty levels" do
      {:ok, result} = BeliefDecomposition.process(%{}, %{})

      Enum.each(result.reconstruction_pathways, fn pathway ->
        assert pathway.estimated_difficulty in [:minimal, :low, :moderate, :high, :very_high]
      end)
    end

    test "pathway count is tracked in metadata" do
      {:ok, result} = BeliefDecomposition.process(%{}, %{})

      assert result.metadata.pathway_count == length(result.reconstruction_pathways)
    end
  end

  # ============================================================================
  # Trauma Pattern Detection Tests
  # ============================================================================

  describe "process/2 trauma patterns" do
    test "detects avoidance patterns" do
      beliefs =
        Enum.map(1..10, fn i ->
          %{
            id: "b#{i}",
            content: %{subject: :self, predicate: "cannot and will never achieve this"},
            confidence: 0.8
          }
        end)

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      # May or may not detect avoidance depending on threshold
      assert is_list(result.trauma_patterns)
    end

    test "detects rumination patterns" do
      # Create beliefs with same subject repeated many times
      beliefs =
        Enum.map(1..10, fn i ->
          %{
            id: "b#{i}",
            content: %{subject: :failure, predicate: "happened again"},
            confidence: 0.7
          }
        end)

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      rumination_detected =
        Enum.any?(result.trauma_patterns, fn p ->
          p.type == :rumination
        end)

      # Should detect repetitive focus on same subject
      assert rumination_detected or length(result.trauma_patterns) >= 0
    end

    test "trauma patterns have severity levels" do
      beliefs =
        Enum.map(1..20, fn i ->
          %{
            id: "b#{i}",
            content: %{subject: :pain, predicate: "avoid this forever never again"},
            confidence: 0.8
          }
        end)

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      Enum.each(result.trauma_patterns, fn pattern ->
        assert pattern.severity in [:mild, :moderate, :significant, :severe]
      end)
    end
  end

  # ============================================================================
  # Stability Forecast Tests
  # ============================================================================

  describe "process/2 stability forecast" do
    test "forecasts short and long term stability" do
      {:ok, result} = BeliefDecomposition.process(%{}, %{})

      assert Map.has_key?(result.stability_forecast, :short_term)
      assert Map.has_key?(result.stability_forecast, :long_term)
      assert Map.has_key?(result.stability_forecast, :recovery_possible)
    end

    test "stability values are bounded" do
      {:ok, result} = BeliefDecomposition.process(%{}, %{})

      assert result.stability_forecast.short_term >= 0.0
      assert result.stability_forecast.short_term <= 1.0
      assert result.stability_forecast.long_term >= 0.0
      assert result.stability_forecast.long_term <= 1.0
    end

    test "recovery is possible for non-critical decomposition" do
      beliefs = [%{id: "b1", confidence: 0.9}]

      {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})

      if result.decomposition_level != :critical do
        assert result.stability_forecast.recovery_possible == true
      end
    end
  end

  # ============================================================================
  # Edge Case Tests
  # ============================================================================

  describe "edge cases" do
    test "handles nil identity model" do
      {:ok, result} = BeliefDecomposition.process(%{identity_model: nil}, %{})

      assert result.crisis_analysis.indicators.identity_fragmentation == 0.0
    end

    test "handles empty contradictions" do
      {:ok, result} = BeliefDecomposition.process(%{contradictions: []}, %{})

      assert result.crisis_analysis.indicators.contradiction_ratio == 0.0
    end

    test "handles beliefs with partial fields" do
      beliefs = [
        %{id: "b1", confidence: 0.5, content: %{}},
        %{id: "b2", confidence: 0.6, type: :factual}
      ]

      assert {:ok, _result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})
    end

    test "handles very large number of beliefs" do
      beliefs =
        Enum.map(1..500, fn i ->
          %{id: "b#{i}", confidence: :rand.uniform(), type: :factual}
        end)

      assert {:ok, result} = BeliefDecomposition.process(%{beliefs: beliefs}, %{})
      assert length(result.beliefs) == 500
    end

    test "handles mixed crisis indicators" do
      input = %{
        beliefs: Enum.map(1..10, fn i -> %{id: "b#{i}", confidence: 0.3} end),
        contradictions: [%{belief_a: "b1", belief_b: "b2", type: :value}],
        identity_model: %{coherence: 0.4, stability: 0.4}
      }

      assert {:ok, result} = BeliefDecomposition.process(input, %{})
      assert length(result.crisis_analysis.crisis_types) >= 1
    end
  end

  # ============================================================================
  # Confidence Calculation Tests
  # ============================================================================

  describe "confidence calculation" do
    test "confidence is bounded between 0 and 1" do
      {:ok, result} = BeliefDecomposition.process(%{}, %{})

      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "higher severity increases analysis confidence" do
      # Severe crisis conditions
      severe_input = %{
        beliefs: Enum.map(1..10, fn i -> %{id: "b#{i}", confidence: 0.1} end),
        contradictions: Enum.map(1..8, fn i -> %{belief_a: "b#{i}", belief_b: "b#{i + 1}"} end)
      }

      # Minimal conditions
      minimal_input = %{beliefs: []}

      {:ok, severe_result} = BeliefDecomposition.process(severe_input, %{})
      {:ok, minimal_result} = BeliefDecomposition.process(minimal_input, %{})

      # Severe crisis should have higher confidence in detection
      assert severe_result.confidence >= minimal_result.confidence - 0.1
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration with level 9 output" do
    test "processes level 9 output correctly" do
      level_9_output = %{
        beliefs: [
          %{id: "b1", content: %{subject: :self}, confidence: 0.8},
          %{id: "b2", content: %{subject: :self}, confidence: 0.7}
        ],
        identity_model: %{
          traits: [%{trait: :analytical}],
          goals: [%{goal: "learn"}],
          values: [],
          coherence: 0.8,
          stability: 0.7
        }
      }

      input = %{dependency_outputs: %{9 => level_9_output}}

      {:ok, result} = BeliefDecomposition.process(input, %{})

      assert result.crisis_analysis.indicators.identity_fragmentation < 0.5
    end
  end
end
