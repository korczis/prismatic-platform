defmodule Prismatic.Societies.Schema.SocietyTest do
  use ExUnit.Case, async: true

  alias Prismatic.Societies.Schema.Society

  describe "schema" do
    test "has required fields" do
      society = %Society{}

      # Verify all schema fields exist
      assert Map.has_key?(society, :name)
      assert Map.has_key?(society, :type)
      assert Map.has_key?(society, :status)
      assert Map.has_key?(society, :description)
      assert Map.has_key?(society, :goals)
      assert Map.has_key?(society, :capabilities)
      assert Map.has_key?(society, :configuration)
      assert Map.has_key?(society, :metadata)
      assert Map.has_key?(society, :total_tasks)
      assert Map.has_key?(society, :completed_tasks)
      assert Map.has_key?(society, :failed_tasks)
      assert Map.has_key?(society, :avg_completion_time_ms)
      assert Map.has_key?(society, :last_active_at)
      assert Map.has_key?(society, :inserted_at)
      assert Map.has_key?(society, :updated_at)

      # Verify default values
      assert society.goals == []
      assert society.capabilities == []
      assert society.configuration == %{}
      assert society.metadata == %{}
      assert society.total_tasks == 0
      assert society.completed_tasks == 0
      assert society.failed_tasks == 0
      assert society.status == :created
      assert society.type == :custom
    end

    test "validates required fields" do
      # Test missing name
      changeset = Society.changeset(%Society{}, %{type: :tech_team})
      refute changeset.valid?
      assert changeset.errors[:name] == {"can't be blank", [validation: :required]}

      # Test missing type
      changeset = Society.changeset(%Society{}, %{name: "Test Society"})
      refute changeset.valid?
      assert changeset.errors[:type] == {"can't be blank", [validation: :required]}

      # Test with all required fields
      changeset =
        Society.changeset(%Society{}, %{
          name: "Valid Society",
          type: :tech_team
        })

      assert changeset.valid?
    end
  end

  describe "changesets" do
    test "changeset/2 with valid attributes" do
      attrs = %{
        name: "Test Society",
        type: :tech_team,
        status: :active,
        description: "A test society for development tasks",
        goals: ["goal1", "goal2"],
        capabilities: ["planning", "implementation"],
        configuration: %{max_agents: 5},
        metadata: %{created_by: "system"},
        total_tasks: 10,
        completed_tasks: 5,
        failed_tasks: 1,
        avg_completion_time_ms: 1500.5
      }

      changeset = Society.changeset(%Society{}, attrs)

      assert changeset.valid?
      assert changeset.changes.name == "Test Society"
      assert changeset.changes.type == :tech_team
      assert changeset.changes.status == :active
      assert changeset.changes.description == "A test society for development tasks"
      assert changeset.changes.goals == ["goal1", "goal2"]
      assert changeset.changes.capabilities == ["planning", "implementation"]
      assert changeset.changes.configuration == %{max_agents: 5}
      assert changeset.changes.metadata == %{created_by: "system"}
      assert changeset.changes.total_tasks == 10
      assert changeset.changes.completed_tasks == 5
      assert changeset.changes.failed_tasks == 1
      assert changeset.changes.avg_completion_time_ms == 1500.5
    end

    test "changeset/2 with invalid attributes" do
      # Test name too short (< 3 characters)
      changeset = Society.changeset(%Society{}, %{name: "ab", type: :tech_team})
      refute changeset.valid?

      assert changeset.errors[:name] ==
               {"should be at least %{count} character(s)",
                [count: 3, validation: :length, kind: :min, type: :string]}

      # Test name too long (> 255 characters)
      long_name = String.duplicate("a", 256)
      changeset = Society.changeset(%Society{}, %{name: long_name, type: :tech_team})
      refute changeset.valid?

      assert changeset.errors[:name] ==
               {"should be at most %{count} character(s)",
                [count: 255, validation: :length, kind: :max, type: :string]}

      # Test description too long (> 1000 characters)
      long_description = String.duplicate("a", 1001)

      changeset =
        Society.changeset(%Society{}, %{
          name: "Valid Society",
          type: :tech_team,
          description: long_description
        })

      refute changeset.valid?

      assert changeset.errors[:description] ==
               {"should be at most %{count} character(s)",
                [count: 1000, validation: :length, kind: :max, type: :string]}

      # Test negative total_tasks
      changeset =
        Society.changeset(%Society{}, %{
          name: "Valid Society",
          type: :tech_team,
          total_tasks: -1
        })

      refute changeset.valid?

      assert changeset.errors[:total_tasks] ==
               {"must be greater than or equal to %{number}",
                [validation: :number, kind: :greater_than_or_equal_to, number: 0]}

      # Test negative completed_tasks
      changeset =
        Society.changeset(%Society{}, %{
          name: "Valid Society",
          type: :tech_team,
          completed_tasks: -1
        })

      refute changeset.valid?

      # Test negative failed_tasks
      changeset =
        Society.changeset(%Society{}, %{
          name: "Valid Society",
          type: :tech_team,
          failed_tasks: -1
        })

      refute changeset.valid?
    end
  end

  describe "error handling" do
    test "handles invalid input gracefully" do
      # Test with nil attributes
      changeset = Society.changeset(%Society{}, nil)
      refute changeset.valid?

      # Test with empty map
      changeset = Society.changeset(%Society{}, %{})
      refute changeset.valid?
      assert changeset.errors[:name]
      assert changeset.errors[:type]

      # Test with invalid type value (should be filtered by cast)
      changeset =
        Society.changeset(%Society{}, %{
          name: "Test Society",
          type: :invalid_type
        })

      # Invalid enum values are dropped during cast
      refute changeset.valid?
      assert changeset.errors[:type]

      # Test with invalid status value
      changeset =
        Society.changeset(%Society{}, %{
          name: "Test Society",
          type: :tech_team,
          status: :invalid_status
        })

      # Invalid enum values are dropped during cast
      # Should be valid if name and type are present
      assert changeset.valid?
    end
  end

  describe "status_changeset/2" do
    test "updates status and last_active_at" do
      society = %Society{
        name: "Test Society",
        type: :tech_team,
        status: :created
      }

      changeset = Society.status_changeset(society, :active)

      assert changeset.valid?
      assert changeset.changes.status == :active
      assert changeset.changes.last_active_at

      assert DateTime.diff(
               changeset.changes.last_active_at,
               DateTime.truncate(DateTime.utc_now(), :second)
             ) < 1
    end
  end

  describe "metrics_changeset/2" do
    test "updates performance metrics" do
      society = %Society{
        name: "Test Society",
        type: :tech_team,
        total_tasks: 0,
        completed_tasks: 0,
        failed_tasks: 0
      }

      metrics = %{
        total_tasks: 10,
        completed_tasks: 8,
        failed_tasks: 2,
        avg_completion_time_ms: 1500.5
      }

      changeset = Society.metrics_changeset(society, metrics)

      assert changeset.valid?
      assert changeset.changes.total_tasks == 10
      assert changeset.changes.completed_tasks == 8
      assert changeset.changes.failed_tasks == 2
      assert changeset.changes.avg_completion_time_ms == 1500.5
    end

    test "validates metrics are non-negative" do
      society = %Society{name: "Test", type: :tech_team}

      # Test negative values
      changeset = Society.metrics_changeset(society, %{total_tasks: -1})
      refute changeset.valid?

      changeset = Society.metrics_changeset(society, %{completed_tasks: -1})
      refute changeset.valid?

      changeset = Society.metrics_changeset(society, %{failed_tasks: -1})
      refute changeset.valid?
    end
  end
end
