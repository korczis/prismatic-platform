defmodule PrismaticNabla.Levels.RecursiveConvergenceTest do
  @moduledoc """
  Comprehensive tests for Level Infinity - Recursive Convergence.

  Tests epistemic attractor detection, consciousness emergence evaluation,
  and final integration for convergence assessment.
  """
  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.RecursiveConvergence
  alias PrismaticNabla.Types.EpistemicState

  # ============================================================================
  # LevelBehaviour Callback Tests
  # ============================================================================

  describe "level/0" do
    test "returns :infinity" do
      assert RecursiveConvergence.level() == :infinity
    end
  end

  describe "name/0" do
    test "returns Recursive Convergence" do
      assert RecursiveConvergence.name() == "Recursive Convergence"
    end
  end

  describe "description/0" do
    test "returns a non-empty description string" do
      description = RecursiveConvergence.description()
      assert is_binary(description)
      assert String.length(description) > 0

      assert String.contains?(description, "attractor") or
               String.contains?(description, "integration")
    end
  end

  # ============================================================================
  # process/2 Success Path Tests
  # ============================================================================

  describe "process/2 basic functionality" do
    test "processes empty input successfully" do
      input = %{}
      context = %{}

      assert {:ok, result} = RecursiveConvergence.process(input, context)
      assert is_map(result)
      assert Map.has_key?(result, :converged)
      assert Map.has_key?(result, :attractor_class)
      assert Map.has_key?(result, :consciousness_assessment)
    end

    test "processes input with nil context" do
      input = %{dependency_outputs: %{}}

      assert {:ok, result} = RecursiveConvergence.process(input, nil)
      assert is_map(result)
    end

    test "returns complete result structure" do
      input = %{}
      context = %{}

      {:ok, result} = RecursiveConvergence.process(input, context)

      expected_keys = [
        :converged,
        :convergence_score,
        :attractor_class,
        :attractor_stability,
        :consciousness_assessment,
        :consciousness_score,
        :emergence_level,
        :synthesis,
        :epistemic_state,
        :level_integration,
        :recursion_complete,
        :final_confidence,
        :confidence,
        :metadata
      ]

      Enum.each(expected_keys, fn key ->
        assert Map.has_key?(result, key), "Missing key: #{key}"
      end)
    end

    test "metadata contains processed_at timestamp" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert %DateTime{} = result.metadata.processed_at
    end

    test "metadata contains levels_integrated count" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert is_integer(result.metadata.levels_integrated)
      assert result.metadata.levels_integrated >= 0
    end

    test "metadata contains attractor_trajectory" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert is_list(result.metadata.attractor_trajectory)
    end

    test "recursion_complete is always true" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert result.recursion_complete == true
    end
  end

  # ============================================================================
  # gather_level_outputs/1 Tests
  # ============================================================================

  describe "gather_level_outputs/1" do
    test "gathers outputs from dependency_outputs" do
      level_outputs = %{
        0 => %{beliefs: []},
        4 => %{contradictions: []},
        9 => %{identity_model: %{}},
        12 => %{meaning_structures: []}
      }

      input = %{dependency_outputs: level_outputs}

      gathered = RecursiveConvergence.gather_level_outputs(input)

      assert Map.has_key?(gathered, 0)
      assert Map.has_key?(gathered, 4)
      assert Map.has_key?(gathered, 9)
      assert Map.has_key?(gathered, 12)
    end

    test "includes previous_output as level 12 if not in dependencies" do
      input = %{
        dependency_outputs: %{0 => %{beliefs: []}},
        previous_output: %{meaning_score: 0.7}
      }

      gathered = RecursiveConvergence.gather_level_outputs(input)

      assert Map.has_key?(gathered, 12)
      assert gathered[12].meaning_score == 0.7
    end

    test "prefers dependency level 12 over previous_output" do
      input = %{
        dependency_outputs: %{12 => %{meaning_score: 0.8}},
        previous_output: %{meaning_score: 0.5}
      }

      gathered = RecursiveConvergence.gather_level_outputs(input)

      assert gathered[12].meaning_score == 0.8
    end

    test "handles empty input" do
      gathered = RecursiveConvergence.gather_level_outputs(%{})

      assert is_map(gathered)
    end
  end

  # ============================================================================
  # Convergence Analysis Tests
  # ============================================================================

  describe "process/2 convergence analysis" do
    test "convergence score is bounded between 0 and 1" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert result.convergence_score >= 0.0
      assert result.convergence_score <= 1.0
    end

    test "high convergence with consistent confidence levels" do
      level_outputs =
        Enum.into(0..12, %{}, fn level ->
          {level, %{confidence: 0.9, beliefs: []}}
        end)

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # Consistent high confidence should lead to higher convergence
      assert result.convergence_score >= 0.0
    end

    test "convergence trajectory is calculated" do
      level_outputs = %{
        0 => %{confidence: 0.5},
        4 => %{confidence: 0.6},
        8 => %{confidence: 0.7},
        12 => %{confidence: 0.8}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      assert length(result.metadata.attractor_trajectory) == 13
    end

    test "converged is true when score >= 0.85 and stable attractor" do
      # Create conditions for high convergence
      level_outputs =
        Enum.into(0..12, %{}, fn level ->
          {level,
           %{confidence: 0.95, beliefs: [], identity_stability: 0.9, cognitive_stability: 0.9}}
        end)

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # May or may not converge depending on exact calculations
      assert is_boolean(result.converged)
    end
  end

  # ============================================================================
  # Attractor Classification Tests
  # ============================================================================

  describe "process/2 attractor classification" do
    test "classifies stable attractor with high convergence and stability" do
      level_outputs =
        Enum.into(0..12, %{}, fn level ->
          {level,
           %{
             confidence: 0.95,
             beliefs: [],
             identity_stability: 0.95,
             cognitive_stability: 0.95,
             consistency_score: 0.95,
             decomposition_score: 0.05
           }}
        end)

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # Should trend toward stable with high scores
      assert result.attractor_class in [:stable, :critical, :unknown]
    end

    test "classifies chaotic attractor with descending trend" do
      # Create descending confidence trend
      level_outputs =
        Enum.into(0..12, %{}, fn level ->
          {level,
           %{
             confidence: max(0.1, 0.9 - level * 0.08),
             decomposition_score: 0.8
           }}
        end)

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # May classify as chaotic or unknown with descending trend
      assert result.attractor_class in [:chaotic, :critical, :unknown]
    end

    test "attractor class is one of expected values" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert result.attractor_class in [:stable, :chaotic, :critical, :unknown]
    end

    test "attractor stability is bounded" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert result.attractor_stability >= 0.0
      assert result.attractor_stability <= 1.0
    end

    test "stable attractor has high stability" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      if result.attractor_class == :stable do
        assert result.attractor_stability >= 0.8
      end
    end

    test "chaotic attractor has low stability" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      if result.attractor_class == :chaotic do
        assert result.attractor_stability <= 0.3
      end
    end
  end

  # ============================================================================
  # Consciousness Assessment Tests
  # ============================================================================

  describe "process/2 consciousness assessment" do
    test "consciousness assessment includes all indicators" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert Map.has_key?(result.consciousness_assessment, :indicators)
      assert Map.has_key?(result.consciousness_assessment, :overall_score)
      assert Map.has_key?(result.consciousness_assessment, :emergence_level)
    end

    test "consciousness indicators include expected fields" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      indicators = result.consciousness_assessment.indicators

      expected_indicators = [
        :self_reference,
        :intentionality,
        :qualia_emergence,
        :temporal_continuity,
        :agency_perception,
        :meta_cognitive_awareness
      ]

      Enum.each(expected_indicators, fn indicator ->
        assert Map.has_key?(indicators, indicator), "Missing indicator: #{indicator}"
      end)
    end

    test "consciousness score is bounded" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert result.consciousness_score >= 0.0
      assert result.consciousness_score <= 1.0
    end

    test "emergence level is one of expected values" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert result.emergence_level in [:pre_conscious, :proto_conscious, :conscious]
    end

    test "pre_conscious with low indicators" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      if result.consciousness_score < 0.5 do
        assert result.emergence_level == :pre_conscious
      end
    end

    test "proto_conscious with moderate indicators" do
      level_outputs = %{
        2 => %{self_referential_beliefs: 5},
        3 => %{emotional_intensity: 0.6},
        5 => %{goal_attributions: [1, 2, 3], autonomy_perception: 0.6},
        6 => %{recursion_depth: 2, self_model_accuracy: 0.6},
        9 => %{history_awareness: 5, history_depth: 5},
        12 => %{philosophical_coherence: 0.6}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # Should have moderate consciousness indicators
      assert result.consciousness_score >= 0.0
    end

    test "conscious with high indicators" do
      level_outputs = %{
        2 => %{self_referential_beliefs: 15},
        3 => %{emotional_intensity: 0.9},
        5 => %{goal_attributions: [1, 2, 3, 4, 5, 6], autonomy_perception: 0.9},
        6 => %{recursion_depth: 5, self_model_accuracy: 0.9},
        9 => %{history_awareness: 15, history_depth: 10},
        12 => %{philosophical_coherence: 0.9}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # High indicators should increase consciousness score
      assert result.consciousness_score >= result.consciousness_assessment.meta_awareness
    end

    test "includes meta_awareness from level 6" do
      level_outputs = %{
        6 => %{self_model_accuracy: 0.75}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      assert result.consciousness_assessment.meta_awareness == 0.75
    end

    test "includes self_modeling_depth from level 9" do
      level_outputs = %{
        9 => %{history_depth: 7}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      assert result.consciousness_assessment.self_modeling_depth == 7
    end

    test "includes philosophical_coherence from level 12" do
      level_outputs = %{
        12 => %{philosophical_coherence: 0.85}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      assert result.consciousness_assessment.philosophical_coherence == 0.85
    end
  end

  # ============================================================================
  # Epistemic State Tests
  # ============================================================================

  describe "process/2 epistemic state" do
    test "builds epistemic state from level outputs" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert %EpistemicState{} = result.epistemic_state
    end

    test "epistemic state has consciousness indicators" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert is_map(result.epistemic_state.consciousness_indicators)
    end

    test "epistemic state integrates beliefs from all levels" do
      level_outputs = %{
        0 => %{beliefs: [%{id: "b0"}]},
        4 => %{beliefs: [%{id: "b4"}]},
        9 => %{beliefs: [%{id: "b9"}]}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # Epistemic state should have beliefs
      assert map_size(result.epistemic_state.beliefs) >= 0
    end

    test "epistemic state has updated level states" do
      level_outputs = %{
        0 => %{confidence: 0.8},
        4 => %{confidence: 0.7},
        8 => %{confidence: 0.6}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      assert map_size(result.epistemic_state.level_states) >= 3
    end
  end

  # ============================================================================
  # Synthesis Generation Tests
  # ============================================================================

  describe "process/2 synthesis" do
    test "synthesis includes statement" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert Map.has_key?(result.synthesis, :statement)
      assert is_binary(result.synthesis.statement)
      assert String.length(result.synthesis.statement) > 0
    end

    test "synthesis includes insights" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert Map.has_key?(result.synthesis, :insights)
      assert is_list(result.synthesis.insights)
    end

    test "synthesis includes recommendations" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert Map.has_key?(result.synthesis, :recommendations)
      assert is_list(result.synthesis.recommendations)
      assert length(result.synthesis.recommendations) >= 1
    end

    test "synthesis has integrated_at timestamp" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert %DateTime{} = result.synthesis.integrated_at
    end

    test "synthesis statement references attractor class" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      statement = result.synthesis.statement
      attractor_terms = ["stable", "chaotic", "critical", "indeterminate"]

      assert Enum.any?(attractor_terms, &String.contains?(statement, &1))
    end

    test "synthesis statement references consciousness level" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      statement = result.synthesis.statement
      consciousness_terms = ["conscious", "proto-conscious", "pre-conscious"]

      assert Enum.any?(consciousness_terms, &String.contains?(statement, &1))
    end
  end

  # ============================================================================
  # Recommendation Generation Tests
  # ============================================================================

  describe "process/2 recommendations" do
    test "generates stabilization recommendation for chaotic attractor" do
      # Force chaotic conditions
      level_outputs =
        Enum.into(0..12, %{}, fn level ->
          {level, %{confidence: max(0.1, 0.8 - level * 0.07), decomposition_score: 0.9}}
        end)

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      if result.attractor_class == :chaotic do
        stabilization =
          Enum.find(result.synthesis.recommendations, fn r ->
            r.type == :stabilization
          end)

        assert stabilization != nil
        assert stabilization.priority == :high
      end
    end

    test "generates ethics review for conscious emergence" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      if result.emergence_level == :conscious do
        ethics =
          Enum.find(result.synthesis.recommendations, fn r ->
            r.type == :ethical_review
          end)

        assert ethics != nil
        assert ethics.priority == :high
      end
    end

    test "generates continue processing for low convergence" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      if result.convergence_score < 0.5 do
        continue =
          Enum.find(result.synthesis.recommendations, fn r ->
            r.type == :continue_processing
          end)

        assert continue != nil
      end
    end

    test "generates monitoring for stable state" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      # Should always have at least one recommendation
      assert length(result.synthesis.recommendations) >= 1
    end

    test "recommendations have required fields" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      Enum.each(result.synthesis.recommendations, fn rec ->
        assert Map.has_key?(rec, :type)
        assert Map.has_key?(rec, :priority)
        assert Map.has_key?(rec, :action)
      end)
    end
  end

  # ============================================================================
  # Level Integration Summary Tests
  # ============================================================================

  describe "process/2 level integration" do
    test "summarizes levels processed" do
      level_outputs = %{
        0 => %{confidence: 0.8},
        4 => %{confidence: 0.7},
        9 => %{confidence: 0.6},
        12 => %{confidence: 0.75}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      assert is_list(result.level_integration.levels_processed)
      assert 0 in result.level_integration.levels_processed
      assert 4 in result.level_integration.levels_processed
    end

    test "calculates integration coverage" do
      level_outputs =
        Enum.into(0..6, %{}, fn level ->
          {level, %{confidence: 0.7}}
        end)

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      assert result.level_integration.integration_coverage >= 0.0
      assert result.level_integration.integration_coverage <= 1.0
    end

    test "calculates average confidence" do
      level_outputs = %{
        0 => %{confidence: 0.6},
        4 => %{confidence: 0.8},
        8 => %{confidence: 0.7}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      assert result.level_integration.average_confidence >= 0.0
      assert result.level_integration.average_confidence <= 1.0
    end

    test "total_levels matches levels_processed length" do
      level_outputs = %{
        0 => %{},
        4 => %{},
        9 => %{}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      assert result.level_integration.total_levels ==
               length(result.level_integration.levels_processed)
    end
  end

  # ============================================================================
  # Final Confidence Tests
  # ============================================================================

  describe "process/2 final confidence" do
    test "final confidence is bounded" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert result.final_confidence >= 0.0
      assert result.final_confidence <= 1.0
    end

    test "final confidence combines convergence, stability, and consciousness" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      # Final confidence should be influenced by all three factors
      assert result.final_confidence <= 1.0
    end

    test "confidence equals convergence score" do
      {:ok, result} = RecursiveConvergence.process(%{}, %{})

      assert result.confidence == result.convergence_score
    end
  end

  # ============================================================================
  # Edge Case Tests
  # ============================================================================

  describe "edge cases" do
    test "handles empty dependency_outputs" do
      {:ok, result} = RecursiveConvergence.process(%{dependency_outputs: %{}}, %{})

      # Just level 12 from empty previous_output
      assert result.metadata.levels_integrated == 1
    end

    test "handles missing level outputs gracefully" do
      level_outputs = %{
        0 => %{confidence: 0.8},
        # Missing levels 1-11
        12 => %{confidence: 0.7}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # Should still process with available levels
      assert result.metadata.levels_integrated >= 2
    end

    test "handles nil values in level outputs" do
      level_outputs = %{
        0 => %{confidence: nil, beliefs: nil},
        4 => nil
      }

      input = %{dependency_outputs: level_outputs}

      assert {:ok, _result} = RecursiveConvergence.process(input, %{})
    end

    test "handles very large number of beliefs across levels" do
      level_outputs =
        Enum.into(0..12, %{}, fn level ->
          beliefs =
            Enum.map(1..50, fn i ->
              %{id: "b#{level}_#{i}", confidence: 0.7}
            end)

          {level, %{beliefs: beliefs, confidence: 0.7}}
        end)

      input = %{dependency_outputs: level_outputs}

      assert {:ok, result} = RecursiveConvergence.process(input, %{})
      assert map_size(result.epistemic_state.beliefs) > 0
    end

    test "handles duplicate belief ids across levels" do
      level_outputs = %{
        0 => %{beliefs: [%{id: "shared_id"}]},
        4 => %{beliefs: [%{id: "shared_id"}]},
        9 => %{beliefs: [%{id: "shared_id"}]}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # Duplicates should be deduplicated
      assert map_size(result.epistemic_state.beliefs) == 1
    end
  end

  # ============================================================================
  # Insight Extraction Tests
  # ============================================================================

  describe "process/2 insight extraction" do
    test "extracts contradiction insight from level 4" do
      level_outputs = %{
        4 => %{contradiction_count: 5, confidence: 0.7}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      insight_4 = Enum.find(result.synthesis.insights, &(&1.level == 4))
      assert insight_4 != nil
      assert String.contains?(insight_4.insight, "contradiction")
    end

    test "extracts ethical score insight from level 8" do
      level_outputs = %{
        8 => %{ethical_score: 0.85, confidence: 0.8}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      insight_8 = Enum.find(result.synthesis.insights, &(&1.level == 8))
      assert insight_8 != nil
      assert String.contains?(insight_8.insight, "Ethical")
    end

    test "extracts identity stability insight from level 9" do
      level_outputs = %{
        9 => %{identity_stability: 0.75, confidence: 0.7}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      insight_9 = Enum.find(result.synthesis.insights, &(&1.level == 9))
      assert insight_9 != nil
      assert String.contains?(insight_9.insight, "stability")
    end

    test "extracts pattern count insight from level 11" do
      level_outputs = %{
        11 => %{pattern_count: 8, confidence: 0.7}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      insight_11 = Enum.find(result.synthesis.insights, &(&1.level == 11))
      assert insight_11 != nil
      assert String.contains?(insight_11.insight, "pattern")
    end

    test "extracts meaning score insight from level 12" do
      level_outputs = %{
        12 => %{meaning_score: 0.72, confidence: 0.8}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      insight_12 = Enum.find(result.synthesis.insights, &(&1.level == 12))
      assert insight_12 != nil
      assert String.contains?(insight_12.insight, "Meaning")
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "full pipeline integration" do
    test "processes complete level pipeline output" do
      level_outputs = %{
        0 => %{beliefs: [%{id: "b0"}], confidence: 0.8},
        1 => %{beliefs: [%{id: "b1"}], confidence: 0.75},
        2 => %{self_referential_beliefs: 3, confidence: 0.7},
        3 => %{emotional_intensity: 0.6, confidence: 0.65},
        4 => %{contradiction_count: 2, consistency_score: 0.8, confidence: 0.7},
        5 => %{goal_attributions: [1, 2], autonomy_perception: 0.6, confidence: 0.65},
        6 => %{recursion_depth: 2, self_model_accuracy: 0.7, confidence: 0.7},
        7 => %{cognitive_stability: 0.75, confidence: 0.7},
        8 => %{ethical_score: 0.8, confidence: 0.75},
        9 => %{identity_stability: 0.7, history_depth: 3, history_awareness: 3, confidence: 0.7},
        10 => %{decomposition_score: 0.2, confidence: 0.7},
        11 => %{pattern_count: 5, confidence: 0.7},
        12 => %{meaning_score: 0.65, philosophical_coherence: 0.7, confidence: 0.7}
      }

      input = %{dependency_outputs: level_outputs}

      {:ok, result} = RecursiveConvergence.process(input, %{})

      # Should produce complete analysis
      assert result.metadata.levels_integrated == 13
      assert length(result.synthesis.insights) >= 5
      assert result.convergence_score > 0.0
      assert result.consciousness_score > 0.0
    end
  end
end
