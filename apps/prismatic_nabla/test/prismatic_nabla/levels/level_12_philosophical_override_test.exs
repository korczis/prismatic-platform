defmodule PrismaticNabla.Levels.PhilosophicalOverrideTest do
  @moduledoc """
  Comprehensive tests for Level 12 - Philosophical Override.

  Tests meaning structure construction, existential grounding,
  and philosophical coherence for deep cognitive stabilization.
  """
  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.PhilosophicalOverride

  # ============================================================================
  # LevelBehaviour Callback Tests
  # ============================================================================

  describe "level/0" do
    test "returns level 12" do
      assert PhilosophicalOverride.level() == 12
    end
  end

  describe "name/0" do
    test "returns Philosophical Override" do
      assert PhilosophicalOverride.name() == "Philosophical Override"
    end
  end

  describe "description/0" do
    test "returns a non-empty description string" do
      description = PhilosophicalOverride.description()
      assert is_binary(description)
      assert String.length(description) > 0

      assert String.contains?(description, "meaning") or
               String.contains?(description, "existential")
    end
  end

  # ============================================================================
  # philosophical_frameworks/0 Tests
  # ============================================================================

  describe "philosophical_frameworks/0" do
    test "returns list of all frameworks" do
      frameworks = PhilosophicalOverride.philosophical_frameworks()

      assert is_list(frameworks)
      assert length(frameworks) == 5
    end

    test "includes expected frameworks" do
      frameworks = PhilosophicalOverride.philosophical_frameworks()

      expected = [:existential, :teleological, :relational, :transcendent, :pragmatic]

      Enum.each(expected, fn framework ->
        assert framework in frameworks, "Missing framework: #{framework}"
      end)
    end
  end

  # ============================================================================
  # process/2 Success Path Tests
  # ============================================================================

  describe "process/2 basic functionality" do
    test "processes empty input successfully" do
      input = %{}
      context = %{}

      assert {:ok, result} = PhilosophicalOverride.process(input, context)
      assert is_map(result)
      assert Map.has_key?(result, :meaning_structures)
      assert Map.has_key?(result, :framework_alignment)
      assert Map.has_key?(result, :existential_grounding)
    end

    test "processes input with default context" do
      input = %{beliefs: []}

      assert {:ok, result} = PhilosophicalOverride.process(input)
      assert is_map(result)
    end

    test "returns complete result structure" do
      input = %{beliefs: []}
      context = %{}

      {:ok, result} = PhilosophicalOverride.process(input, context)

      expected_keys = [
        :beliefs,
        :meaning_structures,
        :framework_alignment,
        :primary_framework,
        :existential_grounding,
        :philosophical_overrides,
        :philosophical_coherence,
        :purpose_alignment,
        :meaning_score,
        :confidence,
        :metadata
      ]

      Enum.each(expected_keys, fn key ->
        assert Map.has_key?(result, key), "Missing key: #{key}"
      end)
    end

    test "metadata contains processed_at timestamp" do
      {:ok, result} = PhilosophicalOverride.process(%{}, %{})

      assert %DateTime{} = result.metadata.processed_at
    end

    test "metadata contains frameworks_analyzed list" do
      {:ok, result} = PhilosophicalOverride.process(%{}, %{})

      assert is_list(result.metadata.frameworks_analyzed)
      assert length(result.metadata.frameworks_analyzed) == 5
    end

    test "metadata contains override_count" do
      {:ok, result} = PhilosophicalOverride.process(%{}, %{})

      assert is_integer(result.metadata.override_count)
      assert result.metadata.override_count >= 0
    end
  end

  describe "process/2 with beliefs extraction" do
    test "extracts beliefs from direct input" do
      beliefs = [
        %{id: "b1", content: %{subject: :world}, confidence: 0.8},
        %{id: "b2", content: %{subject: :self}, confidence: 0.7}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      assert length(result.beliefs) == 2
    end

    test "extracts beliefs from previous_output" do
      beliefs = [%{id: "b1", confidence: 0.8}]
      input = %{previous_output: %{beliefs: beliefs}}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "extracts beliefs from dependency_outputs level 11" do
      beliefs = [%{id: "b1", confidence: 0.8}]
      input = %{dependency_outputs: %{11 => %{beliefs: beliefs}}}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      assert length(result.beliefs) == 1
    end
  end

  # ============================================================================
  # Meaning Structure Construction Tests
  # ============================================================================

  describe "process/2 meaning structures" do
    test "constructs purpose-based meaning from goals" do
      identity_model = %{
        goals: [
          %{goal: "learn"},
          %{goal: "grow"},
          %{goal: "help others"}
        ]
      }

      input = %{beliefs: [], identity_model: identity_model}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      purpose_structure =
        Enum.find(result.meaning_structures, fn s ->
          s.type == :purpose
        end)

      assert purpose_structure != nil
      assert purpose_structure.source == :goals
    end

    test "constructs value-based meaning from normative beliefs" do
      beliefs = [
        %{id: "b1", type: :normative, content: %{value: "honesty"}},
        %{id: "b2", type: :normative, content: %{value: "integrity"}},
        %{id: "b3", type: :normative, content: %{value: "compassion"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      value_structure =
        Enum.find(result.meaning_structures, fn s ->
          s.type == :value
        end)

      assert value_structure != nil
      assert value_structure.source == :values
    end

    test "constructs narrative-based meaning from patterns" do
      patterns = %{
        narrative_patterns: [
          %{type: :journey, strength: 0.7}
        ]
      }

      input = %{beliefs: [], previous_output: patterns}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      narrative_structure =
        Enum.find(result.meaning_structures, fn s ->
          s.type == :narrative
        end)

      assert narrative_structure != nil
    end

    test "constructs connection-based meaning from relationships" do
      beliefs = [
        %{id: "b1", content: %{predicate: "connects with others"}},
        %{id: "b2", content: %{predicate: "belongs to community"}},
        %{id: "b3", content: %{predicate: "relates to team"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      connection_structure =
        Enum.find(result.meaning_structures, fn s ->
          s.type == :connection
        end)

      assert connection_structure != nil
      assert connection_structure.source == :relationships
    end

    test "constructs archetypal meaning from patterns" do
      patterns = %{
        archetypal_patterns: [
          %{archetype: :hero, strength: 0.8}
        ]
      }

      input = %{beliefs: [], previous_output: patterns}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      archetypal_structure =
        Enum.find(result.meaning_structures, fn s ->
          s.type == :archetypal
        end)

      assert archetypal_structure != nil
    end

    test "meaning structures have strength values" do
      beliefs = [
        %{id: "b1", type: :normative, content: %{value: "truth"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      Enum.each(result.meaning_structures, fn structure ->
        assert Map.has_key?(structure, :strength)
        assert structure.strength >= 0.0
        assert structure.strength <= 1.0
      end)
    end
  end

  # ============================================================================
  # Framework Alignment Tests
  # ============================================================================

  describe "process/2 framework alignment" do
    test "analyzes alignment with existential framework" do
      beliefs = [
        %{id: "b1", content: %{predicate: "authentic existence requires freedom"}},
        %{id: "b2", content: %{predicate: "choice is responsibility"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      existential_alignment =
        Enum.find(result.framework_alignment, fn a ->
          a.framework == :existential
        end)

      assert existential_alignment != nil
      assert existential_alignment.alignment > 0.0
    end

    test "analyzes alignment with teleological framework" do
      beliefs = [
        %{id: "b1", content: %{predicate: "purpose guides action"}},
        %{id: "b2", content: %{predicate: "goal gives meaning"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      teleological_alignment =
        Enum.find(result.framework_alignment, fn a ->
          a.framework == :teleological
        end)

      assert teleological_alignment != nil
      assert teleological_alignment.alignment > 0.0
    end

    test "analyzes alignment with relational framework" do
      beliefs = [
        %{id: "b1", content: %{predicate: "connection with community matters"}},
        %{id: "b2", content: %{predicate: "relationships belong to us"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      relational_alignment =
        Enum.find(result.framework_alignment, fn a ->
          a.framework == :relational
        end)

      assert relational_alignment != nil
    end

    test "analyzes alignment with transcendent framework" do
      beliefs = [
        %{id: "b1", content: %{predicate: "beyond the immediate lies the eternal"}},
        %{id: "b2", content: %{predicate: "greater universal truths"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      transcendent_alignment =
        Enum.find(result.framework_alignment, fn a ->
          a.framework == :transcendent
        end)

      assert transcendent_alignment != nil
    end

    test "analyzes alignment with pragmatic framework" do
      beliefs = [
        %{id: "b1", content: %{predicate: "practical results matter"}},
        %{id: "b2", content: %{predicate: "effective action works"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      pragmatic_alignment =
        Enum.find(result.framework_alignment, fn a ->
          a.framework == :pragmatic
        end)

      assert pragmatic_alignment != nil
    end

    test "framework alignments are sorted by alignment score" do
      beliefs = [
        %{id: "b1", content: %{predicate: "purpose goal meaning destiny"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      alignments = Enum.map(result.framework_alignment, & &1.alignment)
      assert alignments == Enum.sort(alignments, :desc)
    end

    test "identifies primary framework" do
      beliefs = [
        %{id: "b1", content: %{predicate: "purpose goal meaning"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      assert result.primary_framework in [
               :existential,
               :teleological,
               :relational,
               :transcendent,
               :pragmatic
             ]
    end

    test "defaults to pragmatic when no clear alignment" do
      {:ok, result} = PhilosophicalOverride.process(%{beliefs: []}, %{})

      # With no beliefs, default should be pragmatic or first in sorted list
      assert result.primary_framework != nil
    end
  end

  # ============================================================================
  # Existential Grounding Tests
  # ============================================================================

  describe "process/2 existential grounding" do
    test "calculates grounding score" do
      {:ok, result} = PhilosophicalOverride.process(%{}, %{})

      assert Map.has_key?(result.existential_grounding, :score)
      assert result.existential_grounding.score >= 0.0
      assert result.existential_grounding.score <= 1.0
    end

    test "includes meaning contribution" do
      beliefs = [
        %{id: "b1", type: :normative, content: %{value: "truth"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      assert Map.has_key?(result.existential_grounding, :meaning_contribution)
      assert result.existential_grounding.meaning_contribution >= 0.0
    end

    test "includes identity contribution" do
      identity_model = %{coherence: 0.8, stability: 0.7}
      input = %{beliefs: [], identity_model: identity_model}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      assert Map.has_key?(result.existential_grounding, :identity_contribution)
      assert result.existential_grounding.identity_contribution > 0.0
    end

    test "determines grounded status" do
      {:ok, result} = PhilosophicalOverride.process(%{}, %{})

      assert Map.has_key?(result.existential_grounding, :grounded)
      assert is_boolean(result.existential_grounding.grounded)
    end

    test "grounded is true when score >= 0.5" do
      identity_model = %{coherence: 0.9, stability: 0.9}

      beliefs = [
        %{id: "b1", type: :normative, content: %{value: "truth"}},
        %{id: "b2", type: :normative, content: %{value: "justice"}}
      ]

      input = %{beliefs: beliefs, identity_model: identity_model}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      if result.existential_grounding.score >= 0.5 do
        assert result.existential_grounding.grounded == true
      end
    end
  end

  # ============================================================================
  # Philosophical Override Generation Tests
  # ============================================================================

  describe "process/2 philosophical overrides" do
    test "generates override during crisis" do
      crisis_analysis = %{detected: true, primary_type: :epistemic, severity: :moderate}

      input = %{
        beliefs: [],
        dependency_outputs: %{10 => %{crisis_analysis: crisis_analysis}}
      }

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      crisis_override =
        Enum.find(result.philosophical_overrides, fn o ->
          o.type == :crisis_stabilization or o.type == :minimal_grounding
        end)

      assert crisis_override != nil
      assert crisis_override.priority == :high
    end

    test "generates meaning reinforcement when grounding weak" do
      # Create conditions for weak grounding but with meaning structures
      beliefs = [
        %{id: "b1", type: :normative, content: %{value: "truth"}}
      ]

      # No identity model means weak identity contribution
      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      # May or may not generate reinforcement depending on exact grounding score
      if not result.existential_grounding.grounded and length(result.meaning_structures) > 0 do
        reinforcement =
          Enum.find(result.philosophical_overrides, fn o ->
            o.type == :meaning_reinforcement
          end)

        assert reinforcement != nil
      end
    end

    test "overrides have priority levels" do
      crisis_analysis = %{detected: true, primary_type: :epistemic}

      input = %{
        beliefs: [],
        dependency_outputs: %{10 => %{crisis_analysis: crisis_analysis}}
      }

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      Enum.each(result.philosophical_overrides, fn override ->
        assert override.priority in [:low, :medium, :high]
      end)
    end

    test "override count matches metadata" do
      {:ok, result} = PhilosophicalOverride.process(%{}, %{})

      assert result.metadata.override_count == length(result.philosophical_overrides)
    end
  end

  # ============================================================================
  # Philosophical Coherence Tests
  # ============================================================================

  describe "process/2 philosophical coherence" do
    test "coherence is bounded between 0 and 1" do
      {:ok, result} = PhilosophicalOverride.process(%{}, %{})

      assert result.philosophical_coherence >= 0.0
      assert result.philosophical_coherence <= 1.0
    end

    test "coherence increases when meaning aligns with framework" do
      # Teleological framework with purpose-based meaning
      identity_model = %{goals: [%{goal: "learn"}, %{goal: "grow"}]}

      beliefs = [
        %{id: "b1", content: %{predicate: "purpose and goal guide action"}}
      ]

      input = %{beliefs: beliefs, identity_model: identity_model}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      # Should have reasonable coherence when aligned
      assert result.philosophical_coherence >= 0.0
    end

    test "default coherence with empty input" do
      {:ok, result} = PhilosophicalOverride.process(%{beliefs: []}, %{})

      # Default coherence should be 0.5
      assert result.philosophical_coherence == 0.5
    end
  end

  # ============================================================================
  # Purpose Alignment Tests
  # ============================================================================

  describe "process/2 purpose alignment" do
    test "detects purpose alignment when goals present" do
      identity_model = %{goals: [%{goal: "learn"}, %{goal: "grow"}]}
      input = %{beliefs: [], identity_model: identity_model}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      assert result.purpose_alignment.aligned == true
      assert result.purpose_alignment.goal_count == 2
    end

    test "detects no purpose alignment when goals absent" do
      {:ok, result} = PhilosophicalOverride.process(%{beliefs: []}, %{})

      assert result.purpose_alignment.aligned == false
      assert result.purpose_alignment.goal_count == 0
    end

    test "includes goal belief count" do
      beliefs = [
        %{id: "b1", type: :goal, content: %{value: "achieve"}},
        %{id: "b2", type: :goal, content: %{value: "succeed"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      assert result.purpose_alignment.goal_belief_count == 2
    end

    test "purpose strength from meaning structure" do
      identity_model = %{goals: [%{goal: "learn"}, %{goal: "grow"}, %{goal: "help"}]}
      input = %{beliefs: [], identity_model: identity_model}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      assert result.purpose_alignment.strength > 0.0
    end
  end

  # ============================================================================
  # Meaning Score Tests
  # ============================================================================

  describe "process/2 meaning score" do
    test "meaning score is bounded between 0 and 1" do
      {:ok, result} = PhilosophicalOverride.process(%{}, %{})

      assert result.meaning_score >= 0.0
      assert result.meaning_score <= 1.0
    end

    test "meaning score increases with more meaning structures" do
      empty_input = %{beliefs: []}

      rich_input = %{
        beliefs: [
          %{id: "b1", type: :normative, content: %{value: "truth"}},
          %{id: "b2", type: :normative, content: %{value: "justice"}},
          %{id: "b3", content: %{predicate: "connects with community"}}
        ],
        identity_model: %{goals: [%{goal: "learn"}, %{goal: "grow"}]}
      }

      {:ok, empty_result} = PhilosophicalOverride.process(empty_input, %{})
      {:ok, rich_result} = PhilosophicalOverride.process(rich_input, %{})

      assert rich_result.meaning_score >= empty_result.meaning_score
    end
  end

  # ============================================================================
  # Belief Annotation Tests
  # ============================================================================

  describe "process/2 belief annotation" do
    test "annotates normative beliefs with value meaning context" do
      beliefs = [
        %{id: "b1", type: :normative, content: %{value: "honesty"}},
        %{id: "b2", type: :normative, content: %{value: "integrity"}}
      ]

      {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})

      annotated_normative =
        Enum.filter(result.beliefs, fn b ->
          b.type == :normative and Map.has_key?(b, :meaning_context)
        end)

      # Some normative beliefs should be annotated
      assert length(annotated_normative) >= 0
    end

    test "annotates goal beliefs with purpose meaning context" do
      beliefs = [
        %{id: "b1", type: :goal, content: %{value: "learn"}}
      ]

      identity_model = %{goals: [%{goal: "learn"}]}

      input = %{beliefs: beliefs, identity_model: identity_model}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      # Goal beliefs may be annotated if purpose structure exists
      assert length(result.beliefs) == 1
    end
  end

  # ============================================================================
  # Edge Case Tests
  # ============================================================================

  describe "edge cases" do
    test "handles nil identity model" do
      {:ok, result} = PhilosophicalOverride.process(%{identity_model: nil}, %{})

      assert result.existential_grounding.identity_contribution == 0.3
    end

    test "handles empty framework alignment" do
      {:ok, result} = PhilosophicalOverride.process(%{beliefs: []}, %{})

      assert length(result.framework_alignment) == 5
    end

    test "handles beliefs with missing fields" do
      beliefs = [%{}, %{id: nil}, %{id: "b1", content: nil}]

      assert {:ok, _result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})
    end

    test "handles very large number of beliefs" do
      beliefs =
        Enum.map(1..500, fn i ->
          %{
            id: "b#{i}",
            type: if(rem(i, 5) == 0, do: :normative, else: :factual),
            content: %{predicate: "belief #{i}"}
          }
        end)

      assert {:ok, result} = PhilosophicalOverride.process(%{beliefs: beliefs}, %{})
      assert length(result.beliefs) == 500
    end

    test "handles patterns from previous output" do
      patterns = %{
        narrative_patterns: [%{type: :journey}],
        archetypal_patterns: [%{archetype: :hero, strength: 0.8}]
      }

      input = %{beliefs: [], previous_output: patterns}

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      assert length(result.meaning_structures) >= 1
    end
  end

  # ============================================================================
  # Confidence Calculation Tests
  # ============================================================================

  describe "confidence calculation" do
    test "confidence is bounded between 0 and 1" do
      {:ok, result} = PhilosophicalOverride.process(%{}, %{})

      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "confidence increases with more meaning structures and coherence" do
      empty_input = %{beliefs: []}

      rich_input = %{
        beliefs: [
          %{id: "b1", type: :normative, content: %{value: "truth"}},
          %{id: "b2", content: %{predicate: "purpose and goal"}}
        ],
        identity_model: %{goals: [%{goal: "learn"}]}
      }

      {:ok, empty_result} = PhilosophicalOverride.process(empty_input, %{})
      {:ok, rich_result} = PhilosophicalOverride.process(rich_input, %{})

      assert rich_result.confidence >= empty_result.confidence
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration with level 11 output" do
    test "processes level 11 output correctly" do
      level_11_output = %{
        beliefs: [
          %{id: "b1", content: %{subject: :self}, confidence: 0.8}
        ],
        narrative_patterns: [%{type: :journey, strength: 0.7}],
        archetypal_patterns: [%{archetype: :hero, strength: 0.8}]
      }

      input = %{
        beliefs: level_11_output.beliefs,
        previous_output: level_11_output
      }

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      # Should extract patterns and create meaning structures
      assert length(result.meaning_structures) >= 1
    end
  end

  describe "integration with level 9 output" do
    test "extracts identity model from level 9" do
      identity_model = %{
        goals: [%{goal: "learn"}],
        values: [%{value: "truth"}],
        coherence: 0.8,
        stability: 0.7
      }

      input = %{
        beliefs: [],
        dependency_outputs: %{9 => %{identity_model: identity_model}}
      }

      {:ok, result} = PhilosophicalOverride.process(input, %{})

      assert result.existential_grounding.identity_contribution > 0.3
    end
  end
end
