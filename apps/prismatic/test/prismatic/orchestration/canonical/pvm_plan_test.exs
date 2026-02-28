defmodule Prismatic.Orchestration.Canonical.PVMPlanTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestration.Canonical.{IRCase, PVMPlan}

  setup do
    # Build sample IR Case
    raw_input = %{
      identifier: "test@example.com",
      identifier_type: :email,
      priority: :high
    }

    {:ok, ir_case} = IRCase.from_input(raw_input, "sess-test")

    %{ir_case: ir_case}
  end

  describe "from_ir_case/1" do
    test "compiles IR Case to PVM Plan", %{ir_case: ir_case} do
      assert {:ok, plan} = PVMPlan.from_ir_case(ir_case)

      assert plan.plan_id =~ ~r/^plan-/
      assert plan.case_id == ir_case.case_id
      assert length(plan.jobs) == length(ir_case.tasks)
      assert is_map(plan.dependencies)
      assert is_map(plan.constraints)
      assert plan.execution_strategy in [:sequential, :parallel, :mixed]
    end

    test "preserves task dependencies in jobs", %{ir_case: ir_case} do
      {:ok, plan} = PVMPlan.from_ir_case(ir_case)

      # Find analysis job
      analysis_job = Enum.find(plan.jobs, fn job -> job.operation == :risk_assessment end)
      assert analysis_job != nil

      # Verify dependencies preserved
      assert "task-osint-email" in analysis_job.dependencies
    end

    test "builds dependency map correctly", %{ir_case: ir_case} do
      {:ok, plan} = PVMPlan.from_ir_case(ir_case)

      # Analysis task depends on osint task
      assert Map.has_key?(plan.dependencies, "task-analysis-risk")
      assert "task-osint-email" in plan.dependencies["task-analysis-risk"]
    end

    test "determines execution strategy based on dependencies", %{ir_case: ir_case} do
      {:ok, plan} = PVMPlan.from_ir_case(ir_case)

      # Email investigation has mixed dependencies
      assert plan.execution_strategy in [:sequential, :mixed]
    end

    test "includes constraints from invariants", %{ir_case: ir_case} do
      {:ok, plan} = PVMPlan.from_ir_case(ir_case)

      assert plan.constraints.failure_policy == :halt_on_error
      assert plan.constraints.timeout_ms > 0
      assert plan.constraints.max_cost > 0
    end
  end

  describe "to_workflow/2" do
    test "converts plan to Workflow format", %{ir_case: ir_case} do
      {:ok, plan} = PVMPlan.from_ir_case(ir_case)
      workflow = PVMPlan.to_workflow(plan, "sess-test")

      assert workflow.id =~ ~r/^workflow-plan-/
      assert workflow.name =~ ~r/PVM Plan Execution/
      assert length(workflow.steps) == length(plan.jobs)
      assert workflow.status == :pending
      assert workflow.context.plan_id == plan.plan_id
    end

    test "workflow steps preserve job dependencies", %{ir_case: ir_case} do
      {:ok, plan} = PVMPlan.from_ir_case(ir_case)
      workflow = PVMPlan.to_workflow(plan, "sess-test")

      # Find analysis step
      analysis_step = Enum.find(workflow.steps, fn step -> step.id == "task-analysis-risk" end)
      assert analysis_step != nil
      assert "task-osint-email" in analysis_step.dependencies
    end
  end

  describe "to_dag_plan/1" do
    test "converts plan to DAG execution plan", %{ir_case: ir_case} do
      {:ok, plan} = PVMPlan.from_ir_case(ir_case)
      dag_plan = PVMPlan.to_dag_plan(plan)

      assert dag_plan.case_id == ir_case.case_id
      assert length(dag_plan.nodes) == length(plan.jobs)
      assert is_list(dag_plan.edges)
    end

    test "DAG edges represent dependencies correctly", %{ir_case: ir_case} do
      {:ok, plan} = PVMPlan.from_ir_case(ir_case)
      dag_plan = PVMPlan.to_dag_plan(plan)

      # Should have edge from osint to analysis
      assert Enum.any?(dag_plan.edges, fn edge ->
               edge.from == "task-osint-email" and edge.to == "task-analysis-risk"
             end)
    end
  end

  describe "execution strategies" do
    test "detects parallel execution for independent tasks" do
      # Create IR Case with parallel tasks
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      {:ok, ir_case} = IRCase.from_input(raw_input, "sess-test")

      # Modify tasks to be independent (no dependencies)
      parallel_tasks =
        Enum.map(ir_case.tasks, fn task ->
          %{task | dependencies: []}
        end)

      parallel_ir_case = %{ir_case | tasks: parallel_tasks}

      {:ok, plan} = PVMPlan.from_ir_case(parallel_ir_case)

      # Should detect parallel execution
      assert plan.execution_strategy == :parallel
    end

    test "detects sequential execution for dependent tasks" do
      # Default email investigation has sequential dependencies
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      {:ok, ir_case} = IRCase.from_input(raw_input, "sess-test")

      # Make all tasks dependent on previous
      sequential_tasks =
        ir_case.tasks
        |> Enum.with_index()
        |> Enum.map(fn {task, index} ->
          if index == 0 do
            %{task | dependencies: []}
          else
            prev_task = Enum.at(ir_case.tasks, index - 1)
            %{task | dependencies: [prev_task.id]}
          end
        end)

      sequential_ir_case = %{ir_case | tasks: sequential_tasks}

      {:ok, plan} = PVMPlan.from_ir_case(sequential_ir_case)

      # Should detect sequential or mixed execution
      assert plan.execution_strategy in [:sequential, :mixed]
    end
  end
end
