defmodule IR.ArtifactBindingTest do
  use ExUnit.Case, async: true

  alias IR.{ArtifactBinding, Case, Edge, Node}

  # Doctests disabled - examples use undefined variables (illustrative only)
  # doctest IR.ArtifactBinding

  # === Test Fixtures ===

  defp simple_case do
    %Case{
      case_id: "test-case-001",
      version: "1.0.0",
      pilot_scenario: "test_binding",
      created_at: DateTime.utc_now(),
      nodes: [
        %Node{
          id: "n1_source",
          kind: :input,
          name: "Source",
          op: "fetch_data",
          inputs: [],
          outputs: [
            %{artifact: "data", type: :json, schema: nil}
          ],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n2_transform",
          kind: :transform,
          name: "Transform",
          op: "transform_data",
          inputs: [
            %{from: "n1_source", artifact: "data"}
          ],
          outputs: [
            %{artifact: "result", type: :json, schema: nil}
          ],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{
          from: "n1_source",
          to: "n2_transform",
          artifacts: ["data"],
          kind: :data,
          conditions: nil
        }
      ],
      outputs: [
        %{from: "n2_transform", artifact: "result", as: "final_result"}
      ],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  defp external_input_case do
    %Case{
      case_id: "test-case-002",
      version: "1.0.0",
      pilot_scenario: "test_external",
      created_at: DateTime.utc_now(),
      nodes: [
        %Node{
          id: "n1_process",
          kind: :transform,
          name: "Process External",
          op: "process_external",
          inputs: [
            %{from: "external", artifact: "user_input"}
          ],
          outputs: [
            %{artifact: "processed", type: :json, schema: nil}
          ],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [],
      outputs: [
        %{from: "n1_process", artifact: "processed", as: "result"}
      ],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  defp missing_artifact_case do
    %Case{
      case_id: "test-case-003",
      version: "1.0.0",
      pilot_scenario: "test_missing",
      created_at: DateTime.utc_now(),
      nodes: [
        %Node{
          id: "n1_source",
          kind: :input,
          name: "Source",
          op: "fetch_data",
          inputs: [],
          outputs: [
            %{artifact: "data", type: :json, schema: nil}
          ],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n2_transform",
          kind: :transform,
          name: "Transform",
          op: "transform_data",
          inputs: [
            %{from: "n1_source", artifact: "missing_artifact"}
          ],
          outputs: [
            %{artifact: "result", type: :json, schema: nil}
          ],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{
          from: "n1_source",
          to: "n2_transform",
          artifacts: ["missing_artifact"],
          kind: :data,
          conditions: nil
        }
      ],
      outputs: [
        %{from: "n2_transform", artifact: "result", as: "final_result"}
      ],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  # === bind_operation/2 Tests ===

  describe "bind_operation/2" do
    test "creates binding for simple node" do
      ir_case = simple_case()
      node = Enum.at(ir_case.nodes, 1)  # n2_transform

      assert {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)
      assert binding.node_id == "n2_transform"
      assert binding.operation == :transform_data
      assert binding.input_bindings == %{"data" => {:from, "n1_source", "data"}}
      assert binding.output_bindings["result"].type == :json
    end

    test "creates binding for source node" do
      ir_case = simple_case()
      node = Enum.at(ir_case.nodes, 0)  # n1_source

      assert {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)
      assert binding.node_id == "n1_source"
      assert binding.operation == :fetch_data
      assert binding.input_bindings == %{}
      assert binding.output_bindings["data"].type == :json
    end

    test "creates binding for external input" do
      ir_case = external_input_case()
      node = Enum.at(ir_case.nodes, 0)

      assert {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)
      assert binding.input_bindings == %{"user_input" => {:external, "user_input"}}
    end

    test "handles node with multiple inputs" do
      node = %Node{
        id: "n3_aggregate",
        kind: :aggregate,
        name: "Aggregate",
        op: "aggregate_data",
        inputs: [
          %{from: "n1_source", artifact: "data1"},
          %{from: "n2_source", artifact: "data2"}
        ],
        outputs: [
          %{artifact: "combined", type: :json, schema: nil}
        ],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: []
      }

      ir_case = %{simple_case() | nodes: [node]}

      assert {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)
      assert map_size(binding.input_bindings) == 2
      assert binding.input_bindings["data1"] == {:from, "n1_source", "data1"}
      assert binding.input_bindings["data2"] == {:from, "n2_source", "data2"}
    end

    test "handles node with multiple outputs" do
      node = %Node{
        id: "n1_multi",
        kind: :transform,
        name: "Multi Output",
        op: "split_data",
        inputs: [],
        outputs: [
          %{artifact: "part1", type: :json, schema: nil},
          %{artifact: "part2", type: :text, schema: nil}
        ],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: []
      }

      ir_case = %{simple_case() | nodes: [node]}

      assert {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)
      assert map_size(binding.output_bindings) == 2
      assert binding.output_bindings["part1"].type == :json
      assert binding.output_bindings["part2"].type == :text
    end
  end

  # === validate_bindings/1 Tests ===

  describe "validate_bindings/1" do
    test "validates simple case successfully" do
      ir_case = simple_case()
      assert :ok = ArtifactBinding.validate_bindings(ir_case)
    end

    test "validates external input case successfully" do
      ir_case = external_input_case()
      assert :ok = ArtifactBinding.validate_bindings(ir_case)
    end

    test "detects missing artifact reference" do
      ir_case = missing_artifact_case()
      assert {:error, errors} = ArtifactBinding.validate_bindings(ir_case)
      assert errors != []

      error = Enum.at(errors, 0)
      assert error.node_id == "n2_transform"
      assert error.severity == :error
      assert String.contains?(error.reason, "not found")
    end

    test "validates case with no nodes" do
      ir_case = %{simple_case() | nodes: [], edges: []}
      assert :ok = ArtifactBinding.validate_bindings(ir_case)
    end

    test "validates case with disconnected nodes" do
      disconnected = %Case{
        case_id: "test-disconnected",
        version: "1.0.0",
        pilot_scenario: "test",
        created_at: DateTime.utc_now(),
        nodes: [
          %Node{
            id: "n1_isolated",
            kind: :transform,
            name: "Isolated",
            op: "do_nothing",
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

      assert :ok = ArtifactBinding.validate_bindings(disconnected)
    end
  end

  # === resolve_dataflow/1 Tests ===

  describe "resolve_dataflow/1" do
    test "resolves dataflow for simple case" do
      ir_case = simple_case()
      assert {:ok, dataflow} = ArtifactBinding.resolve_dataflow(ir_case)

      assert Map.has_key?(dataflow, "n1_source")
      assert Map.has_key?(dataflow, "n2_transform")

      # n1_source has no inputs
      assert dataflow["n1_source"] == []

      # n2_transform has one input from n1_source
      assert dataflow["n2_transform"] == [{:from, "n1_source", "data"}]
    end

    test "resolves dataflow with external inputs" do
      ir_case = external_input_case()
      assert {:ok, dataflow} = ArtifactBinding.resolve_dataflow(ir_case)

      assert dataflow["n1_process"] == [{:external, "user_input"}]
    end

    test "resolves dataflow for complex case" do
      complex = %Case{
        case_id: "test-complex",
        version: "1.0.0",
        pilot_scenario: "test",
        created_at: DateTime.utc_now(),
        nodes: [
          %Node{
            id: "n1_a",
            kind: :input,
            name: "A",
            op: "fetch_a",
            inputs: [],
            outputs: [%{artifact: "a", type: :json, schema: nil}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          },
          %Node{
            id: "n2_b",
            kind: :input,
            name: "B",
            op: "fetch_b",
            inputs: [],
            outputs: [%{artifact: "b", type: :json, schema: nil}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          },
          %Node{
            id: "n3_combine",
            kind: :aggregate,
            name: "Combine",
            op: "combine_ab",
            inputs: [
              %{from: "n1_a", artifact: "a"},
              %{from: "n2_b", artifact: "b"}
            ],
            outputs: [%{artifact: "combined", type: :json, schema: nil}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          }
        ],
        edges: [
          %Edge{from: "n1_a", to: "n3_combine", artifacts: ["a"], kind: :data, conditions: nil},
          %Edge{from: "n2_b", to: "n3_combine", artifacts: ["b"], kind: :data, conditions: nil}
        ],
        outputs: [
          %{from: "n3_combine", artifact: "combined", as: "result"}
        ],
        metadata: %{author: :human, source: "test", tags: []}
      }

      assert {:ok, dataflow} = ArtifactBinding.resolve_dataflow(complex)

      assert dataflow["n1_a"] == []
      assert dataflow["n2_b"] == []

      combine_inputs = dataflow["n3_combine"]
      assert {:from, "n1_a", "a"} in combine_inputs
      assert {:from, "n2_b", "b"} in combine_inputs
    end
  end

  # === check_type_compatibility/2 Tests ===

  describe "check_type_compatibility/2" do
    test "validates type compatibility for simple binding" do
      ir_case = simple_case()
      node = Enum.at(ir_case.nodes, 1)
      {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)

      assert :ok = ArtifactBinding.check_type_compatibility(binding, ir_case)
    end

    test "validates external input binding" do
      ir_case = external_input_case()
      node = Enum.at(ir_case.nodes, 0)
      {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)

      assert :ok = ArtifactBinding.check_type_compatibility(binding, ir_case)
    end

    test "detects missing source artifact" do
      ir_case = missing_artifact_case()
      node = Enum.at(ir_case.nodes, 1)
      {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)

      assert {:error, errors} = ArtifactBinding.check_type_compatibility(binding, ir_case)
      assert errors != []
      assert String.contains?(Enum.at(errors, 0), "not found")
    end

    test "validates binding with no inputs" do
      ir_case = simple_case()
      node = Enum.at(ir_case.nodes, 0)  # Source node
      {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)

      assert :ok = ArtifactBinding.check_type_compatibility(binding, ir_case)
    end
  end

  # === Edge Cases ===

  describe "edge cases" do
    test "handles empty case" do
      empty_case = %Case{
        case_id: "test-empty",
        version: "1.0.0",
        pilot_scenario: "test",
        created_at: DateTime.utc_now(),
        nodes: [],
        edges: [],
        outputs: [],
        metadata: %{author: :human, source: "test", tags: []}
      }

      assert :ok = ArtifactBinding.validate_bindings(empty_case)
      assert {:ok, dataflow} = ArtifactBinding.resolve_dataflow(empty_case)
      assert dataflow == %{}
    end

    test "handles node with no inputs or outputs" do
      no_io_case = %Case{
        case_id: "test-no-io",
        version: "1.0.0",
        pilot_scenario: "test",
        created_at: DateTime.utc_now(),
        nodes: [
          %Node{
            id: "n1_side_effect",
            kind: :side_effect,
            name: "Side Effect",
            op: "log_message",
            inputs: [],
            outputs: [],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          }
        ],
        edges: [],
        outputs: [],
        metadata: %{author: :human, source: "test", tags: []}
      }

      node = Enum.at(no_io_case.nodes, 0)
      assert {:ok, binding} = ArtifactBinding.bind_operation(node, no_io_case)
      assert binding.input_bindings == %{}
      assert binding.output_bindings == %{}
    end
  end

  # === Integration Tests ===

  describe "integration with IR structures" do
    test "works with all node kinds" do
      node_kinds = [:input, :transform, :side_effect, :decision, :aggregate, :mcp_call]

      Enum.each(node_kinds, fn kind ->
        node = %Node{
          id: "n1_test",
          kind: kind,
          name: "Test #{kind}",
          op: "test_op",
          inputs: [],
          outputs: [%{artifact: "result", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }

        ir_case = %{simple_case() | nodes: [node]}
        assert {:ok, _binding} = ArtifactBinding.bind_operation(node, ir_case)
      end)
    end

    test "works with all artifact types" do
      artifact_types = [:text, :json, :id, :score, :boolean, :embedding]

      Enum.each(artifact_types, fn type ->
        node = %Node{
          id: "n1_test",
          kind: :transform,
          name: "Test #{type}",
          op: "test_op",
          inputs: [],
          outputs: [%{artifact: "result", type: type, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }

        ir_case = %{simple_case() | nodes: [node]}
        {:ok, binding} = ArtifactBinding.bind_operation(node, ir_case)
        assert binding.output_bindings["result"].type == type
      end)
    end
  end
end
