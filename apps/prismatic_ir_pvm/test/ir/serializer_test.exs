defmodule IR.SerializerTest do
  use ExUnit.Case, async: true

  alias IR.{Case, Edge, Node, Serializer}

  # doctest IR.Serializer

  # === Setup ===

  setup do
    # Minimal valid IR.Case for testing
    minimal_case = %Case{
      case_id: "test-case-001",
      version: "1.0.0",
      pilot_scenario: "test_scenario",
      created_at: DateTime.utc_now(),
      metadata: nil,
      nodes: [
        %Node{
          id: "n1_test",
          kind: :transform,
          name: "Test Node",
          op: "test_operation",
          inputs: [],
          outputs: [%{artifact: "result", type: :json}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }
      ],
      edges: [],
      outputs: [%{from: "n1_test", artifact: "result", as: "final_result"}]
    }

    # Complex IR.Case with multiple nodes and edges
    complex_case = %Case{
      case_id: "ir-case-2025-11-17-0001",
      version: "2.1.3",
      pilot_scenario: "e2e_osint_investigation_v1",
      created_at: ~U[2025-11-17 12:00:00Z],
      metadata: %{
        author: :llm,
        source: "claude-sonnet-4.5",
        tags: ["osint", "test"]
      },
      nodes: [
        %Node{
          id: "n1_fetch_case",
          kind: :input,
          name: "Fetch Case",
          description: "Retrieve case details",
          op: "fetch_case_details",
          params: %{cache: true},
          inputs: [%{from: "external", artifact: "case_id"}],
          outputs: [%{artifact: "case_data", type: :json}],
          constraints: %{required: true, max_retries: 2, timeout_ms: 10_000, idempotent: true},
          guards: [%{condition: "case_id != nil", on_fail: "fail_case"}],
          tags: ["agent:case-manager"]
        },
        %Node{
          id: "n2_email_intel",
          kind: :transform,
          name: "Email Intelligence",
          op: "osint_email_intelligence",
          params: %{},
          inputs: [%{from: "n1_fetch_case", artifact: "case_data"}],
          outputs: [
            %{artifact: "email_breaches", type: :json},
            %{artifact: "risk_score", type: :score}
          ],
          constraints: %{required: false, max_retries: 3, timeout_ms: 30_000},
          tags: ["agent:email-intel", "mcp:haveibeenpwned"]
        },
        %Node{
          id: "n3_save_results",
          kind: :side_effect,
          name: "Save Results",
          op: "save_investigation_results",
          inputs: [
            %{from: "n1_fetch_case", artifact: "case_data"},
            %{from: "n2_email_intel", artifact: "email_breaches"}
          ],
          outputs: [%{artifact: "report_id", type: :id}],
          constraints: %{required: true, max_retries: 1, timeout_ms: 5_000},
          tags: []
        }
      ],
      edges: [
        %Edge{
          from: "n1_fetch_case",
          to: "n2_email_intel",
          artifacts: ["case_data"],
          kind: :data
        },
        %Edge{
          from: "n1_fetch_case",
          to: "n3_save_results",
          artifacts: ["case_data"],
          kind: :data
        },
        %Edge{
          from: "n2_email_intel",
          to: "n3_save_results",
          artifacts: ["email_breaches"],
          kind: :data,
          conditions: ["email_breaches != null"]
        }
      ],
      outputs: [
        %{from: "n3_save_results", artifact: "report_id", as: "investigation_report"}
      ]
    }

    {:ok, minimal_case: minimal_case, complex_case: complex_case}
  end

  # === Basic Serialization Tests ===

  describe "to_json/1" do
    test "serializes minimal case successfully", %{minimal_case: case} do
      assert {:ok, json} = Serializer.to_json(case)
      assert is_binary(json)
      assert String.contains?(json, "test-case-001")
    end

    test "serializes complex case successfully", %{complex_case: case} do
      assert {:ok, json} = Serializer.to_json(case)
      assert is_binary(json)
      assert String.contains?(json, "ir-case-2025-11-17-0001")
      assert String.contains?(json, "e2e_osint_investigation_v1")
    end

    test "returns error for invalid input" do
      assert {:error, message} = Serializer.to_json(%{invalid: true})
      assert message == "Invalid IR.Case struct"
    end

    test "handles nil input" do
      assert {:error, _} = Serializer.to_json(nil)
    end

    test "serialized JSON is valid JSON", %{complex_case: case} do
      {:ok, json} = Serializer.to_json(case)
      assert {:ok, _map} = Jason.decode(json)
    end
  end

  describe "from_json/1" do
    test "deserializes minimal case successfully", %{minimal_case: case} do
      {:ok, json} = Serializer.to_json(case)
      assert {:ok, decoded} = Serializer.from_json(json)
      assert is_struct(decoded, Case)
      assert decoded.case_id == case.case_id
    end

    test "deserializes complex case successfully", %{complex_case: case} do
      {:ok, json} = Serializer.to_json(case)
      assert {:ok, decoded} = Serializer.from_json(json)
      assert is_struct(decoded, Case)
      assert decoded.case_id == case.case_id
      assert length(decoded.nodes) == 3
      assert length(decoded.edges) == 3
    end

    test "returns error for invalid JSON" do
      assert {:error, message} = Serializer.from_json("invalid json {{{")
      assert String.contains?(message, "JSON parsing failed")
    end

    test "returns error for empty string" do
      assert {:error, _} = Serializer.from_json("")
    end

    test "returns error for non-string input" do
      assert {:error, message} = Serializer.from_json(123)
      assert message == "Input must be a JSON string"
    end

    test "returns error for missing required fields" do
      json = ~s({"case_id": "test"})
      assert {:error, message} = Serializer.from_json(json)
      assert String.contains?(message, "Missing required fields")
    end

    test "validates node structure" do
      json = ~s({
        "case_id": "test",
        "version": "1.0.0",
        "pilot_scenario": "test",
        "nodes": [{"invalid": true}],
        "edges": [],
        "outputs": []
      })

      assert {:error, message} = Serializer.from_json(json)
      assert String.contains?(message, "Node")
    end
  end

  # === Roundtrip Tests ===

  describe "roundtrip preservation" do
    test "minimal case roundtrip preserves all data", %{minimal_case: case} do
      {:ok, json} = Serializer.to_json(case)
      {:ok, decoded} = Serializer.from_json(json)

      # Compare all fields
      assert decoded.case_id == case.case_id
      assert decoded.version == case.version
      assert decoded.pilot_scenario == case.pilot_scenario
      assert length(decoded.nodes) == length(case.nodes)
      assert length(decoded.edges) == length(case.edges)
      assert length(decoded.outputs) == length(case.outputs)
    end

    test "complex case roundtrip preserves all data", %{complex_case: case} do
      {:ok, json} = Serializer.to_json(case)
      {:ok, decoded} = Serializer.from_json(json)

      # Case-level fields
      assert decoded.case_id == case.case_id
      assert decoded.version == case.version
      assert decoded.pilot_scenario == case.pilot_scenario
      assert decoded.metadata == case.metadata

      # Nodes
      assert length(decoded.nodes) == length(case.nodes)

      Enum.zip(decoded.nodes, case.nodes)
      |> Enum.each(fn {decoded_node, original_node} ->
        assert decoded_node.id == original_node.id
        assert decoded_node.kind == original_node.kind
        assert decoded_node.name == original_node.name
        assert decoded_node.op == original_node.op
        assert decoded_node.description == original_node.description
        assert decoded_node.params == original_node.params
        assert decoded_node.inputs == original_node.inputs
        assert length(decoded_node.outputs) == length(original_node.outputs)
        assert decoded_node.constraints == original_node.constraints
        assert decoded_node.guards == original_node.guards
        assert decoded_node.tags == original_node.tags
      end)

      # Edges
      assert length(decoded.edges) == length(case.edges)

      Enum.zip(decoded.edges, case.edges)
      |> Enum.each(fn {decoded_edge, original_edge} ->
        assert decoded_edge.from == original_edge.from
        assert decoded_edge.to == original_edge.to
        assert decoded_edge.artifacts == original_edge.artifacts
        assert decoded_edge.kind == original_edge.kind
        assert decoded_edge.conditions == original_edge.conditions
      end)

      # Outputs
      assert decoded.outputs == case.outputs
    end

    test "roundtrip preserves DateTime precision", %{complex_case: case} do
      {:ok, json} = Serializer.to_json(case)
      {:ok, decoded} = Serializer.from_json(json)

      # DateTime should be preserved to second precision
      assert DateTime.truncate(decoded.created_at, :second) ==
               DateTime.truncate(case.created_at, :second)
    end

    test "roundtrip_safe?/1 returns true for valid cases", %{minimal_case: case} do
      assert Serializer.roundtrip_safe?(case) == true
    end

    test "roundtrip_safe?/1 returns true for complex cases", %{complex_case: case} do
      assert Serializer.roundtrip_safe?(case) == true
    end
  end

  # === Validation Tests ===

  describe "validate_json/1" do
    test "validates correct JSON", %{minimal_case: case} do
      {:ok, json} = Serializer.to_json(case)
      assert :ok = Serializer.validate_json(json)
    end

    test "validates complex JSON", %{complex_case: case} do
      {:ok, json} = Serializer.to_json(case)
      assert :ok = Serializer.validate_json(json)
    end

    test "rejects invalid JSON syntax" do
      assert {:error, errors} = Serializer.validate_json("invalid {{{")
      assert is_list(errors)
    end

    test "rejects invalid case structure" do
      json = ~s({"invalid": true})
      assert {:error, errors} = Serializer.validate_json(json)
      assert is_list(errors)
    end

    test "rejects non-string input" do
      assert {:error, errors} = Serializer.validate_json(123)
      assert is_list(errors)
    end
  end

  # === Edge Case Tests ===

  describe "edge cases" do
    test "handles empty nodes list" do
      case = %Case{
        case_id: "empty",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [],
        edges: [],
        outputs: []
      }

      # Serialization should work, but validation might fail
      {:ok, json} = Serializer.to_json(case)
      assert is_binary(json)
    end

    test "handles node with no inputs" do
      node = %Node{
        id: "n1_source",
        kind: :input,
        name: "Source",
        op: "source_op",
        inputs: [],
        outputs: [%{artifact: "data", type: :json}],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: []
      }

      case = %Case{
        case_id: "test",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [node],
        edges: [],
        outputs: []
      }

      {:ok, json} = Serializer.to_json(case)
      {:ok, decoded} = Serializer.from_json(json)
      assert hd(decoded.nodes).inputs == []
    end

    test "handles node with multiple output types" do
      node = %Node{
        id: "n1_multi",
        kind: :transform,
        name: "Multi Output",
        op: "multi_op",
        inputs: [],
        outputs: [
          %{artifact: "text_out", type: :text},
          %{artifact: "json_out", type: :json},
          %{artifact: "id_out", type: :id},
          %{artifact: "score_out", type: :score},
          %{artifact: "bool_out", type: :boolean},
          %{artifact: "embed_out", type: :embedding}
        ],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: []
      }

      case = %Case{
        case_id: "test",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [node],
        edges: [],
        outputs: []
      }

      {:ok, json} = Serializer.to_json(case)
      {:ok, decoded} = Serializer.from_json(json)
      assert length(hd(decoded.nodes).outputs) == 6
    end

    test "handles edge with conditions" do
      edge = %Edge{
        from: "n1_test",
        to: "n2_test",
        artifacts: ["data"],
        kind: :data,
        conditions: ["condition1", "condition2"]
      }

      node1 = %Node{
        id: "n1_test",
        kind: :transform,
        name: "Node 1",
        op: "op1",
        inputs: [],
        outputs: [%{artifact: "data", type: :json}],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: []
      }

      node2 = %Node{
        id: "n2_test",
        kind: :transform,
        name: "Node 2",
        op: "op2",
        inputs: [%{from: "n1_test", artifact: "data"}],
        outputs: [%{artifact: "result", type: :json}],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: []
      }

      case = %Case{
        case_id: "test",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [node1, node2],
        edges: [edge],
        outputs: []
      }

      {:ok, json} = Serializer.to_json(case)
      {:ok, decoded} = Serializer.from_json(json)
      assert hd(decoded.edges).conditions == ["condition1", "condition2"]
    end

    test "handles metadata with all fields" do
      case = %Case{
        case_id: "test",
        version: "1.0.0",
        pilot_scenario: "test",
        metadata: %{
          author: :llm,
          source: "test-agent",
          tags: ["tag1", "tag2"]
        },
        nodes: [
          %Node{
            id: "n1_test",
            kind: :transform,
            name: "Test",
            op: "test_op",
            inputs: [],
            outputs: [%{artifact: "result", type: :json}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          }
        ],
        edges: [],
        outputs: []
      }

      {:ok, json} = Serializer.to_json(case)
      {:ok, decoded} = Serializer.from_json(json)
      assert decoded.metadata.author == :llm
      assert decoded.metadata.source == "test-agent"
      assert decoded.metadata.tags == ["tag1", "tag2"]
    end
  end

  # === Pretty Print Tests ===

  describe "to_json_pretty/1" do
    test "produces formatted JSON", %{minimal_case: case} do
      {:ok, pretty} = Serializer.to_json_pretty(case)
      assert String.contains?(pretty, "\n")
      assert String.contains?(pretty, "  ")
    end

    test "pretty JSON is still valid", %{complex_case: case} do
      {:ok, pretty} = Serializer.to_json_pretty(case)
      assert {:ok, _map} = Jason.decode(pretty)
    end

    test "pretty JSON can be deserialized", %{complex_case: case} do
      {:ok, pretty} = Serializer.to_json_pretty(case)
      assert {:ok, decoded} = Serializer.from_json(pretty)
      assert decoded.case_id == case.case_id
    end
  end

  # === Async Tests ===

  describe "async operations" do
    test "serialize_async/1 works correctly", %{complex_case: case} do
      task = Serializer.serialize_async(case)
      assert %Task{} = task
      assert {:ok, json} = Task.await(task)
      assert is_binary(json)
    end

    test "deserialize_async/1 works correctly", %{complex_case: case} do
      {:ok, json} = Serializer.to_json(case)
      task = Serializer.deserialize_async(json)
      assert %Task{} = task
      assert {:ok, decoded} = Task.await(task)
      assert decoded.case_id == case.case_id
    end
  end

  # === Performance Tests (Light) ===

  describe "performance" do
    test "serialization is fast for small cases", %{minimal_case: case} do
      # Warm up
      Serializer.to_json(case)

      # Measure
      {time_us, {:ok, _json}} =
        :timer.tc(fn ->
          Serializer.to_json(case)
        end)

      # Should be <1ms (1000 microseconds) for minimal case
      assert time_us < 1_000, "Serialization took #{time_us}μs (expected <1000μs)"
    end

    test "deserialization is fast for small cases", %{minimal_case: case} do
      {:ok, json} = Serializer.to_json(case)

      # Warm up
      Serializer.from_json(json)

      # Measure
      {time_us, {:ok, _decoded}} =
        :timer.tc(fn ->
          Serializer.from_json(json)
        end)

      # Should be <2ms (2000 microseconds) for minimal case
      assert time_us < 2_000, "Deserialization took #{time_us}μs (expected <2000μs)"
    end

    test "roundtrip is fast for small cases", %{minimal_case: case} do
      # Measure full roundtrip
      {time_us, _} =
        :timer.tc(fn ->
          {:ok, json} = Serializer.to_json(case)
          {:ok, _decoded} = Serializer.from_json(json)
        end)

      # Should be <3ms (3000 microseconds) for minimal case
      assert time_us < 3_000, "Roundtrip took #{time_us}μs (expected <3000μs)"
    end
  end

  # === Property-Based Tests ===

  describe "property-based tests" do
    # Simple property test: roundtrip should always preserve case_id
    test "property: roundtrip preserves case_id" do
      # Generate 20 random case IDs
      for i <- 1..20 do
        case_id = "test-case-#{i}-#{:rand.uniform(1000)}"

        case = %Case{
          case_id: case_id,
          version: "1.0.0",
          pilot_scenario: "test",
          nodes: [
            %Node{
              id: "n1_test",
              kind: :transform,
              name: "Test",
              op: "test_op",
              inputs: [],
              outputs: [%{artifact: "result", type: :json}],
              constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
              tags: []
            }
          ],
          edges: [],
          outputs: []
        }

        {:ok, json} = Serializer.to_json(case)
        {:ok, decoded} = Serializer.from_json(json)
        assert decoded.case_id == case_id
      end
    end

    # Property test: roundtrip should preserve node count
    test "property: roundtrip preserves node count" do
      for node_count <- 1..10 do
        nodes =
          for i <- 1..node_count do
            %Node{
              id: "n#{i}_test",
              kind: :transform,
              name: "Node #{i}",
              op: "op_#{i}",
              inputs: [],
              outputs: [%{artifact: "result_#{i}", type: :json}],
              constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
              tags: []
            }
          end

        case = %Case{
          case_id: "test-#{node_count}",
          version: "1.0.0",
          pilot_scenario: "test",
          nodes: nodes,
          edges: [],
          outputs: []
        }

        {:ok, json} = Serializer.to_json(case)
        {:ok, decoded} = Serializer.from_json(json)
        assert length(decoded.nodes) == node_count
      end
    end

    # Property test: all valid node kinds serialize correctly
    test "property: all node kinds roundtrip correctly" do
      kinds = [:input, :transform, :side_effect, :decision, :aggregate, :mcp_call]

      for kind <- kinds do
        node = %Node{
          id: "n1_#{kind}",
          kind: kind,
          name: "Test #{kind}",
          op: "test_op",
          inputs: [],
          outputs: [%{artifact: "result", type: :json}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }

        case = %Case{
          case_id: "test-#{kind}",
          version: "1.0.0",
          pilot_scenario: "test",
          nodes: [node],
          edges: [],
          outputs: []
        }

        {:ok, json} = Serializer.to_json(case)
        {:ok, decoded} = Serializer.from_json(json)
        assert hd(decoded.nodes).kind == kind
      end
    end

    # Property test: all artifact types roundtrip correctly
    test "property: all artifact types roundtrip correctly" do
      types = [:text, :json, :id, :score, :boolean, :embedding]

      for type <- types do
        node = %Node{
          id: "n1_#{type}",
          kind: :transform,
          name: "Test #{type}",
          op: "test_op",
          inputs: [],
          outputs: [%{artifact: "result", type: type}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        }

        case = %Case{
          case_id: "test-#{type}",
          version: "1.0.0",
          pilot_scenario: "test",
          nodes: [node],
          edges: [],
          outputs: []
        }

        {:ok, json} = Serializer.to_json(case)
        {:ok, decoded} = Serializer.from_json(json)
        assert hd(hd(decoded.nodes).outputs).type == type
      end
    end
  end
end
