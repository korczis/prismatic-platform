defmodule PrismaticCore.Schema.Agent.ExecutionTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.Schema.Agent.Execution

  @valid_attrs %{
    agent_id: Ecto.UUID.generate(),
    task_id: "task-123",
    task_type: "osint_analysis",
    input_data: %{target: "example.com"}
  }

  describe "changeset/2" do
    test "creates valid changeset with valid attributes" do
      changeset = Execution.changeset(%Execution{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires agent_id, task_id, and task_type" do
      changeset = Execution.changeset(%Execution{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert errors[:agent_id]
      assert errors[:task_id]
      assert errors[:task_type]
    end

    test "validates task_id length" do
      # Too short
      changeset = Execution.changeset(%Execution{}, %{@valid_attrs | task_id: ""})
      refute changeset.valid?

      # Too long (> 255 chars)
      long_id = String.duplicate("a", 256)
      changeset = Execution.changeset(%Execution{}, %{@valid_attrs | task_id: long_id})
      refute changeset.valid?
    end

    test "validates task_type length" do
      # Too short
      changeset = Execution.changeset(%Execution{}, %{@valid_attrs | task_type: ""})
      refute changeset.valid?

      # Too long (> 100 chars)
      long_type = String.duplicate("a", 101)
      changeset = Execution.changeset(%Execution{}, %{@valid_attrs | task_type: long_type})
      refute changeset.valid?
    end

    test "validates input_data is a map" do
      changeset = Execution.changeset(%Execution{}, %{@valid_attrs | input_data: "invalid"})
      refute changeset.valid?
    end

    test "accepts optional fields" do
      # Note: status transitions are validated, so we can only set :pending on a new execution
      attrs = Map.merge(@valid_attrs, %{
        status: :pending,
        output_data: %{result: "success"},
        error_info: nil,
        metrics: %{duration_ms: 100}
      })
      changeset = Execution.changeset(%Execution{}, attrs)
      assert changeset.valid?
    end

    test "default status is :pending" do
      changeset = Execution.changeset(%Execution{}, @valid_attrs)
      assert Ecto.Changeset.get_field(changeset, :status) == :pending
    end
  end

  describe "start_changeset/2" do
    test "sets status to running" do
      execution = %Execution{status: :pending}
      changeset = Execution.start_changeset(execution)
      # Changeset sets status to :running and started_at
      assert Ecto.Changeset.get_change(changeset, :status) == :running
      assert Ecto.Changeset.get_change(changeset, :started_at)
    end

    test "uses provided timestamp" do
      execution = %Execution{status: :pending}
      timestamp = ~U[2024-01-01 12:00:00.000000Z]
      changeset = Execution.start_changeset(execution, timestamp)
      # Verifies timestamp is set
      assert Ecto.Changeset.get_change(changeset, :started_at) == timestamp
    end

    test "sets required fields" do
      execution = %Execution{status: :pending}
      changeset = Execution.start_changeset(execution)
      # Validates required fields are present
      assert Ecto.Changeset.get_change(changeset, :status) == :running
      assert Ecto.Changeset.get_change(changeset, :started_at)
    end
  end

  describe "complete_changeset/4" do
    test "sets status to completed" do
      execution = %Execution{status: :running, started_at: DateTime.utc_now(), metrics: %{}}
      output_data = %{result: "success"}
      changeset = Execution.complete_changeset(execution, output_data)
      # Changeset sets status and output_data
      assert Ecto.Changeset.get_change(changeset, :status) == :completed
      assert Ecto.Changeset.get_change(changeset, :output_data) == output_data
      assert Ecto.Changeset.get_change(changeset, :completed_at)
    end

    test "includes metrics" do
      execution = %Execution{status: :running, started_at: DateTime.utc_now(), metrics: %{}}
      output_data = %{result: "success"}
      metrics = %{records_processed: 100}
      changeset = Execution.complete_changeset(execution, output_data, metrics)
      # Metrics are merged into the changeset
      final_metrics = Ecto.Changeset.get_change(changeset, :metrics)
      assert final_metrics[:records_processed] == 100
    end

    test "calculates duration metrics" do
      start_time = DateTime.utc_now() |> DateTime.add(-1, :second)
      execution = %Execution{status: :running, started_at: start_time, metrics: %{}}
      output_data = %{result: "success"}
      changeset = Execution.complete_changeset(execution, output_data)
      # Duration is calculated
      final_metrics = Ecto.Changeset.get_change(changeset, :metrics)
      assert is_integer(final_metrics[:duration_ms])
    end
  end

  describe "fail_changeset/3" do
    test "fails execution with error info" do
      execution = %Execution{status: :running, started_at: DateTime.utc_now(), metrics: %{}}
      error_info = %{error: "Something went wrong", code: 500}
      changeset = Execution.fail_changeset(execution, error_info)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :status) == :failed
      assert Ecto.Changeset.get_change(changeset, :error_info) == error_info
      assert Ecto.Changeset.get_change(changeset, :completed_at)
    end

    test "uses provided timestamp" do
      execution = %Execution{status: :running, started_at: DateTime.utc_now(), metrics: %{}}
      timestamp = ~U[2024-01-01 12:00:00.000000Z]
      changeset = Execution.fail_changeset(execution, %{error: "test"}, timestamp)
      assert Ecto.Changeset.get_change(changeset, :completed_at) == timestamp
    end
  end

  describe "cancel_changeset/2" do
    test "cancels execution" do
      execution = %Execution{status: :running, started_at: DateTime.utc_now(), metrics: %{}}
      changeset = Execution.cancel_changeset(execution)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :status) == :cancelled
      assert Ecto.Changeset.get_change(changeset, :completed_at)
    end

    test "uses provided timestamp" do
      execution = %Execution{status: :running, started_at: DateTime.utc_now(), metrics: %{}}
      timestamp = ~U[2024-01-01 12:00:00.000000Z]
      changeset = Execution.cancel_changeset(execution, timestamp)
      assert Ecto.Changeset.get_change(changeset, :completed_at) == timestamp
    end
  end

  describe "create/5" do
    test "creates execution changeset" do
      agent_id = Ecto.UUID.generate()
      changeset = Execution.create(agent_id, "task-1", "analysis", %{data: "test"})
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :agent_id) == agent_id
      assert Ecto.Changeset.get_field(changeset, :task_id) == "task-1"
      assert Ecto.Changeset.get_field(changeset, :task_type) == "analysis"
      assert Ecto.Changeset.get_field(changeset, :status) == :pending
    end

    test "accepts optional status" do
      agent_id = Ecto.UUID.generate()
      changeset = Execution.create(agent_id, "task-1", "analysis", %{}, status: :running)
      assert Ecto.Changeset.get_field(changeset, :status) == :running
    end

    test "accepts optional metrics" do
      agent_id = Ecto.UUID.generate()
      changeset = Execution.create(agent_id, "task-1", "analysis", %{}, metrics: %{priority: 1})
      assert Ecto.Changeset.get_field(changeset, :metrics) == %{priority: 1}
    end
  end

  describe "duration_ms/1" do
    test "returns nil if not started" do
      execution = %Execution{started_at: nil}
      assert Execution.duration_ms(execution) == nil
    end

    test "returns nil if not completed" do
      execution = %Execution{started_at: DateTime.utc_now(), completed_at: nil}
      assert Execution.duration_ms(execution) == nil
    end

    test "calculates duration correctly" do
      start = ~U[2024-01-01 12:00:00.000000Z]
      complete = ~U[2024-01-01 12:00:01.500000Z]
      execution = %Execution{started_at: start, completed_at: complete}
      assert Execution.duration_ms(execution) == 1500
    end
  end

  describe "terminal?/1" do
    test "returns true for terminal statuses" do
      for status <- [:completed, :failed, :cancelled, :timeout] do
        execution = %Execution{status: status}
        assert Execution.terminal?(execution)
      end
    end

    test "returns false for non-terminal statuses" do
      for status <- [:pending, :running] do
        execution = %Execution{status: status}
        refute Execution.terminal?(execution)
      end
    end
  end

  describe "active?/1" do
    test "returns true for active statuses" do
      for status <- [:pending, :running] do
        execution = %Execution{status: status}
        assert Execution.active?(execution)
      end
    end

    test "returns false for inactive statuses" do
      for status <- [:completed, :failed, :cancelled, :timeout] do
        execution = %Execution{status: status}
        refute Execution.active?(execution)
      end
    end
  end

  describe "statuses/0" do
    test "returns all valid statuses" do
      statuses = Execution.statuses()
      assert :pending in statuses
      assert :running in statuses
      assert :completed in statuses
      assert :failed in statuses
      assert :cancelled in statuses
      assert :timeout in statuses
      assert length(statuses) == 6
    end
  end

  describe "deterministic_id/1" do
    test "generates consistent UUID for same task_id" do
      id1 = Execution.deterministic_id("task-123")
      id2 = Execution.deterministic_id("task-123")
      assert id1 == id2
    end

    test "generates different UUIDs for different task_ids" do
      id1 = Execution.deterministic_id("task-123")
      id2 = Execution.deterministic_id("task-456")
      refute id1 == id2
    end

    test "returns valid UUID format" do
      id = Execution.deterministic_id("task-123")
      assert {:ok, _} = Ecto.UUID.cast(id)
    end
  end

  # Helper to extract errors from changeset
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end
end
