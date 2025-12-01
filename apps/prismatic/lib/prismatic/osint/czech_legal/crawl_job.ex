defmodule Prismatic.OSINT.CzechLegal.CrawlJob do
  @moduledoc """
  Ecto schema for Czech legal crawl jobs.

  Manages web crawling jobs for Czech legal sources including courts, registers,
  and other legal databases. Tracks job execution, progress, results, and error
  handling with support for retries and rate limiting.

  ## Job Types

  - `court_cases` - Crawl court case listings
  - `court_documents` - Download court documents
  - `commercial_register` - Crawl commercial register data
  - `insolvency_register` - Crawl insolvency proceedings
  - `enforcement_register` - Crawl enforcement proceedings
  - `land_registry` - Crawl cadastral data
  - `custom` - Custom crawl job

  ## Job Status

  - `:pending` - Job scheduled but not started
  - `:running` - Job currently executing
  - `:completed` - Job finished successfully
  - `:failed` - Job failed after retries
  - `:cancelled` - Job manually cancelled
  - `:retrying` - Job is retrying after failure

  ## Fields

  ### Job Configuration
  - `job_type` - Type of crawl job
  - `job_name` - Human-readable job name
  - `target_url` - Target URL to crawl
  - `search_params` - Search/filter parameters
  - `crawl_depth` - How many levels deep to crawl
  - `max_items` - Maximum items to process

  ### Job Scheduling
  - `scheduled_at` - When job is scheduled to run
  - `started_at` - When job actually started
  - `completed_at` - When job finished
  - `duration_seconds` - How long job took

  ### Job Status
  - `status` - Current job status
  - `progress_percent` - Job progress percentage (0-100)

  ### Results
  - `items_found` - Total items discovered
  - `items_processed` - Items successfully processed
  - `items_failed` - Items that failed processing
  - `cases_created` - Number of cases created
  - `documents_downloaded` - Number of documents downloaded

  ### Error Handling
  - `error_message` - Human-readable error message
  - `error_details` - Detailed error information
  - `retry_count` - Number of retries attempted
  - `max_retries` - Maximum retries allowed

  ### Rate Limiting
  - `requests_made` - Total HTTP requests made
  - `requests_failed` - Failed HTTP requests
  - `rate_limit_hits` - Times rate limit was hit

  ### Worker Information
  - `worker_id` - ID of worker processing job
  - `worker_node` - Erlang node running worker

  ### Results Storage
  - `result_summary` - Summary of job results
  - `log_file_path` - Path to detailed log file

  ## Examples

      # Create court cases crawl job
      %CrawlJob{}
      |> CrawlJob.changeset(%{
        investigation_id: investigation.id,
        court_id: court.id,
        job_type: "court_cases",
        job_name: "Daily court cases check",
        target_url: "https://isir.justice.cz/isir/",
        search_params: %{
          "date_from" => "2024-01-01",
          "court_code" => "KSOS"
        },
        scheduled_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })
      |> Repo.insert()

      # Query pending jobs
      from(j in CrawlJob,
        where: j.status == :pending and j.scheduled_at <= ^DateTime.utc_now() |> DateTime.truncate(:second))
      |> Repo.all()

      # Query failed jobs for retry
      from(j in CrawlJob,
        where: j.status == :failed and j.retry_count < j.max_retries)
      |> Repo.all()
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          investigation_id: Ecto.UUID.t() | nil,
          court_id: Ecto.UUID.t() | nil,
          job_type: String.t(),
          job_name: String.t() | nil,
          target_url: String.t() | nil,
          search_params: map(),
          crawl_depth: integer(),
          max_items: integer() | nil,
          scheduled_at: DateTime.t() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_seconds: integer() | nil,
          status: status(),
          progress_percent: integer(),
          items_found: integer(),
          items_processed: integer(),
          items_failed: integer(),
          cases_created: integer(),
          documents_downloaded: integer(),
          error_message: String.t() | nil,
          error_details: map() | nil,
          retry_count: integer(),
          max_retries: integer(),
          requests_made: integer(),
          requests_failed: integer(),
          rate_limit_hits: integer(),
          worker_id: String.t() | nil,
          worker_node: String.t() | nil,
          result_summary: map(),
          log_file_path: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type status :: :pending | :running | :completed | :failed | :cancelled | :retrying

  schema "czech_crawl_jobs" do
    belongs_to :investigation, Prismatic.OSINT.Investigation
    belongs_to :court, Prismatic.OSINT.CzechLegal.Court

    # Job configuration
    field :job_type, :string
    field :job_name, :string

    # Job parameters
    field :target_url, :string
    field :search_params, :map, default: %{}
    field :crawl_depth, :integer, default: 1
    field :max_items, :integer

    # Job scheduling
    field :scheduled_at, :utc_datetime_usec
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :duration_seconds, :integer

    # Job status
    field :status, Ecto.Enum,
      values: [:pending, :running, :completed, :failed, :cancelled, :retrying],
      default: :pending

    field :progress_percent, :integer, default: 0

    # Results
    field :items_found, :integer, default: 0
    field :items_processed, :integer, default: 0
    field :items_failed, :integer, default: 0
    field :cases_created, :integer, default: 0
    field :documents_downloaded, :integer, default: 0

    # Error handling
    field :error_message, :string
    field :error_details, :map
    field :retry_count, :integer, default: 0
    field :max_retries, :integer, default: 3

    # Rate limiting
    field :requests_made, :integer, default: 0
    field :requests_failed, :integer, default: 0
    field :rate_limit_hits, :integer, default: 0

    # Worker info
    field :worker_id, :string
    field :worker_node, :string

    # Results storage
    field :result_summary, :map, default: %{}
    field :log_file_path, :string

    # Metadata
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a crawl job.

  ## Required Fields
  - `job_type` - Type of crawl job

  ## Optional Fields
  - `investigation_id` - Parent investigation
  - `court_id` - Court to crawl
  - `job_name` - Human-readable name
  - `target_url` - URL to crawl
  - `search_params` - Search parameters
  - `crawl_depth` - Depth to crawl (default: 1)
  - `max_items` - Maximum items to process
  - `scheduled_at` - When to run (default: now)
  - `max_retries` - Maximum retries (default: 3)

  ## Examples

      iex> alias Prismatic.OSINT.CzechLegal.CrawlJob
      iex> cs = CrawlJob.changeset(%CrawlJob{}, %{
      ...>   job_type: "court_cases",
      ...>   job_name: "Daily cases",
      ...>   target_url: "https://example.com"
      ...> })
      iex> cs.valid?
      true
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(job \\ %__MODULE__{}, attrs) do
    job
    |> cast(attrs, [
      :investigation_id,
      :court_id,
      :job_type,
      :job_name,
      :target_url,
      :search_params,
      :crawl_depth,
      :max_items,
      :scheduled_at,
      :started_at,
      :completed_at,
      :duration_seconds,
      :status,
      :progress_percent,
      :items_found,
      :items_processed,
      :items_failed,
      :cases_created,
      :documents_downloaded,
      :error_message,
      :error_details,
      :retry_count,
      :max_retries,
      :requests_made,
      :requests_failed,
      :rate_limit_hits,
      :worker_id,
      :worker_node,
      :result_summary,
      :log_file_path,
      :metadata
    ])
    |> validate_required([:job_type])
    |> validate_length(:job_type, min: 2, max: 50)
    |> validate_length(:job_name, max: 255)
    |> validate_length(:target_url, max: 1000)
    |> validate_number(:crawl_depth, greater_than: 0, less_than_or_equal_to: 10)
    |> validate_number(:max_items, greater_than: 0)
    |> validate_number(:progress_percent, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:retry_count, greater_than_or_equal_to: 0)
    |> validate_number(:max_retries, greater_than_or_equal_to: 0, less_than_or_equal_to: 10)
    |> foreign_key_constraint(:investigation_id)
    |> foreign_key_constraint(:court_id)
    |> set_scheduled_at_if_needed()
  end

  # Set scheduled_at to now if not provided.
  @spec set_scheduled_at_if_needed(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp set_scheduled_at_if_needed(changeset) do
    case get_field(changeset, :scheduled_at) do
      nil ->
        put_change(changeset, :scheduled_at, DateTime.utc_now() |> DateTime.truncate(:second))

      _ ->
        changeset
    end
  end

  @doc """
  Changeset for starting a job.

  Sets status to :running, records started_at timestamp, and worker info.
  """
  @spec start_changeset(t(), String.t(), String.t()) :: Ecto.Changeset.t()
  def start_changeset(job, worker_id, worker_node) do
    job
    |> change(%{
      status: :running,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      worker_id: worker_id,
      worker_node: worker_node
    })
  end

  @doc """
  Changeset for completing a job successfully.

  Sets status to :completed, records completed_at and duration.
  """
  @spec complete_changeset(t(), map()) :: Ecto.Changeset.t()
  def complete_changeset(job, result_summary \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    duration =
      if job.started_at do
        DateTime.diff(now, job.started_at, :second)
      else
        nil
      end

    job
    |> change(%{
      status: :completed,
      completed_at: now,
      duration_seconds: duration,
      progress_percent: 100,
      result_summary: result_summary
    })
  end

  @doc """
  Changeset for failing a job.

  Sets status to :failed, records error information, and determines if retry is possible.
  """
  @spec fail_changeset(t(), String.t(), map()) :: Ecto.Changeset.t()
  def fail_changeset(job, error_message, error_details \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    duration =
      if job.started_at do
        DateTime.diff(now, job.started_at, :second)
      else
        nil
      end

    new_retry_count = job.retry_count + 1
    can_retry = new_retry_count < job.max_retries

    status = if can_retry, do: :retrying, else: :failed

    job
    |> change(%{
      status: status,
      completed_at: now,
      duration_seconds: duration,
      error_message: error_message,
      error_details: error_details,
      retry_count: new_retry_count
    })
  end

  @doc """
  Update job progress.
  """
  @spec update_progress(t(), integer(), map()) :: Ecto.Changeset.t()
  def update_progress(job, progress_percent, stats \\ %{}) do
    job
    |> change(Map.merge(%{progress_percent: progress_percent}, stats))
  end

  @doc """
  Get pending jobs ready to run.
  """
  @spec pending_jobs() :: Ecto.Query.t()
  def pending_jobs do
    import Ecto.Query

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    from j in __MODULE__,
      where: j.status == :pending and j.scheduled_at <= ^now,
      order_by: [asc: j.scheduled_at]
  end

  @doc """
  Get running jobs.
  """
  @spec running_jobs() :: Ecto.Query.t()
  def running_jobs do
    import Ecto.Query

    from j in __MODULE__,
      where: j.status == :running,
      order_by: [asc: j.started_at]
  end

  @doc """
  Get jobs that need retry.
  """
  @spec jobs_for_retry() :: Ecto.Query.t()
  def jobs_for_retry do
    import Ecto.Query

    from j in __MODULE__,
      where: j.status == :retrying and j.retry_count < j.max_retries,
      order_by: [asc: j.retry_count, desc: j.completed_at]
  end

  @doc """
  Get completed jobs.
  """
  @spec completed_jobs() :: Ecto.Query.t()
  def completed_jobs do
    import Ecto.Query

    from j in __MODULE__,
      where: j.status == :completed,
      order_by: [desc: j.completed_at]
  end

  @doc """
  Get failed jobs.
  """
  @spec failed_jobs() :: Ecto.Query.t()
  def failed_jobs do
    import Ecto.Query

    from j in __MODULE__,
      where: j.status == :failed,
      order_by: [desc: j.completed_at]
  end

  @doc """
  Get jobs for investigation.
  """
  @spec for_investigation(Ecto.UUID.t()) :: Ecto.Query.t()
  def for_investigation(investigation_id) do
    import Ecto.Query

    from j in __MODULE__,
      where: j.investigation_id == ^investigation_id,
      order_by: [desc: j.scheduled_at]
  end

  @doc """
  Get jobs for court.
  """
  @spec for_court(Ecto.UUID.t()) :: Ecto.Query.t()
  def for_court(court_id) do
    import Ecto.Query

    from j in __MODULE__,
      where: j.court_id == ^court_id,
      order_by: [desc: j.scheduled_at]
  end
end
