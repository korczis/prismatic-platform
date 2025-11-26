defmodule Prismatic.Orchestration.Canonical.IRCaseTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestration.Canonical.IRCase

  describe "from_input/2 - email investigations" do
    test "builds IR Case for email identifier" do
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        priority: :high
      }

      assert {:ok, ir_case} = IRCase.from_input(raw_input, "sess-123")

      assert ir_case.case_id =~ ~r/^ir-case-/
      assert ir_case.session_id == "sess-123"
      assert length(ir_case.entities) == 1
      assert hd(ir_case.entities).type == :email
      assert hd(ir_case.entities).value == "test@example.com"
      assert "Investigate email security and reputation" in ir_case.hypotheses
      assert length(ir_case.tasks) >= 2
    end

    test "creates email-specific task DAG" do
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      assert {:ok, ir_case} = IRCase.from_input(raw_input, "sess-123")

      task_ids = Enum.map(ir_case.tasks, & &1.id)
      assert "task-osint-email" in task_ids
      assert "task-analysis-risk" in task_ids

      # Verify dependencies
      risk_task = Enum.find(ir_case.tasks, &(&1.id == "task-analysis-risk"))
      assert "task-osint-email" in risk_task.dependencies
    end
  end

  describe "from_input/2 - business investigations" do
    test "builds IR Case for Czech business (IČO)" do
      raw_input = %{
        identifier: "12345678",
        identifier_type: :ico,
        priority: :normal
      }

      assert {:ok, ir_case} = IRCase.from_input(raw_input, "sess-456")

      assert hd(ir_case.entities).type == :ico
      assert hd(ir_case.entities).value == "12345678"
      assert "Investigate Czech business entity" in ir_case.hypotheses
    end

    test "creates business-specific task DAG" do
      raw_input = %{
        identifier: "12345678",
        identifier_type: :ico
      }

      assert {:ok, ir_case} = IRCase.from_input(raw_input, "sess-456")

      task_ids = Enum.map(ir_case.tasks, & &1.id)
      assert "task-osint-business" in task_ids
      assert "task-analysis-compliance" in task_ids
    end
  end

  describe "from_input/2 - validation" do
    test "returns error for missing identifier" do
      raw_input = %{
        identifier_type: :email
      }

      assert {:error, :missing_identifier} = IRCase.from_input(raw_input, "sess-123")
    end

    test "returns error for missing identifier_type" do
      raw_input = %{
        identifier: "test@example.com"
      }

      assert {:error, :missing_identifier_type} = IRCase.from_input(raw_input, "sess-123")
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_input_type} = IRCase.from_input("invalid", "sess-123")
    end
  end

  describe "to_hir/1" do
    test "converts to HIR workflow structure" do
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      {:ok, ir_case} = IRCase.from_input(raw_input, "sess-123")
      {:ok, hir} = IRCase.to_hir(ir_case)

      assert hir.id =~ ~r/^hir-ir-case-/
      assert hir.goal == "Investigate email security and reputation"
      assert hir.strategy == :comprehensive
      assert length(hir.inputs) == 1
      assert hd(hir.inputs).type == :email
    end
  end

  describe "to_lir/1" do
    test "converts to LIR case structure" do
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      {:ok, ir_case} = IRCase.from_input(raw_input, "sess-123")
      {:ok, lir} = IRCase.to_lir(ir_case)

      assert lir.case_id == ir_case.case_id
      assert length(lir.nodes) == length(ir_case.tasks)
      assert is_list(lir.edges)
    end

    test "preserves task dependencies in edges" do
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      {:ok, ir_case} = IRCase.from_input(raw_input, "sess-123")
      {:ok, lir} = IRCase.to_lir(ir_case)

      # Should have edge from osint to analysis
      assert Enum.any?(lir.edges, fn edge ->
               edge.from == "task-osint-email" and edge.to == "task-analysis-risk"
             end)
    end
  end

  describe "to_workflow/1" do
    test "converts to Workflow structure" do
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      {:ok, ir_case} = IRCase.from_input(raw_input, "sess-123")
      {:ok, workflow} = IRCase.to_workflow(ir_case)

      assert workflow.id =~ ~r/^workflow-ir-case-/
      assert workflow.name =~ ~r/Canonical Investigation/
      assert length(workflow.steps) == length(ir_case.tasks)
      assert workflow.status == :pending
      assert workflow.context.case_id == ir_case.case_id
    end
  end
end
