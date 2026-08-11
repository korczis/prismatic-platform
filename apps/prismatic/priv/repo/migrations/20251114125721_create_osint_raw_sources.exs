defmodule Prismatic.Repo.Migrations.CreateOsintRawSources do
  use Ecto.Migration

  def change do
    create table(:osint_raw_sources, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:case_id, references(:investigation_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:source, :string, null: false)
      add(:request_params, :map, default: "{}")
      add(:raw_payload, :map, null: false)
      add(:fetched_at, :utc_datetime, null: false)
      add(:payload_hash, :string)

      timestamps(type: :utc_datetime)
    end

    create(index(:osint_raw_sources, [:case_id]))
    create(index(:osint_raw_sources, [:source]))
    create(index(:osint_raw_sources, [:case_id, :source]))
    create(index(:osint_raw_sources, [:fetched_at]))
    create(index(:osint_raw_sources, [:payload_hash]))
  end
end
