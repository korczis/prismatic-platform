defmodule EpRun.IrTest do
  @moduledoc """
  Comprehensive test suite for IR (Intermediate Representation) modules.

  Tests the epistemic reasoning graph structures:
  - IRNode.V1: Individual nodes in the reasoning graph
  - IREdge.V1: Directed edges between nodes
  - IR.V1: Complete graphs with integrity validation
  """
  use ExUnit.Case, async: true
  doctest IRNode.V1
  doctest IREdge.V1
  doctest IR.V1

  alias IR.V1, as: IR
  alias IREdge.V1, as: IREdge
  alias IRNode.V1, as: IRNode

  # =============================================================================
  # Tests for IRNode.V1
  # =============================================================================

  describe "IRNode.V1.new/1 with valid inputs" do
    test "creates node with all required fields" do
      attrs = %{
        id: "node_001",
        kind: :query,
        text: "What is the capital of France?"
      }

      assert {:ok, node} = IRNode.new(attrs)
      assert node.id == "node_001"
      assert node.kind == :query
      assert node.text == "What is the capital of France?"
      assert node.meta == %{}
    end

    test "creates node with optional meta" do
      attrs = %{
        id: "node_001",
        kind: :evidence,
        text: "Paris is the capital",
        meta: %{source: "wikipedia", confidence: 0.95}
      }

      assert {:ok, node} = IRNode.new(attrs)
      assert node.meta == %{source: "wikipedia", confidence: 0.95}
    end

    test "creates nodes for all valid kinds" do
      kinds = [:query, :evidence, :synthesis]

      Enum.each(kinds, fn kind ->
        attrs = %{id: "node_#{kind}", kind: kind, text: "Test text"}
        assert {:ok, node} = IRNode.new(attrs)
        assert node.kind == kind
      end)
    end
  end

  describe "IRNode.V1.new/1 with invalid id" do
    test "rejects empty id" do
      attrs = %{id: "", kind: :query, text: "test"}
      assert {:error, {:invalid, :id, :empty}} = IRNode.new(attrs)
    end

    test "rejects non-binary id" do
      attrs = %{id: 123, kind: :query, text: "test"}
      assert {:error, {:invalid, :id, :not_binary}} = IRNode.new(attrs)
    end

    test "rejects nil id" do
      attrs = %{id: nil, kind: :query, text: "test"}
      assert {:error, {:invalid, :id, :not_binary}} = IRNode.new(attrs)
    end

    test "rejects missing id" do
      attrs = %{kind: :query, text: "test"}
      assert {:error, {:invalid, :id, :missing}} = IRNode.new(attrs)
    end
  end

  describe "IRNode.V1.new/1 with invalid kind" do
    test "rejects unsupported kind" do
      attrs = %{id: "test", kind: :invalid, text: "test"}
      assert {:error, {:invalid, :kind, :unsupported}} = IRNode.new(attrs)
    end

    test "rejects string kind" do
      attrs = %{id: "test", kind: "query", text: "test"}
      assert {:error, {:invalid, :kind, :not_atom}} = IRNode.new(attrs)
    end

    test "rejects nil kind" do
      attrs = %{id: "test", kind: nil, text: "test"}
      assert {:error, {:invalid, :kind, :unsupported}} = IRNode.new(attrs)
    end

    test "rejects missing kind" do
      attrs = %{id: "test", text: "test"}
      assert {:error, {:invalid, :kind, :missing}} = IRNode.new(attrs)
    end
  end

  describe "IRNode.V1.new/1 with invalid text" do
    test "rejects empty text" do
      attrs = %{id: "test", kind: :query, text: ""}
      assert {:error, {:invalid, :text, :empty}} = IRNode.new(attrs)
    end

    test "rejects non-binary text" do
      attrs = %{id: "test", kind: :query, text: 123}
      assert {:error, {:invalid, :text, :not_binary}} = IRNode.new(attrs)
    end

    test "rejects nil text" do
      attrs = %{id: "test", kind: :query, text: nil}
      assert {:error, {:invalid, :text, :not_binary}} = IRNode.new(attrs)
    end

    test "rejects missing text" do
      attrs = %{id: "test", kind: :query}
      assert {:error, {:invalid, :text, :missing}} = IRNode.new(attrs)
    end
  end

  describe "IRNode.V1.new/1 with invalid meta" do
    test "rejects non-map meta" do
      attrs = %{id: "test", kind: :query, text: "test", meta: "not a map"}
      assert {:error, {:invalid, :meta, :not_map}} = IRNode.new(attrs)
    end

    test "rejects list meta" do
      attrs = %{id: "test", kind: :query, text: "test", meta: [key: "value"]}
      assert {:error, {:invalid, :meta, :not_map}} = IRNode.new(attrs)
    end
  end

  describe "IRNode.V1.new/1 with non-map input" do
    test "rejects list input" do
      assert {:error, {:invalid, :attrs, :not_map}} =
               IRNode.new([id: "test", kind: :query, text: "test"])
    end

    test "rejects nil input" do
      assert {:error, {:invalid, :attrs, :not_map}} = IRNode.new(nil)
    end
  end

  # =============================================================================
  # Tests for IREdge.V1
  # =============================================================================

  describe "IREdge.V1.new/1 with valid inputs" do
    test "creates edge with all required fields" do
      attrs = %{from: "node_001", to: "node_002", kind: :supports}

      assert {:ok, edge} = IREdge.new(attrs)
      assert edge.from == "node_001"
      assert edge.to == "node_002"
      assert edge.kind == :supports
    end

    test "creates edges for all valid kinds" do
      kinds = [:supports, :contradicts, :derives]

      Enum.each(kinds, fn kind ->
        attrs = %{from: "n1", to: "n2", kind: kind}
        assert {:ok, edge} = IREdge.new(attrs)
        assert edge.kind == kind
      end)
    end
  end

  describe "IREdge.V1.new/1 with self-loop" do
    test "rejects self-loop" do
      attrs = %{from: "node_001", to: "node_001", kind: :supports}
      assert {:error, {:invalid, :edge, :self_loop}} = IREdge.new(attrs)
    end
  end

  describe "IREdge.V1.new/1 with invalid from" do
    test "rejects empty from" do
      attrs = %{from: "", to: "node_002", kind: :supports}
      assert {:error, {:invalid, :from, :empty}} = IREdge.new(attrs)
    end

    test "rejects non-binary from" do
      attrs = %{from: 123, to: "node_002", kind: :supports}
      assert {:error, {:invalid, :from, :not_binary}} = IREdge.new(attrs)
    end

    test "rejects missing from" do
      attrs = %{to: "node_002", kind: :supports}
      assert {:error, {:invalid, :from, :missing}} = IREdge.new(attrs)
    end
  end

  describe "IREdge.V1.new/1 with invalid to" do
    test "rejects empty to" do
      attrs = %{from: "node_001", to: "", kind: :supports}
      assert {:error, {:invalid, :to, :empty}} = IREdge.new(attrs)
    end

    test "rejects non-binary to" do
      attrs = %{from: "node_001", to: 123, kind: :supports}
      assert {:error, {:invalid, :to, :not_binary}} = IREdge.new(attrs)
    end

    test "rejects missing to" do
      attrs = %{from: "node_001", kind: :supports}
      assert {:error, {:invalid, :to, :missing}} = IREdge.new(attrs)
    end
  end

  describe "IREdge.V1.new/1 with invalid kind" do
    test "rejects unsupported kind" do
      attrs = %{from: "test", to: "test2", kind: :invalid}
      assert {:error, {:invalid, :kind, :unsupported}} = IREdge.new(attrs)
    end

    test "rejects string kind" do
      attrs = %{from: "test", to: "test2", kind: "supports"}
      assert {:error, {:invalid, :kind, :not_atom}} = IREdge.new(attrs)
    end

    test "rejects missing kind" do
      attrs = %{from: "test", to: "test2"}
      assert {:error, {:invalid, :kind, :missing}} = IREdge.new(attrs)
    end
  end

  describe "IREdge.V1.new/1 with non-map input" do
    test "rejects list input" do
      assert {:error, {:invalid, :attrs, :not_map}} =
               IREdge.new([from: "n1", to: "n2", kind: :supports])
    end

    test "rejects nil input" do
      assert {:error, {:invalid, :attrs, :not_map}} = IREdge.new(nil)
    end
  end

  # =============================================================================
  # Tests for IR.V1
  # =============================================================================

  describe "IR.V1.new/2 with valid inputs" do
    test "creates empty graph" do
      assert {:ok, ir} = IR.new([], [])
      assert ir.nodes == []
      assert ir.edges == []
    end

    test "creates graph with nodes only" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})

      assert {:ok, ir} = IR.new([node1, node2], [])
      assert length(ir.nodes) == 2
      assert ir.edges == []
    end

    test "creates graph with nodes and edges" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, edge1} = IREdge.new(%{from: "n1", to: "n2", kind: :supports})

      assert {:ok, ir} = IR.new([node1, node2], [edge1])
      assert length(ir.nodes) == 2
      assert length(ir.edges) == 1
    end

    test "creates complex acyclic graph" do
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, n3} = IRNode.new(%{id: "n3", kind: :evidence, text: "E2"})
      {:ok, n4} = IRNode.new(%{id: "n4", kind: :synthesis, text: "S1"})

      {:ok, e1} = IREdge.new(%{from: "n1", to: "n2", kind: :derives})
      {:ok, e2} = IREdge.new(%{from: "n1", to: "n3", kind: :derives})
      {:ok, e3} = IREdge.new(%{from: "n2", to: "n4", kind: :supports})
      {:ok, e4} = IREdge.new(%{from: "n3", to: "n4", kind: :supports})

      assert {:ok, ir} = IR.new([n1, n2, n3, n4], [e1, e2, e3, e4])
      assert length(ir.nodes) == 4
      assert length(ir.edges) == 4
    end
  end

  describe "IR.V1.new/2 with dangling edges" do
    test "rejects edge with missing from node" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, edge1} = IREdge.new(%{from: "n1", to: "n_missing", kind: :supports})

      assert {:error, {:invalid, :edges, :dangling}} = IR.new([node1], [edge1])
    end

    test "rejects edge with missing to node" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, edge1} = IREdge.new(%{from: "n_missing", to: "n1", kind: :supports})

      assert {:error, {:invalid, :edges, :dangling}} = IR.new([node1], [edge1])
    end

    test "rejects edge with both endpoints missing" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, edge1} = IREdge.new(%{from: "missing1", to: "missing2", kind: :supports})

      assert {:error, {:invalid, :edges, :dangling}} = IR.new([node1], [edge1])
    end
  end

  describe "IR.V1.new/2 with duplicate node IDs" do
    test "rejects duplicate node IDs" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n1", kind: :evidence, text: "E1"})

      assert {:error, {:invalid, :nodes, :duplicate_ids}} = IR.new([node1, node2], [])
    end
  end

  describe "IR.V1.new/2 with cycles" do
    test "rejects simple cycle (A -> B -> A)" do
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})

      {:ok, e1} = IREdge.new(%{from: "n1", to: "n2", kind: :derives})
      {:ok, e2} = IREdge.new(%{from: "n2", to: "n1", kind: :supports})

      assert {:error, :invariant_violation} = IR.new([n1, n2], [e1, e2])
    end

    test "rejects longer cycle (A -> B -> C -> A)" do
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, n3} = IRNode.new(%{id: "n3", kind: :synthesis, text: "S1"})

      {:ok, e1} = IREdge.new(%{from: "n1", to: "n2", kind: :derives})
      {:ok, e2} = IREdge.new(%{from: "n2", to: "n3", kind: :supports})
      {:ok, e3} = IREdge.new(%{from: "n3", to: "n1", kind: :contradicts})

      assert {:error, :invariant_violation} = IR.new([n1, n2, n3], [e1, e2, e3])
    end
  end

  describe "IR.V1.new/2 with invalid node types" do
    test "rejects non-IRNode structs in nodes list" do
      assert {:error, {:invalid, :nodes, :invalid_node_type}} =
               IR.new([%{id: "n1", kind: :query, text: "Q1"}], [])
    end

    test "rejects mixed valid and invalid nodes" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})

      assert {:error, {:invalid, :nodes, :invalid_node_type}} =
               IR.new([node1, %{id: "n2", kind: :evidence, text: "E1"}], [])
    end
  end

  describe "IR.V1.new/2 with invalid edge types" do
    test "rejects non-IREdge structs in edges list" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})

      assert {:error, {:invalid, :edges, :invalid_edge_type}} =
               IR.new([node1, node2], [%{from: "n1", to: "n2", kind: :supports}])
    end
  end

  describe "IR.V1.new/2 with non-list inputs" do
    test "rejects non-list nodes" do
      assert {:error, {:invalid, :ir, :invalid_structure}} = IR.new("not a list", [])
    end

    test "rejects non-list edges" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      assert {:error, {:invalid, :ir, :invalid_structure}} = IR.new([node1], "not a list")
    end

    test "rejects nil inputs" do
      assert {:error, {:invalid, :ir, :invalid_structure}} = IR.new(nil, nil)
    end
  end

  # =============================================================================
  # Tests for IR.V1.node_ids/1
  # =============================================================================

  describe "IR.V1.node_ids/1" do
    test "returns empty list for empty graph" do
      {:ok, ir} = IR.new([], [])
      assert IR.node_ids(ir) == []
    end

    test "returns all node IDs" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, ir} = IR.new([node1, node2], [])

      assert IR.node_ids(ir) == ["n1", "n2"]
    end

    test "preserves insertion order" do
      {:ok, n1} = IRNode.new(%{id: "c", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "a", kind: :evidence, text: "E1"})
      {:ok, n3} = IRNode.new(%{id: "b", kind: :synthesis, text: "S1"})
      {:ok, ir} = IR.new([n1, n2, n3], [])

      assert IR.node_ids(ir) == ["c", "a", "b"]
    end
  end

  # =============================================================================
  # Tests for IR.V1.find_node/2
  # =============================================================================

  describe "IR.V1.find_node/2" do
    test "finds existing node" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, ir} = IR.new([node1], [])

      assert {:ok, found} = IR.find_node(ir, "n1")
      assert found.id == "n1"
      assert found.kind == :query
    end

    test "returns error for missing node" do
      {:ok, ir} = IR.new([], [])
      assert {:error, :not_found} = IR.find_node(ir, "missing")
    end

    test "finds correct node among multiple" do
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, n3} = IRNode.new(%{id: "n3", kind: :synthesis, text: "S1"})
      {:ok, ir} = IR.new([n1, n2, n3], [])

      assert {:ok, found} = IR.find_node(ir, "n2")
      assert found.id == "n2"
      assert found.kind == :evidence
    end
  end

  # =============================================================================
  # Integration tests
  # =============================================================================

  describe "integration tests" do
    test "builds and queries complex epistemic graph" do
      # Build a knowledge graph:
      # Query -> Evidence1 -> Synthesis
      # Query -> Evidence2 -> Synthesis
      # Evidence1 contradicts Evidence2

      {:ok, query} = IRNode.new(%{id: "q1", kind: :query, text: "What is X?"})
      {:ok, ev1} = IRNode.new(%{id: "ev1", kind: :evidence, text: "X is A", meta: %{source: "paper1"}})
      {:ok, ev2} = IRNode.new(%{id: "ev2", kind: :evidence, text: "X is B", meta: %{source: "paper2"}})
      {:ok, synth} = IRNode.new(%{id: "s1", kind: :synthesis, text: "X is probably A"})

      {:ok, e1} = IREdge.new(%{from: "q1", to: "ev1", kind: :derives})
      {:ok, e2} = IREdge.new(%{from: "q1", to: "ev2", kind: :derives})
      {:ok, e3} = IREdge.new(%{from: "ev1", to: "s1", kind: :supports})
      {:ok, e4} = IREdge.new(%{from: "ev2", to: "s1", kind: :contradicts})

      # Create the graph (no cycle)
      {:ok, ir} = IR.new([query, ev1, ev2, synth], [e1, e2, e3, e4])

      # Verify structure
      assert length(ir.nodes) == 4
      assert length(ir.edges) == 4
      assert IR.node_ids(ir) == ["q1", "ev1", "ev2", "s1"]

      # Query specific nodes
      assert {:ok, found_synth} = IR.find_node(ir, "s1")
      assert found_synth.kind == :synthesis

      # Query non-existent node
      assert {:error, :not_found} = IR.find_node(ir, "missing")
    end

    test "linear chain is valid" do
      # Create linear chain: A -> B -> C -> D
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, n3} = IRNode.new(%{id: "n3", kind: :evidence, text: "E2"})
      {:ok, n4} = IRNode.new(%{id: "n4", kind: :synthesis, text: "S1"})

      {:ok, e1} = IREdge.new(%{from: "n1", to: "n2", kind: :derives})
      {:ok, e2} = IREdge.new(%{from: "n2", to: "n3", kind: :supports})
      {:ok, e3} = IREdge.new(%{from: "n3", to: "n4", kind: :derives})

      assert {:ok, _ir} = IR.new([n1, n2, n3, n4], [e1, e2, e3])
    end

    test "diamond pattern is valid (no cycle)" do
      # Create diamond: A -> B, A -> C, B -> D, C -> D
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, n3} = IRNode.new(%{id: "n3", kind: :evidence, text: "E2"})
      {:ok, n4} = IRNode.new(%{id: "n4", kind: :synthesis, text: "S1"})

      {:ok, e1} = IREdge.new(%{from: "n1", to: "n2", kind: :derives})
      {:ok, e2} = IREdge.new(%{from: "n1", to: "n3", kind: :derives})
      {:ok, e3} = IREdge.new(%{from: "n2", to: "n4", kind: :supports})
      {:ok, e4} = IREdge.new(%{from: "n3", to: "n4", kind: :supports})

      assert {:ok, _ir} = IR.new([n1, n2, n3, n4], [e1, e2, e3, e4])
    end

    test "disconnected graph is valid" do
      # Two separate subgraphs
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, n3} = IRNode.new(%{id: "n3", kind: :query, text: "Q2"})
      {:ok, n4} = IRNode.new(%{id: "n4", kind: :evidence, text: "E2"})

      {:ok, e1} = IREdge.new(%{from: "n1", to: "n2", kind: :derives})
      {:ok, e2} = IREdge.new(%{from: "n3", to: "n4", kind: :derives})

      assert {:ok, ir} = IR.new([n1, n2, n3, n4], [e1, e2])
      assert length(ir.edges) == 2
    end
  end

  # =============================================================================
  # Property tests
  # =============================================================================

  describe "property tests" do
    test "node_ids returns same count as nodes list" do
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, n3} = IRNode.new(%{id: "n3", kind: :synthesis, text: "S1"})

      {:ok, ir} = IR.new([n1, n2, n3], [])
      assert length(IR.node_ids(ir)) == length(ir.nodes)
    end

    test "find_node succeeds for all node_ids" do
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, ir} = IR.new([n1, n2], [])

      Enum.each(IR.node_ids(ir), fn id ->
        assert {:ok, _node} = IR.find_node(ir, id)
      end)
    end

    test "all valid edge kinds can be used in graphs" do
      kinds = [:supports, :contradicts, :derives]
      {:ok, n1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, n2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})

      Enum.each(kinds, fn kind ->
        {:ok, edge} = IREdge.new(%{from: "n1", to: "n2", kind: kind})
        assert {:ok, _ir} = IR.new([n1, n2], [edge])
      end)
    end

    test "all valid node kinds can be used in graphs" do
      kinds = [:query, :evidence, :synthesis]

      nodes =
        kinds
        |> Enum.with_index()
        |> Enum.map(fn {kind, idx} ->
          {:ok, node} = IRNode.new(%{id: "n#{idx}", kind: kind, text: "Text #{idx}"})
          node
        end)

      assert {:ok, _ir} = IR.new(nodes, [])
    end
  end
end
