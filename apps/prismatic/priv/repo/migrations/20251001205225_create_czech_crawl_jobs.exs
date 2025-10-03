defmodule Prismatic.Repo.Migrations.CreateCzechCrawlJobs do
  use Ecto.Migration

  def up do
    create table(:czech_crawl_jobs, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      add :court_id, references(:czech_courts, type: :uuid, on_delete: :nilify_all)

      # Job configuration
      add :job_type, :string, null: false, size: 50
      add :job_name, :string, size: 255

      # Job parameters
      add :target_url, :string, size: 1000
      add :search_params, :map, default: %{}
      add :crawl_depth, :integer, default: 1
      add :max_items, :integer

      # Job scheduling
      add :scheduled_at, :utc_datetime_usec
      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec
      add :duration_seconds, :integer

      # Job status
      add :status, :string, null: false, default: "pending", size: 20
      add :progress_percent, :integer, default: 0

      # Results
      add :items_found, :integer, default: 0
      add :items_processed, :integer, default: 0
      add :items_failed, :integer, default: 0
      add :cases_created, :integer, default: 0
      add :documents_downloaded, :integer, default: 0

      # Error handling
      add :error_message, :text
      add :error_details, :map
      add :retry_count, :integer, default: 0
      add :max_retries, :integer, default: 3

      # Rate limiting
      add :requests_made, :integer, default: 0
      add :requests_failed, :integer, default: 0
      add :rate_limit_hits, :integer, default: 0

      # Worker info
      add :worker_id, :string, size: 100
      add :worker_node, :string, size: 100

      # Results storage
      add :result_summary, :map, default: %{}
      add :log_file_path, :string, size: 500

      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes
    create index(:czech_crawl_jobs, [:investigation_id])
    create index(:czech_crawl_jobs, [:court_id])
    create index(:czech_crawl_jobs, [:status, :scheduled_at])
    create index(:czech_crawl_jobs, [:job_type])
    create index(:czech_crawl_jobs, [:started_at])
    create index(:czech_crawl_jobs, [:completed_at], where: "status = 'completed'")
    create index(:czech_crawl_jobs, [:status], where: "status = 'failed'")

    # Create constraints
    create constraint(:czech_crawl_jobs, :valid_status,
             check:
               "status IN ('pending', 'running', 'completed', 'failed', 'cancelled', 'retrying')"
           )

    # Create update trigger
    execute """
    CREATE TRIGGER update_czech_crawl_jobs_updated_at
    BEFORE UPDATE ON czech_crawl_jobs
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_czech_crawl_jobs_updated_at ON czech_crawl_jobs"

    drop constraint(:czech_crawl_jobs, :valid_status)

    drop table(:czech_crawl_jobs)
  end
end
