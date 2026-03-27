defmodule Prismatic.Repo.Migrations.CreateDdInvestigationsAndFindings do
  @moduledoc """
  Creates dd_investigations and dd_findings tables for persisting
  DD investigation sessions and their OSINT findings.

  These tables enable end-to-end DD workflow persistence:
  - Investigation sessions are recorded with target, status, and timing
  - Individual findings are stored with source attribution and risk scoring
  - Findings are linked to investigations via foreign key
  - Investigations can be linked to DD cases and entities
  """

  use Ecto.Migration

  def change do
    create table(:dd_investigations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :target_type, :string, null: false
      add :target_query, :string, null: false
      add :target_display_name, :string, null: false
      add :target_identifiers, :map, default: %{}
      add :status, :string, null: false, default: "created"
      add :entity_id, :string
      add :case_id, :string
      add :sources_queried, :integer, default: 0
      add :successful_sources, {:array, :string}, default: []
      add :failed_sources, {:array, :string}, default: []
      add :total_findings, :integer, default: 0
      add :duration_ms, :integer
      add :error, :text
      add :metadata, :map, default: %{}
      add :started_at, :utc_datetime
      add :completed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:dd_investigations, [:status])
    create index(:dd_investigations, [:entity_id])
    create index(:dd_investigations, [:case_id])
    create index(:dd_investigations, [:target_type])
    create index(:dd_investigations, [:inserted_at])

    create table(:dd_findings, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :investigation_id, references(:dd_investigations, type: :binary_id, on_delete: :delete_all),
        null: false
      add :title, :string, null: false
      add :snippet, :text
      add :category, :string, null: false
      add :source_type, :string
      add :source_ref, :string
      add :source_module, :string
      add :risk_level, :string, null: false
      add :confidence, :float, null: false
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    create index(:dd_findings, [:investigation_id])
    create index(:dd_findings, [:category])
    create index(:dd_findings, [:risk_level])
    create index(:dd_findings, [:confidence])
  end
end
