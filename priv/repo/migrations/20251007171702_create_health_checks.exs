defmodule PrismaticWeb.Repo.Migrations.CreateHealthChecks do
  use Ecto.Migration

  def change do
    create table(:health_checks, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :check_id, :string, null: false
      add :check_type, :string, null: false
      add :component, :string, null: false
      add :status, :string, null: false
      add :response_time_ms, :integer
      add :error_message, :text
      add :metadata, :map, default: %{}
      add :checked_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:health_checks, [:check_id])
    create index(:health_checks, [:check_type])
    create index(:health_checks, [:component])
    create index(:health_checks, [:status])
    create index(:health_checks, [:checked_at])
  end
end
