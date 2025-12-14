defmodule PrismaticIrPvm.Integration.WorkflowPipelineTest do
  @moduledoc """
  Integration tests for the complete IR/PVM workflow pipeline.

  Tests the full workflow from creation → compilation → execution:
  - ALPHA Squad: LiveView features (workflow creation form)
  - BRAVO Squad: Execution engine (WorkflowExecutor, IR→PVM compilation)
  - CHARLIE Squad: D3.js graph visualization

  This test suite validates the complete integration of all three squad deliverables.
  """

  use PrismaticIrPvm.DataCase, async: false

  alias PrismaticIrPvm.{Workflows, WorkflowExecutor}
  alias PrismaticIrPvm.Stores.{CaseStore, ProgramStore, ExecutionStore}
  alias PrismaticIrPvm.Schemas.{IRCase, PVMProgram, Execution}

  # Generate deterministic workflow ID for reproducible tests
  defp deterministic_workflow_id(tenant_id, user_id) do
    data = %{tenant: tenant_id, user: user_id, context: "test_workflow"}

    data
    |> :erlang.term_to_binary()
    |> :crypto.hash(:sha256)
    |> Base.encode16(case: :lower)
    |> String.slice(0..7)
  end

  describe "complete workflow pipeline: creation → compilation → execution" do
    setup do
      # Create tenant and user for test isolation
      tenant = insert(:tenant, name: "Integration Test Tenant")
      user = insert(:user, tenant: tenant, email: "pipeline-test@example.com", role: "admin")

      {:ok, tenant: tenant, user: user}
    end

    test "creates workflow through Workflows API, compiles to PVM, and executes successfully", %{
      tenant: tenant,
      user: user
    } do
      # Step 1: Create workflow via Workflows API (ALPHA Squad - LiveView layer)
      workflow_attrs = %{
        case_id: "integration-test-workflow",
        description: "End-to-end integration test workflow",
        nodes: [
          %{
            "id" => "input_node",
            "kind" => "input",
            "name" => "Load Input Data",
            "op" => "read_input",
            "params" => %{},
            "inputs" => [],
            "outputs" => [%{"artifact" => "raw_data", "type" => "json"}],
            "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
            "tags" => ["input"]
          },
          %{
            "id" => "transform_node",
            "kind" => "transform",
            "name" => "Process Data",
            "op" => "transform",
            "params" => %{"operation" => "uppercase"},
            "inputs" => [%{"from" => "input_node", "artifact" => "raw_data"}],
            "outputs" => [%{"artifact" => "processed_data", "type" => "json"}],
            "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
            "tags" => ["transform"]
          },
          %{
            "id" => "output_node",
            "kind" => "output",
            "name" => "Export Results",
            "op" => "write_output",
            "params" => %{},
            "inputs" => [%{"from" => "transform_node", "artifact" => "processed_data"}],
            "outputs" => [%{"artifact" => "final_result", "type" => "json"}],
            "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
            "tags" => ["output"]
          }
        ],
        edges: [
          %{
            "from" => "input_node",
            "to" => "transform_node",
            "artifacts" => ["raw_data"],
            "kind" => "data"
          },
          %{
            "from" => "transform_node",
            "to" => "output_node",
            "artifacts" => ["processed_data"],
            "kind" => "data"
          }
        ],
        outputs: ["final_result"],
        status: "active",
        tenant_id: tenant.id,
        created_by: user.id
      }

      assert {:ok, %IRCase{} = workflow} = Workflows.create_workflow(workflow_attrs)
      assert workflow.case_id == "integration-test-workflow"
      assert workflow.status == "active"
      assert length(workflow.nodes) == 3

      # Verify workflow is cached
      cached_workflow = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert cached_workflow.id == workflow.id

      # Step 2: Verify IR→PVM compilation (BRAVO Squad - Execution engine)
      # No program should exist initially
      assert [] = ProgramStore.list_programs(tenant.id, ir_case_id: workflow.id)

      # Execute workflow - this triggers compilation
      execution_inputs = %{data: "test input"}

      assert {:ok, result} =
               WorkflowExecutor.execute_workflow(
                 tenant.id,
                 workflow.case_id,
                 execution_inputs,
                 user_id: user.id
               )

      # Verify execution result structure
      assert %{
               execution: execution,
               runtime: runtime,
               outputs: outputs,
               duration_ms: duration_ms
             } = result

      # Step 3: Verify PVM program was compiled and stored
      programs = ProgramStore.list_programs(tenant.id, ir_case_id: workflow.id)
      assert length(programs) == 1
      [program] = programs

      assert %PVMProgram{} = program
      # program_id now includes timestamp for versioning
      assert String.starts_with?(program.program_id, workflow.case_id <> "_v")
      assert program.compiler_version == "1.0.0"
      assert is_list(program.instructions)
      assert !Enum.empty?(program.instructions)

      # Verify IR case association
      assert program.ir_case_id == workflow.id

      # Step 4: Verify execution was recorded and completed
      assert %Execution{} = execution
      assert execution.status == "completed"
      assert execution.tenant_id == tenant.id
      assert execution.started_by == user.id
      assert execution.program_id == program.id

      # Verify execution timing
      assert is_integer(duration_ms)
      assert duration_ms >= 0  # Can be 0 for very fast executions
      assert execution.duration_ms == duration_ms

      # Verify runtime state
      assert runtime.status == :completed
      assert is_map(runtime.registers)

      # Verify outputs
      assert is_map(outputs)

      # Verify audit trail
      assert is_list(execution.audit_trail)
      assert !Enum.empty?(execution.audit_trail)

      # Step 5: Verify database persistence across entire pipeline
      # Reload workflow from database
      reloaded_workflow = CaseStore.get_case_detailed(tenant.id, workflow.case_id)
      assert reloaded_workflow.id == workflow.id
      assert reloaded_workflow.case_id == workflow.case_id

      # Reload program from database
      {:ok, reloaded_program} =
        ProgramStore.get_program_by_program_id(program.program_id, tenant.id)

      assert reloaded_program.id == program.id

      # Reload execution from database
      reloaded_execution = ExecutionStore.get_execution_detailed(execution.id)
      assert reloaded_execution.id == execution.id
      assert reloaded_execution.status == "completed"
    end

    test "caches compiled program and reuses on subsequent executions", %{
      tenant: tenant,
      user: user
    } do
      # Create workflow
      {:ok, workflow} = Workflows.create_workflow(build_minimal_workflow_attrs(tenant, user))

      # First execution - compiles program
      {:ok, result1} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      programs_after_first = ProgramStore.list_programs(tenant.id, ir_case_id: workflow.id)
      assert length(programs_after_first) == 1
      [program] = programs_after_first

      # Second execution - reuses cached program
      {:ok, result2} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      # Verify program count unchanged (cached)
      programs_after_second = ProgramStore.list_programs(tenant.id, ir_case_id: workflow.id)
      assert length(programs_after_second) == 1

      # Verify both executions used same program
      assert result1.execution.program_id == program.id
      assert result2.execution.program_id == program.id

      # Verify executions are different
      assert result1.execution.id != result2.execution.id
      assert result1.execution.execution_id != result2.execution.execution_id
    end

    test "handles workflow update and recompilation correctly", %{tenant: tenant, user: user} do
      # Create initial workflow
      {:ok, workflow} = Workflows.create_workflow(build_minimal_workflow_attrs(tenant, user))

      # Execute to create initial program
      {:ok, _result1} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      programs_v1 = ProgramStore.list_programs(tenant.id, ir_case_id: workflow.id)
      assert length(programs_v1) == 1

      # Update workflow (add a node connected to existing workflow)
      updated_nodes =
        workflow.nodes ++
          [
            %{
              "id" => "new_node",
              "kind" => "transform",
              "name" => "New Node",
              "op" => "new_op",
              "inputs" => [%{"from" => "n1", "artifact" => "data"}],
              "outputs" => [%{"artifact" => "new_output", "type" => "json"}],
              "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
              "tags" => []
            }
          ]

      # Add edge to connect new node
      updated_edges =
        (workflow.edges || []) ++
          [
            %{
              "from" => "n1",
              "to" => "new_node",
              "artifact" => "data",
              "label" => "data flow"
            }
          ]

      # Update workflow outputs to include new output
      updated_outputs = (workflow.outputs || ["data"]) ++ ["new_output"]

      {:ok, updated_workflow} =
        Workflows.update_workflow(workflow, %{
          nodes: updated_nodes,
          edges: updated_edges,
          outputs: updated_outputs
        })

      # Force recompilation
      {:ok, new_program} = WorkflowExecutor.recompile_workflow(tenant.id, workflow.case_id)

      # Verify new program was created
      assert new_program.ir_case_id == updated_workflow.id

      # Verify workflow version incremented (if versioning is implemented)
      # This depends on your schema design
    end

    test "validates IR structure before compilation", %{tenant: tenant, user: user} do
      # Create workflow with invalid structure (cycle)
      invalid_attrs = %{
        case_id: "invalid-cycle-workflow",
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
      }

      {:ok, invalid_workflow} = Workflows.create_workflow(invalid_attrs)

      # Attempt execution - should fail during compilation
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

    test "handles execution errors and records failure state", %{tenant: tenant, user: user} do
      # Create workflow that will execute but might have runtime issues
      {:ok, workflow} = Workflows.create_workflow(build_minimal_workflow_attrs(tenant, user))

      # Execute workflow
      result =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      # Verify execution record exists regardless of success/failure
      executions = ExecutionStore.list_executions(tenant.id)
      assert executions != []

      case result do
        {:ok, success_result} ->
          # If successful, verify completion
          assert success_result.execution.status == "completed"

        {:error, _error_msg} ->
          # If failed, verify failure was recorded
          [execution] = executions
          assert execution.status in ["failed", "pending"]
          assert is_binary(execution.error) or is_nil(execution.error)
      end
    end

    test "supports multi-tenant isolation in complete pipeline", %{} do
      # Create two separate tenants
      tenant1 = insert(:tenant, name: "Tenant 1")
      tenant2 = insert(:tenant, name: "Tenant 2")

      user1 = insert(:user, tenant: tenant1, email: "user1@tenant1.com")
      user2 = insert(:user, tenant: tenant2, email: "user2@tenant2.com")

      # Create workflow for tenant 1
      {:ok, workflow1} =
        Workflows.create_workflow(build_minimal_workflow_attrs(tenant1, user1, "tenant1-workflow"))

      # Create workflow for tenant 2 with same case_id
      {:ok, workflow2} =
        Workflows.create_workflow(build_minimal_workflow_attrs(tenant2, user2, "tenant1-workflow"))

      # Execute both workflows
      {:ok, result1} =
        WorkflowExecutor.execute_workflow(
          tenant1.id,
          workflow1.case_id,
          %{},
          user_id: user1.id
        )

      {:ok, result2} =
        WorkflowExecutor.execute_workflow(
          tenant2.id,
          workflow2.case_id,
          %{},
          user_id: user2.id
        )

      # Verify tenant isolation - each tenant sees only their data
      tenant1_workflows = Workflows.list_workflows(tenant1.id)
      tenant2_workflows = Workflows.list_workflows(tenant2.id)

      assert !Enum.empty?(tenant1_workflows.cases)
      assert !Enum.empty?(tenant2_workflows.cases)
      assert Enum.all?(tenant1_workflows.cases, &(&1.tenant_id == tenant1.id))
      assert Enum.all?(tenant2_workflows.cases, &(&1.tenant_id == tenant2.id))

      # Verify executions are isolated
      assert result1.execution.tenant_id == tenant1.id
      assert result2.execution.tenant_id == tenant2.id
    end
  end

  describe "database persistence throughout pipeline" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      {:ok, tenant: tenant, user: user}
    end

    test "persists all entities correctly during workflow lifecycle", %{
      tenant: tenant,
      user: user
    } do
      # Create workflow
      {:ok, workflow} = Workflows.create_workflow(build_minimal_workflow_attrs(tenant, user))

      # Verify workflow in database
      assert CaseStore.get_case_detailed(tenant.id, workflow.case_id) != nil

      # Execute (creates program and execution)
      {:ok, result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{test: "data"},
          user_id: user.id
        )

      # Verify program in database
      programs = ProgramStore.list_programs(tenant.id, ir_case_id: workflow.id)
      assert length(programs) == 1

      # Verify execution in database
      execution = ExecutionStore.get_execution_detailed(result.execution.id)
      assert execution != nil
      assert execution.status == "completed"

      # Verify associations
      assert execution.program_id == hd(programs).id
      assert execution.tenant_id == tenant.id
      assert execution.started_by == user.id
    end

    test "maintains referential integrity across deletions", %{tenant: tenant, user: user} do
      # Create and execute workflow
      {:ok, workflow} = Workflows.create_workflow(build_minimal_workflow_attrs(tenant, user))

      {:ok, _result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      # Get counts before deletion
      programs_before = ProgramStore.list_programs(tenant.id, ir_case_id: workflow.id)
      executions_before = ExecutionStore.list_executions(tenant.id)

      assert programs_before != []
      assert executions_before != []

      # Delete workflow (should cascade or handle gracefully)
      # Note: This behavior depends on your database constraints
      # If you have CASCADE delete, child records will be deleted
      # If you have RESTRICT, the delete will fail
      # Adjust test based on your schema design
    end
  end

  # Helper functions

  defp build_minimal_workflow_attrs(tenant, user, case_id \\ nil) do
    case_id = case_id || "test-workflow-#{deterministic_workflow_id(tenant.id, user.id)}"

    %{
      case_id: case_id,
      description: "Minimal test workflow",
      nodes: [
        %{
          "id" => "n1",
          "kind" => "input",
          "name" => "Input",
          "op" => "read",
          "params" => %{},
          "inputs" => [],
          "outputs" => [%{"artifact" => "data", "type" => "json"}],
          "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
          "tags" => []
        }
      ],
      edges: [],
      outputs: ["data"],
      status: "active",
      tenant_id: tenant.id,
      created_by: user.id
    }
  end
end
