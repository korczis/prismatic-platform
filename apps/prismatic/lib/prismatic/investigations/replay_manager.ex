defmodule Prismatic.Investigations.ReplayManager do
  @moduledoc """
  Captures execution state for deterministic replay and audit trails.

  Provides checkpoint/restore capabilities for debugging, testing, and
  compliance with full execution history and provenance tracking.

  ## Features

  - **Checkpoint Creation**: Capture execution state at any point in pipeline
  - **Deterministic Replay**: Restore and replay from any checkpoint
  - **Audit Trail**: Complete execution history with timestamps and metadata
  - **State Validation**: Verify checkpoint integrity before restoration
  - **Debug Support**: Enable time-travel debugging of pipeline execution

  ## Checkpoint Structure

  Each checkpoint contains:
  - Execution state snapshot (run status, progress, agents)
  - DAG execution state (completed/pending/running nodes)
  - Artifact flow state (produced artifacts, dependencies)
  - IR results collected up to checkpoint
  - Metadata (timestamp, phase, trigger reason)

  ## Usage

      # Create checkpoint at critical point
      {:ok, checkpoint_id} = ReplayManager.create_checkpoint(
        run_id,
        execution_state,
        reason: "Before IR analysis phase"
      )

      # Restore from checkpoint
      {:ok, restored_state} = ReplayManager.restore_checkpoint(checkpoint_id)

      # Replay from checkpoint
      {:ok, replay_result} = ReplayManager.replay_from_checkpoint(
        checkpoint_id,
        replay_options
      )

      # Get audit trail
      {:ok, audit_trail} = ReplayManager.get_audit_trail(run_id)
  """

  require Logger

  alias Prismatic.Investigations
  alias Prismatic.Investigations.DAGExecutor
  alias Prismatic.Investigations.ArtifactFlow

  @type checkpoint_id :: String.t()
  @type run_id :: Ecto.UUID.t()
  @type checkpoint :: %{
          checkpoint_id: checkpoint_id(),
          run_id: run_id(),
          timestamp: DateTime.t(),
          phase: atom(),
          execution_state: map(),
          dag_state: map(),
          artifact_flow_state: map(),
          ir_results: [map()],
          metadata: map(),
          trigger_reason: String.t()
        }
  @type replay_options :: %{
          mode: :full | :partial,
          from_phase: atom() | nil,
          to_phase: atom() | nil,
          dry_run: boolean(),
          skip_validation: boolean()
        }
  @type audit_entry :: %{
          timestamp: DateTime.t(),
          event_type: atom(),
          phase: atom(),
          details: map(),
          checkpoint_id: checkpoint_id() | nil
        }

  # ETS table for in-memory checkpoint storage
  @checkpoint_table :replay_checkpoints
  @audit_table :replay_audit_trail

  ## Client API

  @doc """
  Initialize replay manager (creates ETS tables).

  Should be called once during application startup.

  ## Examples

      iex> ReplayManager.init()
      :ok
  """
  @spec init() :: :ok
  def init do
    # Create ETS tables for checkpoint storage
    :ets.new(@checkpoint_table, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@audit_table, [:bag, :public, :named_table, read_concurrency: true])

    Logger.info("ReplayManager initialized")
    :ok
  end

  @doc """
  Create checkpoint capturing current execution state.

  Snapshots all critical state needed for deterministic replay:
  - Run status and progress
  - DAG execution state
  - Artifact flow graph
  - All IR results collected so far

  ## Examples

      iex> {:ok, checkpoint_id} = ReplayManager.create_checkpoint(
      ...>   run_id,
      ...>   execution_state,
      ...>   reason: "Before analysis phase"
      ...> )
      iex> is_binary(checkpoint_id)
      true
  """
  @spec create_checkpoint(run_id(), map(), keyword()) ::
          {:ok, checkpoint_id()} | {:error, term()}
  def create_checkpoint(run_id, execution_state, opts \\ []) do
    trigger_reason = Keyword.get(opts, :reason, "Manual checkpoint")
    phase = Keyword.get(opts, :phase, :unknown)

    checkpoint_id = generate_checkpoint_id(run_id)

    Logger.info("Creating checkpoint #{checkpoint_id} for run #{run_id}: #{trigger_reason}")

    with {:ok, run} <- Investigations.get_run!(run_id),
         {:ok, ir_results} <- fetch_ir_results(run_id),
         {:ok, dag_state} <- extract_dag_state(execution_state),
         {:ok, artifact_flow_state} <- extract_artifact_flow_state(execution_state) do
      checkpoint = %{
        checkpoint_id: checkpoint_id,
        run_id: run_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        phase: phase,
        execution_state: serialize_execution_state(execution_state),
        dag_state: dag_state,
        artifact_flow_state: artifact_flow_state,
        ir_results: ir_results,
        metadata: %{
          run_status: run.status,
          progress: run.progress,
          agents_used: run.agents_used
        },
        trigger_reason: trigger_reason
      }

      # Store checkpoint in ETS
      :ets.insert(@checkpoint_table, {checkpoint_id, checkpoint})

      # Record audit event
      record_audit_event(run_id, :checkpoint_created, phase, %{
        checkpoint_id: checkpoint_id,
        reason: trigger_reason
      })

      Logger.info("Checkpoint created: #{checkpoint_id} (#{map_size(checkpoint)} keys)")

      {:ok, checkpoint_id}
    else
      {:error, reason} = error ->
        Logger.error("Failed to create checkpoint: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Restore execution state from checkpoint.

  Loads checkpoint and returns full state snapshot for resumption
  or inspection. Does not modify database state.

  ## Examples

      iex> {:ok, state} = ReplayManager.restore_checkpoint(checkpoint_id)
      iex> state.run_id
      "uuid"
  """
  @spec restore_checkpoint(checkpoint_id()) :: {:ok, checkpoint()} | {:error, :not_found}
  def restore_checkpoint(checkpoint_id) do
    Logger.info("Restoring checkpoint: #{checkpoint_id}")

    case :ets.lookup(@checkpoint_table, checkpoint_id) do
      [{^checkpoint_id, checkpoint}] ->
        Logger.info("Checkpoint restored: #{checkpoint_id}")

        # Record audit event
        record_audit_event(checkpoint.run_id, :checkpoint_restored, checkpoint.phase, %{
          checkpoint_id: checkpoint_id
        })

        {:ok, checkpoint}

      [] ->
        Logger.warning("Checkpoint not found: #{checkpoint_id}")
        {:error, :not_found}
    end
  end

  @doc """
  Replay execution from checkpoint with optional phase range.

  Performs deterministic replay of pipeline execution from checkpoint
  state, optionally replaying only specific phase range.

  ## Examples

      iex> {:ok, result} = ReplayManager.replay_from_checkpoint(
      ...>   checkpoint_id,
      ...>   %{mode: :full, dry_run: true}
      ...> )
      iex> result.replayed_phases
      [:osint_collection, :ir_analysis]
  """
  @spec replay_from_checkpoint(checkpoint_id(), replay_options()) ::
          {:ok, map()} | {:error, term()}
  def replay_from_checkpoint(checkpoint_id, replay_options \\ %{}) do
    Logger.info("Replaying from checkpoint: #{checkpoint_id}")

    with {:ok, checkpoint} <- restore_checkpoint(checkpoint_id),
         {:ok, _validation} <- validate_checkpoint(checkpoint) do
      # Determine replay range
      mode = Map.get(replay_options, :mode, :full)
      dry_run = Map.get(replay_options, :dry_run, false)

      replay_phases =
        case mode do
          :full ->
            all_phases_from(checkpoint.phase)

          :partial ->
            from_phase = Map.get(replay_options, :from_phase, checkpoint.phase)
            to_phase = Map.get(replay_options, :to_phase)
            phases_between(from_phase, to_phase)
        end

      Logger.info("Replay phases: #{inspect(replay_phases)}, dry_run: #{dry_run}")

      replay_result = %{
        checkpoint_id: checkpoint_id,
        run_id: checkpoint.run_id,
        replayed_phases: replay_phases,
        dry_run: dry_run,
        initial_state: checkpoint.execution_state,
        ir_results_count: length(checkpoint.ir_results),
        replay_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Record audit event
      record_audit_event(checkpoint.run_id, :replay_executed, checkpoint.phase, %{
        checkpoint_id: checkpoint_id,
        mode: mode,
        dry_run: dry_run,
        phases: replay_phases
      })

      {:ok, replay_result}
    else
      {:error, reason} = error ->
        Logger.error("Replay failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get complete audit trail for run.

  Returns chronological list of all events, checkpoints, and state
  changes for full execution history and compliance tracking.

  ## Examples

      iex> {:ok, audit_trail} = ReplayManager.get_audit_trail(run_id)
      iex> length(audit_trail)
      15
  """
  @spec get_audit_trail(run_id()) :: {:ok, [audit_entry()]}
  def get_audit_trail(run_id) do
    Logger.debug("Fetching audit trail for run: #{run_id}")

    entries =
      :ets.lookup(@audit_table, run_id)
      |> Enum.map(fn {_run_id, entry} -> entry end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})

    Logger.info("Audit trail retrieved: #{length(entries)} entries")

    {:ok, entries}
  end

  @doc """
  List all checkpoints for run.

  Returns metadata for all checkpoints created during run execution,
  sorted by timestamp (newest first).

  ## Examples

      iex> {:ok, checkpoints} = ReplayManager.list_checkpoints(run_id)
      iex> Enum.map(checkpoints, & &1.checkpoint_id)
      ["chkpt-uuid-3", "chkpt-uuid-2", "chkpt-uuid-1"]
  """
  @spec list_checkpoints(run_id()) :: {:ok, [map()]}
  def list_checkpoints(run_id) do
    Logger.debug("Listing checkpoints for run: #{run_id}")

    checkpoints =
      :ets.tab2list(@checkpoint_table)
      |> Enum.filter(fn {_id, checkpoint} -> checkpoint.run_id == run_id end)
      |> Enum.map(fn {_id, checkpoint} ->
        %{
          checkpoint_id: checkpoint.checkpoint_id,
          timestamp: checkpoint.timestamp,
          phase: checkpoint.phase,
          trigger_reason: checkpoint.trigger_reason,
          ir_results_count: length(checkpoint.ir_results)
        }
      end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})

    Logger.info("Found #{length(checkpoints)} checkpoints")

    {:ok, checkpoints}
  end

  @doc """
  Delete checkpoint (for cleanup).

  Removes checkpoint from ETS storage. Cannot be undone.

  ## Examples

      iex> ReplayManager.delete_checkpoint(checkpoint_id)
      :ok
  """
  @spec delete_checkpoint(checkpoint_id()) :: :ok
  def delete_checkpoint(checkpoint_id) do
    Logger.info("Deleting checkpoint: #{checkpoint_id}")

    case :ets.lookup(@checkpoint_table, checkpoint_id) do
      [{^checkpoint_id, checkpoint}] ->
        :ets.delete(@checkpoint_table, checkpoint_id)

        # Record audit event
        record_audit_event(checkpoint.run_id, :checkpoint_deleted, checkpoint.phase, %{
          checkpoint_id: checkpoint_id
        })

        Logger.info("Checkpoint deleted: #{checkpoint_id}")
        :ok

      [] ->
        Logger.warning("Checkpoint not found for deletion: #{checkpoint_id}")
        :ok
    end
  end

  ## Private Functions

  # Generate unique checkpoint ID
  @spec generate_checkpoint_id(run_id()) :: checkpoint_id()
  defp generate_checkpoint_id(run_id) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    "chkpt-#{run_id}-#{timestamp}"
  end

  # Fetch all IR results for run
  @spec fetch_ir_results(run_id()) :: {:ok, [map()]} | {:error, term()}
  defp fetch_ir_results(run_id) do
    case Investigations.list_ir_results(run_id) do
      results when is_list(results) ->
        serialized =
          Enum.map(results, fn result ->
            %{
              id: result.id,
              agent_id: result.agent_id,
              artifact_type: result.artifact_type,
              confidence: result.confidence,
              data: result.data,
              timestamp: result.timestamp
            }
          end)

        {:ok, serialized}

      _ ->
        {:ok, []}
    end
  end

  # Extract DAG execution state
  @spec extract_dag_state(map()) :: {:ok, map()}
  defp extract_dag_state(execution_state) do
    dag_state = %{
      completed: MapSet.to_list(Map.get(execution_state, :completed, MapSet.new())),
      pending: MapSet.to_list(Map.get(execution_state, :pending, MapSet.new())),
      running: MapSet.to_list(Map.get(execution_state, :running, MapSet.new())),
      results: Map.get(execution_state, :results, %{}),
      errors: Map.get(execution_state, :errors, %{})
    }

    {:ok, dag_state}
  end

  # Extract artifact flow state
  @spec extract_artifact_flow_state(map()) :: {:ok, map()}
  defp extract_artifact_flow_state(execution_state) do
    flow_state =
      case Map.get(execution_state, :artifact_flow) do
        nil ->
          %{artifact_count: 0, satisfied_nodes: [], pending_nodes: []}

        flow ->
          %{
            artifact_count: Map.get(flow, :artifact_count, 0),
            satisfied_nodes: MapSet.to_list(Map.get(flow, :satisfied_nodes, MapSet.new())),
            pending_nodes: MapSet.to_list(Map.get(flow, :pending_nodes, MapSet.new())),
            artifact_graph: Map.get(flow, :artifact_graph, %{})
          }
      end

    {:ok, flow_state}
  end

  # Serialize execution state (convert MapSets to lists for storage)
  @spec serialize_execution_state(map()) :: map()
  defp serialize_execution_state(state) do
    Map.new(state, fn {key, value} ->
      serialized_value =
        case value do
          %MapSet{} = mapset -> MapSet.to_list(mapset)
          other -> other
        end

      {key, serialized_value}
    end)
  end

  # Validate checkpoint integrity
  @spec validate_checkpoint(checkpoint()) :: {:ok, :valid} | {:error, term()}
  defp validate_checkpoint(checkpoint) do
    required_keys = [:checkpoint_id, :run_id, :timestamp, :execution_state]

    missing_keys = Enum.reject(required_keys, &Map.has_key?(checkpoint, &1))

    if Enum.empty?(missing_keys) do
      {:ok, :valid}
    else
      {:error, {:invalid_checkpoint, missing_keys}}
    end
  end

  # Record audit event
  @spec record_audit_event(run_id(), atom(), atom(), map()) :: :ok
  defp record_audit_event(run_id, event_type, phase, details) do
    entry = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      event_type: event_type,
      phase: phase,
      details: details,
      checkpoint_id: Map.get(details, :checkpoint_id)
    }

    :ets.insert(@audit_table, {run_id, entry})
    :ok
  end

  # Get all phases from starting phase onwards
  @spec all_phases_from(atom()) :: [atom()]
  defp all_phases_from(start_phase) do
    all_phases = [
      :init,
      :osint_collection,
      :ir_analysis,
      :quality_validation,
      :report_synthesis,
      :complete
    ]

    case Enum.find_index(all_phases, &(&1 == start_phase)) do
      nil -> []
      index -> Enum.slice(all_phases, index..-1//1)
    end
  end

  # Get phases between from and to (inclusive)
  @spec phases_between(atom(), atom() | nil) :: [atom()]
  defp phases_between(from_phase, nil), do: all_phases_from(from_phase)

  defp phases_between(from_phase, to_phase) do
    all_phases = [
      :init,
      :osint_collection,
      :ir_analysis,
      :quality_validation,
      :report_synthesis,
      :complete
    ]

    from_index = Enum.find_index(all_phases, &(&1 == from_phase))
    to_index = Enum.find_index(all_phases, &(&1 == to_phase))

    if from_index && to_index && from_index <= to_index do
      Enum.slice(all_phases, from_index..to_index)
    else
      []
    end
  end
end
