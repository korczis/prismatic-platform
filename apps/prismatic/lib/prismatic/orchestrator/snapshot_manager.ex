defmodule Prismatic.Orchestrator.SnapshotManager do
  @moduledoc """
  State snapshot management for deterministic replay.

  Creates periodic snapshots of orchestrator state every 25 events, enabling
  efficient replay from any checkpoint without processing entire event log.

  ## Snapshot Structure

  Snapshots contain complete state at a point in time:
  - Session state
  - All jobs and their status
  - All artifacts
  - Current sequence numbers
  - Metadata and context

  ## Usage

      iex> SnapshotManager.create_snapshot("session-123", state, 25)
      {:ok, "snapshot-session-123-0025"}

      iex> {:ok, restored_state} = SnapshotManager.load_latest_snapshot("session-123")
      iex> restored_state.sequence
      25

  ## Replay Strategy

  1. Load latest snapshot (if exists)
  2. Apply events from snapshot sequence + 1
  3. Rebuild complete state deterministically

  """

  use GenServer
  require Logger

  alias Prismatic.Orchestrator.EventLogger

  # Snapshot every N events
  @snapshot_interval 25

  # State structure for snapshots
  defstruct [
    :session_id,
    :sequence,
    :timestamp,
    :session,
    :jobs,
    :artifacts,
    :metadata,
    :checksum
  ]

  @type t :: %__MODULE__{
          session_id: String.t(),
          sequence: non_neg_integer(),
          timestamp: DateTime.t(),
          session: map() | nil,
          jobs: %{String.t() => map()},
          artifacts: %{String.t() => map()},
          metadata: map(),
          checksum: String.t()
        }

  # Client API

  @doc """
  Start the snapshot manager GenServer.

  ## Options

    * `:snapshot_dir` - Directory for snapshots (default: "logs/orchestrator/snapshots")
    * `:snapshot_interval` - Events between snapshots (default: 25)

  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create snapshot of current orchestrator state.

  Automatically triggered every 25 events, but can be called manually.

  ## Parameters

    * `session_id` - Session identifier
    * `state` - Current orchestrator state
    * `sequence` - Current event sequence number

  ## Returns

  `{:ok, snapshot_id}` or `{:error, reason}`

  ## Examples

      iex> state = %{
      ...>   session: %{id: "session-123"},
      ...>   jobs: %{"job-1" => %{status: :completed}},
      ...>   artifacts: %{"artifact-1" => %{data: %{}}}
      ...> }
      iex> SnapshotManager.create_snapshot("session-123", state, 25)
      {:ok, "snapshot-session-123-0025"}

  """
  @spec create_snapshot(String.t(), map(), non_neg_integer()) ::
          {:ok, String.t()} | {:error, term()}
  def create_snapshot(session_id, state, sequence) do
    GenServer.call(__MODULE__, {:create_snapshot, session_id, state, sequence}, 30_000)
  end

  @doc """
  Load latest snapshot for session.

  Returns the most recent snapshot state, or empty state if no snapshots exist.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

  `{:ok, snapshot_state}` or `{:error, reason}`

  ## Examples

      iex> {:ok, snapshot} = SnapshotManager.load_latest_snapshot("session-123")
      iex> snapshot.sequence
      25
      iex> snapshot.session.id
      "session-123"

  """
  @spec load_latest_snapshot(String.t()) :: {:ok, t()} | {:error, term()}
  def load_latest_snapshot(session_id) do
    GenServer.call(__MODULE__, {:load_latest_snapshot, session_id}, 30_000)
  end

  @doc """
  Load specific snapshot by sequence number.

  ## Parameters

    * `session_id` - Session identifier
    * `sequence` - Snapshot sequence number

  ## Returns

  `{:ok, snapshot_state}` or `{:error, reason}`

  ## Examples

      iex> {:ok, snapshot} = SnapshotManager.load_snapshot("session-123", 50)
      iex> snapshot.sequence
      50

  """
  @spec load_snapshot(String.t(), non_neg_integer()) :: {:ok, t()} | {:error, term()}
  def load_snapshot(session_id, sequence) do
    GenServer.call(__MODULE__, {:load_snapshot, session_id, sequence}, 30_000)
  end

  @doc """
  Check if snapshot should be created based on sequence number.

  ## Parameters

    * `sequence` - Current event sequence

  ## Returns

  `true` if snapshot should be created, `false` otherwise

  ## Examples

      iex> SnapshotManager.should_snapshot?(25)
      true

      iex> SnapshotManager.should_snapshot?(24)
      false

  """
  @spec should_snapshot?(non_neg_integer()) :: boolean()
  def should_snapshot?(sequence) do
    rem(sequence, @snapshot_interval) == 0
  end

  @doc """
  List all snapshots for session.

  Returns list of snapshot metadata ordered by sequence.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

  `{:ok, snapshots}` where snapshots is list of snapshot metadata

  ## Examples

      iex> {:ok, snapshots} = SnapshotManager.list_snapshots("session-123")
      iex> length(snapshots)
      4
      iex> hd(snapshots).sequence
      25

  """
  @spec list_snapshots(String.t()) :: {:ok, [map()]} | {:error, term()}
  def list_snapshots(session_id) do
    GenServer.call(__MODULE__, {:list_snapshots, session_id}, 30_000)
  end

  @doc """
  Replay session from latest snapshot and events.

  Efficient replay that starts from latest snapshot and applies subsequent events.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

  `{:ok, final_state}` or `{:error, reason}`

  ## Examples

      iex> {:ok, state} = SnapshotManager.replay_from_snapshot("session-123")
      iex> state.session.id
      "session-123"

  """
  @spec replay_from_snapshot(String.t()) :: {:ok, map()} | {:error, term()}
  def replay_from_snapshot(session_id) do
    GenServer.call(__MODULE__, {:replay_from_snapshot, session_id}, 30_000)
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    snapshot_dir = Keyword.get(opts, :snapshot_dir, "logs/orchestrator/snapshots")
    snapshot_interval = Keyword.get(opts, :snapshot_interval, @snapshot_interval)

    # Ensure snapshot directory exists
    File.mkdir_p!(snapshot_dir)

    state = %{
      snapshot_dir: snapshot_dir,
      snapshot_interval: snapshot_interval
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:create_snapshot, session_id, orchestrator_state, sequence}, _from, state) do
    try do
      snapshot = create_snapshot_struct(session_id, orchestrator_state, sequence)
      snapshot_id = save_snapshot(state.snapshot_dir, snapshot)

      Logger.info(
        "Created snapshot #{snapshot_id} for session #{session_id} at sequence #{sequence}"
      )

      {:reply, {:ok, snapshot_id}, state}
    rescue
      error ->
        Logger.error("Failed to create snapshot for session #{session_id}: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl true
  def handle_call({:load_latest_snapshot, session_id}, _from, state) do
    case find_latest_snapshot_file(state.snapshot_dir, session_id) do
      {:ok, file_path} ->
        case load_snapshot_from_file(file_path) do
          {:ok, snapshot} ->
            {:reply, {:ok, snapshot}, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      {:error, :not_found} ->
        # Return empty state if no snapshots exist
        empty_snapshot = %__MODULE__{
          session_id: session_id,
          sequence: 0,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          session: nil,
          jobs: %{},
          artifacts: %{},
          metadata: %{},
          checksum: ""
        }

        {:reply, {:ok, empty_snapshot}, state}
    end
  end

  @impl true
  def handle_call({:load_snapshot, session_id, sequence}, _from, state) do
    file_path = get_snapshot_file_path(state.snapshot_dir, session_id, sequence)

    case File.exists?(file_path) do
      true ->
        case load_snapshot_from_file(file_path) do
          {:ok, snapshot} ->
            {:reply, {:ok, snapshot}, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      false ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_snapshots, session_id}, _from, state) do
    # Use GitTrees O(1) instead of Path.wildcard for efficient file listing
    {:ok, files} = PrismaticCore.GitTrees.list_files(state.snapshot_dir, extension: ".json")

    snapshots =
      files
      |> Enum.filter(&String.contains?(&1, "snapshot-#{session_id}-"))
      |> Enum.map(&extract_snapshot_metadata/1)
      |> Enum.sort_by(& &1.sequence)

    {:reply, {:ok, snapshots}, state}
  end

  @impl true
  def handle_call({:replay_from_snapshot, session_id}, _from, state) do
    try do
      # Load latest snapshot
      {:ok, snapshot} = load_latest_snapshot(session_id)

      # Load events after snapshot
      {:ok, all_events} = EventLogger.load_events(session_id)

      events_after_snapshot =
        Enum.filter(all_events, fn event ->
          event["sequence"] > snapshot.sequence
        end)

      # Start with snapshot state
      base_state = %{
        session: snapshot.session,
        jobs: snapshot.jobs,
        artifacts: snapshot.artifacts
      }

      # Apply subsequent events
      final_state =
        if events_after_snapshot != [] do
          {:ok, replayed_state} = EventLogger.replay_session(session_id, events_after_snapshot)
          merge_states(base_state, replayed_state)
        else
          base_state
        end

      {:reply, {:ok, final_state}, state}
    rescue
      error ->
        Logger.error("Replay failed for session #{session_id}: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  # Private functions

  defp create_snapshot_struct(session_id, orchestrator_state, sequence) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    snapshot_data = %{
      session: Map.get(orchestrator_state, :session),
      jobs: Map.get(orchestrator_state, :jobs) || %{},
      artifacts: Map.get(orchestrator_state, :artifacts) || %{},
      metadata: Map.get(orchestrator_state, :metadata) || %{}
    }

    # Create checksum for integrity verification
    checksum = create_checksum(snapshot_data)

    %__MODULE__{
      session_id: session_id,
      sequence: sequence,
      timestamp: timestamp,
      session: snapshot_data.session,
      jobs: snapshot_data.jobs,
      artifacts: snapshot_data.artifacts,
      metadata: snapshot_data.metadata,
      checksum: checksum
    }
  end

  defp save_snapshot(snapshot_dir, snapshot) do
    snapshot_id =
      "snapshot-#{snapshot.session_id}-#{:io_lib.format("~4..0b", [snapshot.sequence])}"

    file_path = Path.join(snapshot_dir, "#{snapshot_id}.json")

    snapshot_json =
      snapshot
      |> Map.from_struct()
      |> Map.update!(:timestamp, &DateTime.to_iso8601/1)
      |> Jason.encode!(pretty: true)

    File.write!(file_path, snapshot_json)

    snapshot_id
  end

  defp load_snapshot_from_file(file_path) do
    try do
      snapshot_data =
        file_path
        |> File.read!()
        |> Jason.decode!()

      # Convert timestamp back to DateTime
      {:ok, timestamp, _offset} = DateTime.from_iso8601(snapshot_data["timestamp"])

      snapshot = %__MODULE__{
        session_id: snapshot_data["session_id"],
        sequence: snapshot_data["sequence"],
        timestamp: timestamp,
        session: snapshot_data["session"],
        jobs: snapshot_data["jobs"] || %{},
        artifacts: snapshot_data["artifacts"] || %{},
        metadata: snapshot_data["metadata"] || %{},
        checksum: snapshot_data["checksum"]
      }

      # Verify checksum
      expected_checksum =
        create_checksum(%{
          session: snapshot.session,
          jobs: snapshot.jobs,
          artifacts: snapshot.artifacts,
          metadata: snapshot.metadata
        })

      if snapshot.checksum == expected_checksum do
        {:ok, snapshot}
      else
        {:error, :checksum_mismatch}
      end
    rescue
      error ->
        {:error, error}
    end
  end

  defp find_latest_snapshot_file(snapshot_dir, session_id) do
    # Use GitTrees O(1) instead of Path.wildcard for efficient file listing
    {:ok, files} = PrismaticCore.GitTrees.list_files(snapshot_dir, extension: ".json")

    matching_files =
      files
      |> Enum.filter(&String.contains?(&1, "snapshot-#{session_id}-"))

    case matching_files do
      [] ->
        {:error, :not_found}

      files_list ->
        latest_file =
          files_list
          |> Enum.map(fn file ->
            sequence = extract_sequence_from_filename(file)
            {sequence, file}
          end)
          |> Enum.max_by(fn {sequence, _file} -> sequence end)
          |> elem(1)

        {:ok, latest_file}
    end
  end

  defp get_snapshot_file_path(snapshot_dir, session_id, sequence) do
    filename = "snapshot-#{session_id}-#{:io_lib.format("~4..0b", [sequence])}.json"
    Path.join(snapshot_dir, filename)
  end


  defp extract_snapshot_metadata(file_path) do
    filename = Path.basename(file_path, ".json")
    sequence = extract_sequence_from_filename(file_path)

    %{
      file_path: file_path,
      filename: filename,
      sequence: sequence
    }
  end

  defp extract_sequence_from_filename(file_path) do
    filename = Path.basename(file_path, ".json")

    case Regex.run(~r/snapshot-.+-(\d+)$/, filename) do
      [_, sequence_str] ->
        String.to_integer(sequence_str)

      _ ->
        0
    end
  end

  defp create_checksum(data) do
    data
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp merge_states(base_state, replayed_state) do
    %{
      session: replayed_state.session || base_state.session,
      jobs: Map.merge(base_state.jobs, replayed_state.jobs || %{}),
      artifacts: Map.merge(base_state.artifacts, replayed_state.artifacts || %{})
    }
  end
end
