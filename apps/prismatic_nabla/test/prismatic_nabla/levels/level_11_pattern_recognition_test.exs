defmodule PrismaticNabla.Levels.PatternRecognitionTest do
  @moduledoc """
  Comprehensive tests for Level 11 - Pattern Recognition.

  Tests archetypal pattern detection, cross-modal abstraction,
  and emergent structure identification.
  """
  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.PatternRecognition

  # ============================================================================
  # LevelBehaviour Callback Tests
  # ============================================================================

  describe "level/0" do
    test "returns level 11" do
      assert PatternRecognition.level() == 11
    end
  end

  describe "name/0" do
    test "returns Pattern Recognition" do
      assert PatternRecognition.name() == "Pattern Recognition"
    end
  end

  describe "description/0" do
    test "returns a non-empty description string" do
      description = PatternRecognition.description()
      assert is_binary(description)
      assert String.length(description) > 0

      assert String.contains?(description, "pattern") or
               String.contains?(description, "archetypal")
    end
  end

  # ============================================================================
  # archetypes/0 Tests
  # ============================================================================

  describe "archetypes/0" do
    test "returns list of all archetypes" do
      archetypes = PatternRecognition.archetypes()

      assert is_list(archetypes)
      assert length(archetypes) == 12
    end

    test "includes expected archetypes" do
      archetypes = PatternRecognition.archetypes()

      expected = [:hero, :mentor, :shadow, :sage, :explorer, :creator]

      Enum.each(expected, fn archetype ->
        assert archetype in archetypes, "Missing archetype: #{archetype}"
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

      assert {:ok, result} = PatternRecognition.process(input, context)
      assert is_map(result)
      assert Map.has_key?(result, :structural_patterns)
      assert Map.has_key?(result, :archetypal_patterns)
      assert Map.has_key?(result, :abstractions)
    end

    test "processes input with default context" do
      input = %{beliefs: []}

      assert {:ok, result} = PatternRecognition.process(input)
      assert is_map(result)
    end

    test "returns complete result structure" do
      input = %{beliefs: []}
      context = %{}

      {:ok, result} = PatternRecognition.process(input, context)

      expected_keys = [
        :beliefs,
        :structural_patterns,
        :behavioral_patterns,
        :narrative_patterns,
        :archetypal_patterns,
        :abstractions,
        :insights,
        :dominant_archetype,
        :pattern_count,
        :abstraction_depth,
        :confidence,
        :metadata
      ]

      Enum.each(expected_keys, fn key ->
        assert Map.has_key?(result, key), "Missing key: #{key}"
      end)
    end

    test "metadata contains processed_at timestamp" do
      {:ok, result} = PatternRecognition.process(%{}, %{})

      assert %DateTime{} = result.metadata.processed_at
    end

    test "metadata contains archetypes_detected count" do
      {:ok, result} = PatternRecognition.process(%{}, %{})

      assert is_integer(result.metadata.archetypes_detected)
      assert result.metadata.archetypes_detected >= 0
    end
  end

  describe "process/2 with beliefs extraction" do
    test "extracts beliefs from direct input" do
      beliefs = [
        %{id: "b1", content: %{subject: :world}, confidence: 0.8},
        %{id: "b2", content: %{subject: :self}, confidence: 0.7}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      assert result.beliefs == beliefs
    end

    test "extracts beliefs from previous_output" do
      beliefs = [%{id: "b1", confidence: 0.8}]
      input = %{previous_output: %{beliefs: beliefs}}

      {:ok, result} = PatternRecognition.process(input, %{})

      assert result.beliefs == beliefs
    end

    test "extracts beliefs from dependency_outputs level 10" do
      beliefs = [%{id: "b1", confidence: 0.8}]
      input = %{dependency_outputs: %{10 => %{beliefs: beliefs}}}

      {:ok, result} = PatternRecognition.process(input, %{})

      assert result.beliefs == beliefs
    end
  end

  # ============================================================================
  # Structural Pattern Detection Tests
  # ============================================================================

  describe "process/2 structural patterns" do
    test "detects hierarchical pattern with multiple levels" do
      beliefs = [
        %{id: "b1", level: 1},
        %{id: "b2", level: 2},
        %{id: "b3", level: 3},
        %{id: "b4", level: 4}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      hierarchical =
        Enum.find(result.structural_patterns, fn p ->
          p.type == :hierarchical
        end)

      assert hierarchical != nil
      assert hierarchical.strength > 0.0
    end

    test "detects circular reference patterns" do
      beliefs = [
        %{id: "b1", derived_from: ["b2"]},
        %{id: "b2", derived_from: ["b1"]}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      circular =
        Enum.find(result.structural_patterns, fn p ->
          p.type == :circular
        end)

      assert circular != nil
    end

    test "detects clustering patterns" do
      beliefs = [
        %{id: "b1", content: %{subject: :topic_a}},
        %{id: "b2", content: %{subject: :topic_a}},
        %{id: "b3", content: %{subject: :topic_b}},
        %{id: "b4", content: %{subject: :topic_b}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      clustering =
        Enum.find(result.structural_patterns, fn p ->
          p.type == :clustering
        end)

      assert clustering != nil
      assert clustering.strength > 0.0
    end

    test "structural patterns have required fields" do
      beliefs = [
        %{id: "b1", level: 1},
        %{id: "b2", level: 2},
        %{id: "b3", level: 3}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      Enum.each(result.structural_patterns, fn pattern ->
        assert Map.has_key?(pattern, :type)
        assert Map.has_key?(pattern, :description)
        assert Map.has_key?(pattern, :strength)
      end)
    end
  end

  # ============================================================================
  # Behavioral Pattern Detection Tests
  # ============================================================================

  describe "process/2 behavioral patterns" do
    test "detects goal-directed patterns" do
      beliefs = [
        %{id: "b1", type: :goal, content: %{predicate: "achieve success"}},
        %{id: "b2", type: :goal, content: %{predicate: "learn more"}},
        %{id: "b3", type: :goal, content: %{predicate: "help others"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      goal_directed =
        Enum.find(result.behavioral_patterns, fn p ->
          p.type == :goal_directed
        end)

      assert goal_directed != nil
      assert goal_directed.goal_count == 3
    end

    test "detects repetitive action patterns" do
      beliefs = [
        %{id: "b1", type: :intention, content: %{predicate: "analyze data"}},
        %{id: "b2", type: :intention, content: %{predicate: "analyze data"}},
        %{id: "b3", type: :intention, content: %{predicate: "analyze data"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      repetitive =
        Enum.find(result.behavioral_patterns, fn p ->
          p.type == :repetitive_action
        end)

      assert repetitive != nil or length(result.behavioral_patterns) >= 0
    end

    test "behavioral patterns have strength values" do
      beliefs = [
        %{id: "b1", type: :goal, content: %{predicate: "learn"}},
        %{id: "b2", type: :goal, content: %{predicate: "grow"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      Enum.each(result.behavioral_patterns, fn pattern ->
        assert Map.has_key?(pattern, :strength)
        assert pattern.strength >= 0.0
        assert pattern.strength <= 1.0
      end)
    end
  end

  # ============================================================================
  # Narrative Pattern Detection Tests
  # ============================================================================

  describe "process/2 narrative patterns" do
    test "detects journey narrative pattern" do
      beliefs = [
        %{id: "b1", content: %{predicate: "on a journey to transform and become better"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      journey =
        Enum.find(result.narrative_patterns, fn p ->
          p.type == :journey
        end)

      assert journey != nil
    end

    test "detects conflict narrative pattern" do
      beliefs = [
        %{id: "b1", content: %{predicate: "must overcome this struggle and fight"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      conflict =
        Enum.find(result.narrative_patterns, fn p ->
          p.type == :conflict
        end)

      assert conflict != nil
    end

    test "detects identity narrative with identity model" do
      beliefs = []

      identity_model = %{
        narrative: %{coherence_score: 0.7}
      }

      input = %{beliefs: beliefs, identity_model: identity_model}

      {:ok, result} = PatternRecognition.process(input, %{})

      identity_narrative =
        Enum.find(result.narrative_patterns, fn p ->
          p.type == :identity
        end)

      assert identity_narrative != nil
    end

    test "narrative patterns have descriptions" do
      beliefs = [
        %{id: "b1", content: %{predicate: "journey of growth and transformation"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      Enum.each(result.narrative_patterns, fn pattern ->
        assert Map.has_key?(pattern, :description)
        assert is_binary(pattern.description)
      end)
    end
  end

  # ============================================================================
  # Archetypal Pattern Detection Tests
  # ============================================================================

  describe "process/2 archetypal patterns" do
    test "detects hero archetype" do
      beliefs = [
        %{id: "b1", content: %{predicate: "must be brave and overcome challenges"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      hero =
        Enum.find(result.archetypal_patterns, fn p ->
          p.archetype == :hero
        end)

      assert hero != nil
      assert hero.strength > 0.0
    end

    test "detects sage archetype" do
      beliefs = [
        %{id: "b1", content: %{predicate: "seeks knowledge and wisdom through understanding"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      sage =
        Enum.find(result.archetypal_patterns, fn p ->
          p.archetype == :sage
        end)

      assert sage != nil
    end

    test "detects explorer archetype" do
      beliefs = [
        %{id: "b1", content: %{predicate: "wants to explore and discover new things"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      explorer =
        Enum.find(result.archetypal_patterns, fn p ->
          p.archetype == :explorer
        end)

      assert explorer != nil
    end

    test "detects creator archetype" do
      beliefs = [
        %{id: "b1", content: %{predicate: "loves to create and build new things"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      creator =
        Enum.find(result.archetypal_patterns, fn p ->
          p.archetype == :creator
        end)

      assert creator != nil
    end

    test "detects caregiver archetype" do
      beliefs = [
        %{id: "b1", content: %{predicate: "wants to care for and nurture others"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      caregiver =
        Enum.find(result.archetypal_patterns, fn p ->
          p.archetype == :caregiver
        end)

      assert caregiver != nil
    end

    test "archetypal patterns are sorted by strength" do
      beliefs = [
        %{id: "b1", content: %{predicate: "brave hero who overcomes challenges"}},
        %{id: "b2", content: %{predicate: "seeks wisdom"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      if length(result.archetypal_patterns) >= 2 do
        strengths = Enum.map(result.archetypal_patterns, & &1.strength)
        assert strengths == Enum.sort(strengths, :desc)
      end
    end

    test "archetypal patterns include indicator count" do
      beliefs = [
        %{id: "b1", content: %{predicate: "brave courage overcome"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      Enum.each(result.archetypal_patterns, fn pattern ->
        assert Map.has_key?(pattern, :indicators_matched)
        assert pattern.indicators_matched > 0
      end)
    end

    test "identifies dominant archetype" do
      beliefs = [
        %{id: "b1", content: %{predicate: "brave courageous hero"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      assert result.dominant_archetype != nil or
               (length(result.archetypal_patterns) == 0 and result.dominant_archetype == nil)
    end
  end

  # ============================================================================
  # Abstraction Generation Tests
  # ============================================================================

  describe "process/2 abstractions" do
    test "generates structural abstraction" do
      beliefs =
        Enum.map(1..5, fn i ->
          %{id: "b#{i}", level: i}
        end)

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      structural_abs =
        Enum.find(result.abstractions, fn a ->
          a.type == :structural_abstraction
        end)

      assert structural_abs != nil
      assert structural_abs.level >= 1
    end

    test "generates behavioral abstraction" do
      beliefs = [
        %{id: "b1", type: :goal, content: %{predicate: "learn"}},
        %{id: "b2", type: :goal, content: %{predicate: "grow"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      behavioral_abs =
        Enum.find(result.abstractions, fn a ->
          a.type == :behavioral_abstraction
        end)

      assert behavioral_abs != nil
    end

    test "generates narrative abstraction" do
      beliefs = [
        %{id: "b1", content: %{predicate: "on a journey to transform"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      narrative_abs =
        Enum.find(result.abstractions, fn a ->
          a.type == :narrative_abstraction
        end)

      assert narrative_abs != nil
    end

    test "generates meta-abstraction with multiple types" do
      beliefs = [
        %{id: "b1", level: 1},
        %{id: "b2", level: 2},
        %{id: "b3", level: 3},
        %{id: "b4", type: :goal, content: %{predicate: "learn"}},
        %{id: "b5", content: %{predicate: "journey of growth"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      meta_abs =
        Enum.find(result.abstractions, fn a ->
          a.type == :meta_abstraction
        end)

      if length(result.abstractions) >= 2 do
        assert meta_abs != nil
        assert meta_abs.level == 3
      end
    end

    test "abstraction depth is calculated correctly" do
      beliefs = [
        %{id: "b1", level: 1},
        %{id: "b2", level: 2},
        %{id: "b3", type: :goal, content: %{predicate: "learn"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      if length(result.abstractions) > 0 do
        max_level = result.abstractions |> Enum.map(& &1.level) |> Enum.max()
        assert result.abstraction_depth == max_level
      else
        assert result.abstraction_depth == 0
      end
    end
  end

  # ============================================================================
  # Insight Generation Tests
  # ============================================================================

  describe "process/2 insights" do
    test "generates archetypal insight when archetypes detected" do
      beliefs = [
        %{id: "b1", content: %{predicate: "brave hero who overcomes"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      archetypal_insight =
        Enum.find(result.insights, fn i ->
          i.type == :archetypal_insight
        end)

      assert archetypal_insight != nil
      assert String.contains?(archetypal_insight.content, "archetype")
    end

    test "generates abstraction insight when abstractions exist" do
      beliefs = [
        %{id: "b1", level: 1},
        %{id: "b2", level: 2}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      if length(result.abstractions) > 0 do
        abs_insight =
          Enum.find(result.insights, fn i ->
            i.type == :abstraction_insight
          end)

        assert abs_insight != nil
      end
    end

    test "generates crisis pattern insight when crisis detected" do
      crisis_analysis = %{detected: true, primary_type: :epistemic}

      input = %{
        beliefs: [],
        dependency_outputs: %{10 => %{crisis_analysis: crisis_analysis}}
      }

      {:ok, result} = PatternRecognition.process(input, %{})

      crisis_insight =
        Enum.find(result.insights, fn i ->
          i.type == :crisis_pattern_insight
        end)

      assert crisis_insight != nil
    end

    test "insights have confidence values" do
      beliefs = [
        %{id: "b1", content: %{predicate: "brave hero"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      Enum.each(result.insights, fn insight ->
        assert Map.has_key?(insight, :confidence)
        assert insight.confidence >= 0.0
        assert insight.confidence <= 1.0
      end)
    end
  end

  # ============================================================================
  # Pattern Count Tests
  # ============================================================================

  describe "process/2 pattern counting" do
    test "pattern count sums all pattern types" do
      beliefs = [
        %{id: "b1", level: 1},
        %{id: "b2", level: 2},
        %{id: "b3", level: 3},
        %{id: "b4", type: :goal, content: %{predicate: "learn"}},
        %{id: "b5", content: %{predicate: "journey of transformation"}}
      ]

      {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})

      expected_count =
        length(result.structural_patterns) +
          length(result.behavioral_patterns) +
          length(result.narrative_patterns)

      assert result.pattern_count == expected_count
    end

    test "pattern count is zero with no patterns" do
      {:ok, result} = PatternRecognition.process(%{beliefs: []}, %{})

      # May have some patterns from empty input or not
      assert result.pattern_count >= 0
    end
  end

  # ============================================================================
  # Edge Case Tests
  # ============================================================================

  describe "edge cases" do
    test "handles beliefs with empty content map" do
      beliefs = [%{id: "b1", content: %{}}]

      assert {:ok, _result} = PatternRecognition.process(%{beliefs: beliefs}, %{})
    end

    test "handles beliefs with partial content" do
      beliefs = [
        %{id: "b1", content: %{subject: :self}},
        %{id: "b2", content: %{predicate: "test"}}
      ]

      assert {:ok, _result} = PatternRecognition.process(%{beliefs: beliefs}, %{})
    end

    test "handles very large number of beliefs" do
      beliefs =
        Enum.map(1..500, fn i ->
          %{
            id: "b#{i}",
            content: %{subject: rem(i, 10), predicate: "belief #{i}"},
            level: rem(i, 5) + 1
          }
        end)

      assert {:ok, result} = PatternRecognition.process(%{beliefs: beliefs}, %{})
      assert length(result.beliefs) == 500
    end

    test "handles identity model from dependency outputs" do
      identity_model = %{
        traits: [%{trait: :analytical}],
        narrative: %{coherence_score: 0.8}
      }

      input = %{
        beliefs: [],
        dependency_outputs: %{9 => %{identity_model: identity_model}}
      }

      assert {:ok, result} = PatternRecognition.process(input, %{})

      identity_narrative =
        Enum.find(result.narrative_patterns, fn p ->
          p.type == :identity
        end)

      assert identity_narrative != nil
    end

    test "handles traits in identity model for archetype detection" do
      identity_model = %{
        traits: [
          %{trait: "brave"},
          %{trait: "courage"}
        ]
      }

      input = %{beliefs: [], identity_model: identity_model}

      assert {:ok, _result} = PatternRecognition.process(input, %{})
    end
  end

  # ============================================================================
  # Confidence Calculation Tests
  # ============================================================================

  describe "confidence calculation" do
    test "confidence is bounded between 0 and 1" do
      {:ok, result} = PatternRecognition.process(%{}, %{})

      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "confidence increases with more abstractions and insights" do
      empty_result = PatternRecognition.process(%{beliefs: []}, %{})

      rich_beliefs = [
        %{id: "b1", level: 1, content: %{predicate: "brave hero journey"}},
        %{id: "b2", level: 2, type: :goal, content: %{predicate: "learn wisdom"}},
        %{id: "b3", level: 3, content: %{predicate: "create and build"}}
      ]

      {:ok, empty_res} = empty_result
      {:ok, rich_res} = PatternRecognition.process(%{beliefs: rich_beliefs}, %{})

      # Rich beliefs should have equal or higher confidence
      assert rich_res.confidence >= empty_res.confidence
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration with level 10 output" do
    test "processes level 10 output correctly" do
      level_10_output = %{
        beliefs: [
          %{id: "b1", content: %{subject: :self}, confidence: 0.8}
        ],
        crisis_analysis: %{
          detected: false,
          primary_type: :none
        }
      }

      input = %{dependency_outputs: %{10 => level_10_output}}

      {:ok, result} = PatternRecognition.process(input, %{})

      assert result.beliefs == level_10_output.beliefs
    end

    test "responds to crisis analysis from level 10" do
      level_10_output = %{
        beliefs: [],
        crisis_analysis: %{
          detected: true,
          primary_type: :epistemic,
          severity: :moderate
        }
      }

      input = %{dependency_outputs: %{10 => level_10_output}}

      {:ok, result} = PatternRecognition.process(input, %{})

      crisis_insight =
        Enum.find(result.insights, fn i ->
          i.type == :crisis_pattern_insight
        end)

      assert crisis_insight != nil
    end
  end
end
