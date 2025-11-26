defmodule Prismatic.Orchestrator.EventWriter do
  @moduledoc """
  PUEL-integrated event writer for Orchestrator with deterministic append-only logging.

  Replaces custom EventLogger implementation with PUEL Event/Writer integration while
  maintaining backward compatibility with existing Orchestrator code.

  ## PUEL Integration

  - Uses `Prismatic.ErrorLedger.Event` for event structure
  - Session-specific JSONL files in `.orchestrator/events/{session_id}/events.jsonl`
  - Snapshots triggered every 25 events via SnapshotManager
  - Concurrent-safe writes with file locking

  ## Event Types

  - `:session_started` - Session initialization
  - `:session_completed` - Session completed successfully
  - `:session_failed` - Session failed
  - `:job_started` - Job execution started
  - `:job_completed` - Job completed successfully
  - `:job_failed` - Job execution failed
  - `:artifact_created` - Artifact generated
  - `:ir_executed` - IR Engine execution
  - `:pvm_executed` - PVM execution
  - `:error_occurred` - Error event
  - `:snapshot_created` - Snapshot created

  ## Storage Path

  Events stored in `.orchestrator/events/{session_id}/events.jsonl` format.

  ## Usage

      # Initialize (automatic on supervisor start)
      {:ok, pid} = EventWriter.start_link([])

      # Write event
      :ok = EventWriter.write_event(
        :session_started,
        "session-123",
        %{metadata: %{}, context: %{}}
      )

      # Get events for session
      {:ok, events} = EventWriter.get_events("session-123")

      # Get event count
      count = EventWriter.get_event_count("session-123")

      # Load events from disk
      {:ok, events} = EventWriter.load_events("session-123")

  ## PUEL Event Structure

  Events use PUEL Event schema with orchestrator-specific metadata:

      %Event{
        id: "evt_abc123",
        ts: ~U[2025-11-26 10:00:00Z],
        level: :info,
        node: :node@host,
        message: "orchestrator.session_started",
        component: "Prismatic.Orchestrator",
        metadata: %{
          session_id: "session-123",
          event_type: :session_started,
          seq: 1,
          ...custom event data...
        },
        session_id: "session-123"
      }

  """

  use GenServer
  require Logger

  alias Prismatic.ErrorLedger.Event
  alias Prismatic.Orchestrator.{BlackboardFrames, SnapshotManager}

  @orchestrator_component "Prismatic.Orchestrator"
  @storage_base_dir ".orchestrator/events"
  @snapshot_interval 25

  # Event types (maintained for compatibility)
  @event_types [
    :session_started,
    :session_completed,
    :session_failed,
    :job_started,
    :job_completed,
    :job_failed,
    :artifact_created,
    :ir_executed,
    :pvm_executed,
    :error_occurred,
    :snapshot_created
  ]

  @type event_type ::
          :session_started
          | :session_completed
          | :session_failed
          | :job_started
          | :job_completed
          | :job_failed
          | :artifact_created
          | :ir_executed
          | :pvm_executed
          | :error_occurred
          | :snapshot_created

  @type event_data :: map()

  # GenServer state
  defstruct [
    :storage_base_dir,
    # session_id => file_handle
    :session_files,
    # session_id => event_count
    :event_counts,
    # session_id => orchestrator_state (for snapshots)
    :session_states
  ]

  @type t :: %__MODULE__{
          storage_base_dir: String.t(),
          session_files: %{String.t() => :file.io_device()},
          event_counts: %{String.t() => non_neg_integer()},
          session_states: %{String.t() => map()}
        }

  # === Client API ===

  @doc """
  Start the EventWriter GenServer.

  ## Options

    * `:storage_dir` - Base directory for event storage (default: ".orchestrator/events")

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Write orchestrator event using PUEL Event structure.

  ## Parameters

    * `event_type` - Type of event (atom from @event_types)
    * `session_id` - Session identifier
    * `data` - Event-specific data

  ## Returns

    * `:ok` on success
    * `{:error, reason}` on failure

  ## Examples

      iex> EventWriter.write_event(:session_started, "session-123", %{
      ...>   metadata: %{type: "ir_analysis"},
      ...>   context: %{user: "test"}
      ...> })
      :ok

      iex> EventWriter.write_event(:job_started, "session-123", %{
      ...>   job_id: "job-456",
      ...>   type: :ir_execution,
      ...>   payload: %{target: "example.com"}
      ...> })
      :ok

  """
  @spec write_event(event_type(), String.t(), event_data()) :: :ok | {:error, term()}
  def write_event(event_type, session_id, data) when event_type in @event_types do
    GenServer.call(__MODULE__, {:write_event, event_type, session_id, data})
  end

  @doc """
  Update session state for snapshot creation.

  Called by orchestrator to maintain current state for snapshots.

  ## Parameters

    * `session_id` - Session identifier
    * `state` - Current orchestrator state

  ## Examples

      iex> EventWriter.update_session_state("session-123", %{
      ...>   session: %{id: "session-123"},
      ...>   jobs: %{},
      ...>   artifacts: %{}
      ...> })
      :ok

  """
  @spec update_session_state(String.t(), map()) :: :ok
  def update_session_state(session_id, state) when is_binary(session_id) do
    GenServer.cast(__MODULE__, {:update_session_state, session_id, state})
  end

  @doc """
  Get all events for a session from JSONL file.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

    * `{:ok, events}` - List of Event structs
    * `{:error, reason}` on failure

  ## Examples

      iex> {:ok, events} = EventWriter.get_events("session-123")
      iex> length(events)
      15

  """
  @spec get_events(String.t()) :: {:ok, [Event.t()]} | {:error, term()}
  def get_events(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:get_events, session_id})
  end

  @doc """
  Load events from disk for session.

  This is an alias for get_events/1 for API compatibility.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

    * `{:ok, events}` - List of Event structs
    * `{:error, reason}` on failure

  """
  @spec load_events(String.t()) :: {:ok, [Event.t()]} | {:error, term()}
  def load_events(session_id) when is_binary(session_id) do
    get_events(session_id)
  end

  @doc """
  Get event count for session.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

    * Non-negative integer event count

  ## Examples

      iex> EventWriter.get_event_count("session-123")
      42

  """
  @spec get_event_count(String.t()) :: non_neg_integer()
  def get_event_count(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:get_event_count, session_id})
  end

  @doc """
  Force flush all session files to disk.

  Ensures all buffered events are written to JSONL files immediately.

  ## Examples

      iex> EventWriter.flush()
      :ok

  """
  @spec flush() :: :ok
  def flush do
    GenServer.call(__MODULE__, :flush)
  end

  # === GenServer Callbacks ===

  @impl true
  @spec init(keyword()) :: {:ok, t()}
  def init(opts) do
    storage_base_dir = Keyword.get(opts, :storage_dir, @storage_base_dir)

    # Ensure base directory exists
    File.mkdir_p!(storage_base_dir)

    state = %__MODULE__{
      storage_base_dir: storage_base_dir,
      session_files: %{},
      event_counts: %{},
      session_states: %{}
    }

    Logger.info("EventWriter initialized with storage_dir=#{storage_base_dir}")

    {:ok, state}
  end

  @impl true
  def handle_call({:write_event, event_type, session_id, data}, _from, state) do
    # Get next sequence number
    current_count = Map.get(state.event_counts, session_id, 0)
    next_seq = current_count + 1

    # Create PUEL Event
    puel_event = create_orchestrator_event(event_type, session_id, next_seq, data)

    # Ensure session directory and file exist
    case ensure_session_file_open(state, session_id) do
      {:ok, file_handle, new_state} ->
        # Write event to JSONL file
        case write_event_to_file(file_handle, puel_event) do
          :ok ->
            # Create Blackboard frame for real-time coordination
            create_blackboard_frame(event_type, session_id, next_seq, data)

            # Update state
            final_state = %{
              new_state
              | event_counts: Map.put(new_state.event_counts, session_id, next_seq)
            }

            # Check if snapshot needed (every 25 events)
            if rem(next_seq, @snapshot_interval) == 0 do
              trigger_snapshot(session_id, next_seq, final_state)
            end

            Logger.debug("Wrote event #{event_type} for session #{session_id} (seq=#{next_seq})")
            {:reply, :ok, final_state}

          {:error, reason} = error ->
            Logger.error(
              "Failed to write event #{event_type} for session #{session_id}: #{inspect(reason)}"
            )

            {:reply, error, new_state}
        end

      {:error, reason} = error ->
        Logger.error("Failed to open session file for #{session_id}: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_events, session_id}, _from, state) do
    file_path = session_file_path(state.storage_base_dir, session_id)

    case File.exists?(file_path) do
      true ->
        case read_events_from_file(file_path) do
          {:ok, events} ->
            {:reply, {:ok, events}, state}

          {:error, reason} = error ->
            Logger.error("Failed to read events for session #{session_id}: #{inspect(reason)}")
            {:reply, error, state}
        end

      false ->
        {:reply, {:ok, []}, state}
    end
  end

  @impl true
  def handle_call({:get_event_count, session_id}, _from, state) do
    count = Map.get(state.event_counts, session_id, 0)
    {:reply, count, state}
  end

  @impl true
  def handle_call(:flush, _from, state) do
    # Sync all session files
    Enum.each(state.session_files, fn {session_id, file_handle} ->
      case :file.sync(file_handle) do
        :ok ->
          Logger.debug("Flushed events for session #{session_id}")

        {:error, reason} ->
          Logger.error("Failed to flush session #{session_id}: #{inspect(reason)}")
      end
    end)

    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:update_session_state, session_id, session_state}, state) do
    new_state = %{
      state
      | session_states: Map.put(state.session_states, session_id, session_state)
    }

    {:noreply, new_state}
  end

  @impl true
  def terminate(_reason, state) do
    # Flush and close all files on shutdown
    Enum.each(state.session_files, fn {session_id, file_handle} ->
      :file.sync(file_handle)
      :file.close(file_handle)
      Logger.info("Closed event file for session #{session_id}")
    end)

    :ok
  end

  # === Private Functions ===

  @spec create_orchestrator_event(event_type(), String.t(), non_neg_integer(), event_data()) ::
          Event.t()
  defp create_orchestrator_event(event_type, session_id, seq, data) do
    timestamp = DateTime.utc_now()
    # Convert to Erlang timestamp format for Event.new
    erl_timestamp = datetime_to_erl_timestamp(timestamp)

    # Prepare metadata with orchestrator-specific fields
    metadata = [
      session_id: session_id,
      event_type: event_type,
      seq: seq,
      component: @orchestrator_component,
      # Merge in event-specific data
      event_data: data
    ]

    # Create PUEL Event
    Event.new(
      :info,
      "orchestrator.#{event_type}",
      erl_timestamp,
      metadata
    )
  end

  @spec ensure_session_file_open(t(), String.t()) ::
          {:ok, :file.io_device(), t()} | {:error, term()}
  defp ensure_session_file_open(state, session_id) do
    case Map.get(state.session_files, session_id) do
      nil ->
        # Create session directory and open file
        session_dir = session_directory(state.storage_base_dir, session_id)

        with :ok <- File.mkdir_p(session_dir),
             file_path <- session_file_path(state.storage_base_dir, session_id),
             {:ok, file_handle} <- open_session_file(file_path) do
          new_state = %{
            state
            | session_files: Map.put(state.session_files, session_id, file_handle)
          }

          {:ok, file_handle, new_state}
        end

      file_handle ->
        {:ok, file_handle, state}
    end
  end

  @spec open_session_file(String.t()) :: {:ok, :file.io_device()} | {:error, term()}
  defp open_session_file(file_path) do
    # Open with delayed_write for performance, append for concurrent safety
    case :file.open(file_path, [:write, :append, :raw, {:delayed_write, 4096, 2000}]) do
      {:ok, file} ->
        {:ok, file}

      {:error, reason} ->
        {:error, {:file_open_failed, reason}}
    end
  end

  @spec write_event_to_file(:file.io_device(), Event.t()) :: :ok | {:error, term()}
  defp write_event_to_file(file_handle, event) do
    case Event.to_jsonl(event) do
      {:ok, json_line} ->
        case :file.write(file_handle, json_line) do
          :ok ->
            :ok

          {:error, reason} ->
            {:error, {:write_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:json_encode_failed, reason}}
    end
  end

  @spec session_directory(String.t(), String.t()) :: String.t()
  defp session_directory(base_dir, session_id) do
    sanitized_id = String.replace(session_id, ["/", "\\", ":"], "_")
    Path.join(base_dir, sanitized_id)
  end

  @spec session_file_path(String.t(), String.t()) :: String.t()
  defp session_file_path(base_dir, session_id) do
    session_dir = session_directory(base_dir, session_id)
    Path.join(session_dir, "events.jsonl")
  end

  @spec read_events_from_file(String.t()) :: {:ok, [Event.t()]} | {:error, term()}
  defp read_events_from_file(file_path) do
    try do
      events =
        file_path
        |> File.stream!()
        |> Stream.map(&String.trim/1)
        |> Stream.reject(&(&1 == ""))
        |> Stream.map(fn line ->
          case Event.from_jsonl(line) do
            {:ok, event} ->
              event

            {:error, reason} ->
              Logger.warning("Failed to parse event line: #{inspect(reason)}")
              nil
          end
        end)
        |> Stream.reject(&is_nil/1)
        |> Enum.to_list()

      {:ok, events}
    rescue
      error ->
        {:error, error}
    end
  end

  @spec datetime_to_erl_timestamp(DateTime.t()) :: tuple()
  defp datetime_to_erl_timestamp(%DateTime{} = dt) do
    {{dt.year, dt.month, dt.day}, {dt.hour, dt.minute, dt.second}}
  end

  @spec create_blackboard_frame(event_type(), String.t(), non_neg_integer(), event_data()) :: :ok
  defp create_blackboard_frame(event_type, session_id, seq, data) do
    # Create lightweight coordination frame for real-time monitoring
    frame = %{
      frame_id: "orchestrator:session:#{session_id}:#{seq}",
      session_id: session_id,
      seq: seq,
      event_type: event_type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data: data
    }

    # Store in Blackboard and broadcast
    :ok = BlackboardFrames.put_frame(frame)
    :ok = BlackboardFrames.broadcast_frame_update(frame)

    :ok
  rescue
    error ->
      # Don't fail event writing if Blackboard frame creation fails
      Logger.warning("Failed to create Blackboard frame for #{event_type}: #{inspect(error)}")
      :ok
  end

  @spec trigger_snapshot(String.t(), non_neg_integer(), t()) :: :ok
  defp trigger_snapshot(session_id, sequence, state) do
    # Check if SnapshotManager is running
    case Process.whereis(SnapshotManager) do
      nil ->
        # SnapshotManager not running (e.g., in tests), skip snapshot
        Logger.debug(
          "SnapshotManager not running, skipping snapshot for session #{session_id} at sequence #{sequence}"
        )

        :ok

      _pid ->
        # Get session state if available
        orchestrator_state = Map.get(state.session_states, session_id, %{})

        # Create snapshot asynchronously to not block event writing
        Task.start(fn ->
          case SnapshotManager.create_snapshot(session_id, orchestrator_state, sequence) do
            {:ok, snapshot_id} ->
              Logger.info("Created snapshot #{snapshot_id} at sequence #{sequence}")

            {:error, reason} ->
              Logger.error(
                "Failed to create snapshot for session #{session_id}: #{inspect(reason)}"
              )
          end
        end)

        :ok
    end
  rescue
    error ->
      Logger.error("Snapshot trigger failed for session #{session_id}: #{inspect(error)}")
      :ok
  end
end
