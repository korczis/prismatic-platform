defmodule PrismaticCrawler.Ingestion do
  @moduledoc """
  GenServer that manages the data ingestion pipeline for OSINT crawler.

  Provides a complete pipeline for:
  1. Fetching content from URLs
  2. Parsing structured data
  3. Generating AI summaries
  4. Storing in multiple storage adapters with fallback

  ## Usage

      # Start ingestion for a URL
      {:ok, job_id} = PrismaticCrawler.Ingestion.start_ingestion("https://example.com/article")

      # Check status
      {:ok, status} = PrismaticCrawler.Ingestion.get_status(job_id)

      # List pending jobs
      pending = PrismaticCrawler.Ingestion.list_pending()

  ## Pipeline Stages

  Each ingestion goes through 4 stages:
  - **Stage 1: Fetch** - Download content using Finch HTTP client
  - **Stage 2: Parse** - Extract structured data from raw content
  - **Stage 3: Summarize** - Generate AI summary with fallback
  - **Stage 4: Store** - Persist to storage adapters with fallback

  ## Telemetry

  Emits events at each stage:
  - `[:crawler, :ingestion, :stage_complete]` - Individual stage completion
  - `[:crawler, :ingestion, :pipeline_complete]` - Full pipeline completion
  - `[:crawler, :ingestion, :pipeline_failed]` - Pipeline failure
  """

  use GenServer
  require Logger

  alias PrismaticCrawler.PipelineOrchestrator

  @typedoc "Job identifier"
  @type job_id :: String.t()

  @typedoc "Ingestion job status"
  @type job_status :: :pending | :processing | :completed | :failed

  @typedoc "Job state"
  @type job :: %{
          id: job_id(),
          url: String.t(),
          status: job_status(),
          stage: atom(),
          result: term(),
          error: term() | nil,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          retry_count: non_neg_integer()
        }

  # Client API

  @doc """
  Starts the Ingestion GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts ingestion for a URL.

  Returns `{:ok, job_id}` where job_id can be used to track progress.
  Job IDs are dynamically generated and unique per invocation.

  ## Examples

      # Start ingestion and verify job_id format
      iex> {:ok, job_id} = PrismaticCrawler.Ingestion.start_ingestion("https://example.com")
      iex> is_binary(job_id) and String.starts_with?(job_id, "job_")
      true

  """
  @spec start_ingestion(String.t(), keyword()) :: {:ok, job_id()} | {:error, term()}
  def start_ingestion(url, opts \\ []) do
    GenServer.call(__MODULE__, {:start_ingestion, url, opts}, 30_000)
  end

  @doc """
  Gets the status of an ingestion job.

  Returns `{:ok, job}` with the job status if found, or `{:error, :not_found}` if
  the job does not exist.

  ## Examples

      iex> PrismaticCrawler.Ingestion.get_status("nonexistent_job")
      {:error, :not_found}

  """
  @spec get_status(job_id()) :: {:ok, job()} | {:error, :not_found}
  def get_status(job_id) do
    GenServer.call(__MODULE__, {:get_status, job_id}, 30_000)
  end

  @doc """
  Lists all pending ingestion jobs.

  Returns a list of job maps with pending or processing status.
  Each job contains `:id`, `:url`, and `:status` keys.

  ## Examples

      # Returns empty list when no jobs are pending
      iex> PrismaticCrawler.Ingestion.list_pending()
      []

  """
  @spec list_pending() :: [job()]
  def list_pending do
    GenServer.call(__MODULE__, :list_pending, 30_000)
  end

  @doc """
  Lists all jobs with a specific status.

  Returns an empty list when no jobs match the given status.

  ## Examples

      # Returns empty list when no jobs exist with the given status
      iex> PrismaticCrawler.Ingestion.list_by_status(:completed)
      []

  """
  @spec list_by_status(job_status()) :: [job()]
  def list_by_status(status) do
    GenServer.call(__MODULE__, {:list_by_status, status}, 30_000)
  end

  @doc """
  Cancels a pending or processing job.

  Returns `{:error, :not_found}` if the job does not exist.

  ## Examples

      # Returns error for non-existent job
      iex> PrismaticCrawler.Ingestion.cancel_job("nonexistent_job")
      {:error, :not_found}

  """
  @spec cancel_job(job_id()) :: :ok | {:error, term()}
  def cancel_job(job_id) do
    GenServer.call(__MODULE__, {:cancel_job, job_id}, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("[Ingestion] Starting ingestion pipeline manager")

    state = %{
      jobs: %{},
      pending_queue: :queue.new(),
      processing_count: 0,
      max_concurrent: 10
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:start_ingestion, url, opts}, _from, state) do
    job_id = generate_job_id()

    job = %{
      id: job_id,
      url: url,
      status: :pending,
      stage: :fetch,
      result: nil,
      error: nil,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      completed_at: nil,
      retry_count: 0,
      opts: opts
    }

    new_state = %{
      state
      | jobs: Map.put(state.jobs, job_id, job),
        pending_queue: :queue.in(job_id, state.pending_queue)
    }

    # Try to process immediately if we have capacity
    send(self(), :process_queue)

    {:reply, {:ok, job_id}, new_state}
  end

  @impl true
  def handle_call({:get_status, job_id}, _from, state) do
    case Map.get(state.jobs, job_id) do
      nil -> {:reply, {:error, :not_found}, state}
      job -> {:reply, {:ok, job}, state}
    end
  end

  @impl true
  def handle_call(:list_pending, _from, state) do
    pending_jobs =
      state.jobs
      |> Enum.filter(fn {_id, job} -> job.status in [:pending, :processing] end)
      |> Enum.map(fn {_id, job} -> job end)

    {:reply, pending_jobs, state}
  end

  @impl true
  def handle_call({:list_by_status, status}, _from, state) do
    jobs =
      state.jobs
      |> Enum.filter(fn {_id, job} -> job.status == status end)
      |> Enum.map(fn {_id, job} -> job end)

    {:reply, jobs, state}
  end

  @impl true
  def handle_call({:cancel_job, job_id}, _from, state) do
    case Map.get(state.jobs, job_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      job when job.status in [:pending, :processing] ->
        updated_job = %{job | status: :failed, error: :cancelled}
        new_state = %{state | jobs: Map.put(state.jobs, job_id, updated_job)}
        {:reply, :ok, new_state}

      _job ->
        {:reply, {:error, :already_completed}, state}
    end
  end

  @impl true
  def handle_info(:process_queue, state) do
    if state.processing_count < state.max_concurrent do
      case :queue.out(state.pending_queue) do
        {{:value, job_id}, new_queue} ->
          # Start processing this job
          case Map.get(state.jobs, job_id) do
            nil ->
              {:noreply, %{state | pending_queue: new_queue}}

            job ->
              # Update job to processing
              updated_job = %{job | status: :processing}

              new_state = %{
                state
                | jobs: Map.put(state.jobs, job_id, updated_job),
                  pending_queue: new_queue,
                  processing_count: state.processing_count + 1
              }

              # Start the pipeline asynchronously
              Task.start(fn -> execute_pipeline(job_id, job.url, job.opts) end)

              # Try to process more jobs
              send(self(), :process_queue)

              {:noreply, new_state}
          end

        {:empty, _queue} ->
          {:noreply, state}
      end
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:pipeline_complete, job_id, result}, state) do
    case Map.get(state.jobs, job_id) do
      nil ->
        {:noreply, state}

      job ->
        updated_job = %{
          job
          | status: :completed,
            result: result,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_state = %{
          state
          | jobs: Map.put(state.jobs, job_id, updated_job),
            processing_count: max(0, state.processing_count - 1)
        }

        # Try to process more jobs
        send(self(), :process_queue)

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:pipeline_failed, job_id, error}, state) do
    case Map.get(state.jobs, job_id) do
      nil ->
        {:noreply, state}

      job ->
        updated_job = %{
          job
          | status: :failed,
            error: error,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_state = %{
          state
          | jobs: Map.put(state.jobs, job_id, updated_job),
            processing_count: max(0, state.processing_count - 1)
        }

        # Try to process more jobs
        send(self(), :process_queue)

        {:noreply, new_state}
    end
  end

  # Private Functions

  defp generate_job_id do
    "job_#{System.unique_integer([:positive])}_#{:erlang.phash2(self())}"
  end

  defp execute_pipeline(job_id, url, opts) do
    case PipelineOrchestrator.execute(url, opts) do
      {:ok, result} ->
        case Process.whereis(__MODULE__) do
          pid when is_pid(pid) ->
            send(pid, {:pipeline_complete, job_id, result})
          nil ->
            Logger.warning("Ingestion process not running, cannot deliver pipeline_complete")
        end

      {:error, error} ->
        case Process.whereis(__MODULE__) do
          pid when is_pid(pid) ->
            send(pid, {:pipeline_failed, job_id, error})
          nil ->
            Logger.warning("Ingestion process not running, cannot deliver pipeline_failed")
        end
    end
  end
end
