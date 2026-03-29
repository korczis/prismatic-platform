defmodule Prismatic.Crawler.Idner.CrawlJob do
  @moduledoc """
  Ecto schema for idner.cz crawl jobs.

  Tracks crawl job execution including status, progress, statistics,
  and timing information. Used for monitoring and analytics of crawler operations.

  ## Fields
  - `job_type` - Type of crawl (full_site, incremental, category)
  - `job_name` - Optional human-readable job identifier
  - `status` - Current job status (pending, running, completed, failed, cancelled)
  - `progress_percent` - Completion percentage (0-100)
  - `pages_crawled` - Number of pages processed
  - `articles_created` - Number of new articles saved
  - `places_created` - Number of new places extracted
  - `started_at` - Job start timestamp
  - `completed_at` - Job completion timestamp
  - `duration_seconds` - Total execution time in seconds
  - `error_message` - Error details if job failed
  - `config` - Job-specific configuration (max_pages, categories, etc.)
  - `metadata` - Additional tracking data
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "crawler_idner_crawl_jobs" do
    field :job_type, :string
    field :job_name, :string
    field :status, :string, default: "pending"
    field :progress_percent, :integer, default: 0
    field :pages_crawled, :integer, default: 0
    field :articles_created, :integer, default: 0
    field :places_created, :integer, default: 0
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime
    field :duration_seconds, :integer
    field :error_message, :string
    field :config, :map, default: %{}
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @valid_statuses ~w(pending running completed failed cancelled)
  @valid_job_types ~w(full_site incremental category)

  @doc """
  Changeset for creating a new crawl job.

  ## Required fields
  - `job_type` - Must be one of: #{inspect(@valid_job_types)}

  ## Optional fields
  - `job_name` - Human-readable identifier
  - `config` - Job configuration parameters
  - `metadata` - Additional tracking data
  """
  @spec changeset(term(), term()) :: term()
  def changeset(crawl_job, attrs) do
    crawl_job
    |> cast(attrs, [
      :job_type,
      :job_name,
      :status,
      :progress_percent,
      :pages_crawled,
      :articles_created,
      :places_created,
      :started_at,
      :completed_at,
      :duration_seconds,
      :error_message,
      :config,
      :metadata
    ])
    |> validate_required([:job_type])
    |> validate_inclusion(:job_type, @valid_job_types,
      message: "must be one of: #{Enum.join(@valid_job_types, ", ")}"
    )
    |> validate_inclusion(:status, @valid_statuses,
      message: "must be one of: #{Enum.join(@valid_statuses, ", ")}"
    )
    |> validate_number(:progress_percent, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:pages_crawled, greater_than_or_equal_to: 0)
    |> validate_number(:articles_created, greater_than_or_equal_to: 0)
    |> validate_number(:places_created, greater_than_or_equal_to: 0)
    |> validate_number(:duration_seconds, greater_than_or_equal_to: 0)
    |> validate_length(:job_name, max: 200)
    |> validate_length(:error_message, max: 1000)
  end

  @doc """
  Changeset for updating job progress during execution.

  Updates progress metrics without requiring full validation.
  """
  @spec progress_changeset(term(), term()) :: term()
  def progress_changeset(crawl_job, attrs) do
    crawl_job
    |> cast(attrs, [
      :progress_percent,
      :pages_crawled,
      :articles_created,
      :places_created
    ])
    |> validate_number(:progress_percent, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:pages_crawled, greater_than_or_equal_to: 0)
    |> validate_number(:articles_created, greater_than_or_equal_to: 0)
    |> validate_number(:places_created, greater_than_or_equal_to: 0)
  end

  @doc """
  Changeset for marking job as started.
  """
  @spec start_changeset(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_changeset(crawl_job, attrs \\ %{}) do
    crawl_job
    |> cast(attrs, [:started_at])
    |> put_change(:status, "running")
    |> put_change(:started_at, DateTime.utc_now() |> DateTime.truncate(:second))
    |> put_change(:progress_percent, 0)
  end

  @doc """
  Changeset for marking job as completed successfully.
  """
  @spec complete_changeset(term(), term()) :: term()
  def complete_changeset(crawl_job, attrs \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    duration =
      if crawl_job.started_at do
        DateTime.diff(now, crawl_job.started_at, :second)
      else
        0
      end

    crawl_job
    |> cast(attrs, [:completed_at, :duration_seconds])
    |> put_change(:status, "completed")
    |> put_change(:completed_at, now)
    |> put_change(:duration_seconds, duration)
    |> put_change(:progress_percent, 100)
  end

  @doc """
  Changeset for marking job as failed with error message.
  """
  @spec fail_changeset(term(), term()) :: term()
  def fail_changeset(crawl_job, error_message) when is_binary(error_message) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    duration =
      if crawl_job.started_at do
        DateTime.diff(now, crawl_job.started_at, :second)
      else
        0
      end

    crawl_job
    |> change()
    |> put_change(:status, "failed")
    |> put_change(:completed_at, now)
    |> put_change(:duration_seconds, duration)
    |> put_change(:error_message, String.slice(error_message, 0, 1000))
  end

  @doc """
  Changeset for marking job as cancelled.
  """
  @spec cancel_changeset(term()) :: term()
  def cancel_changeset(crawl_job) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    duration =
      if crawl_job.started_at do
        DateTime.diff(now, crawl_job.started_at, :second)
      else
        0
      end

    crawl_job
    |> change()
    |> put_change(:status, "cancelled")
    |> put_change(:completed_at, now)
    |> put_change(:duration_seconds, duration)
  end

  # Query Functions

  @doc """
  Query for all running jobs.

  Returns an Ecto query that can be composed or executed with Repo.all/1.
  """
  @spec running_jobs() :: term()
  def running_jobs do
    from(j in __MODULE__,
      where: j.status == "running",
      order_by: [desc: j.started_at],
      limit: 1000
    )
  end

  @doc """
  Query for all pending jobs.

  Returns an Ecto query that can be composed or executed with Repo.all/1.
  """
  @spec pending_jobs() :: term()
  def pending_jobs do
    from(j in __MODULE__,
      where: j.status == "pending",
      order_by: [asc: j.inserted_at]
    )
  end

  @doc """
  Query for completed jobs within a time period.

  ## Parameters
  - `since` - DateTime to filter jobs from (default: 24 hours ago)

  Returns an Ecto query.
  """
  @spec completed_jobs(term()) :: term()
  def completed_jobs(since \\ nil) do
    since =
      since || DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -24 * 3600, :second)

    from(j in __MODULE__,
      where: j.status == "completed" and j.completed_at >= ^since,
      order_by: [desc: j.completed_at]
    )
  end

  @doc """
  Query for failed jobs within a time period.

  ## Parameters
  - `since` - DateTime to filter jobs from (default: 24 hours ago)

  Returns an Ecto query.
  """
  @spec failed_jobs(term()) :: term()
  def failed_jobs(since \\ nil) do
    since =
      since || DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -24 * 3600, :second)

    from(j in __MODULE__,
      where: j.status == "failed" and j.completed_at >= ^since,
      order_by: [desc: j.completed_at]
    )
  end

  @doc """
  Query for recent jobs (all statuses).

  ## Parameters
  - `limit` - Maximum number of jobs to return (default: 20)

  Returns an Ecto query.
  """
  @spec recent_jobs(term()) :: term()
  def recent_jobs(limit \\ 20) do
    from(j in __MODULE__,
      order_by: [desc: j.inserted_at],
      limit: ^limit
    )
  end

  @doc """
  Query for job statistics grouped by status.

  Returns a query that aggregates counts by status.
  """
  @spec status_counts() :: term()
  def status_counts do
    from(j in __MODULE__,
      group_by: j.status,
      select: {j.status, count(j.id)},
      limit: 1000
    )
  end
end
