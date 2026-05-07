defmodule AppIde.Jobs.Registry do
  @moduledoc """
  Tracks the lifecycle of IDE jobs.

  Maintains an ETS-backed registry of all jobs (pending, running, completed, failed)
  with metadata for audit and monitoring purposes.

  ## Job States

  - `:pending` - Job submitted but not yet started
  - `:running` - Job currently executing
  - `:completed` - Job finished successfully
  - `:failed` - Job terminated with an error
  - `:cancelled` - Job was cancelled by user or timeout
  """

  use GenServer

  require Logger

  @type job_id :: String.t()
  @type job_status :: :pending | :running | :completed | :failed | :cancelled
  @type job_entry :: %{
          id: job_id(),
          session_id: String.t(),
          type: atom(),
          status: job_status(),
          command: String.t(),
          workspace: String.t(),
          submitted_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          result: term(),
          error: term()
        }

  @table_name :app_ide_jobs

  # Client API

  @spec start_link(term()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a new job and returns its unique ID.
  """
  @spec register_job(String.t(), atom(), String.t(), String.t()) :: {:ok, job_id()}
  def register_job(session_id, type, command, workspace) do
    GenServer.call(__MODULE__, {:register, session_id, type, command, workspace}, 15_000)
  end

  @doc """
  Updates a job's status.
  """
  @spec update_status(job_id(), job_status(), map()) :: :ok | {:error, :not_found}
  def update_status(job_id, status, attrs \\ %{}) do
    GenServer.call(__MODULE__, {:update_status, job_id, status, attrs}, 15_000)
  end

  @doc """
  Gets a job by its ID.
  """
  @spec get_job(job_id()) :: {:ok, job_entry()} | {:error, :not_found}
  def get_job(job_id) do
    case :ets.lookup(@table_name, job_id) do
      [{^job_id, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all jobs for a given session.

  Defensive: returns [] when the ETS table has not yet been created (e.g. when
  called from a telemetry poller racing with registry init).
  """
  @spec list_jobs(String.t()) :: [job_entry()]
  def list_jobs(session_id) do
    case :ets.whereis(@table_name) do
      :undefined ->
        []

      _ref ->
        @table_name
        |> :ets.tab2list()
        |> Enum.filter(fn {_id, entry} -> entry.session_id == session_id end)
        |> Enum.map(fn {_id, entry} -> entry end)
        |> Enum.sort_by(& &1.submitted_at, {:desc, DateTime})
    end
  end

  @doc """
  Returns the count of currently running jobs for a session.
  """
  @spec running_count(String.t()) :: non_neg_integer()
  def running_count(session_id) do
    list_jobs(session_id)
    |> Enum.count(&(&1.status == :running))
  end

  # Server callbacks

  @impl true
  @spec init(term()) :: {:ok, %{}}
  def init(_opts) do
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          :ets.new(@table_name, [
            :public,
            :named_table,
            :set,
            {:read_concurrency, true}
          ])

        ref ->
          ref
      end

    Logger.info("[AppIde.Jobs.Registry] Initialized with ETS table #{inspect(table)}")
    {:ok, %{}}
  end

  @impl true
  def handle_call({:register, session_id, type, command, workspace}, _from, state) do
    job_id = generate_job_id()

    entry = %{
      id: job_id,
      session_id: session_id,
      type: type,
      status: :pending,
      command: command,
      workspace: workspace,
      submitted_at: DateTime.utc_now(),
      started_at: nil,
      completed_at: nil,
      result: nil,
      error: nil
    }

    :ets.insert(@table_name, {job_id, entry})

    :telemetry.execute(
      [:app_ide, :job, :registered],
      %{count: 1},
      %{session_id: session_id, type: type, job_id: job_id}
    )

    {:reply, {:ok, job_id}, state}
  end

  @impl true
  def handle_call({:update_status, job_id, status, attrs}, _from, state) do
    case :ets.lookup(@table_name, job_id) do
      [{^job_id, entry}] ->
        now = DateTime.utc_now()

        updated =
          entry
          |> Map.put(:status, status)
          |> maybe_set_started(status, now)
          |> maybe_set_completed(status, now)
          |> Map.merge(attrs)

        :ets.insert(@table_name, {job_id, updated})

        :telemetry.execute(
          [:app_ide, :job, :status_changed],
          %{count: 1},
          %{job_id: job_id, status: status, session_id: entry.session_id}
        )

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  # Private helpers

  defp generate_job_id do
    "job_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp maybe_set_started(entry, :running, now), do: Map.put(entry, :started_at, now)
  defp maybe_set_started(entry, _status, _now), do: entry

  defp maybe_set_completed(entry, status, now) when status in [:completed, :failed, :cancelled] do
    Map.put(entry, :completed_at, now)
  end

  defp maybe_set_completed(entry, _status, _now), do: entry
end
