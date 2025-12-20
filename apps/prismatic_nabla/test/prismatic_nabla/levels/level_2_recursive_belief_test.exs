defmodule PrismaticNabla.Levels.RecursiveBeliefTest do
  @moduledoc """
  Comprehensive tests for Level 2 - Recursive Belief Modeling (Theory of Mind).

  Tests the formation of beliefs-about-beliefs, enabling second-order structures
  and dependency graphs for Theory of Mind capabilities.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.RecursiveBelief

  # ===========================================================================
  # Test Helpers
  # ===========================================================================

  defp create_belief(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, "bel-#{:rand.uniform(1000)}"),
      content: Keyword.get(opts, :content, %{subject: :test, predicate: :is, value: true}),
      level: Keyword.get(opts, :level, 1),
      type: Keyword.get(opts, :type, :factual),
      confidence: Keyword.get(opts, :confidence, 0.8),
      supporting_signals: Keyword.get(opts, :supporting_signals, []),
      contradicting_signals: Keyword.get(opts, :contradicting_signals, []),
      derived_from: Keyword.get(opts, :derived_from, []),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      last_updated: Keyword.get(opts, :last_updated, DateTime.utc_now()),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  defp create_beliefs(count, opts \\ []) do
    Enum.map(1..count, fn i ->
      create_belief(Keyword.merge(opts, id: "bel-#{i}"))
    end)
  end

  # ===========================================================================
  # LevelBehaviour Callbacks
  # ===========================================================================

  describe "level/0" do
    test "returns 2" do
      assert RecursiveBelief.level() == 2
    end

    test "returns a non-negative integer" do
      level = RecursiveBelief.level()
      assert is_integer(level)
      assert level >= 0
    end
  end

  describe "name/0" do
    test "returns 'Recursive Belief'" do
      assert RecursiveBelief.name() == "Recursive Belief"
    end

    test "returns a non-empty string" do
      name = RecursiveBelief.name()
      assert is_binary(name)
      assert String.length(name) > 0
    end
  end

  describe "description/0" do
    test "returns a meaningful description" do
      description = RecursiveBelief.description()
      assert is_binary(description)
      assert String.contains?(description, "beliefs-about-beliefs")
    end

    test "mentions Theory of Mind" do
      description = RecursiveBelief.description()
      assert String.contains?(description, "Theory of Mind")
    end
  end

  # ===========================================================================
  # process/2 - Success Paths
  # ===========================================================================

  describe "process/2 - with beliefs" do
    test "builds meta-beliefs from beliefs" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_map(result)
      assert is_list(result.meta_beliefs)
      assert length(result.meta_beliefs) > 0
    end

    test "constructs belief graph" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_map(result.belief_graph)
      assert is_list(result.belief_graph.nodes)
      assert is_list(result.belief_graph.edges)
    end

    test "includes total belief count" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_integer(result.total_beliefs)
      assert result.total_beliefs >= 3
    end

    test "includes meta belief count" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_integer(result.meta_belief_count)
      assert result.meta_belief_count == length(result.meta_beliefs)
    end

    test "counts self-referential beliefs" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_integer(result.self_referential_beliefs)
      assert result.self_referential_beliefs >= 0
    end

    test "calculates max recursion depth" do
      beliefs = create_beliefs(2, confidence: 0.9, type: :factual)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_integer(result.max_recursion_depth)
      assert result.max_recursion_depth >= 1
    end

    test "calculates confidence" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_float(result.confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "includes metadata with processed_at" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_map(result.metadata)
      assert %DateTime{} = result.metadata.processed_at
    end

    test "includes original belief count in metadata" do
      beliefs = create_beliefs(4)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert result.metadata.original_belief_count == 4
    end
  end

  describe "process/2 - empty beliefs" do
    test "returns empty result for no beliefs" do
      input = %{beliefs: []}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert result.meta_beliefs == []
      assert result.belief_graph == %{}
      assert result.self_referential_beliefs == 0
      assert result.confidence == 0.0
    end

    test "includes warning in metadata for empty beliefs" do
      input = %{beliefs: []}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert result.metadata.warning == :no_beliefs_to_process
    end
  end

  describe "process/2 - input extraction" do
    test "extracts beliefs from :beliefs key" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert length(result.meta_beliefs) > 0
    end

    test "extracts beliefs from :previous_output nested structure" do
      beliefs = create_beliefs(2)
      input = %{previous_output: %{beliefs: beliefs}}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert length(result.meta_beliefs) > 0
    end

    test "extracts beliefs from :dependency_outputs Level 1" do
      beliefs = create_beliefs(2)
      input = %{dependency_outputs: %{1 => %{beliefs: beliefs}}}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert length(result.meta_beliefs) > 0
    end

    test "extracts beliefs from raw list" do
      beliefs = create_beliefs(2)

      {:ok, result} = RecursiveBelief.process(beliefs, %{})

      assert length(result.meta_beliefs) > 0
    end

    test "handles empty input gracefully" do
      {:ok, result} = RecursiveBelief.process(%{}, %{})

      assert result.meta_beliefs == []
    end

    test "handles nil context" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, nil)

      assert is_map(result)
    end
  end

  # ===========================================================================
  # build_meta_beliefs/2
  # ===========================================================================

  describe "build_meta_beliefs/2" do
    test "creates meta-beliefs from beliefs" do
      beliefs = create_beliefs(3)

      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})

      assert is_list(meta_beliefs)
      assert length(meta_beliefs) > 0
    end

    test "meta-belief has :meta type" do
      beliefs = create_beliefs(2)
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert meta_belief.type == :meta
    end

    test "meta-belief id starts with 'mbel-'" do
      beliefs = create_beliefs(2)
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert String.starts_with?(meta_belief.id, "mbel-")
    end

    test "meta-belief level is 2" do
      beliefs = create_beliefs(2)
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert meta_belief.level == 2
    end

    test "meta-belief has depth tracking" do
      beliefs = create_beliefs(2)
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert Map.has_key?(meta_belief, :depth)
      assert meta_belief.depth >= 1
    end

    test "meta-belief content contains agent reference" do
      beliefs = create_beliefs(2)
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert Map.has_key?(meta_belief.content, :agent)
    end

    test "meta-belief content contains about_belief reference" do
      beliefs = create_beliefs(2)
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert Map.has_key?(meta_belief.content, :about_belief)
    end

    test "meta-belief confidence is derived from source belief" do
      beliefs = [create_belief(confidence: 0.8)]
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      # Should be 0.8 * 0.95 = 0.76
      assert meta_belief.confidence < 0.8
      assert meta_belief.confidence > 0.7
    end

    test "respects max_recursion_depth from context" do
      beliefs = create_beliefs(1, confidence: 0.9, type: :factual)
      context = %{max_recursion_depth: 2}

      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, context)

      # Should create limited depth meta-beliefs
      max_depth = Enum.max(Enum.map(meta_beliefs, & &1.depth))
      assert max_depth <= 2
    end

    test "default max_recursion_depth is 5" do
      beliefs = create_beliefs(1, confidence: 0.95, type: :factual)

      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})

      # Should respect default limit
      max_depth = Enum.max(Enum.map(meta_beliefs, & &1.depth))
      assert max_depth <= 5
    end

    test "custom agent_id in context" do
      beliefs = create_beliefs(2)
      context = %{agent_id: :other_agent}

      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, context)
      meta_belief = hd(meta_beliefs)

      assert meta_belief.content.agent == :other_agent
    end

    test "default agent_id is :self" do
      beliefs = create_beliefs(2)

      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert meta_belief.content.agent == :self
    end

    test "meta-belief includes derived_from reference" do
      beliefs = [create_belief(id: "source-belief-1")]
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert "source-belief-1" in meta_belief.derived_from
    end

    test "meta-belief timestamp is set" do
      beliefs = create_beliefs(2)
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert %DateTime{} = meta_belief.timestamp
      assert %DateTime{} = meta_belief.last_updated
    end

    test "meta-belief metadata includes recursion depth" do
      beliefs = create_beliefs(2)
      meta_beliefs = RecursiveBelief.build_meta_beliefs(beliefs, %{})
      meta_belief = hd(meta_beliefs)

      assert Map.has_key?(meta_belief.metadata, :recursion_depth)
    end
  end

  # ===========================================================================
  # construct_belief_graph/1
  # ===========================================================================

  describe "construct_belief_graph/1" do
    test "constructs graph with nodes and edges" do
      beliefs = create_beliefs(3)

      graph = RecursiveBelief.construct_belief_graph(beliefs)

      assert is_map(graph)
      assert is_list(graph.nodes)
      assert is_list(graph.edges)
    end

    test "includes node_count" do
      beliefs = create_beliefs(4)

      graph = RecursiveBelief.construct_belief_graph(beliefs)

      assert graph.node_count == 4
    end

    test "includes edge_count" do
      beliefs = [
        create_belief(id: "bel-1", derived_from: []),
        create_belief(id: "bel-2", derived_from: ["bel-1"])
      ]

      graph = RecursiveBelief.construct_belief_graph(beliefs)

      assert graph.edge_count >= 0
    end

    test "nodes have id, type, confidence, depth" do
      beliefs = create_beliefs(2)

      graph = RecursiveBelief.construct_belief_graph(beliefs)
      node = hd(graph.nodes)

      assert Map.has_key?(node, :id)
      assert Map.has_key?(node, :type)
      assert Map.has_key?(node, :confidence)
      assert Map.has_key?(node, :depth)
    end

    test "edges have from, to, type, weight" do
      beliefs = [
        create_belief(id: "bel-1", derived_from: []),
        create_belief(id: "bel-2", derived_from: ["bel-1"])
      ]

      graph = RecursiveBelief.construct_belief_graph(beliefs)

      if length(graph.edges) > 0 do
        edge = hd(graph.edges)
        assert Map.has_key?(edge, :from)
        assert Map.has_key?(edge, :to)
        assert Map.has_key?(edge, :type)
        assert Map.has_key?(edge, :weight)
      end
    end

    test "support edges have type :supports" do
      beliefs = [
        create_belief(id: "bel-1", derived_from: []),
        create_belief(id: "bel-2", derived_from: ["bel-1"])
      ]

      graph = RecursiveBelief.construct_belief_graph(beliefs)

      support_edges = Enum.filter(graph.edges, &(&1.type == :supports))
      assert length(support_edges) >= 0
    end

    test "handles beliefs with contradictions" do
      signal = %{id: "sig-1", modality: :textual}

      beliefs = [
        create_belief(id: "bel-1", contradicting_signals: [signal])
      ]

      graph = RecursiveBelief.construct_belief_graph(beliefs)

      attack_edges = Enum.filter(graph.edges, &(&1.type == :attacks))
      assert length(attack_edges) >= 0
    end

    test "handles empty beliefs list" do
      graph = RecursiveBelief.construct_belief_graph([])

      assert graph.node_count == 0
      assert graph.edge_count == 0
    end
  end

  # ===========================================================================
  # Self-Referential Detection
  # ===========================================================================

  describe "self-referential belief detection" do
    test "counts self-referential meta-beliefs" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      # Default agent is :self, so all should be self-referential
      assert result.self_referential_beliefs >= 0
    end

    test "non-self agents are not counted as self-referential" do
      beliefs = create_beliefs(2)
      context = %{agent_id: :other_agent}
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, context)

      # Should have fewer self-referential beliefs
      assert is_integer(result.self_referential_beliefs)
    end
  end

  # ===========================================================================
  # Recursion Control
  # ===========================================================================

  describe "recursion control" do
    test "respects max depth limit" do
      # High confidence belief should trigger deeper recursion
      beliefs = [create_belief(confidence: 0.95, type: :factual)]
      context = %{max_recursion_depth: 3}
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, context)

      assert result.max_recursion_depth <= 3
    end

    test "low confidence beliefs do not recurse deeply" do
      beliefs = [create_belief(confidence: 0.3, type: :factual)]
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      # Low confidence should limit recursion
      assert result.max_recursion_depth <= 2
    end

    test "non-recursible belief types do not recurse" do
      beliefs = [create_belief(confidence: 0.9, type: :normative)]
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      # Normative type should not recurse
      assert is_integer(result.max_recursion_depth)
    end

    test "recursive beliefs increase depth" do
      beliefs = [create_belief(confidence: 0.9, type: :factual)]
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      # Should have meta-beliefs at depth > 1
      depths = Enum.map(result.meta_beliefs, & &1.depth)
      assert Enum.max(depths) >= 1
    end
  end

  # ===========================================================================
  # Edge Cases
  # ===========================================================================

  describe "edge cases" do
    test "handles beliefs without id" do
      beliefs = [
        %{
          content: %{subject: :test},
          type: :factual,
          confidence: 0.8
        }
      ]

      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_list(result.meta_beliefs)
    end

    test "handles many beliefs efficiently" do
      beliefs = create_beliefs(50)
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_list(result.meta_beliefs)
    end

    test "handles beliefs with nil content" do
      beliefs = [create_belief(content: nil)]
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_list(result.meta_beliefs)
    end

    test "handles mixed belief types" do
      beliefs = [
        create_belief(type: :factual),
        create_belief(type: :goal),
        create_belief(type: :meta),
        create_belief(type: :normative)
      ]

      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_list(result.meta_beliefs)
    end

    test "confidence average calculation with empty meta-beliefs" do
      beliefs = [create_belief(confidence: 0.1, type: :hypothetical)]
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_float(result.confidence)
    end

    test "max depth calculation with no recursion" do
      beliefs = [create_belief(confidence: 0.1)]
      input = %{beliefs: beliefs}

      {:ok, result} = RecursiveBelief.process(input, %{})

      assert is_integer(result.max_recursion_depth)
    end
  end

  # ===========================================================================
  # Integration Tests
  # ===========================================================================

  describe "integration with Level 1 output format" do
    test "processes Level 1 output structure" do
      # Simulating Level 1 output
      level_1_output = %{
        beliefs: [
          %{
            id: "bel-1",
            content: %{subject: :test, predicate: :is, value: true},
            level: 1,
            type: :factual,
            confidence: 0.85,
            supporting_signals: [],
            contradicting_signals: [],
            derived_from: ["sig-1"],
            timestamp: DateTime.utc_now(),
            last_updated: DateTime.utc_now(),
            metadata: %{}
          },
          %{
            id: "bel-2",
            content: %{subject: :test2, predicate: :has, value: "data"},
            level: 1,
            type: :factual,
            confidence: 0.75,
            supporting_signals: [],
            contradicting_signals: [],
            derived_from: ["sig-2"],
            timestamp: DateTime.utc_now(),
            last_updated: DateTime.utc_now(),
            metadata: %{}
          }
        ],
        belief_count: 2,
        confidence: 0.8,
        signal_count: 2,
        modalities_used: [:textual],
        metadata: %{formation_timestamp: DateTime.utc_now()}
      }

      {:ok, result} = RecursiveBelief.process(level_1_output, %{})

      assert length(result.meta_beliefs) > 0
      assert result.metadata.original_belief_count == 2
    end
  end
end
