defmodule PrismaticClaude.SessionContext.IRGenerator.GraphBuilderTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.IRGenerator.GraphBuilder

  @moduletag :session_ir

  describe "build/2" do
    test "builds graph from simple session sections" do
      sections = %{
        "date" => "2025-11-17",
        "mission" => "Test Mission",
        "agent" => "test-agent",
        "objectives" => "Test objective",
        "actions" => ["Action 1", "Action 2"],
        "files_modified" => ["test.ex"],
        "quality_checks" => ["mix compile"]
      }

      assert {:ok, nodes, edges} = GraphBuilder.build(sections)

      # Should have created nodes
      assert nodes != []
      assert edges != []

      # Should have session_start and session_end
      assert Enum.any?(nodes, &(&1.id == "session_start"))
      assert Enum.any?(nodes, &(&1.id == "session_end"))

      # Should have objective node
      assert Enum.any?(nodes, &String.starts_with?(&1.id, "objective_"))

      # Should have action nodes
      action_nodes = Enum.filter(nodes, &String.starts_with?(&1.id, "action_"))
      assert length(action_nodes) == 2

      # Should have file_change node
      assert Enum.any?(nodes, &String.starts_with?(&1.id, "file_"))

      # Should have quality_check node
      assert Enum.any?(nodes, &String.starts_with?(&1.id, "quality_check_"))
    end

    test "builds graph with multiple objectives" do
      sections = %{
        "objectives" => ["Objective 1", "Objective 2", "Objective 3"]
      }

      assert {:ok, nodes, _edges} = GraphBuilder.build(sections)

      objective_nodes = Enum.filter(nodes, &String.starts_with?(&1.id, "objective_"))
      assert length(objective_nodes) == 3

      # Should have correct indices
      assert Enum.any?(objective_nodes, &(&1.params.index == 1))
      assert Enum.any?(objective_nodes, &(&1.params.index == 2))
      assert Enum.any?(objective_nodes, &(&1.params.index == 3))
    end

    test "builds graph with ticket operations" do
      sections = %{
        "tickets_created" => ["PLAT-001", "PLAT-002"],
        "tickets_completed" => ["PLAT-001"]
      }

      assert {:ok, nodes, _edges} = GraphBuilder.build(sections)

      ticket_create_nodes = Enum.filter(nodes, &String.starts_with?(&1.id, "ticket_create_"))
      ticket_complete_nodes = Enum.filter(nodes, &String.starts_with?(&1.id, "ticket_complete_"))

      assert length(ticket_create_nodes) == 2
      assert length(ticket_complete_nodes) == 1
    end

    test "builds graph with git operations" do
      sections = %{
        "git_commits" => ["feat: Add feature X", "fix: Fix bug Y"],
        "git_push" => true
      }

      assert {:ok, nodes, _edges} = GraphBuilder.build(sections)

      git_commit_nodes = Enum.filter(nodes, &String.starts_with?(&1.id, "git_commit_"))
      git_push_nodes = Enum.filter(nodes, &String.starts_with?(&1.id, "git_push_"))

      assert length(git_commit_nodes) == 2
      assert length(git_push_nodes) == 1
    end

    test "builds graph with squad deployments" do
      sections = %{
        "squad_deployments" => ["ECHO Squad", "QA Squad", "Performance Squad"]
      }

      assert {:ok, nodes, _edges} = GraphBuilder.build(sections)

      squad_nodes = Enum.filter(nodes, &String.starts_with?(&1.id, "squad_deploy_"))
      assert length(squad_nodes) == 3

      # Squad nodes should be aggregate kind
      Enum.each(squad_nodes, fn node ->
        assert node.kind == :aggregate
      end)
    end

    test "builds graph with benchmarks and tests" do
      sections = %{
        "benchmarks" => ["Performance benchmark", "Memory benchmark"],
        "test_runs" => ["Unit tests", "Integration tests"]
      }

      assert {:ok, nodes, _edges} = GraphBuilder.build(sections)

      benchmark_nodes = Enum.filter(nodes, &String.starts_with?(&1.id, "benchmark_"))
      test_run_nodes = Enum.filter(nodes, &String.starts_with?(&1.id, "test_run_"))

      assert length(benchmark_nodes) == 2
      assert length(test_run_nodes) == 2
    end

    test "creates sequence edges between nodes" do
      sections = %{
        "actions" => ["Action 1", "Action 2", "Action 3"]
      }

      assert {:ok, nodes, edges} = GraphBuilder.build(sections)

      # Should have edges connecting nodes sequentially
      assert length(edges) >= length(nodes) - 1

      # All edges should connect existing nodes
      Enum.each(edges, fn edge ->
        assert Enum.any?(nodes, &(&1.id == edge.from))
        assert Enum.any?(nodes, &(&1.id == edge.to))
      end)
    end

    test "handles empty sections gracefully" do
      sections = %{}

      assert {:ok, nodes, edges} = GraphBuilder.build(sections)

      # Should still have session_start and session_end
      assert Enum.any?(nodes, &(&1.id == "session_start"))
      assert Enum.any?(nodes, &(&1.id == "session_end"))

      # Should have at least one edge
      assert edges != []
    end
  end

  describe "extract_node_contexts/1" do
    test "extracts contexts from session sections" do
      sections = %{
        "date" => "2025-11-17",
        "mission" => "Test",
        "objectives" => "Test objective",
        "actions" => ["Action 1"]
      }

      assert {:ok, contexts} = GraphBuilder.extract_node_contexts(sections)

      assert is_list(contexts)
      assert contexts != []

      # Should have session_start context
      assert Enum.any?(contexts, &(&1.id == "session_start"))

      # Should have objective context
      assert Enum.any?(contexts, &String.starts_with?(&1.id, "objective_"))

      # Should have action context
      assert Enum.any?(contexts, &String.starts_with?(&1.id, "action_"))

      # Should have session_end context
      assert Enum.any?(contexts, &(&1.id == "session_end"))
    end

    test "contexts have required fields" do
      sections = %{
        "objectives" => "Test objective"
      }

      assert {:ok, contexts} = GraphBuilder.extract_node_contexts(sections)

      Enum.each(contexts, fn ctx ->
        assert is_binary(ctx.id)
        assert is_atom(ctx.type)
        assert is_map(ctx.data)
      end)
    end
  end

  describe "create_nodes/1" do
    test "creates IR.Node structures from contexts" do
      contexts = [
        %{
          id: "test_node_1",
          type: :action,
          timestamp: nil,
          data: %{description: "Test action"}
        },
        %{
          id: "test_node_2",
          type: :decision,
          timestamp: nil,
          data: %{description: "Test decision"}
        }
      ]

      assert {:ok, nodes} = GraphBuilder.create_nodes(contexts)

      assert length(nodes) == 2

      # Verify IR.Node structure
      Enum.each(nodes, fn node ->
        assert is_struct(node, IR.Node)
        assert is_binary(node.id)
        assert node.kind in [:input, :transform, :side_effect, :decision, :aggregate]
        assert is_binary(node.name)
        assert is_binary(node.op)
        assert is_map(node.params)
        assert is_list(node.inputs)
        assert is_list(node.outputs)
        assert is_map(node.constraints)
        assert is_list(node.tags)
      end)
    end

    test "nodes have correct kinds based on type" do
      contexts = [
        %{id: "n1", type: :session_start, timestamp: nil, data: %{}},
        %{id: "n2", type: :action, timestamp: nil, data: %{}},
        %{id: "n3", type: :decision, timestamp: nil, data: %{}},
        %{id: "n4", type: :git_commit, timestamp: nil, data: %{}},
        %{id: "n5", type: :squad_deploy, timestamp: nil, data: %{}}
      ]

      assert {:ok, nodes} = GraphBuilder.create_nodes(contexts)

      assert Enum.find(nodes, &(&1.id == "n1")).kind == :input
      assert Enum.find(nodes, &(&1.id == "n2")).kind == :transform
      assert Enum.find(nodes, &(&1.id == "n3")).kind == :decision
      assert Enum.find(nodes, &(&1.id == "n4")).kind == :side_effect
      assert Enum.find(nodes, &(&1.id == "n5")).kind == :aggregate
    end

    test "nodes have operations matching their types" do
      contexts = [
        %{id: "n1", type: :session_start, timestamp: nil, data: %{}},
        %{id: "n2", type: :file_change, timestamp: nil, data: %{}}
      ]

      assert {:ok, nodes} = GraphBuilder.create_nodes(contexts)

      assert Enum.find(nodes, &(&1.id == "n1")).op == "session_context.session_start"
      assert Enum.find(nodes, &(&1.id == "n2")).op == "session_context.file_change"
    end
  end

  describe "create_edges/2" do
    test "creates edges between nodes" do
      nodes = [
        IR.Node.new(
          id: "n1",
          kind: :input,
          name: "Node 1",
          op: "op1",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        ),
        IR.Node.new(
          id: "n2",
          kind: :transform,
          name: "Node 2",
          op: "op2",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        ),
        IR.Node.new(
          id: "n3",
          kind: :transform,
          name: "Node 3",
          op: "op3",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        )
      ]

      contexts = [
        %{id: "n1", type: :session_start, timestamp: nil, data: %{}},
        %{id: "n2", type: :action, timestamp: nil, data: %{}},
        %{id: "n3", type: :action, timestamp: nil, data: %{}}
      ]

      assert {:ok, edges} = GraphBuilder.create_edges(nodes, contexts)

      assert is_list(edges)

      # Verify IR.Edge structure
      Enum.each(edges, fn edge ->
        assert is_struct(edge, IR.Edge)
        assert is_binary(edge.from)
        assert is_binary(edge.to)
        assert is_list(edge.artifacts)
        assert edge.kind in [:data, :control]
      end)
    end

    test "edges reference valid nodes" do
      nodes = [
        IR.Node.new(
          id: "n1",
          kind: :input,
          name: "Node 1",
          op: "op1",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        ),
        IR.Node.new(
          id: "n2",
          kind: :transform,
          name: "Node 2",
          op: "op2",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        )
      ]

      contexts = [
        %{id: "n1", type: :session_start, timestamp: nil, data: %{}},
        %{id: "n2", type: :action, timestamp: nil, data: %{}}
      ]

      assert {:ok, edges} = GraphBuilder.create_edges(nodes, contexts)

      # All edge endpoints should reference existing nodes
      node_ids = MapSet.new(nodes, & &1.id)

      Enum.each(edges, fn edge ->
        assert MapSet.member?(node_ids, edge.from)
        assert MapSet.member?(node_ids, edge.to)
      end)
    end
  end

  describe "topological_sort/2" do
    test "sorts nodes in dependency order" do
      nodes = [
        IR.Node.new(
          id: "n1",
          kind: :input,
          name: "Node 1",
          op: "op1",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        ),
        IR.Node.new(
          id: "n2",
          kind: :transform,
          name: "Node 2",
          op: "op2",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        ),
        IR.Node.new(
          id: "n3",
          kind: :transform,
          name: "Node 3",
          op: "op3",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        )
      ]

      edges = [
        IR.Edge.new(from: "n1", to: "n2", artifacts: ["data"], kind: :data),
        IR.Edge.new(from: "n2", to: "n3", artifacts: ["data"], kind: :data)
      ]

      assert {:ok, sorted} = GraphBuilder.topological_sort(nodes, edges)

      assert length(sorted) == 3

      # n1 should come before n2
      n1_idx = Enum.find_index(sorted, &(&1.id == "n1"))
      n2_idx = Enum.find_index(sorted, &(&1.id == "n2"))
      n3_idx = Enum.find_index(sorted, &(&1.id == "n3"))

      assert n1_idx < n2_idx
      assert n2_idx < n3_idx
    end

    test "detects cycles in graph" do
      nodes = [
        IR.Node.new(
          id: "n1",
          kind: :input,
          name: "Node 1",
          op: "op1",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        ),
        IR.Node.new(
          id: "n2",
          kind: :transform,
          name: "Node 2",
          op: "op2",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        )
      ]

      # Create cycle: n1 → n2 → n1
      edges = [
        IR.Edge.new(from: "n1", to: "n2", artifacts: ["data"], kind: :data),
        IR.Edge.new(from: "n2", to: "n1", artifacts: ["data"], kind: :data)
      ]

      assert {:error, :graph_contains_cycle} = GraphBuilder.topological_sort(nodes, edges)
    end

    test "handles disconnected nodes" do
      nodes = [
        IR.Node.new(
          id: "n1",
          kind: :input,
          name: "Node 1",
          op: "op1",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        ),
        IR.Node.new(
          id: "n2",
          kind: :transform,
          name: "Node 2",
          op: "op2",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        ),
        IR.Node.new(
          id: "n3",
          kind: :transform,
          name: "Node 3",
          op: "op3",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        )
      ]

      # Only connect n1 and n2, leave n3 disconnected
      edges = [
        IR.Edge.new(from: "n1", to: "n2", artifacts: ["data"], kind: :data)
      ]

      assert {:ok, sorted} = GraphBuilder.topological_sort(nodes, edges)

      assert length(sorted) == 3
      # All nodes should be in result
      assert Enum.any?(sorted, &(&1.id == "n1"))
      assert Enum.any?(sorted, &(&1.id == "n2"))
      assert Enum.any?(sorted, &(&1.id == "n3"))
    end

    test "preserves node structure during sort" do
      nodes = [
        IR.Node.new(
          id: "n1",
          kind: :input,
          name: "Node 1",
          op: "op1",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        ),
        IR.Node.new(
          id: "n2",
          kind: :transform,
          name: "Node 2",
          op: "op2",
          inputs: [],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000}
        )
      ]

      edges = [
        IR.Edge.new(from: "n1", to: "n2", artifacts: ["data"], kind: :data)
      ]

      assert {:ok, sorted} = GraphBuilder.topological_sort(nodes, edges)

      # Nodes should maintain their full structure
      Enum.each(sorted, fn node ->
        assert is_struct(node, IR.Node)
        assert is_binary(node.id)
        assert is_binary(node.name)
        assert is_binary(node.op)
      end)
    end
  end

  describe "integration tests" do
    test "builds complete graph from realistic session" do
      sections = %{
        "date" => "2025-11-17",
        "mission" => "Complete PLAT-102",
        "agent" => "backend-specialist",
        "classification" => "PRODUCTION READY",
        "status" => "✅ COMPLETE",
        "objectives" => ["Implement IR generator", "Add comprehensive tests", "Document integration"],
        "decisions" => ["Use session-specific node types", "Integrate with existing IR system"],
        "actions" => [
          "Created node_types.ex",
          "Created edge_types.ex",
          "Created graph_builder.ex",
          "Created ir_generator.ex",
          "Created comprehensive tests"
        ],
        "files_created" => [
          "apps/prismatic_claude/lib/prismatic_claude/session_context/ir_generator.ex",
          "apps/prismatic_claude/lib/prismatic_claude/session_context/ir_generator/node_types.ex",
          "apps/prismatic_claude/lib/prismatic_claude/session_context/ir_generator/edge_types.ex",
          "apps/prismatic_claude/lib/prismatic_claude/session_context/ir_generator/graph_builder.ex"
        ],
        "quality_checks" => [
          "mix compile --warnings-as-errors",
          "mix test",
          "mix credo --strict"
        ],
        "git_commits" => ["feat(ir): Implement session IR generator (Phase 1)"],
        "deliverables" => [
          "IR generator implementation",
          "Comprehensive test suite",
          "Documentation"
        ]
      }

      assert {:ok, nodes, edges} = GraphBuilder.build(sections)

      # Should have substantial graph
      assert length(nodes) >= 5
      assert length(edges) >= 10

      # Verify graph properties
      assert {:ok, sorted} = GraphBuilder.topological_sort(nodes, edges)
      assert length(sorted) == length(nodes)

      # First node should be session_start
      assert hd(sorted).id == "session_start"

      # Last node should be session_end
      assert List.last(sorted).id == "session_end"

      # All nodes should have valid IR structure
      Enum.each(nodes, fn node ->
        assert is_struct(node, IR.Node)
        assert node.kind in [:input, :transform, :side_effect, :decision, :aggregate]
        assert String.starts_with?(node.op, "session_context.")
      end)

      # All edges should be valid
      Enum.each(edges, fn edge ->
        assert is_struct(edge, IR.Edge)
        assert edge.kind in [:data, :control]
      end)
    end
  end
end
