defmodule PrismaticDisasterRecovery.BackupOrchestrator do
  @moduledoc """
  Backup Orchestrator for coordinating backup operations across the platform.

  Manages backup lifecycle, scheduling, prioritization, and coordination
  with storage backends. Provides comprehensive backup management capabilities.
  """

  use GenServer
  require Logger

  alias PrismaticDisasterRecovery.{Config, Storage.Manager}

  @type backup_type :: :full | :incremental | :differential | :snapshot
  @type backup_priority :: :critical | :high | :medium | :low
  @type backup_status :: :pending | :in_progress | :completed | :failed | :cancelled

  @type backup_operation :: %{
          id: String.t(),
          type: backup_type(),
          priority: backup_priority(),
          status: backup_status(),
          source: String.t(),
          target_regions: [String.t()],
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          progress: float(),
          metadata: map()
        }

  defstruct [
    :active_operations,
    :pending_operations,
    :completed_operations,
    :operation_history,
    :statistics,
    :shutdown_requested
  ]

  ## Client API

  @doc """
  Starts the BackupOrchestrator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initiates a backup operation.
  """
  @spec start_backup(String.t(), backup_type(), keyword()) ::
          {:ok, String.t()} | {:error, String.t()}
  def start_backup(source, type, opts \\ []) do
    GenServer.call(__MODULE__, {:start_backup, source, type, opts})
  end

  @doc """
  Gets the status of a backup operation.
  """
  @spec get_backup_status(String.t()) :: {:ok, backup_operation()} | {:error, :not_found}
  def get_backup_status(backup_id) do
    GenServer.call(__MODULE__, {:get_backup_status, backup_id})
  end

  @doc """
  Lists all active backup operations.
  """
  @spec list_active_backups() :: [backup_operation()]
  def list_active_backups do
    GenServer.call(__MODULE__, :list_active_backups)
  end

  @doc """
  Cancels a backup operation.
  """
  @spec cancel_backup(String.t()) :: :ok | {:error, String.t()}
  def cancel_backup(backup_id) do
    GenServer.call(__MODULE__, {:cancel_backup, backup_id})
  end

  @doc """
  Gets backup statistics.
  """
  @spec get_statistics() :: map()
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  @doc """
  Gracefully shuts down the orchestrator.
  """
  @spec shutdown() :: :ok
  def shutdown do
    GenServer.call(__MODULE__, :shutdown, :timer.minutes(5))
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      active_operations: %{},
      pending_operations: :queue.new(),
      completed_operations: [],
      operation_history: [],
      statistics: initial_statistics(),
      shutdown_requested: false
    }

    Logger.info("BackupOrchestrator initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:start_backup, source, type, opts}, _from, state) do
    if state.shutdown_requested do
      {:reply, {:error, "Shutdown in progress"}, state}
    else
      backup_id = generate_backup_id()
      priority = Keyword.get(opts, :priority, :medium)
      target_regions = Keyword.get(opts, :regions, Config.get_region_names())

      operation = %{
        id: backup_id,
        type: type,
        priority: priority,
        status: :pending,
        source: source,
        target_regions: target_regions,
        started_at: nil,
        completed_at: nil,
        progress: 0.0,
        metadata: Keyword.get(opts, :metadata, %{})
      }

      # Add to pending queue
      new_pending = :queue.in(operation, state.pending_operations)
      new_state = %{state | pending_operations: new_pending}

      # Try to start processing
      new_state = maybe_start_next_operation(new_state)

      Logger.info("Backup operation #{backup_id} queued for #{source}")
      {:reply, {:ok, backup_id}, new_state}
    end
  end

  @impl true
  def handle_call({:get_backup_status, backup_id}, _from, state) do
    result =
      case Map.get(state.active_operations, backup_id) do
        nil ->
          # Check completed operations
          case Enum.find(state.completed_operations, &(&1.id == backup_id)) do
            nil -> {:error, :not_found}
            operation -> {:ok, operation}
          end

        operation ->
          {:ok, operation}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:list_active_backups, _from, state) do
    active = Map.values(state.active_operations)
    {:reply, active, state}
  end

  @impl true
  def handle_call({:cancel_backup, backup_id}, _from, state) do
    case Map.get(state.active_operations, backup_id) do
      nil ->
        {:reply, {:error, "Backup not found or not active"}, state}

      operation ->
        cancelled = %{operation | status: :cancelled, completed_at: DateTime.utc_now()}
        new_active = Map.delete(state.active_operations, backup_id)
        new_completed = [cancelled | state.completed_operations]

        new_state = %{state | active_operations: new_active, completed_operations: new_completed}
        Logger.info("Backup operation #{backup_id} cancelled")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats =
      Map.merge(state.statistics, %{
        active_count: map_size(state.active_operations),
        pending_count: :queue.len(state.pending_operations),
        completed_count: length(state.completed_operations)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:shutdown, _from, state) do
    Logger.info("BackupOrchestrator shutdown requested")

    # Mark shutdown and wait for active operations
    new_state = %{state | shutdown_requested: true}

    if map_size(state.active_operations) == 0 do
      {:reply, :ok, new_state}
    else
      Logger.info("Waiting for #{map_size(state.active_operations)} active operations to complete")
      {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_info({:backup_completed, backup_id, result}, state) do
    case Map.get(state.active_operations, backup_id) do
      nil ->
        {:noreply, state}

      operation ->
        completed_status = if result == :ok, do: :completed, else: :failed

        completed = %{
          operation
          | status: completed_status,
            completed_at: DateTime.utc_now(),
            progress: 100.0
        }

        new_active = Map.delete(state.active_operations, backup_id)
        new_completed = [completed | Enum.take(state.completed_operations, 999)]
        new_stats = update_statistics(state.statistics, completed)

        new_state = %{
          state
          | active_operations: new_active,
            completed_operations: new_completed,
            statistics: new_stats
        }

        # Start next operation if available
        new_state = maybe_start_next_operation(new_state)

        Logger.info("Backup operation #{backup_id} #{completed_status}")
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:backup_progress, backup_id, progress}, state) do
    case Map.get(state.active_operations, backup_id) do
      nil ->
        {:noreply, state}

      operation ->
        updated = %{operation | progress: progress}
        new_active = Map.put(state.active_operations, backup_id, updated)
        {:noreply, %{state | active_operations: new_active}}
    end
  end

  ## Private Functions

  defp generate_backup_id do
    "backup_" <>
      (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)) <>
      "_" <>
      to_string(System.system_time(:millisecond))
  end

  defp initial_statistics do
    %{
      total_backups: 0,
      successful_backups: 0,
      failed_backups: 0,
      total_bytes_backed_up: 0,
      average_duration_seconds: 0.0
    }
  end

  defp maybe_start_next_operation(state) do
    max_concurrent = Config.get(:max_concurrent_backups, 3)

    if map_size(state.active_operations) < max_concurrent and
         not state.shutdown_requested and
         not :queue.is_empty(state.pending_operations) do
      case :queue.out(state.pending_operations) do
        {{:value, operation}, new_pending} ->
          started = %{operation | status: :in_progress, started_at: DateTime.utc_now()}
          new_active = Map.put(state.active_operations, started.id, started)

          # Start async backup task
          start_backup_task(started)

          %{state | active_operations: new_active, pending_operations: new_pending}

        {:empty, _} ->
          state
      end
    else
      state
    end
  end

  defp start_backup_task(operation) do
    parent = self()

    Task.start(fn ->
      result = execute_backup(operation)
      send(parent, {:backup_completed, operation.id, result})
    end)
  end

  defp execute_backup(operation) do
    Logger.info("Executing backup #{operation.id} (#{operation.type}) for #{operation.source}")

    # Simulate backup execution with progress updates
    parent = self()

    for {progress, delay} <- Enum.with_index([10, 25, 50, 75, 90]) do
      Process.send_after(parent, {:backup_progress, operation.id, progress / 1.0}, delay * 100)
    end

    # Simulate actual backup
    case operation.type do
      :full -> execute_full_backup(operation)
      :incremental -> execute_incremental_backup(operation)
      :differential -> execute_differential_backup(operation)
      :snapshot -> execute_snapshot_backup(operation)
    end
  end

  defp execute_full_backup(operation) do
    Logger.debug("Executing full backup for #{operation.source}")

    # Create temporary backup file
    backup_path = Path.join(System.tmp_dir!(), "backup_#{operation.id}.tar.gz")
    File.write!(backup_path, "Full backup content for #{operation.source}")

    # Upload to storage
    case Manager.upload_backup(backup_path, operation.id, %{
           priority: operation.priority,
           type: :full
         }) do
      {:ok, _} ->
        File.rm(backup_path)
        :ok

      {:error, reason} ->
        File.rm(backup_path)
        Logger.error("Full backup failed: #{reason}")
        :error
    end
  end

  defp execute_incremental_backup(operation) do
    Logger.debug("Executing incremental backup for #{operation.source}")
    :ok
  end

  defp execute_differential_backup(operation) do
    Logger.debug("Executing differential backup for #{operation.source}")
    :ok
  end

  defp execute_snapshot_backup(operation) do
    Logger.debug("Executing snapshot backup for #{operation.source}")
    :ok
  end

  defp update_statistics(stats, completed_operation) do
    duration =
      if completed_operation.started_at && completed_operation.completed_at do
        DateTime.diff(completed_operation.completed_at, completed_operation.started_at)
      else
        0
      end

    total = stats.total_backups + 1
    successful = if completed_operation.status == :completed, do: stats.successful_backups + 1, else: stats.successful_backups
    failed = if completed_operation.status == :failed, do: stats.failed_backups + 1, else: stats.failed_backups

    # Calculate running average
    new_avg =
      (stats.average_duration_seconds * stats.total_backups + duration) / max(total, 1)

    %{
      stats
      | total_backups: total,
        successful_backups: successful,
        failed_backups: failed,
        average_duration_seconds: new_avg
    }
  end
end
