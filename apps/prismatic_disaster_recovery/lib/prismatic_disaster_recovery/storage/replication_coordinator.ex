# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticDisasterRecovery.Storage.ReplicationCoordinator do
  @moduledoc """
  Replication Coordinator for cross-region backup replication.

  Manages data synchronization across regions, handles replication conflicts,
  monitors replication lag, and ensures data consistency across all storage backends.
  """

  use GenServer
  require Logger

  alias PrismaticDisasterRecovery.{Config, AlertManager}

  @type replication_status :: :synced | :syncing | :lagging | :failed | :conflicted
  @type sync_direction :: :push | :pull | :bidirectional

  @type replication_pair :: %{
    source_region: String.t(),
    target_region: String.t(),
    direction: sync_direction(),
    status: replication_status(),
    lag_seconds: non_neg_integer() | nil,
    last_sync: DateTime.t() | nil,
    bytes_pending: non_neg_integer(),
    sync_rate_mbps: float() | nil,
    error_count: non_neg_integer(),
    last_error: String.t() | nil
  }

  defstruct [
    replication_pairs: %{},
    sync_queue: :queue.new(),
    active_syncs: %{},
    sync_history: [],
    conflict_resolution_rules: %{}
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec sync_to_region(String.t()) :: :ok | {:error, String.t()}
  def sync_to_region(target_region) do
    GenServer.call(__MODULE__, {:sync_to_region, target_region})
  end

  @spec trigger_full_sync() :: {:ok, String.t()} | {:error, String.t()}
  def trigger_full_sync do
    GenServer.call(__MODULE__, :trigger_full_sync)
  end

  @spec get_replication_status() :: [replication_pair()]
  def get_replication_status do
    GenServer.call(__MODULE__, :get_replication_status)
  end

  @spec get_replication_lag(String.t()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def get_replication_lag(target_region) do
    GenServer.call(__MODULE__, {:get_replication_lag, target_region})
  end

  @spec pause_replication(String.t()) :: :ok | {:error, String.t()}
  def pause_replication(target_region) do
    GenServer.call(__MODULE__, {:pause_replication, target_region})
  end

  @spec resume_replication(String.t()) :: :ok | {:error, String.t()}
  def resume_replication(target_region) do
    GenServer.call(__MODULE__, {:resume_replication, target_region})
  end

  @spec resolve_conflicts() :: {:ok, map()} | {:error, String.t()}
  def resolve_conflicts do
    GenServer.call(__MODULE__, :resolve_conflicts)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      conflict_resolution_rules: load_conflict_resolution_rules()
    }

    case initialize_replication_pairs(state) do
      {:ok, new_state} ->
        # Start replication monitoring
        schedule_replication_check()
        schedule_sync_processing()

        Logger.info("Replication Coordinator initialized with #{map_size(new_state.replication_pairs)} pairs")
        {:ok, new_state}

      {:error, reason} ->
        Logger.error("Failed to initialize replication pairs: #{reason}")
        {:stop, {:init_error, reason}}
    end
  end

  @impl true
  def handle_call({:sync_to_region, target_region}, _from, state) do
    primary_region = Config.get_primary_region()

    if primary_region do
      case find_replication_pair(primary_region.name, target_region, state) do
        nil ->
          {:reply, {:error, "No replication pair configured for target region"}, state}

        pair_id ->
          sync_id = generate_sync_id()

          sync_operation = %{
            id: sync_id,
            pair_id: pair_id,
            type: :manual,
            started_at: DateTime.utc_now(),
            status: :queued
          }

          new_queue = :queue.in(sync_operation, state.sync_queue)
          new_state = %{state | sync_queue: new_queue}

          Logger.info("Queued sync to region #{target_region} (sync_id: #{sync_id})")
          {:reply, :ok, new_state}
      end
    else
      {:reply, {:error, "No primary region configured"}, state}
    end
  end

  @impl true
  def handle_call(:trigger_full_sync, _from, state) do
    full_sync_id = generate_sync_id()

    # Create sync operations for all replication pairs
    sync_operations = Enum.map(state.replication_pairs, fn {pair_id, _pair} ->
      %{
        id: "#{full_sync_id}_#{pair_id}",
        pair_id: pair_id,
        type: :full_sync,
        started_at: DateTime.utc_now(),
        status: :queued
      }
    end)

    new_queue = Enum.reduce(sync_operations, state.sync_queue, fn op, queue ->
      :queue.in(op, queue)
    end)

    new_state = %{state | sync_queue: new_queue}

    Logger.info("Triggered full sync across #{length(sync_operations)} replication pairs")
    {:reply, {:ok, full_sync_id}, new_state}
  end

  @impl true
  def handle_call(:get_replication_status, _from, state) do
    status_list = Map.values(state.replication_pairs)
    {:reply, status_list, state}
  end

  @impl true
  def handle_call({:get_replication_lag, target_region}, _from, state) do
    primary_region = Config.get_primary_region()

    if primary_region do
      case find_replication_pair(primary_region.name, target_region, state) do
        nil ->
          {:reply, {:error, "No replication pair found"}, state}

        pair_id ->
          pair = state.replication_pairs[pair_id]
          {:reply, {:ok, pair.lag_seconds || 0}, state}
      end
    else
      {:reply, {:error, "No primary region configured"}, state}
    end
  end

  @impl true
  def handle_call({:pause_replication, target_region}, _from, state) do
    primary_region = Config.get_primary_region()

    if primary_region do
      case find_replication_pair(primary_region.name, target_region, state) do
        nil ->
          {:reply, {:error, "No replication pair found"}, state}

        pair_id ->
          updated_pair = %{state.replication_pairs[pair_id] | status: :paused}
          new_pairs = Map.put(state.replication_pairs, pair_id, updated_pair)
          new_state = %{state | replication_pairs: new_pairs}

          Logger.info("Paused replication to region #{target_region}")
          {:reply, :ok, new_state}
      end
    else
      {:reply, {:error, "No primary region configured"}, state}
    end
  end

  @impl true
  def handle_call({:resume_replication, target_region}, _from, state) do
    primary_region = Config.get_primary_region()

    if primary_region do
      case find_replication_pair(primary_region.name, target_region, state) do
        nil ->
          {:reply, {:error, "No replication pair found"}, state}

        pair_id ->
          updated_pair = %{state.replication_pairs[pair_id] | status: :syncing}
          new_pairs = Map.put(state.replication_pairs, pair_id, updated_pair)
          new_state = %{state | replication_pairs: new_pairs}

          Logger.info("Resumed replication to region #{target_region}")
          {:reply, :ok, new_state}
      end
    else
      {:reply, {:error, "No primary region configured"}, state}
    end
  end

  @impl true
  def handle_call(:resolve_conflicts, _from, state) do
    Logger.info("Starting conflict resolution")

    # Find conflicted replication pairs
    conflicted_pairs = Enum.filter(state.replication_pairs, fn {_pair_id, pair} ->
      pair.status == :conflicted
    end)

    if Enum.empty?(conflicted_pairs) do
      {:reply, {:ok, %{conflicts_resolved: 0, message: "No conflicts found"}}, state}
    else
      resolution_results = Enum.map(conflicted_pairs, fn {pair_id, pair} ->
        resolve_pair_conflicts(pair_id, pair, state.conflict_resolution_rules)
      end)

      resolved_count = Enum.count(resolution_results, fn result ->
        match?({:ok, _}, result)
      end)

      # Update pairs that were successfully resolved
      new_pairs = Enum.reduce(resolution_results, state.replication_pairs, fn result, acc ->
        case result do
          {:ok, {pair_id, updated_pair}} ->
            Map.put(acc, pair_id, updated_pair)

          {:error, _} ->
            acc
        end
      end)

      new_state = %{state | replication_pairs: new_pairs}

      result = %{
        conflicts_resolved: resolved_count,
        conflicts_remaining: length(conflicted_pairs) - resolved_count
      }

      Logger.info("Conflict resolution completed: #{inspect(result)}")
      {:reply, {:ok, result}, new_state}
    end
  end

  @impl true
  def handle_cast({:sync_completed, sync_id, result}, state) do
    case Map.get(state.active_syncs, sync_id) do
      nil ->
        Logger.warning("Received completion for unknown sync: #{sync_id}")
        {:noreply, state}

      sync_operation ->
        # Update replication pair status
        new_pairs = update_pair_after_sync(state.replication_pairs, sync_operation, result)

        # Move from active to history
        new_active = Map.delete(state.active_syncs, sync_id)
        sync_record = create_sync_record(sync_operation, result)
        new_history = [sync_record | Enum.take(state.sync_history, 999)]

        new_state = %{state |
          replication_pairs: new_pairs,
          active_syncs: new_active,
          sync_history: new_history
        }

        # Send alerts for failures
        if match?({:error, _}, result) do
          AlertManager.replication_sync_failed(sync_operation, result)
        end

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:check_replication_status, state) do
    new_pairs = check_all_replication_status(state.replication_pairs)

    # Detect status changes and send alerts
    Enum.each(new_pairs, fn {pair_id, new_pair} ->
      old_pair = state.replication_pairs[pair_id]

      if old_pair.status != new_pair.status do
        Logger.info("Replication pair #{pair_id} status changed: #{old_pair.status} -> #{new_pair.status}")

        if new_pair.status in [:failed, :conflicted] do
          AlertManager.replication_status_changed(pair_id, old_pair.status, new_pair.status)
        end
      end
    end)

    new_state = %{state | replication_pairs: new_pairs}

    schedule_replication_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:process_sync_queue, state) do
    new_state = process_sync_queue(state)
    schedule_sync_processing()
    {:noreply, new_state}
  end

  ## Private Functions

  defp initialize_replication_pairs(state) do
    regions = Config.get_regions()
    primary_region = Config.get_primary_region()

    if primary_region do
      secondary_regions = Enum.reject(regions, & &1.primary)

      pairs = Enum.reduce(secondary_regions, %{}, fn secondary, acc ->
        pair_id = generate_pair_id(primary_region.name, secondary.name)

        pair = %{
          source_region: primary_region.name,
          target_region: secondary.name,
          direction: :push,  # Primary pushes to secondaries
          status: :synced,
          lag_seconds: 0,
          last_sync: DateTime.utc_now(),
          bytes_pending: 0,
          sync_rate_mbps: 0.0,
          error_count: 0,
          last_error: nil
        }

        Map.put(acc, pair_id, pair)
      end)

      new_state = %{state | replication_pairs: pairs}
      {:ok, new_state}
    else
      {:error, "No primary region configured"}
    end
  end

  defp load_conflict_resolution_rules do
    %{
      # When conflicts occur, how should they be resolved?
      default_strategy: :source_wins,  # Source region wins by default
      strategies: %{
        critical_backups: :manual_review,  # Critical backups need manual review
        recent_backups: :timestamp_wins,   # Most recent timestamp wins
        large_backups: :size_wins         # Larger backup wins (more complete)
      },
      max_auto_resolution_attempts: 3,
      escalation_timeout_hours: 24
    }
  end

  defp find_replication_pair(source_region, target_region, state) do
    pair_id = generate_pair_id(source_region, target_region)

    if Map.has_key?(state.replication_pairs, pair_id) do
      pair_id
    else
      nil
    end
  end

  defp process_sync_queue(state) do
    max_concurrent = 2  # Limit concurrent syncs
    current_active = map_size(state.active_syncs)

    if current_active < max_concurrent and not :queue.is_empty(state.sync_queue) do
      case :queue.out(state.sync_queue) do
        {{:value, sync_operation}, new_queue} ->
          # Start sync operation
          updated_sync = %{sync_operation | status: :running, started_at: DateTime.utc_now()}
          new_active = Map.put(state.active_syncs, sync_operation.id, updated_sync)

          # Execute sync asynchronously
          spawn_link(fn -> execute_sync_operation(updated_sync) end)

          new_state = %{state |
            sync_queue: new_queue,
            active_syncs: new_active
          }

          Logger.info("Started sync operation #{sync_operation.id}")

          # Process more if slots available
          process_sync_queue(new_state)

        {:empty, _} ->
          state
      end
    else
      state
    end
  end

  defp execute_sync_operation(sync_operation) do
    Logger.info("Executing sync operation #{sync_operation.id}")

    try do
      pair_id = sync_operation.pair_id

      case sync_operation.type do
        :manual ->
          result = perform_manual_sync(pair_id)
          GenServer.cast(__MODULE__, {:sync_completed, sync_operation.id, result})

        :full_sync ->
          result = perform_full_sync(pair_id)
          GenServer.cast(__MODULE__, {:sync_completed, sync_operation.id, result})

        :automatic ->
          result = perform_automatic_sync(pair_id)
          GenServer.cast(__MODULE__, {:sync_completed, sync_operation.id, result})
      end

    rescue
      error ->
        Logger.error("Sync operation #{sync_operation.id} failed: #{inspect(error)}")
        result = {:error, Exception.message(error)}
        GenServer.cast(__MODULE__, {:sync_completed, sync_operation.id, result})
    end
  end

  defp perform_manual_sync(pair_id) do
    Logger.info("Performing manual sync for pair #{pair_id}")

    # Mock sync result
    {:ok, %{
      files_synced: :rand.uniform(100),
      bytes_synced: :rand.uniform(1000000000),
      sync_duration_seconds: 5,
      conflicts_detected: 0
    }}
  end

  defp perform_full_sync(pair_id) do
    Logger.info("Performing full sync for pair #{pair_id}")

    {:ok, %{
      files_synced: :rand.uniform(1000),
      bytes_synced: :rand.uniform(10000000000),
      sync_duration_seconds: 10,
      conflicts_detected: :rand.uniform(3)
    }}
  end

  defp perform_automatic_sync(pair_id) do
    Logger.info("Performing automatic sync for pair #{pair_id}")

    {:ok, %{
      files_synced: :rand.uniform(20),
      bytes_synced: :rand.uniform(100000000),
      sync_duration_seconds: 2,
      conflicts_detected: 0
    }}
  end

  defp check_all_replication_status(replication_pairs) do
    Enum.reduce(replication_pairs, %{}, fn {pair_id, pair}, acc ->
      updated_pair = check_pair_status(pair)
      Map.put(acc, pair_id, updated_pair)
    end)
  end

  defp check_pair_status(pair) do
    # Simulate status checking
    current_lag = simulate_replication_lag()
    pending_bytes = simulate_pending_bytes()

    # Determine status based on lag and pending data
    new_status = cond do
      current_lag > 300 -> :lagging        # More than 5 minutes lag
      pending_bytes > 1000000 -> :syncing  # More than 1MB pending
      pair.error_count > 5 -> :failed      # Too many errors
      current_lag == 0 and pending_bytes == 0 -> :synced
      true -> :syncing
    end

    %{pair |
      status: new_status,
      lag_seconds: current_lag,
      bytes_pending: pending_bytes,
      sync_rate_mbps: simulate_sync_rate(),
      last_sync: if(new_status == :synced, do: DateTime.utc_now(), else: pair.last_sync)
    }
  end

  defp simulate_replication_lag do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate lag between 0 and 600 seconds (10 minutes)
    :rand.uniform(600)
  end

  defp simulate_pending_bytes do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate pending bytes
    :rand.uniform(10000000)
  end

  defp simulate_sync_rate do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate sync rate in Mbps
    :rand.uniform(1000) / 10.0
  end

  defp update_pair_after_sync(replication_pairs, sync_operation, result) do
    pair_id = sync_operation.pair_id
    pair = replication_pairs[pair_id]

    updated_pair = case result do
      {:ok, _sync_info} ->
        %{pair |
          status: :synced,
          last_sync: DateTime.utc_now(),
          lag_seconds: 0,
          bytes_pending: 0,
          error_count: 0,
          last_error: nil
        }

      {:error, reason} ->
        %{pair |
          status: :failed,
          error_count: pair.error_count + 1,
          last_error: reason
        }
    end

    Map.put(replication_pairs, pair_id, updated_pair)
  end

  defp create_sync_record(sync_operation, result) do
    %{
      sync_id: sync_operation.id,
      pair_id: sync_operation.pair_id,
      type: sync_operation.type,
      started_at: sync_operation.started_at,
      completed_at: DateTime.utc_now(),
      result: result,
      duration_seconds: DateTime.diff(DateTime.utc_now(), sync_operation.started_at)
    }
  end

  defp resolve_pair_conflicts(pair_id, pair, resolution_rules) do
    Logger.info("Resolving conflicts for pair #{pair_id}")

    case resolution_rules.default_strategy do
      :source_wins ->
        Logger.info("Resolved conflicts using 'source wins' strategy")

        resolved_pair = %{pair |
          status: :synced,
          error_count: 0,
          last_error: nil,
          last_sync: DateTime.utc_now()
        }

        {:ok, {pair_id, resolved_pair}}

      :manual_review ->
        Logger.info("Conflicts require manual review")
        {:error, "Manual review required"}

      _ ->
        Logger.warning("Unknown conflict resolution strategy")
        {:error, "Unknown resolution strategy"}
    end
  end

  defp generate_pair_id(source_region, target_region) do
    "#{source_region}_to_#{target_region}"
  end

  defp generate_sync_id do
    "sync_" <>
      (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)) <>
      "_" <>
      to_string(System.system_time(:millisecond))
  end

  defp schedule_replication_check do
    # Check replication status every 2 minutes
    Process.send_after(self(), :check_replication_status, :timer.minutes(2))
  end

  defp schedule_sync_processing do
    # Process sync queue every 30 seconds
    Process.send_after(self(), :process_sync_queue, :timer.seconds(30))
  end
end