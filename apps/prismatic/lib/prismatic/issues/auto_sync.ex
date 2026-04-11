defmodule Prismatic.Issues.AutoSync do
  @moduledoc """
  Automatic GitLab issue synchronization service.

  Provides:
  - Periodic background synchronization
  - Event-driven sync on issue completion
  - Telemetry for monitoring sync operations

  ## Configuration

  Configure via environment variables:
  - `GITLAB_ENABLED` - Enable/disable GitLab integration (default: "true")
  - `GITLAB_AUTO_SYNC` - Enable auto-sync (default: "true")
  - `GITLAB_AUTO_SYNC_ON_COMPLETION` - Sync on issue completion (default: "true")
  - `GITLAB_SYNC_INTERVAL` - Sync interval in ms (default: 300_000 = 5 min)

  ## Usage

      # Start the auto-sync service (usually via Application supervisor)
      Prismatic.Issues.AutoSync.start_link([])

      # Manually trigger a sync
      Prismatic.Issues.AutoSync.sync_now()

      # Get sync status
      Prismatic.Issues.AutoSync.status()

  ## Events

  Subscribes to issue completion events and triggers sync automatically when
  `GITLAB_AUTO_SYNC_ON_COMPLETION` is enabled.
  """

  use GenServer
  require Logger

  alias Prismatic.Issues

  # 5 minutes
  @default_sync_interval 300_000

  # Client API

  @doc """
  Starts the auto-sync service.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Manually triggers an immediate sync to GitLab.
  """
  @spec sync_now() :: {:ok, map()} | {:error, term()}
  def sync_now do
    GenServer.call(__MODULE__, :sync_now, 30_000)
  end

  @doc """
  Returns the current sync status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 5_000)
  end

  @doc """
  Notifies the auto-sync service of an issue completion event.
  Called automatically when issues are marked complete.
  """
  @spec notify_issue_completed(String.t()) :: :ok
  def notify_issue_completed(issue_id) do
    GenServer.cast(__MODULE__, {:issue_completed, issue_id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      enabled: gitlab_enabled?(),
      auto_sync: auto_sync_enabled?(),
      sync_on_completion: sync_on_completion_enabled?(),
      sync_interval: get_sync_interval(),
      last_sync: nil,
      last_sync_result: nil,
      sync_count: 0,
      error_count: 0,
      pending_syncs: []
    }

    # Schedule first sync if enabled
    if state.enabled and state.auto_sync do
      schedule_sync(state.sync_interval)
      Logger.info("[AutoSync] Started with interval: #{state.sync_interval}ms")
    else
      Logger.info("[AutoSync] Disabled or auto-sync turned off")
    end

    # Subscribe to telemetry events for issue completion
    setup_telemetry_handlers()

    {:ok, state}
  end

  @impl true
  def handle_call(:sync_now, _from, state) do
    {result, new_state} = perform_sync(state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      enabled: state.enabled,
      auto_sync: state.auto_sync,
      sync_on_completion: state.sync_on_completion,
      sync_interval_ms: state.sync_interval,
      last_sync: state.last_sync,
      last_sync_result: state.last_sync_result,
      sync_count: state.sync_count,
      error_count: state.error_count,
      pending_syncs: length(state.pending_syncs)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast({:issue_completed, issue_id}, state) do
    if state.enabled and state.sync_on_completion do
      Logger.info("[AutoSync] Issue completed: #{issue_id}, triggering sync")

      # Add to pending and debounce sync
      new_state = %{state | pending_syncs: [issue_id | state.pending_syncs]}

      # Debounce: schedule sync in 2 seconds if not already scheduled
      Process.send_after(self(), :debounced_sync, 2_000)

      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:scheduled_sync, state) do
    if state.enabled and state.auto_sync do
      {_result, new_state} = perform_sync(state)
      schedule_sync(state.sync_interval)
      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:debounced_sync, state) do
    if state.enabled and !Enum.empty?(state.pending_syncs) do
      Logger.info("[AutoSync] Processing #{length(state.pending_syncs)} pending syncs")
      {_result, new_state} = perform_sync(state)
      {:noreply, %{new_state | pending_syncs: []}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp perform_sync(state) do
    start_time = System.monotonic_time(:millisecond)

    emit_telemetry(:sync_start, %{})

    result =
      try do
        case Issues.sync(:gitlab) do
          {:ok, sync_result} ->
            {:ok, sync_result}

          {:error, reason} ->
            {:error, reason}
        end
      rescue
        e ->
          Logger.error("[AutoSync] Sync error: #{inspect(e)}")
          {:error, {:exception, e}}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    new_state =
      case result do
        {:ok, sync_result} ->
          emit_telemetry(:sync_complete, %{
            duration_ms: duration,
            created: Map.get(sync_result, :created, 0),
            updated: Map.get(sync_result, :updated, 0),
            closed: Map.get(sync_result, :closed, 0)
          })

          Logger.info(
            "[AutoSync] Sync complete in #{duration}ms: " <>
              "created=#{Map.get(sync_result, :created, 0)}, " <>
              "updated=#{Map.get(sync_result, :updated, 0)}, " <>
              "closed=#{Map.get(sync_result, :closed, 0)}"
          )

          %{
            state
            | last_sync: DateTime.utc_now(),
              last_sync_result: sync_result,
              sync_count: state.sync_count + 1
          }

        {:error, reason} ->
          emit_telemetry(:sync_error, %{
            duration_ms: duration,
            reason: inspect(reason)
          })

          Logger.warning("[AutoSync] Sync failed: #{inspect(reason)}")

          %{
            state
            | last_sync: DateTime.utc_now(),
              last_sync_result: {:error, reason},
              error_count: state.error_count + 1
          }
      end

    {result, new_state}
  end

  defp schedule_sync(interval) do
    Process.send_after(self(), :scheduled_sync, interval)
  end

  defp setup_telemetry_handlers do
    :telemetry.attach(
      "prismatic-issues-autosync-completion",
      [:prismatic, :issues, :completed],
      &__MODULE__.handle_issue_completed_event/4,
      nil
    )
  end

  @doc false
  def handle_issue_completed_event(_event, _measurements, metadata, _config) do
    if Process.whereis(__MODULE__) do
      issue_id = Map.get(metadata, :issue_id, "unknown")
      notify_issue_completed(issue_id)
    end
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :issues, :autosync, event],
      measurements,
      %{adapter: :gitlab}
    )
  end

  # Configuration helpers

  defp gitlab_enabled? do
    System.get_env("GITLAB_ENABLED", "true") == "true"
  end

  defp auto_sync_enabled? do
    System.get_env("GITLAB_AUTO_SYNC", "true") == "true"
  end

  defp sync_on_completion_enabled? do
    System.get_env("GITLAB_AUTO_SYNC_ON_COMPLETION", "true") == "true"
  end

  defp get_sync_interval do
    case System.get_env("GITLAB_SYNC_INTERVAL") do
      nil ->
        @default_sync_interval

      value ->
        case Integer.parse(value) do
          {interval, _} -> interval
          :error -> @default_sync_interval
        end
    end
  end
end
