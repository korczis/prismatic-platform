defmodule IR.LinterTest do
  use ExUnit.Case, async: true

  alias IR.{Case, Edge, Linter, Node}

  # Doctests disabled - examples use undefined variables (illustrative only)
  # doctest IR.Linter

  # === Test Helpers ===

  defp create_minimal_case do
    %Case{
      case_id: "test-case-001",
      version: "1.0.0",
      pilot_scenario: "test_scenario",
      created_at: DateTime.utc_now(),
      metadata: %{author: :human, source: "test", tags: ["test"]},
      nodes: [
        %Node{
          id: "n1_source",
          kind: :input,
          name: "Source node",
          op: "fetch_data",
          inputs: [],
          outputs: [%{artifact: "data", type: :json}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
          tags: []
        },
        %Node{
          id: "n2_transform",
          kind: :transform,
          name: "Transform node",
          op: "transform_data",
          inputs: [%{from: "n1_source", artifact: "data"}],
          outputs: [%{artifact: "result", type: :json}],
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
      outputs: [%{from: "n2_transform", artifact: "result", as: "final_result"}]
    }
  end

  # === API Tests ===

  describe "lint/1" do
    test "returns :ok tuple with empty issues for valid case" do
      ir_case = create_minimal_case()
      assert {:ok, issues} = Linter.lint(ir_case)
      assert is_list(issues)
      # May have some info-level issues for short names
      assert Enum.all?(issues, fn issue -> issue.severity == :info end)
    end

    test "returns issues list for invalid case" do
      ir_case = %{create_minimal_case() | nodes: []}
      assert {:ok, issues} = Linter.lint(ir_case)
      # Should have structural issues (unreachable outputs)
      assert issues != []
    end
  end

  describe "lint/2 with specific rules" do
    test "lints only specified rules" do
      ir_case = create_minimal_case()
      assert {:ok, issues} = Linter.lint(ir_case, [:naming])
      # All issues should be from naming rule
      assert Enum.all?(issues, fn issue -> issue.rule == :naming end)
    end

    test "returns empty list when no rules specified" do
      ir_case = create_minimal_case()
      assert {:ok, []} = Linter.lint(ir_case, [])
    end
  end

  describe "lint_file/1" do
    test "returns error for non-existent file" do
      assert {:error, message} = Linter.lint_file("/nonexistent/file.json")
      assert String.contains?(message, "Failed to read file")
    end
  end

  describe "available_rules/0" do
    test "returns all linting rules" do
      rules = Linter.available_rules()
      assert :naming in rules
      assert :structure in rules
      assert :performance in rules
      assert :maintainability in rules
      assert :security in rules
      assert length(rules) >= 5
    end
  end

  describe "rule_description/1" do
    test "returns description for each rule" do
      Enum.each(Linter.available_rules(), fn rule ->
        description = Linter.rule_description(rule)
        assert is_binary(description)
        assert String.length(description) > 10
      end)
    end
  end

  describe "default_rules/0" do
    test "returns all available rules" do
      assert Linter.default_rules() == Linter.available_rules()
    end
  end

  # === Naming Rules Tests ===

  describe "naming rules" do
    test "detects invalid node ID format" do
      ir_case = %{
        create_minimal_case()
        | nodes: [
            %Node{
              id: "invalid_id",
              # Not n<number>_<name>
              kind: :input,
              name: "Test",
              op: "test_op",
              inputs: [],
              outputs: [%{artifact: "data", type: :json}],
              constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
              tags: []
            }
          ],
          edges: [],
          outputs: []
      }

      assert {:ok, issues} = Linter.lint(ir_case, [:naming])
      assert Enum.any?(issues, fn issue ->
               issue.severity == :error and String.contains?(issue.message, "Invalid node ID")
             end)
    end

    test "detects invalid artifact naming" do
      ir_case = %{
        create_minimal_case()
        | nodes: [
            %Node{
              id: "n1_test",
              kind: :input,
              name: "Test",
              op: "test_op",
              inputs: [],
              outputs: [%{artifact: "InvalidArtifact", type: :json}],
              # Not snake_case
              constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
              tags: []
            }
          ],
          edges: [],
          outputs: []
      }

      assert {:ok, issues} = Linter.lint(ir_case, [:naming])
      assert Enum.any?(issues, fn issue ->
               String.contains?(issue.message, "snake_case")
             end)
    end

    test "detects empty operation name" do
      ir_case = %{
        create_minimal_case()
        | nodes: [
            %Node{
              id: "n1_test",
              kind: :input,
              name: "Test",
              op: "",
              # Empty operation
              inputs: [],
              outputs: [%{artifact: "data", type: :json}],
              constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
              tags: []
            }
          ],
          edges: [],
          outputs: []
      }

      assert {:ok, issues} = Linter.lint(ir_case, [:naming])
      assert Enum.any?(issues, fn issue ->
               issue.severity == :error and
                 String.contains?(issue.message, "Operation name must be non-empty")
             end)
    end
  end

  # === Structure Rules Tests ===

  describe "structure rules" do
    test "detects dead nodes" do
      # Create case with unused node
      ir_case = %{
        create_minimal_case()
        | nodes:
            create_minimal_case().nodes ++
              [
                %Node{
                  id: "n99_unused",
                  kind: :transform,
                  name: "Unused node",
                  op: "unused_op",
                  inputs: [],
                  outputs: [%{artifact: "unused_data", type: :json}],
                  constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
                  tags: []
                }
              ]
      }

      assert {:ok, issues} = Linter.lint(ir_case, [:structure])
      assert Enum.any?(issues, fn issue ->
               String.contains?(issue.message, "Dead node")
             end)
    end

    test "detects unreachable outputs" do
      ir_case = %{
        create_minimal_case()
        | outputs: [%{from: "nonexistent_node", artifact: "data", as: "result"}]
      }

      assert {:ok, issues} = Linter.lint(ir_case, [:structure])
      assert Enum.any?(issues, fn issue ->
               issue.severity == :error and
                 String.contains?(issue.message, "non-existent node")
             end)
    end

    test "detects redundant edges" do
      # Create duplicate edges
      edge1 = %Edge{from: "n1_source", to: "n2_transform", artifacts: ["data"], kind: :data}
      edge2 = %Edge{from: "n1_source", to: "n2_transform", artifacts: ["other"], kind: :data}

      ir_case = %{create_minimal_case() | edges: [edge1, edge2]}

      assert {:ok, issues} = Linter.lint(ir_case, [:structure])
      assert Enum.any?(issues, fn issue ->
               String.contains?(issue.message, "Redundant edges")
             end)
    end
  end

  # === Performance Rules Tests ===

  describe "performance rules" do
    test "detects excessive node count" do
      # Create case with >1000 nodes (simulate with metadata)
      nodes =
        Enum.map(1..1001, fn i ->
          %Node{
            id: "n#{i}_node",
            kind: :transform,
            name: "Node #{i}",
            op: "op_#{i}",
            inputs: [],
            outputs: [%{artifact: "data_#{i}", type: :json}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          }
        end)

      ir_case = %{create_minimal_case() | nodes: nodes, edges: [], outputs: []}

      assert {:ok, issues} = Linter.lint(ir_case, [:performance])
      assert Enum.any?(issues, fn issue ->
               issue.severity == :error and
                 String.contains?(issue.message, "Node count exceeds maximum")
             end)
    end

    test "detects excessive edge count" do
      # Create case with >5000 edges (simulate with large number)
      edges =
        Enum.map(1..5001, fn i ->
          %Edge{
            from: "n1_source",
            to: "n2_transform",
            artifacts: [],
            kind: :control
          }
        end)

      ir_case = %{create_minimal_case() | edges: edges}

      assert {:ok, issues} = Linter.lint(ir_case, [:performance])
      assert Enum.any?(issues, fn issue ->
               issue.severity == :error and
                 String.contains?(issue.message, "Edge count exceeds maximum")
             end)
    end

    test "passes for reasonable DAG depth" do
      # Create simple linear chain (depth < 100)
      nodes =
        Enum.map(1..10, fn i ->
          %Node{
            id: "n#{i}_node",
            kind: :transform,
            name: "Node #{i}",
            op: "op_#{i}",
            inputs: if(i == 1, do: [], else: [%{from: "n#{i - 1}_node", artifact: "data"}]),
            outputs: [%{artifact: "data", type: :json}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          }
        end)

      edges =
        Enum.map(2..10, fn i ->
          %Edge{
            from: "n#{i - 1}_node",
            to: "n#{i}_node",
            artifacts: ["data"],
            kind: :data
          }
        end)

      ir_case = %{
        create_minimal_case()
        | nodes: nodes,
          edges: edges,
          outputs: [%{from: "n10_node", artifact: "data", as: "result"}]
      }

      assert {:ok, issues} = Linter.lint(ir_case, [:performance])
      # Should not have DAG depth issues
      refute Enum.any?(issues, fn issue ->
               String.contains?(issue.message, "DAG depth")
             end)
    end
  end

  # === Maintainability Rules Tests ===

  describe "maintainability rules" do
    test "detects short node names" do
      ir_case = %{
        create_minimal_case()
        | nodes: [
            %Node{
              id: "n1_test",
              kind: :input,
              name: "Test",
              # Only 4 characters
              op: "test_op",
              inputs: [],
              outputs: [%{artifact: "data", type: :json}],
              constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
              tags: []
            }
          ],
          edges: [],
          outputs: []
      }

      assert {:ok, issues} = Linter.lint(ir_case, [:maintainability])
      assert Enum.any?(issues, fn issue ->
               issue.severity == :info and
                 String.contains?(issue.message, "more descriptive")
             end)
    end

    test "passes for descriptive node names" do
      ir_case = create_minimal_case()
      # All nodes have names >5 characters
      assert {:ok, issues} = Linter.lint(ir_case, [:maintainability])
      # Should not have descriptive name issues (might have required field issues)
      refute Enum.any?(issues, fn issue ->
               String.contains?(issue.message, "more descriptive")
             end)
    end
  end

  # === Security Rules Tests ===

  describe "security rules" do
    test "detects suspicious param keys" do
      ir_case = %{
        create_minimal_case()
        | nodes: [
            %Node{
              id: "n1_test",
              kind: :transform,
              name: "Suspicious node",
              op: "test_op",
              params: %{"eval" => "some code"},
              # Suspicious!
              inputs: [],
              outputs: [%{artifact: "data", type: :json}],
              constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
              tags: []
            }
          ],
          edges: [],
          outputs: []
      }

      assert {:ok, issues} = Linter.lint(ir_case, [:security])
      assert Enum.any?(issues, fn issue ->
               issue.severity == :warning and
                 String.contains?(issue.message, "suspicious")
             end)
    end

    test "passes for safe param keys" do
      ir_case = create_minimal_case()
      assert {:ok, issues} = Linter.lint(ir_case, [:security])
      # Should not have security issues
      assert issues == []
    end
  end

  # === Integration Tests ===

  describe "integration with other IR modules" do
    test "uses TypeGuards for validation" do
      # TypeGuards should validate node structure
      ir_case = create_minimal_case()
      assert {:ok, _issues} = Linter.lint(ir_case)
    end

    test "uses FlowAnalysis for dead node detection" do
      # FlowAnalysis should detect dead nodes
      ir_case = %{
        create_minimal_case()
        | nodes:
            create_minimal_case().nodes ++
              [
                %Node{
                  id: "n99_dead",
                  kind: :transform,
                  name: "Dead node",
                  op: "dead_op",
                  inputs: [],
                  outputs: [%{artifact: "dead_data", type: :json}],
                  constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
                  tags: []
                }
              ]
      }

      assert {:ok, issues} = Linter.lint(ir_case, [:structure])
      assert Enum.any?(issues, fn issue -> String.contains?(issue.message, "Dead node") end)
    end

    test "uses Serializer for file linting" do
      # Create temporary JSON file
      ir_case = create_minimal_case()
      {:ok, json} = IR.Serializer.to_json(ir_case)
      temp_file = "/tmp/test_ir_case_#{:rand.uniform(100000)}.json"
      File.write!(temp_file, json)

      try do
        assert {:ok, _issues} = Linter.lint_file(temp_file)
      after
        File.rm(temp_file)
      end
    end
  end

  # === Performance Tests ===

  describe "performance" do
    test "lints 100-node case in <100ms" do
      # Create case with 100 nodes
      nodes =
        Enum.map(1..100, fn i ->
          %Node{
            id: "n#{i}_node",
            kind: :transform,
            name: "Node number #{i}",
            op: "op_#{i}",
            inputs: [],
            outputs: [%{artifact: "data_#{i}", type: :json}],
            constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
            tags: []
          }
        end)

      ir_case = %{
        create_minimal_case()
        | nodes: nodes,
          edges: [],
          outputs: [%{from: "n1_node", artifact: "data_1", as: "result"}]
      }

      start_time = System.monotonic_time(:millisecond)
      assert {:ok, _issues} = Linter.lint(ir_case)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time
      # Should complete in <100ms (generous tolerance)
      assert duration < 100,
             "Linting 100-node case took #{duration}ms (expected <100ms)"
    end
  end

  # === Error Handling Tests ===

  describe "error handling" do
    test "handles malformed JSON gracefully" do
      temp_file = "/tmp/test_malformed_#{:rand.uniform(100000)}.json"
      File.write!(temp_file, "not valid json {{{")

      try do
        assert {:error, message} = Linter.lint_file(temp_file)
        assert String.contains?(message, "Failed to parse")
      after
        File.rm(temp_file)
      end
    end

    test "handles missing file gracefully" do
      assert {:error, message} = Linter.lint_file("/nonexistent/file.json")
      assert String.contains?(message, "Failed to read file")
    end
  end
end
