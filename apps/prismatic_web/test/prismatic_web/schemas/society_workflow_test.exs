defmodule PrismaticWeb.Schemas.SocietyWorkflowTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Schemas.SocietyWorkflow

  test "module is loaded" do
    assert Code.ensure_loaded?(SocietyWorkflow)
  end

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        name: "Test Workflow",
        version: "1.0.0",
        status: "draft",
        definition: %{"name" => "test", "steps" => [%{"id" => "s1", "type" => "task"}]},
        execution_pattern: "sequential"
      }

      changeset = SocietyWorkflow.changeset(%SocietyWorkflow{}, attrs)
      assert changeset.valid?
    end

    test "invalid changeset missing required fields" do
      changeset = SocietyWorkflow.changeset(%SocietyWorkflow{}, %{})
      refute changeset.valid?
      assert %{society_id: ["can't be blank"]} = errors_on(changeset)
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end

    test "rejects invalid status" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        name: "Test",
        version: "1.0.0",
        status: "invalid",
        definition: %{"name" => "test", "steps" => [%{"id" => "s1", "type" => "task"}]},
        execution_pattern: "sequential"
      }

      changeset = SocietyWorkflow.changeset(%SocietyWorkflow{}, attrs)
      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "rejects invalid execution_pattern" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        name: "Test",
        version: "1.0.0",
        status: "draft",
        definition: %{"name" => "test", "steps" => [%{"id" => "s1", "type" => "task"}]},
        execution_pattern: "bogus"
      }

      changeset = SocietyWorkflow.changeset(%SocietyWorkflow{}, attrs)
      refute changeset.valid?
      assert %{execution_pattern: ["is invalid"]} = errors_on(changeset)
    end

    test "validates definition requires steps and name keys" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        name: "Test",
        version: "1.0.0",
        status: "draft",
        definition: %{"invalid" => "structure"},
        execution_pattern: "sequential"
      }

      changeset = SocietyWorkflow.changeset(%SocietyWorkflow{}, attrs)
      refute changeset.valid?
    end
  end

  describe "validate_workflow_definition/1" do
    test "valid definition" do
      definition = %{
        "name" => "test",
        "steps" => [%{"id" => "s1", "type" => "task"}]
      }

      assert :ok = SocietyWorkflow.validate_workflow_definition(definition)
    end

    test "invalid definition - missing name" do
      definition = %{"steps" => []}
      assert {:error, _} = SocietyWorkflow.validate_workflow_definition(definition)
    end

    test "invalid definition - not a map" do
      assert {:error, "Definition must be a map"} = SocietyWorkflow.validate_workflow_definition("not a map")
    end
  end

  describe "executable?/1" do
    test "returns true for active workflow with valid definition" do
      workflow = %SocietyWorkflow{
        status: "active",
        definition: %{"steps" => [%{"id" => "s1", "type" => "task"}]}
      }

      assert SocietyWorkflow.executable?(workflow)
    end

    test "returns false for draft workflow" do
      workflow = %SocietyWorkflow{
        status: "draft",
        definition: %{"steps" => [%{"id" => "s1", "type" => "task"}]}
      }

      refute SocietyWorkflow.executable?(workflow)
    end

    test "returns false for workflow without steps" do
      workflow = %SocietyWorkflow{
        status: "active",
        definition: %{}
      }

      refute SocietyWorkflow.executable?(workflow)
    end
  end

  describe "get_workflow_stats/1" do
    test "returns stats with zero executions" do
      workflow = %SocietyWorkflow{
        execution_count: 0,
        success_count: 0,
        failure_count: 0,
        avg_execution_time_ms: nil,
        last_executed_at: nil,
        status: "active",
        version: "1.0.0",
        execution_pattern: "sequential",
        required_capabilities: ["osint"]
      }

      stats = SocietyWorkflow.get_workflow_stats(workflow)
      assert stats.execution_count == 0
      assert stats.success_rate == 0.0
      assert stats.version == "1.0.0"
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
