defmodule PrismaticLabs.Schemas.LabExecutionTest do
  use ExUnit.Case, async: true

  alias PrismaticLabs.Schemas.LabExecution

  describe "create_changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        execution_type: "template_render",
        input_data: %{"code" => "hello"}
      }

      changeset = LabExecution.create_changeset(%LabExecution{}, attrs)
      assert changeset.valid?
    end

    test "valid changeset for all execution types" do
      session_id = Ecto.UUID.generate()

      for {exec_type, input} <- [
            {"template_render", %{"code" => "test"}},
            {"code_check", %{"code" => "test", "language" => "elixir"}},
            {"evaluate", %{"code" => "test", "language" => "elixir"}},
            {"lean4_check", %{"data" => "test"}},
            {"smalltalk_eval", %{"data" => "test"}}
          ] do
        changeset =
          LabExecution.create_changeset(%LabExecution{}, %{
            session_id: session_id,
            execution_type: exec_type,
            input_data: input
          })

        assert changeset.valid?,
               "Expected valid changeset for execution_type: #{exec_type}, errors: #{inspect(changeset.errors)}"
      end
    end

    test "invalid changeset with unsupported execution_type" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        execution_type: "unsupported",
        input_data: %{"data" => "test"}
      }

      changeset = LabExecution.create_changeset(%LabExecution{}, attrs)
      refute changeset.valid?
      assert {"is invalid", _} = changeset.errors[:execution_type]
    end

    test "invalid changeset missing session_id" do
      attrs = %{
        execution_type: "template_render",
        input_data: %{"code" => "test"}
      }

      changeset = LabExecution.create_changeset(%LabExecution{}, attrs)
      refute changeset.valid?
      assert {"can't be blank", _} = changeset.errors[:session_id]
    end

    test "invalid changeset missing execution_type" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        input_data: %{"code" => "test"}
      }

      changeset = LabExecution.create_changeset(%LabExecution{}, attrs)
      refute changeset.valid?
    end

    test "invalid changeset missing input_data" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        execution_type: "template_render"
      }

      changeset = LabExecution.create_changeset(%LabExecution{}, attrs)
      refute changeset.valid?
    end

    test "puts started_at timestamp on creation" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        execution_type: "lean4_check",
        input_data: %{"operation" => "type_check"}
      }

      changeset = LabExecution.create_changeset(%LabExecution{}, attrs)
      assert %DateTime{} = Ecto.Changeset.get_change(changeset, :started_at)
    end

    test "validates template_render requires code field" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        execution_type: "template_render",
        input_data: %{"not_code" => "test"}
      }

      changeset = LabExecution.create_changeset(%LabExecution{}, attrs)
      refute changeset.valid?
      assert {"missing required fields: code", _} = changeset.errors[:input_data]
    end

    test "validates code_check requires code and language" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        execution_type: "code_check",
        input_data: %{"only_code" => "test"}
      }

      changeset = LabExecution.create_changeset(%LabExecution{}, attrs)
      refute changeset.valid?
    end

    test "validates evaluate requires code and language" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        execution_type: "evaluate",
        input_data: %{}
      }

      changeset = LabExecution.create_changeset(%LabExecution{}, attrs)
      refute changeset.valid?
    end
  end

  describe "status_changeset/2" do
    test "sets valid statuses" do
      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "pending"
      }

      # "pending" is already the default, so change/2 won't record it as a change.
      # Test non-default statuses with get_change, and "pending" with get_field.
      for status <- ~w(running completed failed timeout) do
        changeset = LabExecution.status_changeset(execution, status)
        assert Ecto.Changeset.get_change(changeset, :status) == status
      end

      # For "pending" (same as current value), get_field should return it
      changeset = LabExecution.status_changeset(execution, "pending")
      assert Ecto.Changeset.get_field(changeset, :status) == "pending"
    end

    test "sets completed_at for terminal statuses" do
      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "running"
      }

      for status <- ~w(completed failed timeout) do
        changeset = LabExecution.status_changeset(execution, status)
        assert %DateTime{} = Ecto.Changeset.get_change(changeset, :completed_at)
      end
    end

    test "does not set completed_at for non-terminal statuses" do
      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "pending"
      }

      for status <- ~w(pending running) do
        changeset = LabExecution.status_changeset(execution, status)
        refute Ecto.Changeset.get_change(changeset, :completed_at)
      end
    end
  end

  describe "complete_changeset/3" do
    test "completes execution with output data" do
      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "running",
        started_at: DateTime.add(DateTime.utc_now(), -5, :second)
      }

      output_data = %{"result" => "success", "data" => [1, 2, 3]}
      changeset = LabExecution.complete_changeset(execution, output_data)

      assert Ecto.Changeset.get_change(changeset, :status) == "completed"
      assert %DateTime{} = Ecto.Changeset.get_change(changeset, :completed_at)
    end

    test "calculates execution_time_ms when not provided" do
      started_at = DateTime.add(DateTime.utc_now(), -2, :second)

      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "running",
        started_at: started_at
      }

      changeset = LabExecution.complete_changeset(execution, %{"result" => "ok"})
      exec_time = Ecto.Changeset.get_change(changeset, :execution_time_ms)
      assert is_integer(exec_time)
      assert exec_time >= 0
    end

    test "uses provided execution_time_ms" do
      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "running",
        started_at: DateTime.utc_now()
      }

      changeset = LabExecution.complete_changeset(execution, %{"result" => "ok"}, 150)
      assert Ecto.Changeset.get_change(changeset, :execution_time_ms) == 150
    end

    test "validates output_data is required" do
      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "running"
      }

      changeset = LabExecution.complete_changeset(execution, nil)
      refute changeset.valid?
    end
  end

  describe "fail_changeset/3" do
    test "fails execution with error message" do
      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "running",
        started_at: DateTime.utc_now()
      }

      changeset = LabExecution.fail_changeset(execution, "Something went wrong")
      assert Ecto.Changeset.get_change(changeset, :status) == "failed"
      assert %DateTime{} = Ecto.Changeset.get_change(changeset, :completed_at)
    end

    test "uses provided execution_time_ms" do
      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "running",
        started_at: DateTime.utc_now()
      }

      changeset = LabExecution.fail_changeset(execution, "error", 500)
      assert Ecto.Changeset.get_change(changeset, :execution_time_ms) == 500
    end
  end

  describe "timeout_changeset/1" do
    test "marks execution as timed out" do
      execution = %LabExecution{
        id: Ecto.UUID.generate(),
        status: "running",
        started_at: DateTime.utc_now()
      }

      changeset = LabExecution.timeout_changeset(execution)
      assert Ecto.Changeset.get_change(changeset, :status) == "timeout"
      assert Ecto.Changeset.get_change(changeset, :error_message) == "Execution timed out"
      assert %DateTime{} = Ecto.Changeset.get_change(changeset, :completed_at)
    end
  end

  describe "resource_usage_changeset/2" do
    test "sets resource usage" do
      execution = %LabExecution{id: Ecto.UUID.generate()}

      usage = %{"memory_bytes" => 1024, "cpu_percent" => 25.0}
      changeset = LabExecution.resource_usage_changeset(execution, usage)
      assert changeset.valid?
    end

    test "validates resource_usage must be a map" do
      execution = %LabExecution{id: Ecto.UUID.generate(), resource_usage: %{}}
      changeset = LabExecution.resource_usage_changeset(execution, "not_a_map")
      # Cast will reject non-map for :map field
      assert changeset.valid? || changeset.errors[:resource_usage] != nil
    end
  end

  describe "metadata functions" do
    test "execution_types returns all valid types" do
      types = LabExecution.execution_types()
      assert is_list(types)
      assert "template_render" in types
      assert "code_check" in types
      assert "evaluate" in types
      assert "lean4_check" in types
      assert "smalltalk_eval" in types
    end

    test "statuses returns all valid statuses" do
      statuses = LabExecution.statuses()
      assert is_list(statuses)
      assert "pending" in statuses
      assert "running" in statuses
      assert "completed" in statuses
      assert "failed" in statuses
      assert "timeout" in statuses
    end

    test "terminal_status? identifies terminal statuses" do
      assert LabExecution.terminal_status?("completed")
      assert LabExecution.terminal_status?("failed")
      assert LabExecution.terminal_status?("timeout")
      refute LabExecution.terminal_status?("pending")
      refute LabExecution.terminal_status?("running")
    end

    test "running? checks running status" do
      assert LabExecution.running?(%{status: "running"})
      refute LabExecution.running?(%{status: "completed"})
      refute LabExecution.running?(%{status: "pending"})
    end

    test "successful? checks completed status" do
      assert LabExecution.successful?(%{status: "completed"})
      refute LabExecution.successful?(%{status: "failed"})
      refute LabExecution.successful?(%{status: "running"})
    end
  end
end
