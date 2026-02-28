defmodule PrismaticWeb.Repo.Migrations.CreateOpsExecutionsTable do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:ops_executions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:execution_id, :string, null: false)
      add(:operation_id, references(:ops_operations, type: :binary_id, on_delete: :delete_all), null: false)
      add(:playbook_id, references(:ops_playbooks, type: :binary_id, on_delete: :nilify_all))
      add(:status, :string, null: false, default: "pending")
      add(:priority, :string, null: false, default: "medium")
      add(:executed_by, references(:users, type: :binary_id, on_delete: :nilify_all))
      add(:agent_id, :string)
      add(:society_id, :string)
      add(:started_at, :utc_datetime_usec)
      add(:completed_at, :utc_datetime_usec)
      add(:duration_ms, :integer)
      add(:result_data, :map, default: %{})
      add(:error_message, :text)
      add(:logs, :text)
      add(:metadata, :map, default: %{})
      add(:classification_level, :string, null: false)
      add(:audit_trail, {:array, :map}, default: [])

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(unique_index(:ops_executions, [:execution_id]))
    create_if_not_exists(index(:ops_executions, [:operation_id]))
    create_if_not_exists(index(:ops_executions, [:playbook_id]))
    create_if_not_exists(index(:ops_executions, [:status]))
    create_if_not_exists(index(:ops_executions, [:priority]))
    create_if_not_exists(index(:ops_executions, [:executed_by]))
    create_if_not_exists(index(:ops_executions, [:agent_id]))
    create_if_not_exists(index(:ops_executions, [:society_id]))
    create_if_not_exists(index(:ops_executions, [:started_at]))
    create_if_not_exists(index(:ops_executions, [:completed_at]))
    create_if_not_exists(index(:ops_executions, [:classification_level]))

    # Add check constraints for valid enum values
    create(
      constraint(:ops_executions, :valid_status,
        check: "status IN ('pending', 'running', 'completed', 'failed', 'cancelled', 'timeout')"
      )
    )

    create(
      constraint(:ops_executions, :valid_priority,
        check: "priority IN ('low', 'medium', 'high', 'critical', 'emergency')"
      )
    )

    create(
      constraint(:ops_executions, :valid_classification_level,
        check: "classification_level IN ('public', 'internal', 'confidential', 'secret', 'top_secret')"
      )
    )

    create(constraint(:ops_executions, :valid_duration, check: "duration_ms >= 0"))
  end
end
