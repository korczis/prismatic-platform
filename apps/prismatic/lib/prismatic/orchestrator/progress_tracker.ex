defmodule Prismatic.Orchestrator.ProgressTracker do
  @moduledoc """
  Real-time job progress monitoring with ETA calculation and throughput metrics.

  Tracks job execution progress, calculates estimated time to completion,
  measures throughput, and provides performance insights.

  ## Features

  - **Progress Tracking** - Monitor job completion percentage
  - **ETA Calculation** - Estimate time to completion based on current rate
  - **Throughput Metrics** - Track items processed per second
  - **Performance Insights** - Identify slow jobs and bottlenecks
  - **Historical Data** - Track progress history for analysis
  - **Event Broadcasting** - Notify listeners of progress updates

  ## Architecture

      ProgressTracker (GenServer)
      ├── Job Progress (job_id -> progress_data)
      ├── Progress History (job_id -> [historical_snapshots])
      ├── Listeners (job_id -> [pids])
      └── Metrics (throughput, avg_completion_time)

  ## Usage

      # Start ProgressTracker
      {:ok, _pid} = ProgressTracker.start_link([])

      # Start tracking a job
      :ok = ProgressTracker.start_tracking(job_id, %{
        total_items: 1000,
        estimated_duration_ms: 60_000
      })

      # Update progress
      :ok = ProgressTracker.update_progress(job_id, 50.0)

      # Get current progress
      {:ok, progress} = ProgressTracker.get_progress(job_id)

      # Subscribe to progress updates
      :ok = ProgressTracker.subscribe(job_id, self())

      # Complete tracking
      :ok = ProgressTracker.complete_tracking(job_id)
  """

  use GenServer
  require Logger

  defstruct [
    :job_progress,
    :progress_history,
    :listeners,
    :metrics
  ]

  @type progress_data :: %{
          job_id: String.t(),
          percentage: float(),
          items_processed: non_neg_integer(),
          total_items: non_neg_integer(),
          started_at: DateTime.t(),
          last_updated_at: DateTime.t(),
          estimated_duration_ms: non_neg_integer() | nil,
          eta_ms: non_neg_integer() | nil,
          throughput_items_per_sec: float() | nil,
          status: :tracking | :completed | :failed
        }

  @type t :: %__MODULE__{
          job_progress: %{String.t() => progress_data()},
          progress_history: %{String.t() => [progress_data()]},
          listeners: %{String.t() => [pid()]},
          metrics: map()
        }

  @history_limit 100

  # Client API

  @doc """
  Start the ProgressTracker GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  Start tracking progress for a job.

  ## Parameters

  - `job_id` - Job identifier
  - `opts` - Tracking options

  ## Options

  - `:total_items` - Total number of items to process (optional)
  - `:estimated_duration_ms` - Estimated execution time (optional)

  ## Examples

      iex> ProgressTracker.start_tracking("job-123", total_items: 1000)
      :ok
  """
  @spec start_tracking(String.t(), keyword()) :: :ok | {:error, :already_tracking}
  def start_tracking(job_id, opts \\ []) when is_binary(job_id) do
    GenServer.call(__MODULE__, {:start_tracking, job_id, opts}, 10_000)
  end

  @doc """
  Update job progress.

  ## Parameters

  - `job_id` - Job identifier
  - `percentage` - Progress percentage (0.0 - 100.0)
  - `opts` - Update options

  ## Options

  - `:items_processed` - Number of items processed (optional)

  ## Examples

      iex> ProgressTracker.update_progress("job-123", 50.0)
      :ok

      iex> ProgressTracker.update_progress("job-123", 75.0, items_processed: 750)
      :ok
  """
  @spec update_progress(String.t(), float(), keyword()) :: :ok | {:error, :not_tracking}
  def update_progress(job_id, percentage, opts \\ [])
      when is_binary(job_id) and is_float(percentage) do
    GenServer.call(__MODULE__, {:update_progress, job_id, percentage, opts}, 5_000)
  end

  @doc """
  Get current progress for a job.

  ## Parameters

  - `job_id` - Job identifier

  ## Returns

  `{:ok, progress_data}` if tracking, `{:error, :not_found}` otherwise.

  ## Examples

      iex> {:ok, progress} = ProgressTracker.get_progress("job-123")
      iex> progress.percentage
      50.0
  """
  @spec get_progress(String.t()) :: {:ok, progress_data()} | {:error, :not_found}
  def get_progress(job_id) when is_binary(job_id) do
    GenServer.call(__MODULE__, {:get_progress, job_id}, 1_000)
  end

  @doc """
  Subscribe to progress updates for a job.

  ## Parameters

  - `job_id` - Job identifier
  - `listener_pid` - PID to receive progress updates

  ## Returns

  `:ok` if subscribed successfully.

  ## Examples

      iex> ProgressTracker.subscribe("job-123", self())
      :ok

      # Listener will receive messages:
      # {:progress_update, job_id, progress_data}
  """
  @spec subscribe(String.t(), pid()) :: :ok
  def subscribe(job_id, listener_pid) when is_binary(job_id) and is_pid(listener_pid) do
    GenServer.call(__MODULE__, {:subscribe, job_id, listener_pid}, 5_000)
  end

  @doc """
  Unsubscribe from progress updates.

  ## Parameters

  - `job_id` - Job identifier
  - `listener_pid` - PID to unsubscribe

  ## Examples

      iex> ProgressTracker.unsubscribe("job-123", self())
      :ok
  """
  @spec unsubscribe(String.t(), pid()) :: :ok
  def unsubscribe(job_id, listener_pid) when is_binary(job_id) and is_pid(listener_pid) do
    GenServer.call(__MODULE__, {:unsubscribe, job_id, listener_pid}, 5_000)
  end

  @doc """
  Complete tracking for a job.

  ## Parameters

  - `job_id` - Job identifier

  ## Examples

      iex> ProgressTracker.complete_tracking("job-123")
      :ok
  """
  @spec complete_tracking(String.t()) :: :ok | {:error, :not_found}
  def complete_tracking(job_id) when is_binary(job_id) do
    GenServer.call(__MODULE__, {:complete_tracking, job_id}, 10_000)
  end

  @doc """
  Fail tracking for a job.

  ## Parameters

  - `job_id` - Job identifier
  - `reason` - Failure reason

  ## Examples

      iex> ProgressTracker.fail_tracking("job-123", "timeout")
      :ok
  """
  @spec fail_tracking(String.t(), term()) :: :ok | {:error, :not_found}
  def fail_tracking(job_id, reason) when is_binary(job_id) do
    GenServer.call(__MODULE__, {:fail_tracking, job_id, reason}, 10_000)
  end

  @doc """
  Get progress history for a job.

  ## Parameters

  - `job_id` - Job identifier

  ## Returns

  List of historical progress snapshots (most recent first).

  ## Examples

      iex> {:ok, history} = ProgressTracker.get_history("job-123")
      iex> length(history)
      10
  """
  @spec get_history(String.t()) :: {:ok, [progress_data()]} | {:error, :not_found}
  def get_history(job_id) when is_binary(job_id) do
    GenServer.call(__MODULE__, {:get_history, job_id}, 5_000)
  end

  @doc """
  Get overall tracker metrics.

  ## Returns

  Map with tracker statistics.

  ## Examples

      iex> {:ok, metrics} = ProgressTracker.metrics()
      iex> metrics.active_jobs
      5
  """
  @spec metrics() :: {:ok, map()}
  def metrics do
    GenServer.call(__MODULE__, :metrics, 1_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      job_progress: %{},
      progress_history: %{},
      listeners: %{},
      metrics: initialize_metrics()
    }

    Logger.info("ProgressTracker initialized")

    {:ok, state}
  end

  @impl true
  def handle_call({:start_tracking, job_id, opts}, _from, state) do
    if Map.has_key?(state.job_progress, job_id) do
      {:reply, {:error, :already_tracking}, state}
    else
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      progress_data = %{
        job_id: job_id,
        percentage: 0.0,
        items_processed: 0,
        total_items: Keyword.get(opts, :total_items, 0),
        started_at: now,
        last_updated_at: now,
        estimated_duration_ms: Keyword.get(opts, :estimated_duration_ms),
        eta_ms: Keyword.get(opts, :estimated_duration_ms),
        throughput_items_per_sec: nil,
        status: :tracking
      }

      updated_progress = Map.put(state.job_progress, job_id, progress_data)
      updated_state = %{state | job_progress: updated_progress}

      Logger.info("Started tracking job", job_id: job_id, opts: opts)

      {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:update_progress, job_id, percentage, opts}, _from, state) do
    case Map.get(state.job_progress, job_id) do
      nil ->
        {:reply, {:error, :not_tracking}, state}

      progress_data ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        items_processed = Keyword.get(opts, :items_processed, progress_data.items_processed)

        # Calculate throughput
        elapsed_ms = DateTime.diff(now, progress_data.started_at, :millisecond)

        throughput =
          if items_processed > 0 and elapsed_ms > 0 do
            Float.round(items_processed / (elapsed_ms / 1000.0), 2)
          else
            nil
          end

        # Calculate ETA based on current rate
        eta_ms =
          if percentage > 0 and percentage < 100.0 do
            remaining_pct = 100.0 - percentage
            round(elapsed_ms * (remaining_pct / percentage))
          else
            0
          end

        updated_progress_data = %{
          progress_data
          | percentage: percentage,
            items_processed: items_processed,
            last_updated_at: now,
            eta_ms: eta_ms,
            throughput_items_per_sec: throughput
        }

        # Update progress
        updated_progress = Map.put(state.job_progress, job_id, updated_progress_data)

        # Add to history (keep last N entries)
        history = Map.get(state.progress_history, job_id, [])
        updated_history = [updated_progress_data | history] |> Enum.take(@history_limit)
        updated_history_map = Map.put(state.progress_history, job_id, updated_history)

        # Notify listeners
        listeners = Map.get(state.listeners, job_id, [])

        Enum.each(listeners, fn pid ->
          send(pid, {:progress_update, job_id, updated_progress_data})
        end)

        updated_state = %{
          state
          | job_progress: updated_progress,
            progress_history: updated_history_map
        }

        Logger.debug("Progress updated",
          job_id: job_id,
          percentage: percentage,
          eta_ms: eta_ms
        )

        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:get_progress, job_id}, _from, state) do
    case Map.get(state.job_progress, job_id) do
      nil -> {:reply, {:error, :not_found}, state}
      progress_data -> {:reply, {:ok, progress_data}, state}
    end
  end

  @impl true
  def handle_call({:subscribe, job_id, listener_pid}, _from, state) do
    current_listeners = Map.get(state.listeners, job_id, [])
    updated_listeners = [listener_pid | current_listeners] |> Enum.uniq()
    updated_listeners_map = Map.put(state.listeners, job_id, updated_listeners)

    updated_state = %{state | listeners: updated_listeners_map}

    Logger.debug("Listener subscribed", job_id: job_id, pid: listener_pid)

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:unsubscribe, job_id, listener_pid}, _from, state) do
    current_listeners = Map.get(state.listeners, job_id, [])
    updated_listeners = List.delete(current_listeners, listener_pid)
    updated_listeners_map = Map.put(state.listeners, job_id, updated_listeners)

    updated_state = %{state | listeners: updated_listeners_map}

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:complete_tracking, job_id}, _from, state) do
    case Map.get(state.job_progress, job_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      progress_data ->
        updated_progress_data = %{progress_data | status: :completed, percentage: 100.0}
        updated_progress = Map.put(state.job_progress, job_id, updated_progress_data)

        # Notify listeners
        listeners = Map.get(state.listeners, job_id, [])

        Enum.each(listeners, fn pid ->
          send(pid, {:progress_complete, job_id, updated_progress_data})
        end)

        updated_state = %{state | job_progress: updated_progress}

        Logger.info("Job tracking completed", job_id: job_id)

        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:fail_tracking, job_id, reason}, _from, state) do
    case Map.get(state.job_progress, job_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      progress_data ->
        updated_progress_data = %{progress_data | status: :failed}
        updated_progress = Map.put(state.job_progress, job_id, updated_progress_data)

        # Notify listeners
        listeners = Map.get(state.listeners, job_id, [])

        Enum.each(listeners, fn pid ->
          send(pid, {:progress_failed, job_id, reason, updated_progress_data})
        end)

        updated_state = %{state | job_progress: updated_progress}

        Logger.warning("Job tracking failed", job_id: job_id, reason: reason)

        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:get_history, job_id}, _from, state) do
    case Map.get(state.progress_history, job_id) do
      nil -> {:reply, {:error, :not_found}, state}
      history -> {:reply, {:ok, history}, state}
    end
  end

  @impl true
  def handle_call(:metrics, _from, state) do
    metrics = calculate_metrics(state)
    {:reply, {:ok, metrics}, state}
  end

  # Private Helpers

  @spec initialize_metrics() :: map()
  defp initialize_metrics do
    %{
      total_jobs_tracked: 0,
      active_jobs: 0,
      completed_jobs: 0,
      failed_jobs: 0
    }
  end

  @spec calculate_metrics(t()) :: map()
  defp calculate_metrics(state) do
    active_jobs =
      state.job_progress
      |> Enum.filter(fn {_id, data} -> data.status == :tracking end)
      |> length()

    completed_jobs =
      state.job_progress
      |> Enum.filter(fn {_id, data} -> data.status == :completed end)
      |> length()

    failed_jobs =
      state.job_progress
      |> Enum.filter(fn {_id, data} -> data.status == :failed end)
      |> length()

    %{
      total_jobs_tracked: map_size(state.job_progress),
      active_jobs: active_jobs,
      completed_jobs: completed_jobs,
      failed_jobs: failed_jobs,
      total_listeners: state.listeners |> Map.values() |> List.flatten() |> length()
    }
  end
end
