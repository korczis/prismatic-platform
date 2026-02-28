defmodule PrismaticWeb.Repo.Migrations.CreateOpsPlaybooksTable do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:ops_playbooks, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:description, :text)
      add(:taxonomy, :string, null: false)
      add(:classification_level, :string, null: false)
      add(:template_content, :text, null: false)
      add(:template_variables, {:array, :string}, default: [])
      add(:version, :string, null: false, default: "1.0.0")
      add(:status, :string, null: false, default: "draft")
      add(:tags, {:array, :string}, default: [])
      add(:metadata, :map, default: %{})
      add(:created_by, references(:users, type: :binary_id, on_delete: :nilify_all))
      add(:approved_by, references(:users, type: :binary_id, on_delete: :nilify_all))
      add(:approved_at, :utc_datetime_usec)
      add(:execution_count, :integer, default: 0)
      add(:success_rate, :float, default: 0.0)
      add(:average_duration_minutes, :float)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:ops_playbooks, [:taxonomy]))
    create_if_not_exists(index(:ops_playbooks, [:classification_level]))
    create_if_not_exists(index(:ops_playbooks, [:status]))
    create_if_not_exists(index(:ops_playbooks, [:created_by]))
    create_if_not_exists(index(:ops_playbooks, [:approved_by]))
    create_if_not_exists(index(:ops_playbooks, [:version]))
    create_if_not_exists(index(:ops_playbooks, [:tags], using: :gin))
    create_if_not_exists(unique_index(:ops_playbooks, [:name, :version]))

    # Add check constraints for valid enum values
    create(
      constraint(:ops_playbooks, :valid_taxonomy,
        check: "taxonomy IN ('white', 'gray', 'tactical', 'strategic', 'psychological', 'cognitive', 'black')"
      )
    )

    create(
      constraint(:ops_playbooks, :valid_classification_level,
        check: "classification_level IN ('public', 'internal', 'confidential', 'secret', 'top_secret')"
      )
    )

    create(
      constraint(:ops_playbooks, :valid_status,
        check: "status IN ('draft', 'review', 'approved', 'active', 'deprecated', 'archived')"
      )
    )

    create(constraint(:ops_playbooks, :valid_success_rate, check: "success_rate >= 0.0 AND success_rate <= 1.0"))
  end
end
