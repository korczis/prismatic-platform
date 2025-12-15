defmodule IR.InvariantsTest do
  use ExUnit.Case, async: true

  alias IR.{Invariants, Case, Node, Edge}

  # Doctests disabled - examples use undefined variables (illustrative only)
  # doctest IR.Invariants

  # === Test Fixtures ===

  defp valid_case do
    %Case{
      case_id: "test-valid",
      version: "1.0.0",
      pilot_scenario: "valid_test",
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
          outputs: [%{artifact: "result", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{from: "n1_source", to: "n2_transform", artifacts: ["data"], kind: :data, conditions: nil}
      ],
      outputs: [
        %{from: "n2_transform", artifact: "result", as: "final_result"}
      ],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  defp self_loop_case do
    %Case{
      case_id: "test-self-loop",
      version: "1.0.0",
      pilot_scenario: "self_loop",
      created_at: DateTime.utc_now(),
      nodes: [
        %Node{
          id: "n1_loop",
          kind: :transform,
          name: "Loop",
          op: "loop",
          inputs: [%{from: "n1_loop", artifact: "data"}],
          outputs: [%{artifact: "data", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{from: "n1_loop", to: "n1_loop", artifacts: ["data"], kind: :data, conditions: nil}
      ],
      outputs: [],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  defp missing_endpoint_case do
    %Case{
      case_id: "test-missing-endpoint",
      version: "1.0.0",
      pilot_scenario: "missing_endpoint",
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
        }
      ],
      edges: [
        %Edge{from: "n1_source", to: "n999_missing", artifacts: ["data"], kind: :data, conditions: nil}
      ],
      outputs: [],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  defp missing_artifact_case do
    %Case{
      case_id: "test-missing-artifact",
      version: "1.0.0",
      pilot_scenario: "missing_artifact",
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
          id: "n2_consumer",
          kind: :transform,
          name: "Consumer",
          op: "consume",
          inputs: [%{from: "n1_source", artifact: "missing"}],
          outputs: [%{artifact: "result", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{from: "n1_source", to: "n2_consumer", artifacts: ["missing"], kind: :data, conditions: nil}
      ],
      outputs: [],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  defp cyclic_case do
    %Case{
      case_id: "test-cyclic",
      version: "1.0.0",
      pilot_scenario: "cyclic",
      created_at: DateTime.utc_now(),
      nodes: [
        %Node{
          id: "n1_a",
          kind: :transform,
          name: "A",
          op: "a",
          inputs: [%{from: "n3_c", artifact: "c_data"}],
          outputs: [%{artifact: "a_data", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n2_b",
          kind: :transform,
          name: "B",
          op: "b",
          inputs: [%{from: "n1_a", artifact: "a_data"}],
          outputs: [%{artifact: "b_data", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n3_c",
          kind: :transform,
          name: "C",
          op: "c",
          inputs: [%{from: "n2_b", artifact: "b_data"}],
          outputs: [%{artifact: "c_data", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{from: "n1_a", to: "n2_b", artifacts: ["a_data"], kind: :data, conditions: nil},
        %Edge{from: "n2_b", to: "n3_c", artifacts: ["b_data"], kind: :data, conditions: nil},
        %Edge{from: "n3_c", to: "n1_a", artifacts: ["c_data"], kind: :data, conditions: nil}
      ],
      outputs: [],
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
          name: "Dead",
          op: "unused",
          inputs: [],
          outputs: [%{artifact: "unused", type: :json, schema: nil}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [
        %Edge{from: "n1_source", to: "n2_used", artifacts: ["data"], kind: :data, conditions: nil}
      ],
      outputs: [
        %{from: "n2_used", artifact: "result", as: "final"}
      ],
      metadata: %{author: :human, source: "test", tags: []}
    }
  end

  # === check_all/1 Tests ===

  describe "check_all/1" do
    test "validates valid case" do
      ir_case = valid_case()
      assert :ok = Invariants.check_all(ir_case)
    end

    test "detects self-loop violation" do
      ir_case = self_loop_case()
      assert {:error, violations} = Invariants.check_all(ir_case)
      assert violations != []
      assert Enum.any?(violations, &String.contains?(&1, "Self-loop"))
    end

    test "detects missing endpoint violation" do
      ir_case = missing_endpoint_case()
      assert {:error, violations} = Invariants.check_all(ir_case)
      assert Enum.any?(violations, &String.contains?(&1, "does not exist"))
    end

    test "detects missing artifact violation" do
      ir_case = missing_artifact_case()
      assert {:error, violations} = Invariants.check_all(ir_case)
      assert Enum.any?(violations, &String.contains?(&1, "not found"))
    end

    test "detects cycle violation" do
      ir_case = cyclic_case()
      assert {:error, violations} = Invariants.check_all(ir_case)
      assert Enum.any?(violations, &String.contains?(&1, "Cycle detected"))
    end

    test "detects dead node violation" do
      ir_case = dead_node_case()
      assert {:error, violations} = Invariants.check_all(ir_case)
      assert Enum.any?(violations, &String.contains?(&1, "Dead node"))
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

      assert :ok = Invariants.check_all(empty_case)
    end
  end

  # === check_structural/1 Tests ===

  describe "check_structural/1" do
    test "validates structural invariants for valid case" do
      ir_case = valid_case()
      assert :ok = Invariants.check_structural(ir_case)
    end

    test "detects self-loop in structural check" do
      ir_case = self_loop_case()
      assert {:error, violations} = Invariants.check_structural(ir_case)
      assert Enum.any?(violations, &String.contains?(&1, "Self-loop"))
    end

    test "detects missing endpoint in structural check" do
      ir_case = missing_endpoint_case()
      assert {:error, violations} = Invariants.check_structural(ir_case)
      assert Enum.any?(violations, &String.contains?(&1, "does not exist"))
    end

    test "detects missing artifact in structural check" do
      ir_case = missing_artifact_case()
      assert {:error, violations} = Invariants.check_structural(ir_case)
      assert Enum.any?(violations, &String.contains?(&1, "not found"))
    end
  end

  # === check_semantic/1 Tests ===

  describe "check_semantic/1" do
    test "validates semantic invariants for valid case" do
      ir_case = valid_case()
      assert :ok = Invariants.check_semantic(ir_case)
    end

    test "detects cycle in semantic check" do
      ir_case = cyclic_case()
      assert {:error, violations} = Invariants.check_semantic(ir_case)
      assert Enum.any?(violations, &String.contains?(&1, "Cycle"))
    end
  end

  # === check_flow/1 Tests ===

  describe "check_flow/1" do
    test "validates flow invariants for valid case" do
      ir_case = valid_case()
      assert :ok = Invariants.check_flow(ir_case)
    end

    test "detects dead node in flow check" do
      ir_case = dead_node_case()
      assert {:error, violations} = Invariants.check_flow(ir_case)
      assert Enum.any?(violations, &String.contains?(&1, "Dead node"))
    end
  end

  # === Individual Invariant Predicates ===

  describe "acyclic?/1" do
    test "returns true for valid DAG" do
      assert Invariants.acyclic?(valid_case()) == true
    end

    test "returns false for cyclic graph" do
      assert Invariants.acyclic?(cyclic_case()) == false
    end
  end

  describe "well_typed?/1" do
    test "returns true for well-typed case" do
      assert Invariants.well_typed?(valid_case()) == true
    end

    test "returns false for type mismatch" do
      # Missing artifact will trigger type compatibility failure
      assert Invariants.well_typed?(missing_artifact_case()) == false
    end
  end

  describe "no_dangling_refs?/1" do
    test "returns true when all references resolve" do
      assert Invariants.no_dangling_refs?(valid_case()) == true
    end

    test "returns false when artifact missing" do
      assert Invariants.no_dangling_refs?(missing_artifact_case()) == false
    end
  end

  describe "no_dead_nodes?/1" do
    test "returns true when all nodes contribute" do
      assert Invariants.no_dead_nodes?(valid_case()) == true
    end

    test "returns false when dead node exists" do
      assert Invariants.no_dead_nodes?(dead_node_case()) == false
    end
  end

  describe "all_inputs_satisfied?/1" do
    test "returns true when all inputs bound" do
      assert Invariants.all_inputs_satisfied?(valid_case()) == true
    end

    test "returns false when input missing" do
      assert Invariants.all_inputs_satisfied?(missing_artifact_case()) == false
    end
  end

  # === Utility Functions ===

  describe "all_invariants/0" do
    test "returns all invariant identifiers" do
      invariants = Invariants.all_invariants()

      assert :no_self_loops in invariants
      assert :valid_endpoints in invariants
      assert :artifact_existence in invariants
      assert :type_compatibility in invariants
      assert :acyclic in invariants
      assert :well_typed in invariants
      assert :no_dangling_refs in invariants
      assert :no_dead_nodes in invariants
      assert :all_inputs_satisfied in invariants

      assert length(invariants) == 9
    end
  end

  describe "describe_invariant/1" do
    test "returns descriptions for all invariants" do
      invariants = Invariants.all_invariants()

      Enum.each(invariants, fn invariant ->
        description = Invariants.describe_invariant(invariant)
        assert is_binary(description)
        assert String.description != []
      end)
    end

    test "returns correct description for edge invariants" do
      desc = Invariants.describe_invariant(:no_self_loops)
      assert String.contains?(desc, "Self-Loop")
    end

    test "returns correct description for flow invariants" do
      desc = Invariants.describe_invariant(:well_typed)
      assert String.contains?(desc, "Type consistency")
    end
  end

  # === Integration Tests ===

  describe "integration with edge invariants" do
    test "uses ALPHA Squad edge invariants" do
      # Verify that check_all uses EdgeInvariants under the hood
      ir_case = self_loop_case()
      {:error, violations} = Invariants.check_all(ir_case)

      # Should detect self-loop (from EdgeInvariants)
      assert Enum.any?(violations, &String.contains?(&1, "Self-loop"))
    end
  end

  describe "integration with flow analysis" do
    test "uses CHARLIE Squad flow analysis" do
      # Verify that check_all uses FlowAnalysis under the hood
      ir_case = dead_node_case()
      {:error, violations} = Invariants.check_all(ir_case)

      # Should detect dead node (from FlowAnalysis)
      assert Enum.any?(violations, &String.contains?(&1, "Dead node"))
    end
  end

  describe "integration with artifact binding" do
    test "uses CHARLIE Squad artifact binding" do
      # Verify that check_all uses ArtifactBinding under the hood
      ir_case = missing_artifact_case()
      {:error, violations} = Invariants.check_all(ir_case)

      # Should detect missing artifact binding
      assert Enum.any?(violations, &String.contains?(&1, "not found"))
    end
  end

  # === Performance Tests ===

  describe "performance" do
    test "validates large case efficiently" do
      # Create a case with 100 nodes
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
        pilot_scenario: "performance",
        created_at: DateTime.utc_now(),
        nodes: nodes,
        edges: edges,
        outputs: [%{from: "n99_node", artifact: "data", as: "final"}],
        metadata: %{author: :human, source: "test", tags: []}
      }

      # Should complete in reasonable time
      {time_us, result} = :timer.tc(fn -> Invariants.check_all(large_case) end)

      assert result == :ok
      assert time_us < 50_000, "Validation took #{time_us}µs, expected <50ms"
    end
  end
end
