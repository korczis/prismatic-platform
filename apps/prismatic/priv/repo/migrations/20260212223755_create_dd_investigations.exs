defmodule Prismatic.Repo.Migrations.CreateDdInvestigations do
  use Ecto.Migration

  def change do
    # Investigation sessions - tracks each investigation lifecycle
    create table(:dd_investigations, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:target_type, :string, null: false)
      add(:target_query, :string, null: false)
      add(:target_display_name, :string, null: false)
      add(:target_identifiers, :map, default: %{})
      add(:status, :string, null: false, default: "created")
      add(:entity_id, :string)
      add(:case_id, :string)
      add(:sources_queried, :integer, default: 0)
      add(:successful_sources, {:array, :string}, default: [])
      add(:failed_sources, {:array, :string}, default: [])
      add(:total_findings, :integer, default: 0)
      add(:duration_ms, :integer)
      add(:error, :text)
      add(:metadata, :map, default: %{})

      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      timestamps(type: :utc_datetime)
    end

    create(index(:dd_investigations, [:status]))
    create(index(:dd_investigations, [:target_type]))
    create(index(:dd_investigations, [:entity_id]))
    create(index(:dd_investigations, [:case_id]))
    create(index(:dd_investigations, [:inserted_at]))

    # Investigation findings - individual OSINT results
    create table(:dd_findings, primary_key: false) do
      add(:id, :uuid, primary_key: true)

      add(:investigation_id, references(:dd_investigations, type: :uuid, on_delete: :delete_all),
        null: false
      )

      add(:title, :string, null: false)
      add(:snippet, :text)
      add(:category, :string, null: false)
      add(:source_type, :string)
      add(:source_ref, :text)
      add(:source_module, :string)
      add(:risk_level, :string, null: false)
      add(:confidence, :float, null: false)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(index(:dd_findings, [:investigation_id]))
    create(index(:dd_findings, [:category]))
    create(index(:dd_findings, [:risk_level]))
    create(index(:dd_findings, [:confidence]))
  end
end
