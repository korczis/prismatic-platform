defmodule Prismatic.Repo.Migrations.CreateCrawlerIdnerCrawlJobs do
  use Ecto.Migration

  def change do
    create table(:crawler_idner_crawl_jobs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:job_type, :string, null: false)
      add(:job_name, :string)
      add(:status, :string, null: false, default: "pending")
      add(:progress_percent, :integer, null: false, default: 0)
      add(:pages_crawled, :integer, null: false, default: 0)
      add(:articles_created, :integer, null: false, default: 0)
      add(:places_created, :integer, null: false, default: 0)
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:duration_seconds, :integer)
      add(:error_message, :string)
      add(:config, :map, null: false, default: "{}")
      add(:metadata, :map, null: false, default: "{}")

      timestamps(type: :utc_datetime)
    end

    # Indexes for common queries
    create(index(:crawler_idner_crawl_jobs, [:status]))
    create(index(:crawler_idner_crawl_jobs, [:job_type]))
    create(index(:crawler_idner_crawl_jobs, [:started_at]))
    create(index(:crawler_idner_crawl_jobs, [:completed_at]))
    create(index(:crawler_idner_crawl_jobs, [:inserted_at]))

    # Composite index for filtering running/pending jobs
    create(index(:crawler_idner_crawl_jobs, [:status, :started_at]))
    create(index(:crawler_idner_crawl_jobs, [:status, :inserted_at]))
  end
end
