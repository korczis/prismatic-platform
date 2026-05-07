defmodule IR.ValidatorTest do
  use ExUnit.Case, async: true

  alias IR.{Case, Edge, Node, Validator}

  # doctest IR.Validator

  describe "validate/1 - basic validation" do
    test "validates a correct IR case" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      assert :ok = Validator.validate(ir_case)
    end

    test "detects duplicate node IDs" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          },
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1 duplicate",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out2", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          }
        ],
        edges: [],
        outputs: []
      }

      assert {:error, errors} = Validator.validate(ir_case)
      assert Enum.any?(errors, &String.contains?(&1, "Duplicate node IDs"))
    end

    test "detects invalid edge references" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n_nonexistent", artifacts: ["out1"], kind: :data}
        ],
        outputs: []
      }

      assert {:error, errors} = Validator.validate(ir_case)
      assert Enum.any?(errors, &String.contains?(&1, "Invalid edge references"))
    end

    test "detects invalid artifact flow" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          },
          %Node{
            id: "n2",
            kind: :transform,
            name: "Node 2",
            op: "test_transform",
            inputs: [%{from: "n1", artifact: "nonexistent_artifact"}],
            outputs: [%{artifact: "out2", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n2", artifacts: ["out1"], kind: :data}
        ],
        outputs: []
      }

      assert {:error, errors} = Validator.validate(ir_case)
      assert Enum.any?(errors, &String.contains?(&1, "Invalid artifact flow"))
    end

    test "detects invalid constraint bounds" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            # Timeout too short (< 1 second)
            constraints: %{required: true, max_retries: 0, timeout_ms: 500}
          }
        ],
        edges: [],
        outputs: []
      }

      assert {:error, errors} = Validator.validate(ir_case)
      assert Enum.any?(errors, &String.contains?(&1, "Invalid constraints"))
    end
  end

  describe "validate_acyclic/1" do
    test "accepts acyclic graph" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      assert :ok = Validator.validate_acyclic(ir_case)
    end

    test "detects cycles in graph" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :transform,
            name: "Node 1",
            op: "test_op",
            inputs: [%{from: "n2", artifact: "out2"}],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          },
          %Node{
            id: "n2",
            kind: :transform,
            name: "Node 2",
            op: "test_op",
            inputs: [%{from: "n1", artifact: "out1"}],
            outputs: [%{artifact: "out2", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n2", artifacts: ["out1"], kind: :data},
          %Edge{from: "n2", to: "n1", artifacts: ["out2"], kind: :data}
        ],
        outputs: []
      }

      assert {:error, errors} = Validator.validate_acyclic(ir_case)
      assert Enum.any?(errors, &String.contains?(&1, "Cycle detected"))
    end
  end

  describe "validate_reachability/1" do
    test "accepts fully connected graph" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      assert :ok = Validator.validate_reachability(ir_case)
    end

    test "detects dead nodes" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          },
          %Node{
            id: "n2",
            kind: :transform,
            name: "Node 2 (dead)",
            op: "test_transform",
            inputs: [%{from: "n1", artifact: "out1"}],
            outputs: [%{artifact: "out2", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          },
          %Node{
            id: "n3",
            kind: :side_effect,
            name: "Node 3",
            op: "test_save",
            inputs: [%{from: "n1", artifact: "out1"}],
            outputs: [%{artifact: "saved_id", type: :id}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n2", artifacts: ["out1"], kind: :data},
          %Edge{from: "n1", to: "n3", artifacts: ["out1"], kind: :data}
        ],
        # Output only references n3, not n2 -> n2 is dead
        outputs: [
          %{from: "n3", artifact: "saved_id", as: "result"}
        ]
      }

      assert {:error, errors} = Validator.validate_reachability(ir_case)
      assert Enum.any?(errors, &String.contains?(&1, "Dead nodes detected"))
      assert Enum.any?(errors, &String.contains?(&1, "n2"))
    end

    test "detects unreachable outputs" do
      # Create a graph where n2 is an orphaned input node (no dependencies)
      # and the output references it, but it's not reachable from the main source n1
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1 (main source)",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          },
          %Node{
            id: "n2",
            kind: :input,
            name: "Node 2 (orphaned source, unreachable)",
            op: "test_transform",
            inputs: [],
            outputs: [%{artifact: "out2", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          },
          %Node{
            id: "n3",
            kind: :side_effect,
            name: "Node 3 (connected to n1)",
            op: "test_save",
            inputs: [%{from: "n1", artifact: "out1"}],
            outputs: [%{artifact: "saved_id", type: :id}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n3", artifacts: ["out1"], kind: :data}
        ],
        # Output references n2, but it's an orphaned branch not connected to main flow
        outputs: [
          %{from: "n2", artifact: "out2", as: "result"}
        ]
      }

      assert {:error, errors} = Validator.validate_reachability(ir_case)
      # Either detects unreachable outputs or dead nodes (n1, n3 are dead relative to outputs)
      assert Enum.any?(errors, fn err ->
               String.contains?(err, "Unreachable outputs") or String.contains?(err, "Dead nodes")
             end)
    end
  end

  describe "validate_type_consistency/1" do
    test "accepts type-consistent graph" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      assert :ok = Validator.validate_type_consistency(ir_case)
    end

    test "detects edges flowing artifacts not declared in consumer inputs" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          },
          %Node{
            id: "n2",
            kind: :transform,
            name: "Node 2",
            op: "test_transform",
            # Consumer doesn't declare out1 as input
            inputs: [],
            outputs: [%{artifact: "out2", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          }
        ],
        edges: [
          # Edge flows out1 but consumer doesn't declare it
          %Edge{from: "n1", to: "n2", artifacts: ["out1"], kind: :data}
        ],
        outputs: [%{from: "n2", artifact: "out2", as: "result"}]
      }

      assert {:error, errors} = Validator.validate_type_consistency(ir_case)

      assert Enum.any?(
               errors,
               &String.contains?(&1, "consumer doesn't declare it as input")
             )
    end
  end

  describe "validate_guards/1" do
    test "accepts valid guards" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      assert :ok = Validator.validate_guards(ir_case)
    end

    test "detects empty guard conditions" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
            guards: [
              %{condition: "", on_fail: "skip_node"}
            ]
          }
        ],
        edges: [],
        outputs: []
      }

      assert {:error, errors} = Validator.validate_guards(ir_case)
      assert Enum.any?(errors, &String.contains?(&1, "empty condition"))
    end

    test "detects invalid guard actions" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
            guards: [
              %{condition: "identifier_type == 'ico'", on_fail: "invalid_action"}
            ]
          }
        ],
        edges: [],
        outputs: []
      }

      assert {:error, errors} = Validator.validate_guards(ir_case)
      assert Enum.any?(errors, &String.contains?(&1, "invalid on_fail action"))
    end

    test "accepts valid guard actions" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
            guards: [
              %{condition: "identifier_type == 'ico'", on_fail: "skip_node"}
            ]
          },
          %Node{
            id: "n2",
            kind: :input,
            name: "Node 2",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out2", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
            guards: [
              %{condition: "risk_score > 0.7", on_fail: "fail_case"}
            ]
          },
          %Node{
            id: "n3",
            kind: :input,
            name: "Node 3",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out3", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
            guards: [
              %{condition: "data_available", on_fail: "fallback_node:n1"}
            ]
          }
        ],
        edges: [],
        outputs: []
      }

      assert :ok = Validator.validate_guards(ir_case)
    end
  end

  describe "validate_comprehensive/1" do
    test "runs all validations on correct IR" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      assert :ok = Validator.validate_comprehensive(ir_case)
    end

    test "combines errors from multiple validation failures" do
      ir_case = %Case{
        case_id: "test-case",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out1", type: :text}],
            # Invalid timeout (too short)
            constraints: %{required: true, max_retries: 0, timeout_ms: 500},
            # Invalid guard
            guards: [%{condition: "", on_fail: "skip_node"}]
          },
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1 duplicate",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "out2", type: :text}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000}
          }
        ],
        edges: [],
        outputs: []
      }

      assert {:error, errors} = Validator.validate_comprehensive(ir_case)

      # Should detect multiple types of errors
      assert Enum.any?(errors, &String.contains?(&1, "Duplicate node IDs"))
      assert Enum.any?(errors, &String.contains?(&1, "Invalid constraints"))
      assert Enum.any?(errors, &String.contains?(&1, "empty condition"))
    end
  end

  describe "source_nodes/1 and sink_nodes/1" do
    test "identifies source nodes correctly" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      source_nodes = Validator.source_nodes(ir_case)

      # E2E OSINT has 1 source node (n1_fetch_case)
      assert length(source_nodes) == 1
      assert hd(source_nodes).id == "n1_fetch_case"
    end

    test "identifies sink nodes correctly" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      sink_nodes = Validator.sink_nodes(ir_case)

      # E2E OSINT has 1 sink node (n9_export_markdown)
      # n8_save_report has outgoing edge to n9_export_markdown, so it's not a sink
      assert length(sink_nodes) == 1
      assert hd(sink_nodes).id == "n9_export_markdown"
    end
  end
end
