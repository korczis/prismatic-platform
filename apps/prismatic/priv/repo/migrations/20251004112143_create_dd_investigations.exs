defmodule Prismatic.Repo.Migrations.CreateDdInvestigations do
  use Ecto.Migration

  def change do
    # Main investigations table
    create table(:dd_investigations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :investigation_id, :string, null: false
      add :subject, :map, null: false
      add :status, :string, null: false, default: "running"
      add :summary, :map
      add :providers_used, {:array, :string}, default: []
      add :started_at, :utc_datetime, null: false
      add :completed_at, :utc_datetime
      add :duration_seconds, :integer

      timestamps(type: :utc_datetime)
    end

    create unique_index(:dd_investigations, [:investigation_id])
    create index(:dd_investigations, [:status])
    create index(:dd_investigations, [:started_at])

    # Findings table
    create table(:dd_findings, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :investigation_id, :string, null: false
      add :finding_id, :string, null: false
      add :title, :string, null: false
      add :category, :string, null: false
      add :risk_level, :string, null: false
      add :confidence, :float, null: false
      add :snippet, :text
      add :source_ref, :string
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    create unique_index(:dd_findings, [:finding_id])
    create index(:dd_findings, [:investigation_id])
    create index(:dd_findings, [:category])
    create index(:dd_findings, [:risk_level])
  end
end
