defmodule PrismaticNabla.Levels.SelfModelingTest do
  @moduledoc """
  Comprehensive tests for Level 9 - Self-Modeling.

  Tests identity construction, narrative coherence, and temporal continuity
  for consciousness emergence detection.
  """
  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.SelfModeling

  # ============================================================================
  # LevelBehaviour Callback Tests
  # ============================================================================

  describe "level/0" do
    test "returns level 9" do
      assert SelfModeling.level() == 9
    end
  end

  describe "name/0" do
    test "returns Self-Modeling" do
      assert SelfModeling.name() == "Self-Modeling"
    end
  end

  describe "description/0" do
    test "returns a non-empty description string" do
      description = SelfModeling.description()
      assert is_binary(description)
      assert String.length(description) > 0
      assert String.contains?(description, "identity")
    end
  end

  # ============================================================================
  # process/2 Success Path Tests
  # ============================================================================

  describe "process/2 basic functionality" do
    test "processes empty input successfully" do
      input = %{}
      context = %{}

      assert {:ok, result} = SelfModeling.process(input, context)
      assert is_map(result)
      assert Map.has_key?(result, :identity_model)
      assert Map.has_key?(result, :narrative)
      assert Map.has_key?(result, :confidence)
    end

    test "processes input with nil context" do
      input = %{beliefs: []}

      assert {:ok, result} = SelfModeling.process(input, nil)
      assert is_map(result)
      assert result.metadata.has_prior_model == false
    end

    test "returns complete result structure" do
      input = %{beliefs: []}
      context = %{}

      {:ok, result} = SelfModeling.process(input, context)

      # Verify all expected keys are present
      expected_keys = [
        :beliefs,
        :self_beliefs,
        :identity_model,
        :narrative,
        :narrative_coherence,
        :identity_coherence,
        :identity_stability,
        :history_awareness,
        :history_depth,
        :traits,
        :goals,
        :values,
        :confidence,
        :metadata
      ]

      Enum.each(expected_keys, fn key ->
        assert Map.has_key?(result, key), "Missing key: #{key}"
      end)
    end

    test "metadata contains processed_at timestamp" do
      {:ok, result} = SelfModeling.process(%{}, %{})

      assert %DateTime{} = result.metadata.processed_at
    end
  end

  describe "process/2 with beliefs" do
    test "extracts beliefs from direct input" do
      beliefs = [
        %{id: "b1", content: %{subject: :self, predicate: "is analytical"}, confidence: 0.8},
        %{id: "b2", content: %{subject: :other, predicate: "is helpful"}, confidence: 0.7}
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})

      assert result.beliefs == beliefs
    end

    test "extracts beliefs from previous_output" do
      beliefs = [%{id: "b1", content: %{subject: :self}, confidence: 0.8}]
      input = %{previous_output: %{beliefs: beliefs}}

      {:ok, result} = SelfModeling.process(input, %{})

      assert result.beliefs == beliefs
    end

    test "extracts beliefs from dependency_outputs" do
      beliefs = [%{id: "b1", content: %{subject: :self}, confidence: 0.8}]
      input = %{dependency_outputs: %{8 => %{beliefs: beliefs}}}

      {:ok, result} = SelfModeling.process(input, %{})

      assert result.beliefs == beliefs
    end

    test "filters self-referential beliefs correctly" do
      beliefs = [
        %{id: "b1", content: %{subject: :self, predicate: "is curious"}, confidence: 0.8},
        %{id: "b2", content: %{subject: "self", predicate: "learns"}, confidence: 0.7},
        %{id: "b3", content: %{subject: "I", predicate: "think"}, confidence: 0.9},
        %{id: "b4", content: %{subject: :world, predicate: "is complex"}, confidence: 0.6}
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})

      assert length(result.self_beliefs) == 3
      assert result.metadata.self_belief_count == 3
    end

    test "detects self-referential content in predicate" do
      beliefs = [
        %{
          id: "b1",
          content: %{subject: :unknown, predicate: "I believe in growth"},
          confidence: 0.8
        }
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})

      assert length(result.self_beliefs) == 1
    end
  end

  describe "process/2 identity model construction" do
    test "constructs identity model with traits" do
      beliefs = [
        %{
          id: "b1",
          content: %{subject: :self, predicate: "is analytical and logical"},
          confidence: 0.8
        },
        %{
          id: "b2",
          content: %{subject: :self, predicate: "is curious about everything"},
          confidence: 0.7
        }
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})

      assert is_list(result.traits)
      trait_names = Enum.map(result.traits, & &1.trait)
      assert :analytical in trait_names or :curious in trait_names
    end

    test "constructs identity model with goals" do
      beliefs = [
        %{
          id: "b1",
          type: :goal,
          content: %{subject: :self, value: "learn new things"},
          confidence: 0.8
        }
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})

      assert length(result.goals) >= 1
    end

    test "constructs identity model with values" do
      beliefs = [
        %{
          id: "b1",
          type: :normative,
          content: %{subject: :self, value: "honesty"},
          confidence: 0.9
        }
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})

      assert length(result.values) >= 1
    end

    test "identity model contains core beliefs" do
      beliefs = [
        %{id: "b1", content: %{subject: :self, predicate: "is determined"}, confidence: 0.9},
        %{id: "b2", content: %{subject: :self, predicate: "is creative"}, confidence: 0.85}
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})

      assert is_list(result.identity_model.core_beliefs)
    end

    test "identity model has unique id" do
      {:ok, result} = SelfModeling.process(%{beliefs: []}, %{})

      assert String.starts_with?(result.identity_model.id, "ident-")
      assert String.length(result.identity_model.id) > 6
    end
  end

  describe "process/2 narrative building" do
    test "builds narrative with past, present, future components" do
      beliefs = [
        %{id: "b1", content: %{subject: :self, predicate: "grows"}, confidence: 0.8}
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})

      assert Map.has_key?(result.narrative, :past)
      assert Map.has_key?(result.narrative, :present)
      assert Map.has_key?(result.narrative, :future)
      assert Map.has_key?(result.narrative, :themes)
      assert Map.has_key?(result.narrative, :coherence_score)
    end

    test "identifies narrative themes" do
      beliefs = [
        %{
          id: "b1",
          content: %{subject: :self, predicate: "wants to learn and improve"},
          confidence: 0.8
        },
        %{
          id: "b2",
          content: %{subject: :self, predicate: "seeks to grow and develop"},
          confidence: 0.7
        }
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})

      themes = result.narrative.themes
      theme_names = Enum.map(themes, & &1.theme)

      assert :growth in theme_names
    end

    test "narrative coherence score is calculated" do
      {:ok, result} = SelfModeling.process(%{beliefs: []}, %{})

      assert is_number(result.narrative_coherence)
      assert result.narrative_coherence >= 0.0
      assert result.narrative_coherence <= 1.0
    end
  end

  describe "process/2 with prior self model" do
    test "merges with prior model when present" do
      prior_model = %{
        traits: [%{trait: :analytical, confidence: 0.7, evidence_count: 2}],
        goals: [],
        values: [],
        version: 1
      }

      beliefs = [
        %{id: "b1", content: %{subject: :self, predicate: "is analytical"}, confidence: 0.8}
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{prior_self_model: prior_model})

      assert result.metadata.has_prior_model == true
      assert result.identity_model.version > 1
    end

    test "calculates identity stability with prior model" do
      prior_model = %{
        traits: [%{trait: :analytical, confidence: 0.7}],
        goals: [%{goal: "learn"}],
        values: [%{value: "truth"}]
      }

      beliefs = [
        %{id: "b1", content: %{subject: :self, predicate: "is analytical"}, confidence: 0.8},
        %{id: "b2", type: :goal, content: %{subject: :self, value: "learn"}, confidence: 0.8},
        %{id: "b3", type: :normative, content: %{subject: :self, value: "truth"}, confidence: 0.9}
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{prior_self_model: prior_model})

      assert result.identity_stability > 0.0
      assert result.identity_stability <= 1.0
    end

    test "calculates identity coherence with prior model" do
      prior_model = %{
        traits: [%{trait: :curious, confidence: 0.6}]
      }

      beliefs = [
        %{id: "b1", content: %{subject: :self, predicate: "is curious"}, confidence: 0.8}
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{prior_self_model: prior_model})

      assert result.identity_coherence >= 0.0
      assert result.identity_coherence <= 1.0
    end
  end

  describe "process/2 history awareness" do
    test "builds history awareness from prior model" do
      prior_model = %{version: 3}

      {:ok, result} = SelfModeling.process(%{beliefs: []}, %{self_model: prior_model})

      assert result.history_depth >= 1
    end

    test "history awareness starts at 1 without prior model" do
      {:ok, result} = SelfModeling.process(%{beliefs: []}, %{})

      assert result.history_depth == 1
    end
  end

  # ============================================================================
  # construct_identity_model/2 Tests
  # ============================================================================

  describe "construct_identity_model/2" do
    test "constructs model from empty beliefs" do
      model = SelfModeling.construct_identity_model([], nil)

      assert is_map(model)
      assert String.starts_with?(model.id, "ident-")
      assert model.version == 1
      assert %DateTime{} = model.created_at
    end

    test "extracts multiple traits from beliefs" do
      beliefs = [
        %{content: %{predicate: "is analytical and systematic"}},
        %{content: %{predicate: "is creative and imaginative"}}
      ]

      model = SelfModeling.construct_identity_model(beliefs, nil)

      assert length(model.traits) >= 2
    end

    test "extracts capabilities from beliefs" do
      beliefs = [
        %{content: %{predicate: "can analyze data", value: "data analysis"}, confidence: 0.9}
      ]

      model = SelfModeling.construct_identity_model(beliefs, nil)

      assert is_list(model.capabilities)
    end

    test "extracts relationships from beliefs" do
      beliefs = [
        %{content: %{predicate: "works with others", value: "team"}, confidence: 0.8}
      ]

      model = SelfModeling.construct_identity_model(beliefs, nil)

      assert is_list(model.relationships)
    end
  end

  # ============================================================================
  # build_self_narrative/3 Tests
  # ============================================================================

  describe "build_self_narrative/3" do
    test "builds narrative from beliefs and identity model" do
      beliefs = [%{content: %{subject: :self, predicate: "grows"}}]
      identity_model = %{traits: [], goals: [], values: []}

      narrative = SelfModeling.build_self_narrative(beliefs, identity_model, %{})

      assert Map.has_key?(narrative, :past)
      assert Map.has_key?(narrative, :present)
      assert Map.has_key?(narrative, :future)
      assert %DateTime{} = narrative.created_at
    end

    test "includes context history in past narrative" do
      beliefs = []
      identity_model = %{traits: [], goals: [], values: []}
      context = %{history: ["event1", "event2", "event3"]}

      narrative = SelfModeling.build_self_narrative(beliefs, identity_model, context)

      assert narrative.past.event_count == 3
    end

    test "calculates coherence score" do
      beliefs = []
      identity_model = %{traits: [%{trait: :analytical}], goals: [%{goal: "learn"}], values: []}

      narrative = SelfModeling.build_self_narrative(beliefs, identity_model, %{})

      assert is_number(narrative.coherence_score)
      assert narrative.coherence_score >= 0.0
      assert narrative.coherence_score <= 1.0
    end
  end

  # ============================================================================
  # Edge Case Tests
  # ============================================================================

  describe "edge cases" do
    test "handles beliefs with empty content map" do
      beliefs = [
        %{id: "b1", content: %{}, confidence: 0.5}
      ]

      assert {:ok, _result} = SelfModeling.process(%{beliefs: beliefs}, %{})
    end

    test "handles beliefs with partial fields" do
      beliefs = [
        %{id: "b1", content: %{subject: :self}},
        %{id: "b2", content: %{predicate: "test"}}
      ]

      assert {:ok, _result} = SelfModeling.process(%{beliefs: beliefs}, %{})
    end

    test "handles very large number of beliefs" do
      beliefs =
        Enum.map(1..100, fn i ->
          %{
            id: "b#{i}",
            content: %{subject: :self, predicate: "belief #{i}"},
            confidence: :rand.uniform()
          }
        end)

      assert {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{})
      assert result.metadata.self_belief_count == 100
    end

    test "handles beliefs with timestamps for temporal span" do
      now = DateTime.utc_now()
      past = DateTime.add(now, -3600, :second)

      beliefs = [
        %{id: "b1", content: %{subject: :self}, timestamp: past},
        %{id: "b2", content: %{subject: :self}, timestamp: now}
      ]

      assert {:ok, _result} = SelfModeling.process(%{beliefs: beliefs}, %{})
    end

    test "handles context with alternate self_model key" do
      {:ok, result} = SelfModeling.process(%{beliefs: []}, %{self_model: %{version: 5}})

      assert result.metadata.has_prior_model == true
    end
  end

  # ============================================================================
  # Confidence Calculation Tests
  # ============================================================================

  describe "confidence calculation" do
    test "confidence increases with more traits" do
      empty_beliefs = []

      rich_beliefs = [
        %{content: %{subject: :self, predicate: "is analytical"}},
        %{content: %{subject: :self, predicate: "is creative"}},
        %{content: %{subject: :self, predicate: "is curious"}},
        %{content: %{subject: :self, predicate: "is empathetic"}},
        %{content: %{subject: :self, predicate: "is determined"}}
      ]

      {:ok, empty_result} = SelfModeling.process(%{beliefs: empty_beliefs}, %{})
      {:ok, rich_result} = SelfModeling.process(%{beliefs: rich_beliefs}, %{})

      assert rich_result.confidence >= empty_result.confidence
    end

    test "confidence is bounded between 0 and 1" do
      {:ok, result} = SelfModeling.process(%{beliefs: []}, %{})

      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end
  end

  # ============================================================================
  # Temporal Continuity (Consciousness Indicator) Tests
  # ============================================================================

  describe "temporal continuity for consciousness" do
    test "history awareness supports temporal continuity detection" do
      prior_model = %{version: 10}

      {:ok, result} = SelfModeling.process(%{beliefs: []}, %{prior_self_model: prior_model})

      # High history depth indicates temporal continuity
      assert result.history_depth > 1
    end

    test "identity stability indicates continuous self" do
      prior_model = %{
        traits: [%{trait: :analytical, confidence: 0.8}],
        goals: [],
        values: []
      }

      beliefs = [
        %{content: %{subject: :self, predicate: "is analytical"}, confidence: 0.85}
      ]

      {:ok, result} = SelfModeling.process(%{beliefs: beliefs}, %{prior_self_model: prior_model})

      # Stable identity suggests continuous self
      assert result.identity_stability > 0.3
    end
  end
end
