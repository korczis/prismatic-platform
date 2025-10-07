defmodule PrismaticWeb.Repo.Migrations.CreateRollbackEvents do
  use Ecto.Migration

  def change do
    create table(:rollback_events, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :rollback_id, :string, null: false
      add :from_version, :string, null: false
      add :to_version, :string, null: false
      add :reason, :string, null: false
      add :status, :string, null: false, default: "in_progress"
      add :triggered_by, :string
      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec
      add :duration_seconds, :integer
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:rollback_events, [:rollback_id])
    create index(:rollback_events, [:from_version])
    create index(:rollback_events, [:to_version])
    create index(:rollback_events, [:status])
    create index(:rollback_events, [:started_at])
  end
end
