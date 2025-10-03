defmodule Prismatic.Repo.Migrations.CreateCzechParseJobs do
  use Ecto.Migration

  def up do
    create table(:czech_parse_jobs, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      add :document_id, references(:czech_court_documents, type: :uuid, on_delete: :delete_all),
        null: false

      # Job configuration
      add :parser_type, :string, null: false, size: 50
      add :parser_version, :string, size: 50
      add :parser_config, :map, default: %{}

      # Job scheduling
      add :scheduled_at, :utc_datetime_usec
      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec
      add :duration_seconds, :integer

      # Job status
      add :status, :string, null: false, default: "pending", size: 20
      add :progress_percent, :integer, default: 0

      # Parsing results
      add :success, :boolean, default: false
      add :text_extracted, :boolean, default: false
      add :entities_extracted, :integer, default: 0
      add :pages_processed, :integer, default: 0

      # Quality metrics
      add :extraction_quality, :decimal, precision: 3, scale: 2
      add :ocr_confidence, :decimal, precision: 3, scale: 2
      add :parse_warnings, :integer, default: 0

      # Error handling
      add :error_message, :text
      add :error_details, :map
      add :retry_count, :integer, default: 0
      add :max_retries, :integer, default: 3

      # Worker info
      add :worker_id, :string, size: 100
      add :worker_node, :string, size: 100

      # Results
      add :extracted_text_length, :integer
      add :extracted_entities, :map, default: %{}
      add :result_summary, :map, default: %{}
      add :log_file_path, :string, size: 500

      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes
    create index(:czech_parse_jobs, [:investigation_id])
    create index(:czech_parse_jobs, [:document_id])
    create index(:czech_parse_jobs, [:status, :scheduled_at])
    create index(:czech_parse_jobs, [:parser_type])
    create index(:czech_parse_jobs, [:started_at])
    create index(:czech_parse_jobs, [:completed_at], where: "status = 'completed'")
    create index(:czech_parse_jobs, [:status], where: "status = 'failed'")

    # Create constraints
    create constraint(:czech_parse_jobs, :valid_status,
             check:
               "status IN ('pending', 'running', 'completed', 'failed', 'cancelled', 'retrying')"
           )

    # Create update trigger
    execute """
    CREATE TRIGGER update_czech_parse_jobs_updated_at
    BEFORE UPDATE ON czech_parse_jobs
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_czech_parse_jobs_updated_at ON czech_parse_jobs"

    drop constraint(:czech_parse_jobs, :valid_status)

    drop table(:czech_parse_jobs)
  end
end
