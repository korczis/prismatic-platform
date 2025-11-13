defmodule PrismaticWeb.Repo.Migrations.CreateOpsOperationsTable do
  @moduledoc false
  use Ecto.Migration

  def change do
    create table(:ops_operations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:description, :text)
      add(:taxonomy, :string, null: false)
      add(:classification_level, :string, null: false)
      add(:status, :string, null: false, default: "pending")
      add(:priority, :string, null: false, default: "medium")
      add(:tags, {:array, :string}, default: [])
      add(:metadata, :map, default: %{})
      add(:created_by, references(:users, type: :binary_id, on_delete: :nilify_all))
      add(:assigned_to, references(:users, type: :binary_id, on_delete: :nilify_all))
      add(:started_at, :utc_datetime_usec)
      add(:completed_at, :utc_datetime_usec)
      add(:estimated_duration_minutes, :integer)
      add(:actual_duration_minutes, :integer)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:ops_operations, [:taxonomy]))
    create(index(:ops_operations, [:classification_level]))
    create(index(:ops_operations, [:status]))
    create(index(:ops_operations, [:priority]))
    create(index(:ops_operations, [:created_by]))
    create(index(:ops_operations, [:assigned_to]))
    create(index(:ops_operations, [:started_at]))
    create(index(:ops_operations, [:completed_at]))
    create(index(:ops_operations, [:tags], using: :gin))
    create(unique_index(:ops_operations, [:name]))

    # Add check constraints for valid enum values
    create(
      constraint(:ops_operations, :valid_taxonomy,
        check: "taxonomy IN ('white', 'gray', 'tactical', 'strategic', 'psychological', 'cognitive', 'black')"
      )
    )

    create(
      constraint(:ops_operations, :valid_classification_level,
        check: "classification_level IN ('public', 'internal', 'confidential', 'secret', 'top_secret')"
      )
    )

    create(
      constraint(:ops_operations, :valid_status,
        check: "status IN ('pending', 'in_progress', 'completed', 'failed', 'cancelled', 'on_hold')"
      )
    )

    create(
      constraint(:ops_operations, :valid_priority,
        check: "priority IN ('low', 'medium', 'high', 'critical', 'emergency')"
      )
    )
  end
end
