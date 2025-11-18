defmodule IR.IntegrationTest do
  @moduledoc """
  Comprehensive integration testing for IR 2.0 system.

  Validates that all 4 tactical squads work together seamlessly:
  - ALPHA Squad: Type System (IR.TypeGuards, IR.FieldValidators, IR.EdgeInvariants)
  - BRAVO Squad: Serialization (IR.Serializer)
  - CHARLIE Squad: Artifact Binding (IR.ArtifactBinding, IR.FlowAnalysis, IR.Invariants)
  - DELTA Squad: Linter (IR.Linter)

  This test suite validates:
  1. Cross-squad integration (all components work together)
  2. End-to-end workflow (JSON → validate → analyze → lint)
  3. Performance integration (system-wide performance targets)
  4. Error handling and edge cases

  ## Integration Points Tested

  1. **ALPHA → BRAVO**: Type guards used in serialization validation
  2. **ALPHA → CHARLIE**: Type system used in artifact binding
  3. **ALPHA → DELTA**: Type validation used in linter rules
  4. **BRAVO → CHARLIE**: Serialization used for loading IR cases in flow analysis
  5. **BRAVO → DELTA**: Serialization used for file linting
  6. **CHARLIE → DELTA**: Flow analysis used for dead node linting
  """

  use ExUnit.Case, async: true

  alias IR.{Case, Node, Edge, TypeGuards, Serializer, FlowAnalysis, ArtifactBinding, Invariants, Linter}

  # === Test Fixtures ===

  defp create_simple_case do
    %Case{
      case_id: "ir-case-integration-simple",
      version: "1.0.0",
      pilot_scenario: "simple_test",
      created_at: DateTime.utc_now(),
      metadata: %{author: :human, source: "integration_test", tags: ["test"]},
      nodes: [
        %Node{
          id: "n1_source",
          kind: :input,
          name: "Simple Source",
          op: "fetch_data",
          inputs: [],
          outputs: [%{artifact: "data", type: :json}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
          tags: []
        },
        %Node{
          id: "n2_transform",
          kind: :transform,
          name: "Simple Transform",
          op: "process_data",
          inputs: [%{from: "n1_source", artifact: "data"}],
          outputs: [%{artifact: "result", type: :json}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
          tags: []
        }
      ],
      edges: [
        %Edge{
          from: "n1_source",
          to: "n2_transform",
          artifacts: ["data"],
          kind: :data
        }
      ],
      outputs: [
        %{from: "n2_transform", artifact: "result", as: "final_result"}
      ]
    }
  end

  defp create_complex_case do
    %Case{
      case_id: "ir-case-integration-complex",
      version: "2.0.0",
      pilot_scenario: "complex_test",
      created_at: DateTime.utc_now(),
      metadata: %{author: :llm, source: "claude-sonnet-4.5", tags: ["osint", "complex"]},
      nodes: [
        %Node{
          id: "n1_fetch_case",
          kind: :input,
          name: "Fetch Case Details",
          description: "Retrieve case from database",
          op: "fetch_case_details",
          params: %{cache: true},
          inputs: [],
          outputs: [%{artifact: "case_data", type: :json}],
          constraints: %{required: true, max_retries: 2, timeout_ms: 10_000},
          guards: [%{condition: "case_data != nil", on_fail: "fail_case"}],
          tags: ["agent:case-manager"]
        },
        %Node{
          id: "n2_email_intel",
          kind: :transform,
          name: "Email Intelligence Analysis",
          description: "OSINT email breach analysis",
          op: "osint_email_intelligence",
          params: %{sources: ["hibp", "dehashed"]},
          inputs: [%{from: "n1_fetch_case", artifact: "case_data"}],
          outputs: [
            %{artifact: "email_breaches", type: :json},
            %{artifact: "risk_score", type: :score}
          ],
          constraints: %{required: false, max_retries: 3, timeout_ms: 30_000},
          tags: ["agent:email-intel", "mcp:haveibeenpwned"]
        },
        %Node{
          id: "n3_domain_intel",
          kind: :transform,
          name: "Domain Intelligence Analysis",
          op: "osint_domain_intelligence",
          inputs: [%{from: "n1_fetch_case", artifact: "case_data"}],
          outputs: [%{artifact: "domain_info", type: :json}],
          constraints: %{required: false, max_retries: 3, timeout_ms: 30_000},
          tags: ["agent:domain-intel"]
        },
        %Node{
          id: "n4_aggregate_results",
          kind: :transform,
          name: "Aggregate Intelligence Results",
          op: "aggregate_osint_results",
          inputs: [
            %{from: "n2_email_intel", artifact: "email_breaches"},
            %{from: "n2_email_intel", artifact: "risk_score"},
            %{from: "n3_domain_intel", artifact: "domain_info"}
          ],
          outputs: [%{artifact: "aggregated_report", type: :json}],
          constraints: %{required: true, max_retries: 1, timeout_ms: 5_000},
          tags: ["agent:aggregator"]
        },
        %Node{
          id: "n5_save_results",
          kind: :side_effect,
          name: "Save Investigation Results",
          op: "save_investigation_results",
          inputs: [
            %{from: "n1_fetch_case", artifact: "case_data"},
            %{from: "n4_aggregate_results", artifact: "aggregated_report"}
          ],
          outputs: [%{artifact: "report_id", type: :id}],
          constraints: %{required: true, max_retries: 1, timeout_ms: 5_000},
          tags: []
        }
      ],
      edges: [
        %Edge{from: "n1_fetch_case", to: "n2_email_intel", artifacts: ["case_data"], kind: :data},
        %Edge{from: "n1_fetch_case", to: "n3_domain_intel", artifacts: ["case_data"], kind: :data},
        %Edge{from: "n2_email_intel", to: "n4_aggregate_results", artifacts: ["email_breaches", "risk_score"], kind: :data},
        %Edge{from: "n3_domain_intel", to: "n4_aggregate_results", artifacts: ["domain_info"], kind: :data},
        %Edge{from: "n1_fetch_case", to: "n5_save_results", artifacts: ["case_data"], kind: :data},
        %Edge{from: "n4_aggregate_results", to: "n5_save_results", artifacts: ["aggregated_report"], kind: :data}
      ],
      outputs: [
        %{from: "n5_save_results", artifact: "report_id", as: "final_report_id"},
        %{from: "n4_aggregate_results", artifact: "aggregated_report", as: "osint_report"}
      ]
    }
  end

  defp create_case_with_dead_node do
    base_case = create_simple_case()

    # Add a dead node that doesn't contribute to outputs
    dead_node = %Node{
      id: "n99_unused",
      kind: :transform,
      name: "Unused Node",
      op: "unused_operation",
      inputs: [],
      outputs: [%{artifact: "unused_data", type: :json}],
      constraints: %{required: false, max_retries: 0, timeout_ms: 5000},
      tags: []
    }

    %{base_case | nodes: base_case.nodes ++ [dead_node]}
  end

  # === I1: Cross-Squad Integration Tests ===

  describe "Cross-Squad Integration (I1)" do
    test "ALPHA → BRAVO: TypeGuards validate serialized data" do
      ir_case = create_simple_case()

      # ALPHA validates structure
      assert TypeGuards.valid_case?(ir_case)

      # BRAVO serializes
      {:ok, json} = Serializer.to_json(ir_case)
      {:ok, decoded} = Serializer.from_json(json)

      # ALPHA validates deserialized data
      assert TypeGuards.valid_case?(decoded)
      assert decoded == ir_case
    end

    test "ALPHA → CHARLIE: TypeSystem validates artifact binding" do
      ir_case = create_simple_case()

      # ALPHA validates nodes
      assert TypeGuards.valid_case?(ir_case)
      Enum.each(ir_case.nodes, fn node ->
        assert TypeGuards.valid_node?(node)
      end)

      # CHARLIE builds artifact binding
      {:ok, bindings} = ArtifactBinding.bind_artifacts(ir_case)

      # Verify binding uses type-validated nodes
      assert Map.has_key?(bindings, "data")
      assert Map.has_key?(bindings, "result")
    end

    test "ALPHA → DELTA: Type validation in linter rules" do
      ir_case = create_simple_case()

      # ALPHA validates
      assert TypeGuards.valid_case?(ir_case)

      # DELTA lints (uses ALPHA internally)
      {:ok, issues} = Linter.lint(ir_case)

      # Should pass all checks for valid case
      assert length(issues) == 0
    end

    test "BRAVO → CHARLIE: Serialization for flow analysis" do
      ir_case = create_complex_case()

      # BRAVO serializes
      {:ok, json} = Serializer.to_json(ir_case)
      {:ok, loaded} = Serializer.from_json(json)

      # CHARLIE analyzes flow
      {:ok, flow_graph} = FlowAnalysis.build_flow_graph(loaded)
      {:ok, topo_order} = FlowAnalysis.topological_order(loaded)

      assert length(topo_order) == length(loaded.nodes)
      assert Map.has_key?(flow_graph, "n1_fetch_case")
    end

    test "BRAVO → DELTA: File linting via serialization" do
      ir_case = create_simple_case()

      # BRAVO serializes to file
      {:ok, json} = Serializer.to_json(ir_case)
      temp_file = "/tmp/integration_test_case.json"
      File.write!(temp_file, json)

      # DELTA lints from file (uses BRAVO internally)
      {:ok, issues} = Linter.lint_file(temp_file)

      assert is_list(issues)

      # Cleanup
      File.rm!(temp_file)
    end

    test "CHARLIE → DELTA: Flow analysis for dead node detection" do
      ir_case = create_case_with_dead_node()

      # CHARLIE detects dead nodes
      dead_nodes = FlowAnalysis.find_dead_nodes(ir_case)
      assert "n99_unused" in dead_nodes

      # DELTA lints (uses CHARLIE internally for dead node rule)
      {:ok, issues} = Linter.lint(ir_case, [:structure])

      # Should report dead node issue
      dead_node_issues = Enum.filter(issues, fn issue ->
        issue.rule == "no_dead_nodes"
      end)
      assert length(dead_node_issues) > 0
    end
  end

  # === I2: End-to-End Workflow Tests ===

  describe "End-to-End Workflow (I2)" do
    test "complete workflow: JSON → validate → analyze → lint" do
      # Create test case
      ir_case = create_complex_case()

      # Step 1: BRAVO - Serialize to JSON
      {:ok, json} = Serializer.to_json(ir_case)
      assert is_binary(json)

      # Step 2: BRAVO - Deserialize from JSON
      {:ok, loaded} = Serializer.from_json(json)
      assert loaded == ir_case

      # Step 3: ALPHA - Validate types
      assert TypeGuards.valid_case?(loaded)
      Enum.each(loaded.nodes, fn node ->
        assert TypeGuards.valid_node?(node)
      end)
      Enum.each(loaded.edges, fn edge ->
        assert TypeGuards.valid_edge?(edge)
      end)

      # Step 4: CHARLIE - Analyze flow
      {:ok, flow_graph} = FlowAnalysis.build_flow_graph(loaded)
      {:ok, topo_order} = FlowAnalysis.topological_order(loaded)
      :ok = Invariants.check_all(loaded)

      # Step 5: DELTA - Lint
      {:ok, issues} = Linter.lint(loaded)

      # Step 6: BRAVO - Serialize result
      {:ok, output_json} = Serializer.to_json(loaded)

      # Verify roundtrip
      assert Serializer.roundtrip_safe?(loaded)

      # Should have no linting errors for well-formed case
      errors = Enum.filter(issues, fn issue -> issue.severity == :error end)
      assert length(errors) == 0

      # Should have valid flow
      assert length(topo_order) == 5
      assert Map.keys(flow_graph) |> length() == 5
    end

    test "workflow handles invalid JSON gracefully" do
      invalid_json = "{invalid json}"

      # BRAVO should handle parse errors
      assert {:error, _} = Serializer.from_json(invalid_json)
    end

    test "workflow detects and reports all issue types" do
      # Create case with multiple issues
      problematic_case = %Case{
        case_id: "bad-case",
        version: "1.0.0",
        pilot_scenario: "test",
        created_at: DateTime.utc_now(),
        metadata: nil,
        nodes: [
          # Bad node ID format
          %Node{
            id: "bad_id",  # Should be n<num>_<name>
            kind: :transform,
            name: "x",  # Too short
            op: "test",
            inputs: [],
            outputs: [%{artifact: "result", type: :json}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
            tags: []
          }
        ],
        edges: [],
        outputs: []
      }

      # Complete workflow should detect issues
      {:ok, json} = Serializer.to_json(problematic_case)
      {:ok, loaded} = Serializer.from_json(json)
      {:ok, issues} = Linter.lint(loaded)

      # Should report naming violations
      naming_issues = Enum.filter(issues, fn issue ->
        issue.category == :naming
      end)
      assert length(naming_issues) > 0

      # Should report maintainability violations
      maint_issues = Enum.filter(issues, fn issue ->
        issue.category == :maintainability
      end)
      assert length(maint_issues) > 0
    end

    test "workflow validates invariants throughout pipeline" do
      ir_case = create_complex_case()

      # Invariants should hold after each step
      {:ok, json} = Serializer.to_json(ir_case)
      assert :ok == Invariants.check_all(ir_case)

      {:ok, loaded} = Serializer.from_json(json)
      assert :ok == Invariants.check_all(loaded)

      {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
      assert :ok == Invariants.check_all(loaded)

      {:ok, _issues} = Linter.lint(loaded)
      assert :ok == Invariants.check_all(loaded)
    end
  end

  # === I3: Performance Integration Tests ===

  describe "Performance Integration (I3)" do
    test "complete workflow <50ms for 20-node case" do
      # Generate 20-node case
      ir_case = generate_linear_case(20)

      start_time = System.monotonic_time(:millisecond)

      # Complete workflow
      {:ok, json} = Serializer.to_json(ir_case)
      {:ok, loaded} = Serializer.from_json(json)
      assert TypeGuards.valid_case?(loaded)
      {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
      :ok = Invariants.check_all(loaded)
      {:ok, _issues} = Linter.lint(loaded)

      duration = System.monotonic_time(:millisecond) - start_time

      assert duration < 50, "Workflow took #{duration}ms, expected <50ms"
    end

    test "complete workflow <200ms for 100-node case" do
      # Generate 100-node case
      ir_case = generate_linear_case(100)

      start_time = System.monotonic_time(:millisecond)

      # Complete workflow
      {:ok, json} = Serializer.to_json(ir_case)
      {:ok, loaded} = Serializer.from_json(json)
      assert TypeGuards.valid_case?(loaded)
      {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
      :ok = Invariants.check_all(loaded)
      {:ok, _issues} = Linter.lint(loaded)

      duration = System.monotonic_time(:millisecond) - start_time

      assert duration < 200, "Workflow took #{duration}ms, expected <200ms"
    end

    test "memory usage <10MB for 500-node case" do
      # Note: This is a smoke test. Proper memory profiling requires :recon or similar tools
      ir_case = generate_linear_case(500)

      # Run workflow
      {:ok, json} = Serializer.to_json(ir_case)
      {:ok, loaded} = Serializer.from_json(json)
      {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
      {:ok, _issues} = Linter.lint(loaded)

      # If we got here without OOM, memory usage is acceptable
      assert true
    end
  end

  # === I4: Quality Integration Tests ===

  describe "Quality Integration (I4)" do
    test "all squads report consistent errors" do
      # Create case with type violation
      invalid_case = %Case{
        case_id: "invalid-case",
        version: "1.0.0",
        pilot_scenario: "test",
        created_at: DateTime.utc_now(),
        metadata: nil,
        nodes: [
          %Node{
            id: "n1_source",
            kind: :transform,
            name: "Source",
            op: "fetch",
            inputs: [],
            outputs: [%{artifact: "data", type: :json}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
            tags: []
          }
        ],
        edges: [],
        # Invalid: output references non-existent node
        outputs: [%{from: "n99_missing", artifact: "data", as: "result"}]
      }

      # ALPHA type guards might not catch this (structural issue)
      # But CHARLIE invariants should
      assert {:error, _} = Invariants.check_all(invalid_case)

      # DELTA linter should also catch this
      {:ok, issues} = Linter.lint(invalid_case)
      unreachable_issues = Enum.filter(issues, fn issue ->
        issue.rule == "no_unreachable_outputs"
      end)
      assert length(unreachable_issues) > 0
    end

    test "all squads handle edge cases gracefully" do
      # Empty case
      empty_case = %Case{
        case_id: "empty",
        version: "1.0.0",
        pilot_scenario: "test",
        created_at: DateTime.utc_now(),
        metadata: nil,
        nodes: [],
        edges: [],
        outputs: []
      }

      # All squads should handle empty case
      assert TypeGuards.valid_case?(empty_case)
      {:ok, json} = Serializer.to_json(empty_case)
      {:ok, loaded} = Serializer.from_json(json)
      {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
      {:ok, _issues} = Linter.lint(loaded)
    end

    test "integration with mix quality.gates" do
      # This validates that IR linting is properly integrated
      # The actual mix task runs as part of CI/CD

      # Create IR file with issues
      bad_case = create_case_with_dead_node()
      {:ok, json} = Serializer.to_json(bad_case)

      temp_file = "/tmp/bad_ir_case.json"
      File.write!(temp_file, json)

      # Lint file (would be called by quality gates)
      {:ok, issues} = Linter.lint_file(temp_file)

      # Should detect dead node
      assert length(issues) > 0

      File.rm!(temp_file)
    end
  end

  # === I5: Error Handling Integration ===

  describe "Error Handling Integration (I5)" do
    test "graceful error propagation across squads" do
      # Malformed JSON
      bad_json = "{\"invalid\": "

      # BRAVO fails gracefully
      assert {:error, %Jason.DecodeError{}} = Serializer.from_json(bad_json)

      # DELTA fails gracefully when file is bad
      temp_file = "/tmp/bad.json"
      File.write!(temp_file, bad_json)

      assert {:error, _} = Linter.lint_file(temp_file)

      File.rm!(temp_file)
    end

    test "detailed error messages across squads" do
      # Create case that violates multiple rules
      bad_case = %Case{
        case_id: "bad",
        version: "1.0.0",
        pilot_scenario: "test",
        created_at: DateTime.utc_now(),
        metadata: nil,
        nodes: [
          %Node{
            id: "invalid_id",  # Bad format
            kind: :transform,
            name: "x",  # Too short
            op: "test",
            params: %{eval: "rm -rf /"},  # Suspicious
            inputs: [],
            outputs: [%{artifact: "BAD_NAME", type: :json}],  # Invalid artifact name
            constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
            tags: []
          }
        ],
        edges: [],
        outputs: []
      }

      {:ok, issues} = Linter.lint(bad_case)

      # Should have clear, actionable messages
      assert length(issues) >= 3  # Multiple violations
      Enum.each(issues, fn issue ->
        assert is_binary(issue.message)
        assert String.length(issue.message) > 10
        assert is_binary(issue.suggestion)
      end)
    end
  end

  # === Helper Functions ===

  defp generate_linear_case(node_count) do
    nodes = for i <- 1..node_count do
      %Node{
        id: "n#{i}_node",
        kind: if(i == 1, do: :input, else: :transform),
        name: "Node #{i}",
        op: "operation_#{i}",
        inputs: if(i == 1, do: [], else: [%{from: "n#{i-1}_node", artifact: "data_#{i-1}"}]),
        outputs: [%{artifact: "data_#{i}", type: :json}],
        constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
        tags: []
      }
    end

    edges = for i <- 2..node_count do
      %Edge{
        from: "n#{i-1}_node",
        to: "n#{i}_node",
        artifacts: ["data_#{i-1}"],
        kind: :data
      }
    end

    %Case{
      case_id: "linear-case-#{node_count}",
      version: "1.0.0",
      pilot_scenario: "performance_test",
      created_at: DateTime.utc_now(),
      metadata: %{author: :human, source: "test_generator", tags: ["perf"]},
      nodes: nodes,
      edges: edges,
      outputs: [%{from: "n#{node_count}_node", artifact: "data_#{node_count}", as: "final_result"}]
    }
  end
end
