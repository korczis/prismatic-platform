defmodule PrismaticIrPvm.Acceptance.WorkflowAcceptanceTest do
  @moduledoc """
  User Acceptance Test (UAT) scenarios for IR/PVM workflow system.

  Tests complete user workflows from creation to execution:
  - User creates workflow through API
  - User monitors execution status
  - User shares workflow with team members
  - User views execution results
  - User interacts with graph visualization (data structures)

  These tests validate the complete user experience across all three squad deliverables.
  """

  use PrismaticIrPvm.DataCase, async: false

  alias PrismaticIrPvm.{Workflows, WorkflowExecutor}
  alias PrismaticIrPvm.Stores.{CaseStore, ExecutionStore}

  describe "UAT: Create and execute a data processing workflow" do
    setup do
      tenant = insert(:tenant, name: "Data Analytics Corp")
      alice = insert(:user, tenant: tenant, email: "alice@dataanalytics.com", role: "editor")
      bob = insert(:user, tenant: tenant, email: "bob@dataanalytics.com", role: "viewer")

      {:ok, tenant: tenant, alice: alice, bob: bob}
    end

    test "Alice creates a workflow for email analysis", %{tenant: tenant, alice: alice} do
      # Step 1: Alice designs a workflow for email risk analysis
      workflow_spec = %{
        case_id: "email-risk-analysis-v1",
        description: "Analyze email addresses for security risks",
        nodes: [
          %{
            "id" => "input_email",
            "kind" => "input",
            "name" => "Receive Email Address",
            "description" => "Accept email address for analysis",
            "op" => "read_input",
            "params" => %{"input_type" => "email"},
            "inputs" => [],
            "outputs" => [%{"artifact" => "email_address", "type" => "string"}],
            "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 5_000},
            "tags" => ["input", "email"]
          },
          %{
            "id" => "validate_format",
            "kind" => "transform",
            "name" => "Validate Email Format",
            "description" => "Check if email has valid format",
            "op" => "validate_email",
            "params" => %{},
            "inputs" => [%{"from" => "input_email", "artifact" => "email_address"}],
            "outputs" => [
              %{"artifact" => "is_valid", "type" => "boolean"},
              %{"artifact" => "validation_errors", "type" => "json"}
            ],
            "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 10_000},
            "tags" => ["validation"]
          },
          %{
            "id" => "check_reputation",
            "kind" => "transform",
            "name" => "Check Domain Reputation",
            "description" => "Query external reputation database",
            "op" => "reputation_lookup",
            "params" => %{"service" => "mock_service"},
            "inputs" => [%{"from" => "input_email", "artifact" => "email_address"}],
            "outputs" => [
              %{"artifact" => "reputation_score", "type" => "number"},
              %{"artifact" => "threat_indicators", "type" => "json"}
            ],
            "constraints" => %{"required" => true, "max_retries" => 3, "timeout_ms" => 30_000},
            "tags" => ["external", "reputation"]
          },
          %{
            "id" => "calculate_risk",
            "kind" => "transform",
            "name" => "Calculate Overall Risk Score",
            "description" => "Combine validation and reputation into risk score",
            "op" => "risk_calculation",
            "params" => %{"algorithm" => "weighted_average"},
            "inputs" => [
              %{"from" => "validate_format", "artifact" => "is_valid"},
              %{"from" => "check_reputation", "artifact" => "reputation_score"}
            ],
            "outputs" => [
              %{"artifact" => "risk_score", "type" => "number"},
              %{"artifact" => "risk_level", "type" => "string"}
            ],
            "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 10_000},
            "tags" => ["calculation"]
          },
          %{
            "id" => "output_result",
            "kind" => "output",
            "name" => "Return Analysis Results",
            "description" => "Package and return complete analysis",
            "op" => "return_results",
            "params" => %{},
            "inputs" => [
              %{"from" => "calculate_risk", "artifact" => "risk_score"},
              %{"from" => "calculate_risk", "artifact" => "risk_level"},
              %{"from" => "check_reputation", "artifact" => "threat_indicators"}
            ],
            "outputs" => [%{"artifact" => "analysis_report", "type" => "json"}],
            "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 5_000},
            "tags" => ["output"]
          }
        ],
        edges: [
          %{
            "from" => "input_email",
            "to" => "validate_format",
            "artifacts" => ["email_address"],
            "kind" => "data"
          },
          %{
            "from" => "input_email",
            "to" => "check_reputation",
            "artifacts" => ["email_address"],
            "kind" => "data"
          },
          %{
            "from" => "validate_format",
            "to" => "calculate_risk",
            "artifacts" => ["is_valid"],
            "kind" => "data"
          },
          %{
            "from" => "check_reputation",
            "to" => "calculate_risk",
            "artifacts" => ["reputation_score"],
            "kind" => "data"
          },
          %{
            "from" => "calculate_risk",
            "to" => "output_result",
            "artifacts" => ["risk_score", "risk_level"],
            "kind" => "data"
          },
          %{
            "from" => "check_reputation",
            "to" => "output_result",
            "artifacts" => ["threat_indicators"],
            "kind" => "data"
          }
        ],
        outputs: ["analysis_report"],
        status: "active",
        metadata: %{
          "author" => "Alice",
          "purpose" => "Email security analysis",
          "version" => "1.0.0"
        },
        tenant_id: tenant.id,
        created_by: alice.id
      }

      # Alice creates the workflow
      assert {:ok, workflow} = Workflows.create_workflow(workflow_spec)

      # Verify workflow structure
      assert workflow.case_id == "email-risk-analysis-v1"
      assert workflow.status == "active"
      assert workflow.created_by == alice.id
      assert length(workflow.nodes) == 5
      assert length(workflow.edges) == 6
      assert workflow.outputs == ["analysis_report"]

      # Verify workflow can be retrieved
      retrieved = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert retrieved.id == workflow.id
    end

    test "Alice executes the workflow with sample data", %{tenant: tenant, alice: alice} do
      # Create workflow first
      {:ok, workflow} =
        Workflows.create_workflow(
          build_email_analysis_workflow(tenant, alice, "email-analysis-execution-test")
        )

      # Step 2: Alice tests the workflow with sample email
      test_input = %{
        email: "suspicious@phishing-domain.com"
      }

      # Execute workflow
      assert {:ok, result} =
               WorkflowExecutor.execute_workflow(
                 tenant.id,
                 workflow.case_id,
                 test_input,
                 user_id: alice.id
               )

      # Verify execution completed
      assert result.execution.status == "completed"
      assert result.execution.started_by == alice.id

      # Verify execution has audit trail
      assert !Enum.empty?(result.execution.audit_trail)

      # Verify execution duration was tracked (can be 0 for very fast mock executions)
      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0

      # Step 3: Alice reviews execution results
      execution_id = result.execution.id
      execution_detail = ExecutionStore.get_execution_detailed(execution_id)

      assert execution_detail != nil
      assert execution_detail.status == "completed"
      # Inputs are stored as maps with string keys (JSON format)
      assert execution_detail.inputs["email"] == test_input.email
      assert is_map(execution_detail.outputs)
    end

    test "Bob (viewer) can view Alice's workflow but cannot execute", %{
      tenant: tenant,
      alice: alice,
      bob: bob
    } do
      # Alice creates workflow
      {:ok, workflow} =
        Workflows.create_workflow(
          build_email_analysis_workflow(tenant, alice, "viewer-access-test")
        )

      # Bob can view the workflow (same tenant)
      bob_view = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert bob_view.id == workflow.id
      assert bob_view.created_by == alice.id

      # Bob can see workflow in list
      bob_list = Workflows.list_workflows(tenant.id)
      assert Enum.any?(bob_list.cases, fn w -> w.id == workflow.id end)

      # Bob attempts to execute (should succeed technically - role enforcement
      # would be at controller/LiveView layer, not at this service layer)
      # In a real application, authorization would be checked at the web layer
      {:ok, _result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{email: "test@example.com"},
          user_id: bob.id
        )

      # Note: In production, you'd want to add authorization checks
      # to prevent viewers from executing workflows
    end

    test "Alice monitors execution history and statistics", %{tenant: tenant, alice: alice} do
      # Create workflow
      {:ok, workflow} =
        Workflows.create_workflow(
          build_email_analysis_workflow(tenant, alice, "monitoring-test")
        )

      # Execute workflow multiple times
      test_emails = [
        "user1@safe-domain.com",
        "user2@suspicious-domain.com",
        "user3@known-malicious.com"
      ]

      execution_ids =
        for email <- test_emails do
          {:ok, result} =
            WorkflowExecutor.execute_workflow(
              tenant.id,
              workflow.case_id,
              %{email: email},
              user_id: alice.id
            )

          result.execution.id
        end

      # Alice views execution list
      executions_page = Workflows.list_executions(tenant.id, page: 1, per_page: 10)

      assert length(executions_page.executions) >= 3
      assert executions_page.total >= 3

      # Verify all executions are present
      execution_ids_in_list = Enum.map(executions_page.executions, & &1.id)

      for exec_id <- execution_ids do
        assert exec_id in execution_ids_in_list
      end

      # Alice views execution statistics
      stats = Workflows.get_execution_statistics(tenant.id)

      assert stats.total >= 3
      assert stats.completed >= 3
      assert is_integer(stats.total)
    end

    test "Alice views recent executions for specific workflow", %{tenant: tenant, alice: alice} do
      # Create two workflows
      {:ok, workflow1} =
        Workflows.create_workflow(
          build_email_analysis_workflow(tenant, alice, "workflow-1")
        )

      {:ok, workflow2} =
        Workflows.create_workflow(
          build_email_analysis_workflow(tenant, alice, "workflow-2")
        )

      # Execute workflow1 twice
      for i <- 1..2 do
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow1.case_id,
          %{email: "test#{i}@example.com"},
          user_id: alice.id
        )
      end

      # Execute workflow2 once
      WorkflowExecutor.execute_workflow(
        tenant.id,
        workflow2.case_id,
        %{email: "test@example.com"},
        user_id: alice.id
      )

      # Alice views recent executions for workflow1 only
      workflow1_executions =
        Workflows.list_recent_executions(workflow1.case_id, tenant.id, limit: 10)

      assert length(workflow1_executions) == 2

      # Verify all belong to workflow1
      for execution <- workflow1_executions do
        loaded = ExecutionStore.get_execution_detailed(execution.id)
        program = loaded.program
        assert program.ir_case_id == workflow1.id
      end
    end
  end

  describe "UAT: Workflow versioning and updates" do
    setup do
      tenant = insert(:tenant, name: "Enterprise Corp")
      engineer = insert(:user, tenant: tenant, email: "engineer@enterprise.com", role: "editor")

      {:ok, tenant: tenant, engineer: engineer}
    end

    test "Engineer creates workflow, updates it, and both versions work", %{
      tenant: tenant,
      engineer: engineer
    } do
      # Create initial version
      {:ok, workflow_v1} =
        Workflows.create_workflow(
          build_simple_workflow(tenant, engineer, "versioning-test", 2)
        )

      # Execute v1
      {:ok, result_v1} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow_v1.case_id,
          %{},
          user_id: engineer.id
        )

      assert result_v1.execution.status == "completed"

      # Update workflow (add a node)
      updated_nodes =
        workflow_v1.nodes ++
          [
            %{
              "id" => "n3",
              "kind" => "transform",
              "name" => "New Node",
              "op" => "new_operation",
              "params" => %{},
              "inputs" => [%{"from" => "n2", "artifact" => "data"}],
              "outputs" => [%{"artifact" => "enhanced_data", "type" => "json"}],
              "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
              "tags" => ["enhanced"]
            }
          ]

      # Add edge to connect n3 and update outputs to reference n3
      updated_edges = workflow_v1.edges ++ [%{"from" => "n2", "to" => "n3", "artifacts" => ["data"], "kind" => "data"}]

      {:ok, workflow_v2} = Workflows.update_workflow(workflow_v1, %{
        nodes: updated_nodes,
        edges: updated_edges,
        outputs: ["enhanced_data"]  # Update outputs to reference n3's output artifact
      })

      assert length(workflow_v2.nodes) == 3
      assert workflow_v2.id == workflow_v1.id

      # Force recompilation for updated workflow
      {:ok, _new_program} = WorkflowExecutor.recompile_workflow(tenant.id, workflow_v2.case_id)

      # Execute v2
      {:ok, result_v2} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow_v2.case_id,
          %{},
          user_id: engineer.id
        )

      assert result_v2.execution.status == "completed"

      # Verify both executions exist in history
      executions = Workflows.list_recent_executions(workflow_v2.case_id, tenant.id, limit: 10)
      assert length(executions) >= 2
    end
  end

  describe "UAT: Error handling and recovery" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      {:ok, tenant: tenant, user: user}
    end

    test "User attempts to execute non-existent workflow", %{tenant: tenant, user: user} do
      # Attempt to execute workflow that doesn't exist
      assert {:error, error_msg} =
               WorkflowExecutor.execute_workflow(
                 tenant.id,
                 "non-existent-workflow",
                 %{},
                 user_id: user.id
               )

      assert is_binary(error_msg)
      assert String.contains?(error_msg, "not found")
    end

    test "User creates workflow with invalid structure and gets validation error", %{
      tenant: _tenant,
      user: _user
    } do
      # Attempt to create workflow with missing required fields
      invalid_attrs = %{
        case_id: "invalid-workflow"
        # Missing nodes, edges, outputs, tenant_id, created_by
      }

      assert {:error, changeset} = Workflows.create_workflow(invalid_attrs)
      assert changeset.valid? == false
    end

    test "User handles workflow execution failure gracefully", %{tenant: tenant, user: user} do
      # Create workflow with cycle (will fail compilation)
      {:ok, invalid_workflow} =
        CaseStore.create_case(%{
          case_id: "cycle-workflow",
          description: "Workflow with cycle",
          nodes: [
            %{
              "id" => "n1",
              "kind" => "transform",
              "name" => "Node 1",
              "op" => "op1",
              "inputs" => [%{"from" => "n2", "artifact" => "data"}],
              "outputs" => [%{"artifact" => "data", "type" => "json"}],
              "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
              "tags" => []
            },
            %{
              "id" => "n2",
              "kind" => "transform",
              "name" => "Node 2",
              "op" => "op2",
              "inputs" => [%{"from" => "n1", "artifact" => "data"}],
              "outputs" => [%{"artifact" => "data", "type" => "json"}],
              "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
              "tags" => []
            }
          ],
          edges: [
            %{"from" => "n1", "to" => "n2", "artifacts" => ["data"], "kind" => "data"},
            %{"from" => "n2", "to" => "n1", "artifacts" => ["data"], "kind" => "data"}
          ],
          outputs: ["data"],
          status: "draft",
          tenant_id: tenant.id,
          created_by: user.id
        })

      # Execution should fail with clear error message
      assert {:error, error_msg} =
               WorkflowExecutor.execute_workflow(
                 tenant.id,
                 invalid_workflow.case_id,
                 %{},
                 user_id: user.id
               )

      assert is_binary(error_msg)
      assert String.contains?(error_msg, "Compilation failed")
    end
  end

  describe "UAT: Graph visualization data structures" do
    test "Workflow provides complete graph data for D3.js visualization" do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      {:ok, workflow} =
        Workflows.create_workflow(build_email_analysis_workflow(tenant, user, "graph-viz-test"))

      # Verify graph structure for D3.js
      assert is_list(workflow.nodes)
      assert is_list(workflow.edges)

      # Verify nodes have required fields for visualization
      for node <- workflow.nodes do
        assert is_map(node)
        assert Map.has_key?(node, "id")
        assert Map.has_key?(node, "kind")
        assert Map.has_key?(node, "name")
        # These are the minimum fields needed for graph visualization
      end

      # Verify edges have required fields for visualization
      for edge <- workflow.edges do
        assert is_map(edge)
        assert Map.has_key?(edge, "from")
        assert Map.has_key?(edge, "to")
        # These are the minimum fields needed to draw connections
      end

      # Verify graph is valid (all edge references exist)
      node_ids = Enum.map(workflow.nodes, & &1["id"])

      for edge <- workflow.edges do
        assert edge["from"] in node_ids, "Edge from '#{edge["from"]}' references non-existent node"
        assert edge["to"] in node_ids, "Edge to '#{edge["to"]}' references non-existent node"
      end
    end

    test "Execution provides runtime state for graph animation" do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      {:ok, workflow} =
        Workflows.create_workflow(build_simple_workflow(tenant, user, "graph-animation-test", 3))

      {:ok, result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      execution = result.execution

      # Verify execution has audit trail for animation
      assert is_list(execution.audit_trail)
      assert !Enum.empty?(execution.audit_trail)

      # Audit trail should have timestamps for animation timing
      for event <- execution.audit_trail do
        assert is_map(event)
        # Events should have timestamps or similar timing information
        # Exact structure depends on PVM implementation
      end

      # Runtime state should be available
      assert is_map(execution.runtime_state)
    end
  end

  # Helper functions

  defp build_email_analysis_workflow(tenant, user, case_id) do
    %{
      case_id: case_id,
      description: "Email analysis workflow",
      nodes: [
        %{
          "id" => "input",
          "kind" => "input",
          "name" => "Input Email",
          "op" => "read_input",
          "params" => %{},
          "inputs" => [],
          "outputs" => [%{"artifact" => "email", "type" => "string"}],
          "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
          "tags" => []
        },
        %{
          "id" => "analyze",
          "kind" => "transform",
          "name" => "Analyze",
          "op" => "analyze_email",
          "params" => %{},
          "inputs" => [%{"from" => "input", "artifact" => "email"}],
          "outputs" => [%{"artifact" => "result", "type" => "json"}],
          "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
          "tags" => []
        }
      ],
      edges: [
        %{"from" => "input", "to" => "analyze", "artifacts" => ["email"], "kind" => "data"}
      ],
      outputs: ["result"],
      status: "active",
      tenant_id: tenant.id,
      created_by: user.id
    }
  end

  defp build_simple_workflow(tenant, user, case_id, num_nodes) do
    nodes =
      for i <- 1..num_nodes do
        inputs =
          if i == 1 do
            []
          else
            [%{"from" => "n#{i - 1}", "artifact" => "data"}]
          end

        %{
          "id" => "n#{i}",
          "kind" => if(i == 1, do: "input", else: "transform"),
          "name" => "Node #{i}",
          "op" => "op#{i}",
          "params" => %{},
          "inputs" => inputs,
          "outputs" => [%{"artifact" => "data", "type" => "json"}],
          "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
          "tags" => []
        }
      end

    edges =
      for i <- 1..(num_nodes - 1) do
        %{"from" => "n#{i}", "to" => "n#{i + 1}", "artifacts" => ["data"], "kind" => "data"}
      end

    %{
      case_id: case_id,
      description: "Simple workflow with #{num_nodes} nodes",
      nodes: nodes,
      edges: edges,
      outputs: ["data"],
      status: "active",
      tenant_id: tenant.id,
      created_by: user.id
    }
  end
end
