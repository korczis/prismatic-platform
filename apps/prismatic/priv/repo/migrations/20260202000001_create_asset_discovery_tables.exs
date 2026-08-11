defmodule Prismatic.Repo.Migrations.CreateAssetDiscoveryTables do
  use Ecto.Migration

  def change do
    # Create discoveries table
    create table(:discoveries, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:discovery_id, :string, null: false)
      add(:domain, :string, null: false)
      add(:status, :string, null: false, default: "pending")
      add(:error_message, :text)
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)

      timestamps()
    end

    create(unique_index(:discoveries, [:discovery_id]))
    create(index(:discoveries, [:domain]))
    create(index(:discoveries, [:status]))
    create(index(:discoveries, [:inserted_at]))

    # Create assets table
    create table(:assets, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:discovery_id, references(:discoveries, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:type, :string, null: false)
      add(:data, :jsonb, null: false)
      add(:discovered_at, :utc_datetime, null: false)

      timestamps()
    end

    create(index(:assets, [:discovery_id]))
    create(index(:assets, [:type]))
    create(index(:assets, [:discovered_at]))
    # GIN index for JSONB data column for efficient querying
    create(index(:assets, [:data], using: :gin))
  end
end
