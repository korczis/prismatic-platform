defmodule Prismatic.Repo.Migrations.CreateDdEntitiesAndRelationships do
  use Ecto.Migration

  def change do
    # DD Entities - core entity store for due diligence
    create_if_not_exists table(:dd_entities, primary_key: false) do
      add(:id, :string, primary_key: true)
      add(:type, :string, null: false)
      add(:name, :string, null: false)
      add(:identifiers, :map, default: %{})
      add(:attributes, :map, default: %{})
      add(:documents, :map, default: %{})
      add(:analysis, :map, default: %{})
      add(:metadata, :map, default: %{})
      add(:group, :string)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:dd_entities, [:type]))
    create_if_not_exists(index(:dd_entities, [:name]))
    create_if_not_exists(index(:dd_entities, [:group]))
    create_if_not_exists(index(:dd_entities, [:inserted_at]))

    # DD Relationships - edges between entities
    create_if_not_exists table(:dd_relationships, primary_key: false) do
      add(:id, :string, primary_key: true)
      add(:from_id, :string, null: false)
      add(:to_id, :string, null: false)
      add(:type, :string, null: false)
      add(:attributes, :map, default: %{})
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:dd_relationships, [:from_id]))
    create_if_not_exists(index(:dd_relationships, [:to_id]))
    create_if_not_exists(index(:dd_relationships, [:type]))
    create_if_not_exists(unique_index(:dd_relationships, [:from_id, :to_id, :type]))

    # DD Cases - investigation case records
    create_if_not_exists table(:dd_cases, primary_key: false) do
      add(:id, :string, primary_key: true)
      add(:name, :string, null: false)
      add(:description, :text)
      add(:status, :string, default: "draft")
      add(:risk_level, :string, default: "unknown")
      add(:entity_ids, {:array, :string}, default: [])
      add(:tags, {:array, :string}, default: [])
      add(:notes, :text)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:dd_cases, [:status]))
    create_if_not_exists(index(:dd_cases, [:name]))
    create_if_not_exists(index(:dd_cases, [:inserted_at]))

    # DD Bulk Checkpoints - tracks bulk seeding progress
    create_if_not_exists table(:dd_bulk_checkpoints) do
      add(:group, :string, null: false)
      add(:entity_key, :string, null: false)
      add(:status, :string, null: false, default: "pending")
      add(:error_message, :text)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:dd_bulk_checkpoints, [:group]))
    create_if_not_exists(index(:dd_bulk_checkpoints, [:status]))
    create_if_not_exists(unique_index(:dd_bulk_checkpoints, [:group, :entity_key]))
  end
end
