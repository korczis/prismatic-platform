defmodule Prismatic.Orchestration.Canonical.OrchestratorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.Canonical.Orchestrator
  alias Prismatic.Orchestration.{Session, Job, Artifact}

  setup do
    # Initialize ETS tables
    Session.init_storage()
    Job.init_storage()
    Artifact.init_storage()

    :ok
  end

  describe "run/1 - happy path" do
    test "successfully processes minimal email investigation" do
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        priority: :normal
      }

      assert {:ok, result} = Orchestrator.run(raw_input)

      # Verify result structure
      assert %{
               session: session,
               case: ir_case,
               plan: plan,
               artifacts: artifacts,
               duration_ms: duration_ms
             } = result

      # Verify session
      assert session.id =~ ~r/^sess-/
      assert session.status == :running
      assert session.metadata.orchestration_type == :canonical

      # Verify IR Case
      assert ir_case.case_id =~ ~r/^ir-case-/
      assert ir_case.session_id == session.id
      assert length(ir_case.entities) == 1
      assert hd(ir_case.entities).type == :email
      assert hd(ir_case.entities).value == "test@example.com"

      # Verify Plan
      assert plan.plan_id =~ ~r/^plan-/
      assert plan.case_id == ir_case.case_id
      assert !Enum.empty?(plan.jobs)

      # Verify artifacts (may be empty for MVP)
      assert is_list(artifacts)

      # Verify duration
      assert is_integer(duration_ms)
      assert duration_ms >= 0
    end

    test "successfully processes Czech business investigation" do
      raw_input = %{
        identifier: "12345678",
        identifier_type: :ico,
        priority: :high
      }

      assert {:ok, result} = Orchestrator.run(raw_input)

      assert %{
               session: session,
               case: ir_case,
               plan: _plan,
               artifacts: _artifacts
             } = result

      # Verify business-specific entities
      assert length(ir_case.entities) == 1
      assert hd(ir_case.entities).type == :ico
      assert hd(ir_case.entities).value == "12345678"

      # Verify business-specific hypotheses
      assert "Investigate Czech business entity" in ir_case.hypotheses

      # Verify session metadata
      assert session.metadata.raw_input.identifier_type == :ico
    end

    test "successfully processes domain investigation" do
      raw_input = %{
        identifier: "example.com",
        identifier_type: :domain,
        priority: :low
      }

      assert {:ok, result} = Orchestrator.run(raw_input)

      assert %{case: ir_case} = result

      # Verify domain-specific setup
      assert hd(ir_case.entities).type == :domain
      assert "Investigate domain ownership and security" in ir_case.hypotheses
    end
  end

  describe "run/1 - error handling" do
    test "returns error for invalid input (missing identifier)" do
      raw_input = %{
        identifier_type: :email,
        priority: :normal
      }

      assert {:error, {:ir_build_failed, :missing_identifier}} = Orchestrator.run(raw_input)
    end

    test "returns error for invalid input (missing identifier_type)" do
      raw_input = %{
        identifier: "test@example.com",
        priority: :normal
      }

      assert {:error, {:ir_build_failed, :missing_identifier_type}} =
               Orchestrator.run(raw_input)
    end

    test "returns error for non-map input" do
      raw_input = "invalid"

      assert {:error, {:ir_build_failed, :invalid_input_type}} = Orchestrator.run(raw_input)
    end
  end

  describe "run/1 - execution strategies" do
    test "determines sequential strategy for dependent tasks" do
      raw_input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        priority: :normal
      }

      assert {:ok, result} = Orchestrator.run(raw_input)

      # Email investigation has dependent tasks (osint → analysis)
      assert result.plan.execution_strategy in [:sequential, :mixed]
    end
  end

  describe "replay/1" do
    test "returns not_found for non-existent session" do
      assert {:error, :not_found} = Orchestrator.replay("sess-nonexistent")
    end
  end
end
