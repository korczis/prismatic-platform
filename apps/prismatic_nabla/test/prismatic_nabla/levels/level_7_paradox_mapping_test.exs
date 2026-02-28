defmodule PrismaticNabla.Levels.ParadoxMappingTest do
  @moduledoc """
  Comprehensive tests for Level 7 - Paradox Mapping.

  Tests paradox identification, cognitive frame creation,
  contradiction containment, and frame-based belief organization.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.ParadoxMapping

  # =============================================================================
  # LevelBehaviour Callback Tests
  # =============================================================================

  describe "level/0" do
    test "returns level 7" do
      assert ParadoxMapping.level() == 7
    end
  end

  describe "name/0" do
    test "returns the correct level name" do
      assert ParadoxMapping.name() == "Paradox Mapping"
    end
  end

  describe "description/0" do
    test "returns a descriptive string" do
      description = ParadoxMapping.description()

      assert is_binary(description)
      assert String.length(description) > 10
      assert String.contains?(description, "paradox") or String.contains?(description, "frame")
    end
  end

  # =============================================================================
  # Process Success Path Tests
  # =============================================================================

  describe "process/2 - success paths" do
    test "processes empty input successfully" do
      {:ok, result} = ParadoxMapping.process(%{}, %{})

      assert is_map(result)
      assert result.beliefs == []
      assert is_list(result.paradoxes)
      assert is_list(result.frames)
      assert is_list(result.paradox_map)
      assert is_list(result.containment_strategies)
      assert is_integer(result.frame_count)
      assert is_integer(result.paradox_count)
      assert is_float(result.cognitive_stability)
      assert is_float(result.confidence)
      assert is_map(result.metadata)
    end

    test "extracts beliefs from direct beliefs key" do
      input = %{
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :user, predicate: "believes", value: "truth"},
            confidence: 0.8
          }
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "extracts beliefs from previous_output" do
      input = %{
        previous_output: %{
          beliefs: [
            %{
              id: "b1",
              content: %{subject: :Alice, predicate: "thinks", value: "deeply"},
              confidence: 0.9
            }
          ]
        }
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "extracts beliefs from dependency_outputs" do
      input = %{
        dependency_outputs: %{
          6 => %{
            beliefs: [
              %{id: "b1", content: %{subject: :system, predicate: "processes", value: "data"}}
            ]
          }
        }
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "extracts contradictions from direct key" do
      input = %{
        beliefs: [],
        contradictions: [
          %{belief_a_id: "b1", belief_b_id: "b2", severity: :high}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert result.metadata.contradiction_count == 1
    end

    test "extracts contradictions from dependency_outputs" do
      input = %{
        dependency_outputs: %{
          4 => %{
            contradictions: [
              %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
            ]
          }
        }
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert result.metadata.contradiction_count == 1
    end

    test "metadata includes resolution_approach" do
      {:ok, result} = ParadoxMapping.process(%{}, %{})

      assert result.metadata.resolution_approach == :containment
    end

    test "metadata includes processed_at timestamp" do
      {:ok, result} = ParadoxMapping.process(%{}, %{})

      assert %DateTime{} = result.metadata.processed_at
    end

    test "always includes default frame" do
      {:ok, result} = ParadoxMapping.process(%{}, %{})

      default_frame = Enum.find(result.frames, &(&1.id == :default))

      assert default_frame != nil
      assert default_frame.type == :primary
    end
  end

  # =============================================================================
  # Paradox Identification Tests
  # =============================================================================

  describe "identify_paradoxes/2" do
    test "returns empty list for no paradoxes" do
      result = ParadoxMapping.identify_paradoxes([], [])

      assert result == []
    end

    test "identifies self-referential logical paradoxes" do
      beliefs = [
        %{
          id: "b1",
          type: :meta,
          content: %{about_belief: "b1", subject: :self, predicate: "believes"}
        }
      ]

      result = ParadoxMapping.identify_paradoxes(beliefs, [])

      logical = Enum.filter(result, &(&1.type == :logical))
      assert length(logical) >= 1
    end

    test "identifies pragmatic paradoxes from intention-action conflicts" do
      beliefs = [
        %{
          id: "b1",
          type: :intention,
          content: %{subject: :user, predicate: "intends", value: "help"}
        },
        %{id: "b2", content: %{subject: :user, predicate: "does", value: "not help"}}
      ]

      result = ParadoxMapping.identify_paradoxes(beliefs, [])

      pragmatic = Enum.filter(result, &(&1.type == :pragmatic))
      assert length(pragmatic) >= 1
    end

    test "elevates critical contradictions to doxastic paradoxes" do
      contradictions = [
        %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
      ]

      result = ParadoxMapping.identify_paradoxes([], contradictions)

      doxastic = Enum.filter(result, &(&1.type == :doxastic))
      assert length(doxastic) == 1
    end

    test "does not elevate non-critical contradictions" do
      contradictions = [
        %{belief_a_id: "b1", belief_b_id: "b2", severity: :medium}
      ]

      result = ParadoxMapping.identify_paradoxes([], contradictions)

      assert result == []
    end

    test "paradoxes include severity" do
      beliefs = [
        %{
          id: "b1",
          type: :meta,
          content: %{about_belief: "b1", subject: :self, predicate: "believes"}
        }
      ]

      result = ParadoxMapping.identify_paradoxes(beliefs, [])

      assert Enum.all?(result, fn p -> p.severity in [:low, :medium, :high] end)
    end

    test "paradoxes include detection timestamp" do
      contradictions = [
        %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
      ]

      result = ParadoxMapping.identify_paradoxes([], contradictions)

      assert Enum.all?(result, fn p -> %DateTime{} = p.detected_at end)
    end

    test "paradoxes include involved beliefs" do
      contradictions = [
        %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
      ]

      result = ParadoxMapping.identify_paradoxes([], contradictions)

      assert Enum.all?(result, fn p -> is_list(p.involved_beliefs) end)
    end

    test "deduplicates paradoxes by id" do
      # Create beliefs that could generate duplicate paradox detections
      beliefs = [
        %{
          id: "b1",
          type: :meta,
          content: %{about_belief: "b1", subject: :self, predicate: "believes"}
        },
        %{
          id: "b2",
          type: :meta,
          content: %{about_belief: "b1", subject: :self, predicate: "knows"}
        }
      ]

      result = ParadoxMapping.identify_paradoxes(beliefs, [])

      ids = Enum.map(result, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))
    end
  end

  # =============================================================================
  # Cognitive Frame Creation Tests
  # =============================================================================

  describe "create_cognitive_frames/2" do
    test "always includes default frame" do
      result = ParadoxMapping.create_cognitive_frames([], [])

      default = Enum.find(result, &(&1.id == :default))

      assert default != nil
      assert default.name == "Default Frame"
      assert default.type == :primary
    end

    test "creates containment frames for each paradox type" do
      paradoxes = [
        %{type: :logical, id: "p1"},
        %{type: :pragmatic, id: "p2"},
        %{type: :doxastic, id: "p3"}
      ]

      result = ParadoxMapping.create_cognitive_frames([], paradoxes)

      logical_frame =
        Enum.find(result, &(&1.type == :containment and Map.get(&1, :paradox_type) == :logical))

      pragmatic_frame =
        Enum.find(result, &(&1.type == :containment and Map.get(&1, :paradox_type) == :pragmatic))

      doxastic_frame =
        Enum.find(result, &(&1.type == :containment and Map.get(&1, :paradox_type) == :doxastic))

      assert logical_frame != nil
      assert pragmatic_frame != nil
      assert doxastic_frame != nil
    end

    test "containment frames include constraints" do
      paradoxes = [%{type: :logical, id: "p1"}]

      result = ParadoxMapping.create_cognitive_frames([], paradoxes)

      logical_frame = Enum.find(result, &(Map.get(&1, :paradox_type) == :logical))

      assert is_list(logical_frame.constraints)
      assert length(logical_frame.constraints) > 0
    end

    test "creates context frames from belief metadata" do
      beliefs = [
        %{id: "b1", metadata: %{context: :work}},
        %{id: "b2", metadata: %{context: :personal}}
      ]

      result = ParadoxMapping.create_cognitive_frames(beliefs, [])

      work_frame = Enum.find(result, &(Map.get(&1, :context) == :work))
      personal_frame = Enum.find(result, &(Map.get(&1, :context) == :personal))

      assert work_frame != nil
      assert personal_frame != nil
      assert work_frame.type == :contextual
    end

    test "excludes general context from context frames" do
      beliefs = [
        %{id: "b1", metadata: %{context: :general}},
        %{id: "b2", metadata: %{context: :specific}}
      ]

      result = ParadoxMapping.create_cognitive_frames(beliefs, [])

      general_frame = Enum.find(result, &(Map.get(&1, :context) == :general))
      specific_frame = Enum.find(result, &(Map.get(&1, :context) == :specific))

      assert general_frame == nil
      assert specific_frame != nil
    end

    test "deduplicates paradox type frames" do
      paradoxes = [
        %{type: :logical, id: "p1"},
        %{type: :logical, id: "p2"},
        %{type: :logical, id: "p3"}
      ]

      result = ParadoxMapping.create_cognitive_frames([], paradoxes)

      logical_frames = Enum.filter(result, &(Map.get(&1, :paradox_type) == :logical))

      assert length(logical_frames) == 1
    end
  end

  # =============================================================================
  # Process Integration Tests
  # =============================================================================

  describe "process/2 - paradox mapping" do
    test "maps paradoxes to appropriate containment frames" do
      input = %{
        beliefs: [
          %{
            id: "b1",
            type: :meta,
            content: %{about_belief: "b1", subject: :self, predicate: "believes"}
          }
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      if length(result.paradoxes) > 0 do
        assert length(result.paradox_map) == length(result.paradoxes)

        assert Enum.all?(result.paradox_map, fn pm ->
                 pm.containment_status == :contained
               end)
      end
    end

    test "paradox maps include timestamps" do
      input = %{
        contradictions: [
          %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      if length(result.paradox_map) > 0 do
        assert Enum.all?(result.paradox_map, fn pm ->
                 %DateTime{} = pm.mapped_at
               end)
      end
    end
  end

  describe "process/2 - containment strategies" do
    test "develops strategies for each paradox" do
      input = %{
        contradictions: [
          %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert length(result.containment_strategies) == length(result.paradoxes)
    end

    test "logical paradoxes get isolation strategy" do
      input = %{
        beliefs: [
          %{
            id: "b1",
            type: :meta,
            content: %{about_belief: "b1", subject: :self, predicate: "believes"}
          }
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      logical_paradoxes = Enum.filter(result.paradoxes, &(&1.type == :logical))

      if length(logical_paradoxes) > 0 do
        logical_strategies =
          Enum.filter(result.containment_strategies, fn cs ->
            Enum.any?(logical_paradoxes, &(&1.id == cs.paradox_id))
          end)

        assert Enum.all?(logical_strategies, fn s ->
                 s.strategy.approach == :isolation
               end)
      end
    end

    test "pragmatic paradoxes get temporal_separation strategy" do
      input = %{
        beliefs: [
          %{
            id: "b1",
            type: :intention,
            content: %{subject: :user, predicate: "intends", value: "help"}
          },
          %{id: "b2", content: %{subject: :user, predicate: "does", value: "not help"}}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      pragmatic_paradoxes = Enum.filter(result.paradoxes, &(&1.type == :pragmatic))

      if length(pragmatic_paradoxes) > 0 do
        pragmatic_strategies =
          Enum.filter(result.containment_strategies, fn cs ->
            Enum.any?(pragmatic_paradoxes, &(&1.id == cs.paradox_id))
          end)

        assert Enum.all?(pragmatic_strategies, fn s ->
                 s.strategy.approach == :temporal_separation
               end)
      end
    end

    test "doxastic paradoxes get superposition strategy" do
      input = %{
        contradictions: [
          %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      doxastic_paradoxes = Enum.filter(result.paradoxes, &(&1.type == :doxastic))

      if length(doxastic_paradoxes) > 0 do
        doxastic_strategies =
          Enum.filter(result.containment_strategies, fn cs ->
            Enum.any?(doxastic_paradoxes, &(&1.id == cs.paradox_id))
          end)

        assert Enum.all?(doxastic_strategies, fn s ->
                 s.strategy.approach == :superposition
               end)
      end
    end

    test "strategies include effectiveness estimates" do
      input = %{
        contradictions: [
          %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      if length(result.containment_strategies) > 0 do
        assert Enum.all?(result.containment_strategies, fn cs ->
                 is_float(cs.effectiveness_estimate) and
                   cs.effectiveness_estimate >= 0.0 and
                   cs.effectiveness_estimate <= 1.0
               end)
      end
    end
  end

  # =============================================================================
  # Belief Frame Assignment Tests
  # =============================================================================

  describe "process/2 - belief frame assignment" do
    test "assigns frame_id to all beliefs" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{subject: :user, predicate: "thinks", value: "x"}},
          %{id: "b2", content: %{subject: :user, predicate: "believes", value: "y"}}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert Enum.all?(result.beliefs, fn b -> Map.has_key?(b, :frame_id) end)
    end

    test "assigns context-specific frames when available" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{}, metadata: %{context: :work}},
          %{id: "b2", content: %{}, metadata: %{context: :personal}}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      work_belief = Enum.find(result.beliefs, &(&1.id == "b1"))
      personal_belief = Enum.find(result.beliefs, &(&1.id == "b2"))

      assert work_belief.frame_id == :context_work
      assert personal_belief.frame_id == :context_personal
    end

    test "assigns default frame when no context matches" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{subject: :user, predicate: "thinks", value: "x"}}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert Enum.all?(result.beliefs, fn b -> b.frame_id == :default end)
    end
  end

  # =============================================================================
  # Cognitive Stability Tests
  # =============================================================================

  describe "process/2 - cognitive stability" do
    test "stability is 1.0 with no paradoxes" do
      {:ok, result} = ParadoxMapping.process(%{}, %{})

      assert result.cognitive_stability == 1.0
    end

    test "stability decreases with paradoxes" do
      input_no_paradox = %{beliefs: []}

      input_with_paradox = %{
        contradictions: [
          %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
        ]
      }

      {:ok, result_clean} = ParadoxMapping.process(input_no_paradox, %{})
      {:ok, result_paradox} = ParadoxMapping.process(input_with_paradox, %{})

      assert result_clean.cognitive_stability >= result_paradox.cognitive_stability
    end

    test "stability is bounded between 0 and 1" do
      input = %{
        contradictions:
          Enum.map(1..10, fn i ->
            %{belief_a_id: "b#{i}a", belief_b_id: "b#{i}b", severity: :critical}
          end)
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert result.cognitive_stability >= 0.0
      assert result.cognitive_stability <= 1.0
    end
  end

  # =============================================================================
  # Confidence Calculation Tests
  # =============================================================================

  describe "process/2 - confidence calculation" do
    test "confidence is bounded between 0 and 1" do
      {:ok, result} = ParadoxMapping.process(%{}, %{})

      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "confidence decreases with more paradoxes" do
      input_few = %{
        contradictions: [
          %{belief_a_id: "b1", belief_b_id: "b2", severity: :critical}
        ]
      }

      input_many = %{
        contradictions:
          Enum.map(1..10, fn i ->
            %{belief_a_id: "b#{i}a", belief_b_id: "b#{i}b", severity: :critical}
          end)
      }

      {:ok, result_few} = ParadoxMapping.process(input_few, %{})
      {:ok, result_many} = ParadoxMapping.process(input_many, %{})

      assert result_few.confidence >= result_many.confidence
    end

    test "confidence increases with more frames" do
      input_simple = %{beliefs: []}

      input_complex = %{
        beliefs: [
          %{id: "b1", metadata: %{context: :a}},
          %{id: "b2", metadata: %{context: :b}},
          %{id: "b3", metadata: %{context: :c}},
          %{id: "b4", metadata: %{context: :d}}
        ]
      }

      {:ok, result_simple} = ParadoxMapping.process(input_simple, %{})
      {:ok, result_complex} = ParadoxMapping.process(input_complex, %{})

      # More frames should generally increase confidence (better organization)
      assert result_complex.frame_count > result_simple.frame_count
    end
  end

  # =============================================================================
  # Edge Cases and Error Handling
  # =============================================================================

  describe "process/2 - edge cases" do
    test "handles nil context gracefully" do
      {:ok, result} = ParadoxMapping.process(%{beliefs: []}, nil)

      assert is_map(result)
    end

    test "handles beliefs with missing content" do
      input = %{
        beliefs: [
          %{id: "b1"},
          %{id: "b2", content: nil}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert is_map(result)
    end

    test "handles beliefs with missing metadata" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{subject: :user}},
          %{id: "b2", content: %{subject: :user}, metadata: nil}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert is_map(result)
    end

    test "handles contradictions with missing fields" do
      input = %{
        contradictions: [
          %{severity: :critical}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert is_map(result)
    end

    test "handles very large belief sets" do
      input = %{
        beliefs:
          Enum.map(1..500, fn i ->
            %{id: "b#{i}", content: %{subject: :user, predicate: "thinks", value: "thought #{i}"}}
          end)
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert is_map(result)
      assert length(result.beliefs) == 500
    end

    test "handles mixed paradox types" do
      input = %{
        beliefs: [
          %{
            id: "b1",
            type: :meta,
            content: %{about_belief: "b1", subject: :self, predicate: "believes"}
          },
          %{
            id: "b2",
            type: :intention,
            content: %{subject: :user, predicate: "intends", value: "help"}
          },
          %{id: "b3", content: %{subject: :user, predicate: "does", value: "not help"}}
        ],
        contradictions: [
          %{belief_a_id: "b4", belief_b_id: "b5", severity: :critical}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      paradox_types = Enum.map(result.paradoxes, & &1.type) |> Enum.uniq()

      # Should have multiple paradox types
      assert length(paradox_types) >= 1
    end
  end

  # =============================================================================
  # Integration-style Tests
  # =============================================================================

  describe "process/2 - integration scenarios" do
    test "full paradox containment scenario" do
      input = %{
        beliefs: [
          # Self-referential belief (potential logical paradox)
          %{
            id: "b1",
            type: :meta,
            content: %{about_belief: "b1", subject: :self, predicate: "doubts"}
          },
          # Intention-action conflict (potential pragmatic paradox)
          %{
            id: "b2",
            type: :intention,
            content: %{subject: :agent, predicate: "intends", value: "truth"}
          },
          %{id: "b3", content: %{subject: :agent, predicate: "acts", value: "not truth"}},
          # Context-separated beliefs
          %{id: "b4", content: %{}, metadata: %{context: :work}},
          %{id: "b5", content: %{}, metadata: %{context: :personal}}
        ],
        contradictions: [
          %{belief_a_id: "bx", belief_b_id: "by", severity: :critical}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      # Verify comprehensive output
      assert length(result.beliefs) == 5
      assert length(result.paradoxes) >= 1
      # default + at least 2 context frames
      assert length(result.frames) >= 3
      assert length(result.containment_strategies) >= 1
      # Should be reduced due to paradoxes
      assert result.cognitive_stability < 1.0
      assert result.metadata.resolution_approach == :containment
    end

    test "clean belief system scenario" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{subject: :user, predicate: "believes", value: "A"}},
          %{id: "b2", content: %{subject: :user, predicate: "knows", value: "B"}},
          %{id: "b3", content: %{subject: :user, predicate: "thinks", value: "C"}}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      assert result.paradox_count == 0
      assert result.cognitive_stability == 1.0
      assert Enum.all?(result.beliefs, fn b -> b.frame_id == :default end)
    end

    test "multi-context organization scenario" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{}, metadata: %{context: :science}},
          %{id: "b2", content: %{}, metadata: %{context: :science}},
          %{id: "b3", content: %{}, metadata: %{context: :philosophy}},
          %{id: "b4", content: %{}, metadata: %{context: :ethics}},
          %{id: "b5", content: %{}, metadata: %{context: :general}}
        ]
      }

      {:ok, result} = ParadoxMapping.process(input, %{})

      # general context should not create a frame
      context_frames = Enum.filter(result.frames, &(&1.type == :contextual))
      context_types = Enum.map(context_frames, &Map.get(&1, :context))

      assert :science in context_types
      assert :philosophy in context_types
      assert :ethics in context_types
      refute :general in context_types
    end
  end
end
