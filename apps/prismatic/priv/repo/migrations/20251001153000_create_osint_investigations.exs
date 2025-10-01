defmodule Prismatic.Repo.Migrations.CreateOsintInvestigations do
  use Ecto.Migration

  def change do
    create table(:osint_investigations, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :investigation_id, :string, null: false
      add :target_name, :string, null: false
      add :target_location, :string
      add :investigation_type, :string, null: false
      add :status, :string, null: false, default: "pending"
      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec
      add :error_message, :text
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:osint_investigations, [:investigation_id])
    create index(:osint_investigations, [:target_name])
    create index(:osint_investigations, [:investigation_type])
    create index(:osint_investigations, [:status])
    create index(:osint_investigations, [:started_at])
  end
end
