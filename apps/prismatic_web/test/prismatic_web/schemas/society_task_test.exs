defmodule PrismaticWeb.Schemas.SocietyTaskTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Schemas.SocietyTask

  test "module is loaded" do
    assert Code.ensure_loaded?(SocietyTask)
  end

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        title: "Test Task",
        status: "pending",
        priority: "normal",
        type: "general"
      }

      changeset = SocietyTask.changeset(%SocietyTask{}, attrs)
      assert changeset.valid?
    end

    test "invalid changeset missing required fields" do
      changeset = SocietyTask.changeset(%SocietyTask{}, %{})
      refute changeset.valid?
      assert %{society_id: ["can't be blank"]} = errors_on(changeset)
      assert %{title: ["can't be blank"]} = errors_on(changeset)
    end

    test "rejects invalid status" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        title: "Test",
        status: "invalid",
        priority: "normal",
        type: "general"
      }

      changeset = SocietyTask.changeset(%SocietyTask{}, attrs)
      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "rejects invalid priority" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        title: "Test",
        status: "pending",
        priority: "bogus",
        type: "general"
      }

      changeset = SocietyTask.changeset(%SocietyTask{}, attrs)
      refute changeset.valid?
      assert %{priority: ["is invalid"]} = errors_on(changeset)
    end

    test "validates title length" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        title: String.duplicate("a", 256),
        status: "pending",
        priority: "normal",
        type: "general"
      }

      changeset = SocietyTask.changeset(%SocietyTask{}, attrs)
      refute changeset.valid?
    end

    test "validates progress percentage range" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        title: "Test",
        status: "pending",
        priority: "normal",
        type: "general",
        progress_percentage: 101
      }

      changeset = SocietyTask.changeset(%SocietyTask{}, attrs)
      refute changeset.valid?
    end
  end

  describe "get_task_stats/1" do
    test "returns stats for a task" do
      task = %SocietyTask{
        status: "in_progress",
        priority: "high",
        progress_percentage: 50,
        assigned_agents: ["agent-1", "agent-2"],
        dependencies: [],
        estimated_duration_ms: 10_000,
        actual_duration_ms: nil,
        started_at: nil,
        completed_at: nil,
        deadline_at: nil
      }

      stats = SocietyTask.get_task_stats(task)
      assert stats.status == "in_progress"
      assert stats.priority == "high"
      assert stats.progress_percentage == 50
      assert stats.assigned_agents_count == 2
      assert stats.dependencies_count == 0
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
