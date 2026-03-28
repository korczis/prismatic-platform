defmodule PrismaticWeb.Schemas.SocietyExecutionTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Schemas.SocietyExecution

  test "module is loaded" do
    assert Code.ensure_loaded?(SocietyExecution)
  end

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        workflow_id: Ecto.UUID.generate(),
        status: "pending",
        execution_mode: "normal",
        trigger_type: "manual"
      }

      changeset = SocietyExecution.changeset(%SocietyExecution{}, attrs)
      assert changeset.valid?
    end

    test "invalid changeset missing required fields" do
      changeset = SocietyExecution.changeset(%SocietyExecution{}, %{})
      refute changeset.valid?
      assert %{society_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "rejects invalid status" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        workflow_id: Ecto.UUID.generate(),
        status: "invalid_status",
        execution_mode: "normal",
        trigger_type: "manual"
      }

      changeset = SocietyExecution.changeset(%SocietyExecution{}, attrs)
      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "rejects progress out of range" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        workflow_id: Ecto.UUID.generate(),
        status: "running",
        execution_mode: "normal",
        trigger_type: "manual",
        progress_percentage: 150
      }

      changeset = SocietyExecution.changeset(%SocietyExecution{}, attrs)
      refute changeset.valid?
    end
  end

  describe "active?/1" do
    test "returns true for running execution" do
      execution = %SocietyExecution{status: "running"}
      assert SocietyExecution.active?(execution)
    end

    test "returns false for completed execution" do
      execution = %SocietyExecution{status: "completed"}
      refute SocietyExecution.active?(execution)
    end
  end

  describe "completed?/1" do
    test "returns true for completed execution" do
      execution = %SocietyExecution{status: "completed"}
      assert SocietyExecution.completed?(execution)
    end

    test "returns true for failed execution" do
      execution = %SocietyExecution{status: "failed"}
      assert SocietyExecution.completed?(execution)
    end

    test "returns false for running execution" do
      execution = %SocietyExecution{status: "running"}
      refute SocietyExecution.completed?(execution)
    end
  end

  describe "get_execution_stats/1" do
    test "returns stats map for execution" do
      execution = %SocietyExecution{
        status: "completed",
        execution_mode: "normal",
        trigger_type: "manual",
        progress_percentage: 100,
        steps_total: 10,
        steps_completed: 8,
        steps_failed: 2,
        participating_agents: ["agent-1", "agent-2"],
        estimated_duration_ms: 5000,
        started_at: nil,
        completed_at: nil
      }

      stats = SocietyExecution.get_execution_stats(execution)
      assert stats.status == "completed"
      assert stats.steps_total == 10
      assert stats.success_rate == 80.0
      assert stats.participating_agents_count == 2
    end
  end

  describe "get_duration_ms/1" do
    test "returns 0 when no timing data" do
      execution = %SocietyExecution{
        actual_duration_ms: nil,
        started_at: nil,
        completed_at: nil
      }

      assert SocietyExecution.get_duration_ms(execution) == 0
    end

    test "returns actual_duration_ms when available" do
      execution = %SocietyExecution{
        actual_duration_ms: 5000,
        started_at: nil,
        completed_at: nil
      }

      assert SocietyExecution.get_duration_ms(execution) == 5000
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
