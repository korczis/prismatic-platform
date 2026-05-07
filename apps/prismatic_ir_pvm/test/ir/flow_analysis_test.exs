defmodule IR.FlowAnalysisTest do
  use ExUnit.Case, async: true

  alias IR.{Case, Edge, FlowAnalysis, Node}

  # Doctests disabled - examples use undefined variables (illustrative only)
  # doctest IR.FlowAnalysis

  # === Test Fixtures ===

  defp linear_case do
    %Case{
      case_id: "test-linear",
      version: "1.0.0",
      pilot_scenario: "linear_flow",
      created_at: DateTime.utc_now(),
      nodes: [
        %Node{
          id: "n1_source",
          kind: :input,
          name: "Source",
          op: "fetch",
          inputs: [],
          outputs: [%{artifact: "data", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n2_transform",
          kind: :transform,
          name: "Transform",
          op: "transform",
          inputs: [%{from: "n1_source", artifact: "data"}],
          outputs: [%{artifact: "transformed", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n3_sink",
          kind: :side_effect,
          name: "Sink",
          op: "save",
          inputs: [%{from: "n2_transform", artifact: "transformed"}],
          outputs: [%{artifact: "id", type: :id, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{from: "n1_source", to: "n2_transform", artifacts: ["data"], kind: :data, conditions: nil},
        %Edge{from: "n2_transform", to: "n3_sink", artifacts: ["transformed"], kind: :data, conditions: nil}
      ],
      outputs: [
        %{from: "n3_sink", artifact: "id", as: "result_id"}
      ],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  defp diamond_case do
    %Case{
      case_id: "test-diamond",
      version: "1.0.0",
      pilot_scenario: "diamond_flow",
      created_at: DateTime.utc_now(),
      nodes: [
        %Node{
          id: "n1_source",
          kind: :input,
          name: "Source",
          op: "fetch",
          inputs: [],
          outputs: [%{artifact: "data", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n2_path_a",
          kind: :transform,
          name: "Path A",
          op: "process_a",
          inputs: [%{from: "n1_source", artifact: "data"}],
          outputs: [%{artifact: "result_a", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n3_path_b",
          kind: :transform,
          name: "Path B",
          op: "process_b",
          inputs: [%{from: "n1_source", artifact: "data"}],
          outputs: [%{artifact: "result_b", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n4_merge",
          kind: :aggregate,
          name: "Merge",
          op: "merge",
          inputs: [
            %{from: "n2_path_a", artifact: "result_a"},
            %{from: "n3_path_b", artifact: "result_b"}
          ],
          outputs: [%{artifact: "merged", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{from: "n1_source", to: "n2_path_a", artifacts: ["data"], kind: :data, conditions: nil},
        %Edge{from: "n1_source", to: "n3_path_b", artifacts: ["data"], kind: :data, conditions: nil},
        %Edge{from: "n2_path_a", to: "n4_merge", artifacts: ["result_a"], kind: :data, conditions: nil},
        %Edge{from: "n3_path_b", to: "n4_merge", artifacts: ["result_b"], kind: :data, conditions: nil}
      ],
      outputs: [
        %{from: "n4_merge", artifact: "merged", as: "final_result"}
      ],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  defp dead_node_case do
    %Case{
      case_id: "test-dead-node",
      version: "1.0.0",
      pilot_scenario: "dead_node",
      created_at: DateTime.utc_now(),
      nodes: [
        %Node{
          id: "n1_source",
          kind: :input,
          name: "Source",
          op: "fetch",
          inputs: [],
          outputs: [%{artifact: "data", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n2_used",
          kind: :transform,
          name: "Used",
          op: "process",
          inputs: [%{from: "n1_source", artifact: "data"}],
          outputs: [%{artifact: "result", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n3_dead",
          kind: :transform,
          name: "Dead Node",
          op: "unused",
          inputs: [%{from: "n1_source", artifact: "data"}],
          outputs: [%{artifact: "unused_result", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{from: "n1_source", to: "n2_used", artifacts: ["data"], kind: :data, conditions: nil},
        %Edge{from: "n1_source", to: "n3_dead", artifacts: ["data"], kind: :data, conditions: nil}
      ],
      outputs: [
        %{from: "n2_used", artifact: "result", as: "final_result"}
      ],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  # === build_flow_graph/1 Tests ===

  describe "build_flow_graph/1" do
    test "builds flow graph for linear case" do
      ir_case = linear_case()
      assert {:ok, graph} = FlowAnalysis.build_flow_graph(ir_case)

      assert Map.has_key?(graph, "n1_source")
      assert Map.has_key?(graph, "n2_transform")
      assert Map.has_key?(graph, "n3_sink")

      # n1_source: no inputs, outputs to n2_transform
      assert graph["n1_source"].inputs == []
      assert graph["n1_source"].outputs == ["n2_transform"]
      assert graph["n1_source"].artifacts == ["data"]

      # n2_transform: input from n1_source, outputs to n3_sink
      assert graph["n2_transform"].inputs == ["n1_source"]
      assert graph["n2_transform"].outputs == ["n3_sink"]
      assert graph["n2_transform"].artifacts == ["transformed"]

      # n3_sink: input from n2_transform, no outputs
      assert graph["n3_sink"].inputs == ["n2_transform"]
      assert graph["n3_sink"].outputs == []
      assert graph["n3_sink"].artifacts == ["id"]
    end

    test "builds flow graph for diamond case" do
      ir_case = diamond_case()
      assert {:ok, graph} = FlowAnalysis.build_flow_graph(ir_case)

      # n1_source: no inputs, outputs to both paths
      assert graph["n1_source"].inputs == []
      assert length(graph["n1_source"].outputs) == 2
      assert "n2_path_a" in graph["n1_source"].outputs
      assert "n3_path_b" in graph["n1_source"].outputs

      # n4_merge: inputs from both paths, no outputs
      assert length(graph["n4_merge"].inputs) == 2
      assert "n2_path_a" in graph["n4_merge"].inputs
      assert "n3_path_b" in graph["n4_merge"].inputs
      assert graph["n4_merge"].outputs == []
    end

    test "handles empty case" do
      empty_case = %Case{
        case_id: "test-empty",
        version: "1.0.0",
        pilot_scenario: "empty",
        created_at: DateTime.utc_now(),
        nodes: [],
        edges: [],
        outputs: [],
        metadata: %{author: :human, source: "test", tags: []}
      }

      assert {:ok, graph} = FlowAnalysis.build_flow_graph(empty_case)
      assert graph == %{}
    end

    test "handles isolated nodes" do
      isolated_case = %Case{
        case_id: "test-isolated",
        version: "1.0.0",
        pilot_scenario: "isolated",
        created_at: DateTime.utc_now(),
        nodes: [
          %Node{
            id: "n1_isolated",
            kind: :transform,
            name: "Isolated",
            op: "isolated",
            inputs: [],
            outputs: [%{artifact: "result", type: :json, schema: nil}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          }
        ],
        edges: [],
        outputs: [],
        metadata: %{author: :human, source: "test", tags: []}
      }

      assert {:ok, graph} = FlowAnalysis.build_flow_graph(isolated_case)
      assert graph["n1_isolated"].inputs == []
      assert graph["n1_isolated"].outputs == []
    end
  end

  # === topological_order/1 Tests ===

  describe "topological_order/1" do
    test "computes topological order for linear case" do
      ir_case = linear_case()
      assert {:ok, order} = FlowAnalysis.topological_order(ir_case)

      assert length(order) == 3
      assert Enum.at(order, 0) == "n1_source"
      assert Enum.at(order, 1) == "n2_transform"
      assert Enum.at(order, 2) == "n3_sink"
    end

    test "computes topological order for diamond case" do
      ir_case = diamond_case()
      assert {:ok, order} = FlowAnalysis.topological_order(ir_case)

      assert length(order) == 4

      # n1_source must be first
      assert Enum.at(order, 0) == "n1_source"

      # n4_merge must be last
      assert Enum.at(order, 3) == "n4_merge"

      # n2_path_a and n3_path_b can be in any order (parallel)
      middle = Enum.slice(order, 1..2)
      assert "n2_path_a" in middle
      assert "n3_path_b" in middle
    end

    test "handles empty case" do
      empty_case = %Case{
        case_id: "test-empty",
        version: "1.0.0",
        pilot_scenario: "empty",
        created_at: DateTime.utc_now(),
        nodes: [],
        edges: [],
        outputs: [],
        metadata: %{author: :human, source: "test", tags: []}
      }

      assert {:ok, order} = FlowAnalysis.topological_order(empty_case)
      assert order == []
    end

    test "maintains dependency order" do
      ir_case = linear_case()
      {:ok, order} = FlowAnalysis.topological_order(ir_case)
      {:ok, graph} = FlowAnalysis.build_flow_graph(ir_case)

      # Verify each node appears after all its dependencies
      order_map = Map.new(Enum.with_index(order))

      Enum.each(graph, fn {node_id, node_flow} ->
        node_position = Map.get(order_map, node_id)

        Enum.each(node_flow.inputs, fn input_id ->
          input_position = Map.get(order_map, input_id)
          assert input_position < node_position,
                 "Dependency #{input_id} must appear before #{node_id}"
        end)
      end)
    end
  end

  # === find_dead_nodes/1 Tests ===

  describe "find_dead_nodes/1" do
    test "finds no dead nodes in linear case" do
      ir_case = linear_case()
      assert FlowAnalysis.find_dead_nodes(ir_case) == []
    end

    test "finds no dead nodes in diamond case" do
      ir_case = diamond_case()
      assert FlowAnalysis.find_dead_nodes(ir_case) == []
    end

    test "finds dead node in dead node case" do
      ir_case = dead_node_case()
      dead_nodes = FlowAnalysis.find_dead_nodes(ir_case)

      assert length(dead_nodes) == 1
      assert "n3_dead" in dead_nodes
    end

    test "finds all nodes as dead when no outputs" do
      no_outputs = %{linear_case() | outputs: []}
      dead_nodes = FlowAnalysis.find_dead_nodes(no_outputs)

      # All nodes should be dead since none contribute to outputs
      assert length(dead_nodes) == 3
    end

    test "handles empty case" do
      empty_case = %Case{
        case_id: "test-empty",
        version: "1.0.0",
        pilot_scenario: "empty",
        created_at: DateTime.utc_now(),
        nodes: [],
        edges: [],
        outputs: [],
        metadata: %{author: :human, source: "test", tags: []}
      }

      assert FlowAnalysis.find_dead_nodes(empty_case) == []
    end
  end

  # === trace_dependencies/2 Tests ===

  describe "trace_dependencies/2" do
    test "traces dependencies in linear case" do
      ir_case = linear_case()

      # n3_sink depends on n2_transform and n1_source
      deps = FlowAnalysis.trace_dependencies(ir_case, "n3_sink")
      assert length(deps) == 2
      assert "n1_source" in deps
      assert "n2_transform" in deps
    end

    test "traces dependencies in diamond case" do
      ir_case = diamond_case()

      # n4_merge depends on all upstream nodes
      deps = FlowAnalysis.trace_dependencies(ir_case, "n4_merge")
      assert length(deps) == 3
      assert "n1_source" in deps
      assert "n2_path_a" in deps
      assert "n3_path_b" in deps
    end

    test "source node has no dependencies" do
      ir_case = linear_case()
      deps = FlowAnalysis.trace_dependencies(ir_case, "n1_source")
      assert deps == []
    end

    test "handles isolated node" do
      isolated_case = %Case{
        case_id: "test-isolated",
        version: "1.0.0",
        pilot_scenario: "isolated",
        created_at: DateTime.utc_now(),
        nodes: [
          %Node{
            id: "n1_isolated",
            kind: :transform,
            name: "Isolated",
            op: "isolated",
            inputs: [],
            outputs: [%{artifact: "result", type: :json, schema: nil}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          }
        ],
        edges: [],
        outputs: [],
        metadata: %{author: :human, source: "test", tags: []}
      }

      deps = FlowAnalysis.trace_dependencies(isolated_case, "n1_isolated")
      assert deps == []
    end
  end

  # === analyze/1 Tests ===

  describe "analyze/1" do
    test "performs complete analysis for linear case" do
      ir_case = linear_case()
      assert {:ok, analysis} = FlowAnalysis.analyze(ir_case)

      assert Map.has_key?(analysis, :flow_graph)
      assert Map.has_key?(analysis, :topological_order)
      assert Map.has_key?(analysis, :dead_nodes)
      assert Map.has_key?(analysis, :source_nodes)
      assert Map.has_key?(analysis, :sink_nodes)
      assert Map.has_key?(analysis, :node_depths)

      assert analysis.dead_nodes == []
      assert analysis.source_nodes == ["n1_source"]
      assert analysis.sink_nodes == ["n3_sink"]

      # Check node depths
      assert analysis.node_depths["n1_source"] == 0
      assert analysis.node_depths["n2_transform"] == 1
      assert analysis.node_depths["n3_sink"] == 2
    end

    test "performs complete analysis for diamond case" do
      ir_case = diamond_case()
      assert {:ok, analysis} = FlowAnalysis.analyze(ir_case)

      assert analysis.dead_nodes == []
      assert analysis.source_nodes == ["n1_source"]
      assert analysis.sink_nodes == ["n4_merge"]

      # Check node depths
      assert analysis.node_depths["n1_source"] == 0
      assert analysis.node_depths["n2_path_a"] == 1
      assert analysis.node_depths["n3_path_b"] == 1
      assert analysis.node_depths["n4_merge"] == 2
    end

    test "detects dead nodes in analysis" do
      ir_case = dead_node_case()
      assert {:ok, analysis} = FlowAnalysis.analyze(ir_case)

      assert length(analysis.dead_nodes) == 1
      assert "n3_dead" in analysis.dead_nodes
    end

    test "handles empty case" do
      empty_case = %Case{
        case_id: "test-empty",
        version: "1.0.0",
        pilot_scenario: "empty",
        created_at: DateTime.utc_now(),
        nodes: [],
        edges: [],
        outputs: [],
        metadata: %{author: :human, source: "test", tags: []}
      }

      assert {:ok, analysis} = FlowAnalysis.analyze(empty_case)
      assert analysis.flow_graph == %{}
      assert analysis.topological_order == []
      assert analysis.dead_nodes == []
      assert analysis.source_nodes == []
      assert analysis.sink_nodes == []
    end
  end

  # === Performance Tests ===

  describe "performance" do
    test "handles large graph efficiently" do
      # Create a case with 100 nodes in a linear chain
      nodes =
        Enum.map(0..99, fn i ->
          %Node{
            id: "n#{i}_node",
            kind: :transform,
            name: "Node #{i}",
            op: "op_#{i}",
            inputs:
              if i == 0 do
                []
              else
                [%{from: "n#{i - 1}_node", artifact: "data"}]
              end,
            outputs: [%{artifact: "data", type: :json, schema: nil}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          }
        end)

      edges =
        Enum.map(0..98, fn i ->
          %Edge{
            from: "n#{i}_node",
            to: "n#{i + 1}_node",
            artifacts: ["data"],
            kind: :data,
            conditions: nil
          }
        end)

      large_case = %Case{
        case_id: "test-large",
        version: "1.0.0",
        pilot_scenario: "performance_test",
        created_at: DateTime.utc_now(),
        nodes: nodes,
        edges: edges,
        outputs: [%{from: "n99_node", artifact: "data", as: "final"}],
        metadata: %{author: :human, source: "test", tags: []}
      }

      # Should complete in reasonable time (<10ms for 100 nodes)
      {time_us, {:ok, analysis}} = :timer.tc(fn -> FlowAnalysis.analyze(large_case) end)

      assert time_us < 10_000,
             "Flow analysis took #{time_us}µs, expected <10ms"

      assert length(analysis.topological_order) == 100
      assert analysis.dead_nodes == []
    end
  end
end
