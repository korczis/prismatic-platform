defmodule PrismaticNabla.Levels.MetacognitiveEchoTest do
  @moduledoc """
  Comprehensive tests for Level 6 - Metacognitive Echo.

  Tests recursive Theory of Mind, self-in-other modeling,
  cognitive monitoring, and perspective-taking capabilities.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.MetacognitiveEcho

  # =============================================================================
  # LevelBehaviour Callback Tests
  # =============================================================================

  describe "level/0" do
    test "returns level 6" do
      assert MetacognitiveEcho.level() == 6
    end
  end

  describe "name/0" do
    test "returns the correct level name" do
      assert MetacognitiveEcho.name() == "Metacognitive Echo"
    end
  end

  describe "description/0" do
    test "returns a descriptive string" do
      description = MetacognitiveEcho.description()

      assert is_binary(description)
      assert String.length(description) > 10
      assert String.contains?(description, "Recursive") or String.contains?(description, "ToM")
    end
  end

  # =============================================================================
  # Process Success Path Tests
  # =============================================================================

  describe "process/2 - success paths" do
    test "processes empty input successfully" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert is_map(result)
      assert result.beliefs == []
      assert is_list(result.tom_models)
      assert is_list(result.self_in_other_models)
      assert is_integer(result.recursion_depth)
      assert is_float(result.self_model_accuracy)
      assert result.monitoring_active == true
      assert is_atom(result.cognitive_load)
      assert is_integer(result.perspective_count)
      assert is_float(result.confidence)
      assert is_map(result.metadata)
    end

    test "extracts beliefs from direct beliefs key" do
      input = %{
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :user, predicate: "thinks", value: "deeply"},
            confidence: 0.8
          }
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "extracts beliefs from previous_output" do
      input = %{
        previous_output: %{
          beliefs: [
            %{
              id: "b1",
              content: %{subject: :Alice, predicate: "believes", value: "something"},
              confidence: 0.9
            }
          ]
        }
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "extracts beliefs from dependency_outputs" do
      input = %{
        dependency_outputs: %{
          5 => %{
            beliefs: [
              %{id: "b1", content: %{subject: :system, predicate: "processes", value: "data"}}
            ]
          }
        }
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "extracts agents from direct agents key" do
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Alice, type: :external, name: "Alice"}
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.metadata.agent_count == 2
    end

    test "extracts agents from dependency_outputs" do
      input = %{
        dependency_outputs: %{
          5 => %{
            agents: [
              %{id: :self, type: :self, name: "Self"},
              %{id: :Bob, type: :external, name: "Bob"}
            ]
          }
        }
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.metadata.agent_count == 2
    end

    test "provides default agent when none specified" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert result.metadata.agent_count == 1
    end

    test "metadata includes max_supported_depth" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert result.metadata.max_supported_depth == 4
    end

    test "metadata includes processed_at timestamp" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert %DateTime{} = result.metadata.processed_at
    end
  end

  # =============================================================================
  # Recursive ToM Building Tests
  # =============================================================================

  describe "build_recursive_tom/3" do
    test "returns empty list for empty agents" do
      result = MetacognitiveEcho.build_recursive_tom([], [], %{})

      assert result == []
    end

    test "returns empty list when only self agent present" do
      agents = [%{id: :self, type: :self, name: "Self"}]

      result = MetacognitiveEcho.build_recursive_tom(agents, [], %{})

      assert result == []
    end

    test "builds ToM models for external agents" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Alice, type: :external, name: "Alice"}
      ]

      beliefs = [
        %{
          id: "b1",
          content: %{subject: :Alice, predicate: "believes", value: "truth"},
          confidence: 0.8
        }
      ]

      result = MetacognitiveEcho.build_recursive_tom(agents, beliefs, %{})

      assert length(result) > 0
      assert Enum.any?(result, &(&1.target == :Alice))
    end

    test "ToM models include depth information" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Bob, type: :external, name: "Bob"}
      ]

      beliefs = [
        %{
          id: "b1",
          content: %{subject: :Bob, predicate: "thinks", value: "deeply"},
          confidence: 0.9
        }
      ]

      result = MetacognitiveEcho.build_recursive_tom(agents, beliefs, %{})

      assert Enum.all?(result, fn m -> is_integer(m.depth) and m.depth >= 1 end)
    end

    test "ToM models include confidence values" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Carol, type: :external, name: "Carol"}
      ]

      beliefs = [
        %{
          id: "b1",
          content: %{subject: :Carol, predicate: "knows", value: "facts"},
          confidence: 0.85
        }
      ]

      result = MetacognitiveEcho.build_recursive_tom(agents, beliefs, %{})

      assert Enum.all?(result, fn m -> is_float(m.confidence) end)
    end

    test "ToM models include unique IDs" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Dave, type: :external, name: "Dave"}
      ]

      beliefs = [
        %{
          id: "b1",
          content: %{subject: :Dave, predicate: "believes", value: "something"},
          confidence: 0.7
        }
      ]

      result = MetacognitiveEcho.build_recursive_tom(agents, beliefs, %{})

      ids = Enum.map(result, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))
    end

    test "respects max_tom_depth from context" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Eve, type: :external, name: "Eve"}
      ]

      beliefs = [
        %{
          id: "b1",
          content: %{subject: :Eve, predicate: "thinks", value: "about self"},
          confidence: 0.9
        }
      ]

      result = MetacognitiveEcho.build_recursive_tom(agents, beliefs, %{max_tom_depth: 2})

      max_depth = Enum.map(result, & &1.depth) |> Enum.max(fn -> 0 end)
      assert max_depth <= 2
    end

    test "confidence decays with depth" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Frank, type: :external, name: "Frank"}
      ]

      beliefs = [
        %{
          id: "b1",
          content: %{subject: :Frank, predicate: "believes", value: "something"},
          confidence: 1.0
        }
      ]

      result = MetacognitiveEcho.build_recursive_tom(agents, beliefs, %{})

      # Group by depth and check confidence decreases
      by_depth = Enum.group_by(result, & &1.depth)

      if map_size(by_depth) > 1 do
        depths = Map.keys(by_depth) |> Enum.sort()

        first_depth_avg =
          Enum.map(by_depth[hd(depths)], & &1.confidence)
          |> Enum.sum()
          |> Kernel./(length(by_depth[hd(depths)]))

        last_depth_avg =
          Enum.map(by_depth[List.last(depths)], & &1.confidence)
          |> Enum.sum()
          |> Kernel./(length(by_depth[List.last(depths)]))

        assert first_depth_avg >= last_depth_avg
      end
    end
  end

  # =============================================================================
  # Self-in-Other Modeling Tests
  # =============================================================================

  describe "model_self_in_other/3" do
    test "returns empty list for only self agent" do
      agents = [%{id: :self, type: :self, name: "Self"}]

      result = MetacognitiveEcho.model_self_in_other(agents, [], [])

      assert result == []
    end

    test "creates models for each external agent" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Alice, type: :external, name: "Alice"},
        %{id: :Bob, type: :external, name: "Bob"}
      ]

      result = MetacognitiveEcho.model_self_in_other(agents, [], [])

      assert length(result) == 2
      assert Enum.any?(result, &(&1.agent_id == :Alice))
      assert Enum.any?(result, &(&1.agent_id == :Bob))
    end

    test "includes attributed beliefs about self" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Carol, type: :external, name: "Carol"}
      ]

      beliefs = [
        %{
          id: "b1",
          content: %{subject: :self, predicate: "believes", value: "truth"},
          confidence: 0.9
        }
      ]

      result = MetacognitiveEcho.model_self_in_other(agents, beliefs, [])

      carol_model = Enum.find(result, &(&1.agent_id == :Carol))
      assert is_list(carol_model.attributed_beliefs_about_self)
    end

    test "includes estimated accuracy" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Dave, type: :external, name: "Dave"}
      ]

      result = MetacognitiveEcho.model_self_in_other(agents, [], [])

      dave_model = Enum.find(result, &(&1.agent_id == :Dave))
      assert is_float(dave_model.estimated_accuracy)
    end

    test "includes perspective model summary" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Eve, type: :external, name: "Eve"}
      ]

      result = MetacognitiveEcho.model_self_in_other(agents, [], [])

      eve_model = Enum.find(result, &(&1.agent_id == :Eve))
      assert is_map(eve_model.perspective_model)
    end

    test "includes confidence score" do
      agents = [
        %{id: :self, type: :self, name: "Self"},
        %{id: :Frank, type: :external, name: "Frank"}
      ]

      result = MetacognitiveEcho.model_self_in_other(agents, [], [])

      frank_model = Enum.find(result, &(&1.agent_id == :Frank))
      assert is_float(frank_model.confidence)
      assert frank_model.confidence >= 0.0
      assert frank_model.confidence <= 1.0
    end
  end

  # =============================================================================
  # Cognitive Monitoring Tests
  # =============================================================================

  describe "process/2 - cognitive monitoring" do
    test "monitoring is always active" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert result.monitoring_active == true
    end

    test "cognitive load is low for few beliefs" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{subject: :user, predicate: "thinks", value: "lightly"}}
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.cognitive_load == :low
    end

    test "cognitive load is medium for moderate beliefs" do
      input = %{
        beliefs:
          Enum.map(1..60, fn i ->
            %{id: "b#{i}", content: %{subject: :user, predicate: "thinks", value: "thought #{i}"}}
          end)
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.cognitive_load in [:medium, :high]
    end

    test "cognitive load is high for many complex beliefs" do
      input = %{
        beliefs:
          Enum.map(1..150, fn i ->
            %{
              id: "b#{i}",
              type: :meta,
              content: %{subject: :user, predicate: "meta-thinks", value: "meta #{i}"}
            }
          end)
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.cognitive_load in [:medium, :high]
    end
  end

  # =============================================================================
  # Recursion Depth Tests
  # =============================================================================

  describe "process/2 - recursion depth" do
    test "recursion depth is 0 for no external agents" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert result.recursion_depth == 0
    end

    test "recursion depth increases with ToM models" do
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Alice, type: :external, name: "Alice"}
        ],
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :Alice, predicate: "thinks", value: "about self"},
            confidence: 0.9
          }
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.recursion_depth >= 1
    end

    test "recursion depth is bounded by max_supported_depth" do
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Bob, type: :external, name: "Bob"}
        ],
        beliefs:
          Enum.map(1..10, fn i ->
            %{
              id: "b#{i}",
              content: %{subject: :Bob, predicate: "thinks", value: "level #{i}"},
              confidence: 0.9
            }
          end)
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.recursion_depth <= result.metadata.max_supported_depth
    end
  end

  # =============================================================================
  # Perspective Count Tests
  # =============================================================================

  describe "process/2 - perspective count" do
    test "perspective count is 0 for no ToM models" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert result.perspective_count == 0
    end

    test "perspective count reflects unique modeler-target pairs" do
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Alice, type: :external, name: "Alice"},
          %{id: :Bob, type: :external, name: "Bob"}
        ],
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :Alice, predicate: "thinks", value: "something"},
            confidence: 0.9
          },
          %{
            id: "b2",
            content: %{subject: :Bob, predicate: "believes", value: "something else"},
            confidence: 0.8
          }
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.perspective_count >= 2
    end
  end

  # =============================================================================
  # Self Model Accuracy Tests
  # =============================================================================

  describe "process/2 - self model accuracy" do
    test "accuracy is 0 for no ToM models" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert result.self_model_accuracy == 0.0
    end

    test "accuracy is derived from ToM model confidences" do
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Carol, type: :external, name: "Carol"}
        ],
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :Carol, predicate: "knows", value: "facts"},
            confidence: 0.9
          }
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.self_model_accuracy >= 0.0
      assert result.self_model_accuracy <= 1.0
    end
  end

  # =============================================================================
  # Confidence Calculation Tests
  # =============================================================================

  describe "process/2 - confidence calculation" do
    test "confidence is between 0 and 1" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "confidence is 0.5 for no ToM models" do
      {:ok, result} = MetacognitiveEcho.process(%{}, %{})

      assert result.confidence == 0.5
    end

    test "confidence increases with more ToM models" do
      input_few = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Alice, type: :external, name: "Alice"}
        ],
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :Alice, predicate: "thinks", value: "a"},
            confidence: 0.8
          }
        ]
      }

      input_many = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Alice, type: :external, name: "Alice"},
          %{id: :Bob, type: :external, name: "Bob"},
          %{id: :Carol, type: :external, name: "Carol"}
        ],
        beliefs:
          Enum.flat_map([:Alice, :Bob, :Carol], fn agent ->
            Enum.map(1..3, fn i ->
              %{
                id: "b_#{agent}_#{i}",
                content: %{subject: agent, predicate: "thinks", value: "thought #{i}"},
                confidence: 0.9
              }
            end)
          end)
      }

      {:ok, result_few} = MetacognitiveEcho.process(input_few, %{})
      {:ok, result_many} = MetacognitiveEcho.process(input_many, %{})

      assert result_many.confidence >= result_few.confidence
    end
  end

  # =============================================================================
  # Edge Cases and Error Handling
  # =============================================================================

  describe "process/2 - edge cases" do
    test "handles nil context gracefully" do
      {:ok, result} = MetacognitiveEcho.process(%{beliefs: []}, nil)

      assert is_map(result)
    end

    test "handles beliefs with missing content" do
      input = %{
        beliefs: [
          %{id: "b1"},
          %{id: "b2", content: nil}
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert is_map(result)
    end

    test "handles agents with nil id value" do
      # Note: Agents must have an id key, but nil value is handled
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: nil, type: :external, name: "Unknown"}
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert is_map(result)
    end

    test "handles very large belief sets" do
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :tester, type: :external, name: "Tester"}
        ],
        beliefs:
          Enum.map(1..500, fn i ->
            %{
              id: "b#{i}",
              content: %{subject: :tester, predicate: "thinks", value: "thought #{i}"},
              confidence: 0.5
            }
          end)
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert is_map(result)
      assert length(result.tom_models) > 0
    end

    test "handles empty agents list" do
      input = %{
        agents: [],
        beliefs: [%{id: "b1", content: %{subject: :someone, predicate: "thinks", value: "x"}}]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert is_map(result)
    end

    test "handles beliefs with binary value mentioning agents" do
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Alice, type: :external, name: "Alice"}
        ],
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :someone, predicate: "mentions", value: "Alice knows things"},
            confidence: 0.7
          }
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert is_map(result)
    end

    test "handles deeply recursive context" do
      input = %{
        previous_output: %{
          beliefs: [%{id: "b1", content: %{subject: :self}}],
          agents: [%{id: :self, type: :self, name: "Self"}],
          tom_models: [%{id: "tom1", modeler: :self, target: :other, depth: 3}]
        }
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert is_map(result)
    end
  end

  # =============================================================================
  # Integration-style Tests
  # =============================================================================

  describe "process/2 - integration scenarios" do
    test "full recursive ToM scenario" do
      # Scenario: Self thinking about what Alice thinks about what Self thinks
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Alice, type: :external, name: "Alice"}
        ],
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :self, predicate: "believes", value: "I am conscious"},
            confidence: 0.95
          },
          %{
            id: "b2",
            content: %{subject: :Alice, predicate: "thinks", value: "Self is aware"},
            confidence: 0.8
          },
          %{
            id: "b3",
            content: %{subject: :Alice, predicate: "believes", value: "Self knows about self"},
            confidence: 0.75
          }
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.recursion_depth >= 1
      assert length(result.tom_models) >= 1
      assert length(result.self_in_other_models) >= 1
      assert result.monitoring_active == true
    end

    test "multi-agent perspective scenario" do
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :Alice, type: :external, name: "Alice"},
          %{id: :Bob, type: :external, name: "Bob"},
          %{id: :Carol, type: :external, name: "Carol"}
        ],
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :Alice, predicate: "believes", value: "Bob trusts Carol"},
            confidence: 0.8
          },
          %{
            id: "b2",
            content: %{subject: :Bob, predicate: "thinks", value: "Carol knows Alice"},
            confidence: 0.75
          },
          %{
            id: "b3",
            content: %{subject: :Carol, predicate: "assumes", value: "Alice understands"},
            confidence: 0.7
          }
        ]
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.metadata.agent_count == 4
      assert result.perspective_count >= 3
    end

    test "meta-cognitive complexity scenario" do
      input = %{
        agents: [
          %{id: :self, type: :self, name: "Self"},
          %{id: :observer, type: :external, name: "Observer"}
        ],
        beliefs:
          Enum.map(1..50, fn i ->
            %{
              id: "meta#{i}",
              type: :meta,
              content: %{subject: :self, predicate: "meta-reflects", value: "level #{i}"},
              confidence: 0.5
            }
          end)
      }

      {:ok, result} = MetacognitiveEcho.process(input, %{})

      assert result.cognitive_load in [:medium, :high]
      assert is_float(result.confidence)
    end
  end
end
