defmodule Prismatic.Repo.Migrations.CreateCzechIntelLogs do
  use Ecto.Migration

  def up do
    create table(:czech_intel_logs, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all),
          null: false

      # Log classification
      add :log_type, :string, null: false, size: 50
      add :log_category, :string, size: 50
      add :severity, :string, default: "info", size: 20

      # Log content
      add :title, :string, null: false, size: 500
      add :message, :text, null: false
      add :details, :map, default: %{}

      # Context references
      add :case_id, references(:czech_court_cases, type: :uuid, on_delete: :nilify_all)
      add :document_id, references(:czech_court_documents, type: :uuid, on_delete: :nilify_all)
      add :entity_id, references(:czech_court_entities, type: :uuid, on_delete: :nilify_all)

      # Attribution
      add :source, :string, size: 100
      add :user_id, :string, size: 100
      add :agent_id, :string, size: 100

      # Metadata
      add :metadata, :map, default: %{}
      add :tags, {:array, :string}

      timestamps(inserted_at: :inserted_at, updated_at: false, type: :utc_datetime_usec)
    end

    # Create indexes
    create index(:czech_intel_logs, [:investigation_id])
    create index(:czech_intel_logs, [:log_type])
    create index(:czech_intel_logs, [:severity, :inserted_at])
    create index(:czech_intel_logs, [:case_id], where: "case_id IS NOT NULL")
    create index(:czech_intel_logs, [:entity_id], where: "entity_id IS NOT NULL")
    create index(:czech_intel_logs, [:inserted_at])

    # GIN index for tags
    create index(:czech_intel_logs, [:tags], using: :gin)

    # Create constraints
    create constraint(:czech_intel_logs, :valid_log_type,
             check:
               "log_type IN ('discovery', 'analysis', 'enrichment', 'verification', 'alert', 'error')"
           )

    create constraint(:czech_intel_logs, :valid_severity,
             check: "severity IN ('debug', 'info', 'warning', 'error', 'critical')"
           )
  end

  def down do
    drop constraint(:czech_intel_logs, :valid_severity)
    drop constraint(:czech_intel_logs, :valid_log_type)

    drop table(:czech_intel_logs)
  end
end
