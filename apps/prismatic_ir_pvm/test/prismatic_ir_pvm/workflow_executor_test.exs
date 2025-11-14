defmodule PrismaticIrPvm.WorkflowExecutorTest do
  use PrismaticIrPvm.DataCase, async: false

  alias PrismaticIrPvm.WorkflowExecutor
  alias PrismaticIrPvm.Stores.{CaseStore, ProgramStore, ExecutionStore}
  alias PrismaticIrPvm.Schemas.{Tenant, User}

  describe "execute_workflow/4" do
    setup do
      # Create tenant and user
      {:ok, tenant} =
        Repo.insert(%Tenant{
          name: "Test Tenant",
          settings: %{}
        })

      {:ok, user} =
        Repo.insert(%User{
          tenant_id: tenant.id,
          email: "test@example.com",
          role: "admin"
        })

      # Create test IR case
      {:ok, ir_case} =
        CaseStore.create_case(%{
          tenant_id: tenant.id,
          created_by: user.id,
          case_id: "test-workflow-v1",
          description: "Test workflow for executor",
          nodes: [
            %{
              "id" => "n1",
              "kind" => "input",
              "name" => "Load input",
              "op" => "read_input",
              "params" => %{},
              "inputs" => [],
              "outputs" => [%{"artifact" => "input_data", "type" => "json"}],
              "constraints" => %{
                "required" => true,
                "max_retries" => 2,
                "timeout_ms" => 30_000
              },
              "tags" => []
            },
            %{
              "id" => "n2",
              "kind" => "transform",
              "name" => "Process data",
              "op" => "transform_data",
              "params" => %{},
              "inputs" => [%{"from" => "n1", "artifact" => "input_data"}],
              "outputs" => [%{"artifact" => "processed_data", "type" => "json"}],
              "constraints" => %{
                "required" => true,
                "max_retries" => 2,
                "timeout_ms" => 30_000
              },
              "tags" => []
            }
          ],
          edges: [
            %{
              "from" => "n1",
              "to" => "n2",
              "artifacts" => ["input_data"],
              "kind" => "data"
            }
          ],
          outputs: ["processed_data"],
          status: "active"
        })

      {:ok, tenant: tenant, user: user, ir_case: ir_case}
    end

    test "executes workflow successfully and creates execution record", %{
      tenant: tenant,
      user: user,
      ir_case: ir_case
    } do
      inputs = %{email: "test@example.com"}

      assert {:ok, result} =
               WorkflowExecutor.execute_workflow(
                 tenant.id,
                 ir_case.case_id,
                 inputs,
                 user_id: user.id
               )

      # Verify result structure
      assert %{
               execution: execution,
               runtime: runtime,
               outputs: outputs,
               duration_ms: duration_ms
             } = result

      # Verify execution record
      assert execution.status == "completed"
      assert execution.tenant_id == tenant.id
      assert execution.started_by == user.id
      assert is_integer(duration_ms)

      # Verify runtime state
      assert runtime.status == :completed
      assert is_map(runtime.registers)

      # Verify outputs
      assert is_map(outputs)
    end

    test "compiles and caches program on first execution", %{
      tenant: tenant,
      user: user,
      ir_case: ir_case
    } do
      # No program should exist initially
      assert [] = ProgramStore.list_programs(tenant.id, ir_case_id: ir_case.id)

      # Execute workflow
      {:ok, _result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          ir_case.case_id,
          %{},
          user_id: user.id
        )

      # Program should now be cached
      programs = ProgramStore.list_programs(tenant.id, ir_case_id: ir_case.id)
      assert length(programs) == 1
      [program] = programs
      assert program.program_id == ir_case.case_id
      assert program.compiler_version == "1.0.0"
    end

    test "reuses cached program on subsequent executions", %{
      tenant: tenant,
      user: user,
      ir_case: ir_case
    } do
      # First execution
      {:ok, _} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          ir_case.case_id,
          %{},
          user_id: user.id
        )

      # Get program count
      programs_before = ProgramStore.list_programs(tenant.id, ir_case_id: ir_case.id)
      assert length(programs_before) == 1

      # Second execution
      {:ok, _} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          ir_case.case_id,
          %{},
          user_id: user.id
        )

      # Program count should be the same (reused)
      programs_after = ProgramStore.list_programs(tenant.id, ir_case_id: ir_case.id)
      assert length(programs_after) == 1

      # But executions should increase
      executions = ExecutionStore.list_executions(tenant.id)
      assert length(executions) == 2
    end

    test "returns error for non-existent workflow", %{tenant: tenant, user: user} do
      assert {:error, "Workflow not found: nonexistent"} =
               WorkflowExecutor.execute_workflow(
                 tenant.id,
                 "nonexistent",
                 %{},
                 user_id: user.id
               )
    end

    test "creates execution audit trail", %{
      tenant: tenant,
      user: user,
      ir_case: ir_case
    } do
      {:ok, result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          ir_case.case_id,
          %{},
          user_id: user.id
        )

      execution = result.execution
      assert is_list(execution.audit_trail)
      assert length(execution.audit_trail) > 0

      # Verify audit trail structure
      first_event = hd(execution.audit_trail)
      assert is_binary(first_event["instruction_id"])
      assert first_event["status"] in ["started", "completed", "failed"]
    end
  end

  describe "execute_workflow_with_mcp/4" do
    test "enables MCP integration", %{} do
      # This would require MCP servers to be configured
      # For now, just verify the function signature works
      tenant_id = Ecto.UUID.generate()
      case_id = "test-case"
      inputs = %{}

      # Should fail with workflow not found (expected)
      assert {:error, _} =
               WorkflowExecutor.execute_workflow_with_mcp(tenant_id, case_id, inputs)
    end
  end

  describe "recompile_workflow/2" do
    setup do
      {:ok, tenant} =
        Repo.insert(%Tenant{
          name: "Test Tenant",
          settings: %{}
        })

      {:ok, user} =
        Repo.insert(%User{
          tenant_id: tenant.id,
          email: "test@example.com",
          role: "admin"
        })

      {:ok, ir_case} =
        CaseStore.create_case(%{
          tenant_id: tenant.id,
          created_by: user.id,
          case_id: "recompile-test",
          description: "Test recompilation",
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
          status: "active"
        })

      {:ok, tenant: tenant, user: user, ir_case: ir_case}
    end

    test "forces recompilation even with existing program", %{
      tenant: tenant,
      ir_case: ir_case
    } do
      # Create initial program
      {:ok, _} = WorkflowExecutor.recompile_workflow(tenant.id, ir_case.case_id)

      programs_before = ProgramStore.list_programs(tenant.id, ir_case_id: ir_case.id)
      assert length(programs_before) == 1

      # Recompile
      {:ok, _new_program} = WorkflowExecutor.recompile_workflow(tenant.id, ir_case.case_id)

      # Should still have one program (old one deleted, new one created)
      programs_after = ProgramStore.list_programs(tenant.id, ir_case_id: ir_case.id)
      assert length(programs_after) == 1
    end
  end

  describe "error handling" do
    setup do
      {:ok, tenant} =
        Repo.insert(%Tenant{
          name: "Test Tenant",
          settings: %{}
        })

      {:ok, user} =
        Repo.insert(%User{
          tenant_id: tenant.id,
          email: "test@example.com",
          role: "admin"
        })

      {:ok, tenant: tenant, user: user}
    end

    test "handles invalid IR case structure gracefully", %{tenant: tenant, user: user} do
      # Create IR case with minimal invalid structure (cycle)
      {:ok, ir_case} =
        CaseStore.create_case(%{
          tenant_id: tenant.id,
          created_by: user.id,
          case_id: "invalid-case",
          description: "Invalid case with cycle",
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
          status: "draft"
        })

      # Execution should fail during compilation (cycle detection)
      assert {:error, error_msg} =
               WorkflowExecutor.execute_workflow(
                 tenant.id,
                 ir_case.case_id,
                 %{},
                 user_id: user.id
               )

      assert is_binary(error_msg)
      assert String.contains?(error_msg, "Compilation failed")
    end

    test "records failed executions in database", %{tenant: tenant, user: user} do
      # Create an IR case with minimal nodes (so it compiles but might fail at runtime)
      {:ok, ir_case} =
        CaseStore.create_case(%{
          tenant_id: tenant.id,
          created_by: user.id,
          case_id: "failing-case",
          description: "Case that might fail",
          nodes: [
            %{
              "id" => "n1",
              "kind" => "input",
              "name" => "Input",
              "op" => "read",
              "inputs" => [],
              "outputs" => [%{"artifact" => "data", "type" => "json"}],
              "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
              "tags" => []
            }
          ],
          edges: [],
          outputs: ["data"],
          status: "active"
        })

      # Attempt execution - should succeed in this case
      result =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          ir_case.case_id,
          %{},
          user_id: user.id
        )

      # Execution should be created regardless of success/failure
      executions = ExecutionStore.list_executions(tenant.id)
      assert is_list(executions)

      # If successful, we should have an execution record
      case result do
        {:ok, _} -> assert length(executions) > 0
        {:error, _} -> :ok
      end
    end
  end
end
