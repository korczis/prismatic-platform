defmodule Sparkline.Repo.Migrations.CreateAnalyses do
  use Ecto.Migration

  def change do
    # Analyses table - core content analysis
    create table(:analyses, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :workspace_id, references(:workspaces, type: :uuid, on_delete: :delete_all), null: false
      add :user_id, references(:users, type: :uuid, on_delete: :nilify_all)
      add :api_key_id, references(:api_keys, type: :uuid, on_delete: :nilify_all)
      add :external_id, :string
      add :title, :string
      add :description, :text
      add :input_type, :string, null: false, default: "text"
      add :input_content, :text
      add :input_metadata, :map, default: %{}
      add :analysis_type, :string, null: false, default: "auto"
      add :status, :string, null: false, default: "pending"
      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec
      add :failed_at, :utc_datetime_usec
      add :error_message, :text
      add :error_details, :map
      add :retry_count, :integer, default: 0
      add :processing_time_ms, :integer
      add :result_summary, :text
      add :result_data, :map, default: %{}
      add :result_scores, :map, default: %{}
      add :result_categories, {:array, :string}, default: []
      add :result_entities, {:array, :map}, default: []
      add :result_keywords, {:array, :string}, default: []
      add :confidence_score, :float
      add :language, :string
      add :word_count, :integer
      add :character_count, :integer
      add :metadata, :map, default: %{}
      add :tags, {:array, :string}, default: []
      add :archived_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:analyses, [:workspace_id])
    create index(:analyses, [:user_id])
    create index(:analyses, [:api_key_id])
    create index(:analyses, [:external_id])
    create index(:analyses, [:status])
    create index(:analyses, [:analysis_type])
    create index(:analyses, [:inserted_at])
    create index(:analyses, [:completed_at])
    create index(:analyses, [:tags], using: :gin)
    create index(:analyses, [:result_categories], using: :gin)
    create index(:analyses, [:archived_at])

    # Analysis attachments
    create table(:analysis_attachments, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :analysis_id, references(:analyses, type: :uuid, on_delete: :delete_all), null: false
      add :file_name, :string, null: false
      add :file_path, :string
      add :file_size, :integer
      add :content_type, :string
      add :storage_type, :string, default: "local"
      add :storage_url, :text
      add :checksum, :string
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:analysis_attachments, [:analysis_id])

    # Add trigger to validate status transitions
    execute """
            CREATE OR REPLACE FUNCTION validate_analysis_status() RETURNS trigger AS $$
            BEGIN
              IF NEW.status NOT IN ('pending', 'processing', 'completed', 'failed', 'cancelled') THEN
                RAISE EXCEPTION 'Invalid status: %', NEW.status;
              END IF;

              -- Set timestamps based on status changes
              IF NEW.status = 'processing' AND OLD.status = 'pending' THEN
                NEW.started_at = CURRENT_TIMESTAMP;
              ELSIF NEW.status = 'completed' AND OLD.status = 'processing' THEN
                NEW.completed_at = CURRENT_TIMESTAMP;
                IF NEW.started_at IS NOT NULL THEN
                  NEW.processing_time_ms = EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP - NEW.started_at)) * 1000;
                END IF;
              ELSIF NEW.status = 'failed' AND OLD.status IN ('pending', 'processing') THEN
                NEW.failed_at = CURRENT_TIMESTAMP;
              END IF;

              RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
            """,
            "DROP FUNCTION IF EXISTS validate_analysis_status()"

    execute """
            CREATE TRIGGER validate_analysis_status_trigger
            BEFORE UPDATE ON analyses
            FOR EACH ROW
            WHEN (OLD.status IS DISTINCT FROM NEW.status)
            EXECUTE FUNCTION validate_analysis_status();
            """,
            "DROP TRIGGER IF EXISTS validate_analysis_status_trigger ON analyses"
  end
end
