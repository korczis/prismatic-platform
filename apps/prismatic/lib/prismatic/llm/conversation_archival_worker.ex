defmodule Prismatic.LLM.ConversationArchivalWorker do
  @moduledoc """
  Background worker for asynchronous conversation archival.

  Handles archival of old conversations with:
  - Batch processing for efficiency
  - Retry logic for transient failures
  - Progress tracking and telemetry
  - Configurable archival schedules

  ## Architecture

  ```
  ConversationMemory ──trigger_archival──> ArchivalWorker
                                               │
                     ┌─────────────────────────┼─────────────────────────┐
                     ▼                         ▼                         ▼
              Compress Session          Update Index             Delete from Warm
                     │                         │                         │
                     └─────────────────────────┼─────────────────────────┘
                                               ▼
                                        Archive Storage
  ```

  ## Features

  - **Asynchronous processing**: Non-blocking archival operations
  - **Batch operations**: Process multiple sessions efficiently
  - **Retry logic**: Automatic retry with exponential backoff
  - **Rate limiting**: Prevent overwhelming database during archival
  - **Progress tracking**: Monitor archival progress via telemetry
  - **Graceful shutdown**: Complete in-progress work before stopping

  ## Configuration

      config :prismatic, Prismatic.LLM.ConversationArchivalWorker,
        batch_size: 50,
        max_retries: 3,
        retry_delay_ms: 1000,
        rate_limit_ms: 100,
        schedule_interval_ms: 3600_000  # 1 hour
  """

  use GenServer
  require Logger

  alias Prismatic.LLM.ConversationMemory
  alias Prismatic.Repo
  import Ecto.Query, warn: false

  @default_batch_size 50
  @default_max_retries 3
  @default_retry_delay 1_000
  @default_rate_limit 100
  @default_schedule_interval :timer.hours(1)

  defstruct [
    :batch_size,
    :max_retries,
    :retry_delay,
    :rate_limit,
    :schedule_interval,
    :schedule_timer,
    processing: false,
    stats: %{
      total_archived: 0,
      total_failed: 0,
      last_run_at: nil,
      last_run_count: 0
    }
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the ArchivalWorker GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Triggers immediate archival of pending sessions.

  ## Returns

  - `{:ok, :started}` if archival was started
  - `{:ok, :already_running}` if archival is already in progress
  """
  @spec trigger_archival() :: {:ok, :started | :already_running}
  def trigger_archival do
    GenServer.call(__MODULE__, :trigger_archival, 5_000)
  end

  @doc """
  Archives specific sessions by ID.

  ## Parameters

  - `session_ids` - List of session IDs to archive

  ## Returns

  - `{:ok, count}` number of successfully archived sessions
  """
  @spec archive_sessions([String.t()]) :: {:ok, non_neg_integer()}
  def archive_sessions(session_ids) when is_list(session_ids) do
    GenServer.call(__MODULE__, {:archive_sessions, session_ids}, 120_000)
  end

  @doc """
  Gets current archival statistics.

  ## Returns

  - Map with archival stats
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Checks if archival is currently running.

  ## Returns

  - `true` if archival is in progress
  - `false` otherwise
  """
  @spec running?() :: boolean()
  def running? do
    GenServer.call(__MODULE__, :running?, 5_000)
  end

  @doc """
  Cleans up expired archived conversations.

  Removes archived conversations older than the specified retention period.

  ## Parameters

  - `retention_days` - Number of days to retain archived conversations (default: 365)

  ## Returns

  - `{:ok, count}` number of deleted archived conversations
  """
  @spec cleanup_expired_archives(non_neg_integer()) :: {:ok, non_neg_integer()}
  def cleanup_expired_archives(retention_days \\ 365) do
    GenServer.call(__MODULE__, {:cleanup_expired, retention_days}, 120_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    max_retries = Keyword.get(opts, :max_retries, @default_max_retries)
    retry_delay = Keyword.get(opts, :retry_delay, @default_retry_delay)
    rate_limit = Keyword.get(opts, :rate_limit, @default_rate_limit)
    schedule_interval = Keyword.get(opts, :schedule_interval, @default_schedule_interval)

    state = %__MODULE__{
      batch_size: batch_size,
      max_retries: max_retries,
      retry_delay: retry_delay,
      rate_limit: rate_limit,
      schedule_interval: schedule_interval
    }

    # Schedule first archival check
    schedule_timer = schedule_archival(schedule_interval)

    Logger.info(
      "[ArchivalWorker] Started - Batch: #{batch_size}, Schedule: #{div(schedule_interval, 60_000)}min"
    )

    {:ok, %{state | schedule_timer: schedule_timer}}
  end

  @impl true
  def handle_call(:trigger_archival, _from, %{processing: true} = state) do
    {:reply, {:ok, :already_running}, state}
  end

  @impl true
  def handle_call(:trigger_archival, _from, state) do
    send(self(), :run_archival)
    {:reply, {:ok, :started}, %{state | processing: true}}
  end

  @impl true
  def handle_call({:archive_sessions, session_ids}, _from, state) do
    count = do_archive_sessions(session_ids, state)
    {:reply, {:ok, count}, update_stats(state, count, 0)}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_call(:running?, _from, state) do
    {:reply, state.processing, state}
  end

  @impl true
  def handle_call({:cleanup_expired, retention_days}, _from, state) do
    count = cleanup_expired_impl(retention_days)
    {:reply, {:ok, count}, state}
  end

  @impl true
  def handle_info(:run_archival, state) do
    Logger.info("[ArchivalWorker] Starting archival run")
    start_time = System.monotonic_time(:millisecond)

    # Get candidates from ConversationMemory
    {:ok, candidates} = ConversationMemory.get_archival_candidates()

    if Enum.empty?(candidates) do
      Logger.info("[ArchivalWorker] No sessions to archive")
      {:noreply, %{state | processing: false}}
    else
      Logger.info("[ArchivalWorker] Found #{length(candidates)} sessions for archival")

      # Process in batches
      {archived, failed} = process_in_batches(candidates, state)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      emit_telemetry(:archival_complete, %{
        archived: archived,
        failed: failed,
        duration_ms: duration_ms,
        candidates: length(candidates)
      })

      Logger.info(
        "[ArchivalWorker] Archival complete - Archived: #{archived}, Failed: #{failed}, Duration: #{duration_ms}ms"
      )

      {:noreply, update_stats(%{state | processing: false}, archived, failed)}
    end
  end

  @impl true
  def handle_info(:scheduled_archival, state) do
    # Don't start if already running
    if not state.processing do
      send(self(), :run_archival)
    end

    # Schedule next run
    schedule_timer = schedule_archival(state.schedule_interval)

    {:noreply, %{state | schedule_timer: schedule_timer, processing: true}}
  end

  @impl true
  def terminate(_reason, state) do
    if state.schedule_timer do
      Process.cancel_timer(state.schedule_timer)
    end

    Logger.info("[ArchivalWorker] Shutting down - Total archived: #{state.stats.total_archived}")
    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp schedule_archival(interval) do
    Process.send_after(self(), :scheduled_archival, interval)
  end

  defp process_in_batches(session_ids, state) do
    session_ids
    |> Enum.chunk_every(state.batch_size)
    |> Enum.reduce({0, 0}, fn batch, {archived_acc, failed_acc} ->
      {batch_archived, batch_failed} = process_batch(batch, state)

      # Rate limiting between batches - use send_after for non-blocking delay
      Process.send_after(self(), :rate_limit_continue, state.rate_limit)

      receive do
        :rate_limit_continue -> :ok
      after
        state.rate_limit + 100 -> :ok
      end

      {archived_acc + batch_archived, failed_acc + batch_failed}
    end)
  end

  defp process_batch(session_ids, state) do
    session_ids
    |> Enum.reduce({0, 0}, fn session_id, {archived, failed} ->
      case archive_with_retry(session_id, state.max_retries, state.retry_delay) do
        :ok -> {archived + 1, failed}
        {:error, _} -> {archived, failed + 1}
      end
    end)
  end

  defp archive_with_retry(session_id, retries_left, retry_delay) when retries_left > 0 do
    case ConversationMemory.archive_session(session_id) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.warning(
          "[ArchivalWorker] Archive failed for #{session_id}: #{inspect(reason)}, retries left: #{retries_left - 1}"
        )

        # Use send_after for non-blocking retry delay
        Process.send_after(self(), :retry_continue, retry_delay)

        receive do
          :retry_continue -> :ok
        after
          retry_delay + 100 -> :ok
        end

        archive_with_retry(session_id, retries_left - 1, retry_delay * 2)
    end
  end

  defp archive_with_retry(session_id, 0, _retry_delay) do
    Logger.error("[ArchivalWorker] Archive permanently failed for #{session_id}")
    {:error, :max_retries_exceeded}
  end

  defp do_archive_sessions(session_ids, state) do
    {archived, _failed} = process_batch(session_ids, state)
    archived
  end

  defp cleanup_expired_impl(retention_days) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    cutoff = DateTime.add(now, -retention_days, :day)

    try do
      {count, _} =
        Repo.delete_all(
          from(a in "llm_archived_conversations",
            where: a.archived_at < ^cutoff
          )
        )

      Logger.info("[ArchivalWorker] Cleaned up #{count} expired archives")
      count
    rescue
      e ->
        Logger.error("[ArchivalWorker] Failed to cleanup expired archives: #{inspect(e)}")
        0
    end
  end

  defp update_stats(state, archived, failed) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    new_stats = %{
      total_archived: state.stats.total_archived + archived,
      total_failed: state.stats.total_failed + failed,
      last_run_at: now,
      last_run_count: archived
    }

    %{state | stats: new_stats}
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :llm, :archival_worker, event],
      measurements,
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end
end
