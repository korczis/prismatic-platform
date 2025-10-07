defmodule PrismaticWeb.Repo.Migrations.CreateDeployments do
  use Ecto.Migration

  def change do
    create table(:deployments, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :deployment_id, :string, null: false
      add :version, :string, null: false
      add :status, :string, null: false, default: "in_progress"
      add :pipeline_id, :string
      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec
      add :duration_seconds, :integer
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:deployments, [:deployment_id])
    create index(:deployments, [:version])
    create index(:deployments, [:status])
    create index(:deployments, [:started_at])
  end
end
