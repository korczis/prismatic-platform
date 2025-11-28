defmodule PrismaticWeb.Repo.Migrations.CreateOpsMetricsTable do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:ops_metrics, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:metric_name, :string, null: false)
      add(:metric_type, :string, null: false)
      add(:value, :float, null: false)
      add(:unit, :string)
      add(:operation_id, references(:ops_operations, type: :binary_id, on_delete: :delete_all))
      add(:execution_id, references(:ops_executions, type: :binary_id, on_delete: :delete_all))
      add(:playbook_id, references(:ops_playbooks, type: :binary_id, on_delete: :delete_all))
      add(:taxonomy, :string, null: false)
      add(:classification_level, :string, null: false)
      add(:tags, {:array, :string}, default: [])
      add(:metadata, :map, default: %{})
      add(:recorded_at, :utc_datetime_usec, null: false)
      add(:recorded_by, references(:users, type: :binary_id, on_delete: :nilify_all))
      add(:agent_id, :string)
      add(:society_id, :string)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:ops_metrics, [:metric_name]))
    create_if_not_exists(index(:ops_metrics, [:metric_type]))
    create_if_not_exists(index(:ops_metrics, [:operation_id]))
    create_if_not_exists(index(:ops_metrics, [:execution_id]))
    create_if_not_exists(index(:ops_metrics, [:playbook_id]))
    create_if_not_exists(index(:ops_metrics, [:taxonomy]))
    create_if_not_exists(index(:ops_metrics, [:classification_level]))
    create_if_not_exists(index(:ops_metrics, [:recorded_at]))
    create_if_not_exists(index(:ops_metrics, [:recorded_by]))
    create_if_not_exists(index(:ops_metrics, [:agent_id]))
    create_if_not_exists(index(:ops_metrics, [:society_id]))
    create_if_not_exists(index(:ops_metrics, [:tags], using: :gin))

    # Composite indexes for performance queries
    create_if_not_exists(index(:ops_metrics, [:metric_name, :recorded_at]))
    create_if_not_exists(index(:ops_metrics, [:taxonomy, :metric_type, :recorded_at]))
    create_if_not_exists(index(:ops_metrics, [:operation_id, :metric_name, :recorded_at]))

    # Add check constraints for valid enum values
    create(
      constraint(:ops_metrics, :valid_metric_type,
        check: "metric_type IN ('counter', 'gauge', 'histogram', 'summary', 'timer')"
      )
    )

    create(
      constraint(:ops_metrics, :valid_taxonomy,
        check: "taxonomy IN ('white', 'gray', 'tactical', 'strategic', 'psychological', 'cognitive', 'black')"
      )
    )

    create(
      constraint(:ops_metrics, :valid_classification_level,
        check: "classification_level IN ('public', 'internal', 'confidential', 'secret', 'top_secret')"
      )
    )
  end
end
