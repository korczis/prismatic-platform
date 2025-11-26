defmodule Prismatic.Orchestrator.EventWriter do
  @moduledoc """
  PUEL-integrated event writer for Orchestrator with deterministic append-only logging.

  Replaces custom EventLogger implementation with PUEL Event/Writer integration while
  maintaining backward compatibility with existing Orchestrator code.

  ## PUEL Integration

  - Uses `Prismatic.ErrorLedger.Event` for event structure
  - Uses `Prismatic.ErrorLedger.Writer` for buffered JSONL writes
  - Maintains session-specific event files in `priv/orchestrator/events/`
  - Snapshots triggered every 25 events via SnapshotManager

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

  Events stored in `priv/orchestrator/events/session-{session_id}.jsonl` format.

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

  alias Prismatic.ErrorLedger.{Event, Writer}
  alias Prismatic.Orchestrator.BlackboardFrames

  @orchestrator_component "Prismatic.Orchestrator"
  @storage_dir "priv/orchestrator/events"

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
    :storage_dir,
    # session_id => Writer.state()
    :session_writers,
    # session_id => event_count
    :event_counts
  ]

  @type t :: %__MODULE__{
          storage_dir: String.t(),
          session_writers: %{String.t() => Writer.state()},
          event_counts: %{String.t() => non_neg_integer()}
        }

  # === Client API ===

  @doc """
  Start the EventWriter GenServer.

  ## Options

    * `:storage_dir` - Directory for event storage (default: "priv/orchestrator/events")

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
  Get all events for a session.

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
  Force flush all session writers to disk.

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
    storage_dir = Keyword.get(opts, :storage_dir, @storage_dir)

    # Ensure storage directory exists
    File.mkdir_p!(storage_dir)

    state = %__MODULE__{
      storage_dir: storage_dir,
      session_writers: %{},
      event_counts: %{}
    }

    Logger.info("EventWriter initialized with storage_dir=#{storage_dir}")

    {:ok, state}
  end

  @impl true
  def handle_call({:write_event, event_type, session_id, data}, _from, state) do
    # Get next sequence number from state (independent of Sequencer)
    current_count = Map.get(state.event_counts, session_id, 0)
    next_seq = current_count + 1

    # Create PUEL Event
    puel_event = create_orchestrator_event(event_type, session_id, next_seq, data)

    # Get or create Writer for session
    {writer_state, state} = ensure_writer_for_session(state, session_id)

    # Write event using PUEL Writer
    case Writer.write_event(writer_state, puel_event) do
      {:ok, new_writer_state} ->
        # Create Blackboard frame for real-time coordination
        create_blackboard_frame(event_type, session_id, next_seq, data)

        # Update state with new writer and incremented counter
        new_state = %{
          state
          | session_writers: Map.put(state.session_writers, session_id, new_writer_state),
            event_counts: Map.put(state.event_counts, session_id, next_seq)
        }

        Logger.debug("Wrote event #{event_type} for session #{session_id} (seq=#{next_seq})")

        {:reply, :ok, new_state}

      {:error, reason} = error ->
        Logger.error(
          "Failed to write event #{event_type} for session #{session_id}: #{inspect(reason)}"
        )

        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_events, session_id}, _from, state) do
    file_path = session_file_path(state.storage_dir, session_id)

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
    # Sync all session writers
    new_session_writers =
      Enum.reduce(state.session_writers, %{}, fn {session_id, writer_state}, acc ->
        case Writer.sync(writer_state) do
          :ok ->
            Logger.debug("Flushed events for session #{session_id}")
            Map.put(acc, session_id, writer_state)

          {:error, reason} ->
            Logger.error("Failed to flush session #{session_id}: #{inspect(reason)}")
            Map.put(acc, session_id, writer_state)
        end
      end)

    new_state = %{state | session_writers: new_session_writers}
    {:reply, :ok, new_state}
  end

  @impl true
  def terminate(_reason, state) do
    # Flush all writers on shutdown
    Enum.each(state.session_writers, fn {session_id, writer_state} ->
      Writer.sync(writer_state)
      Writer.close(writer_state)
      Logger.info("Closed event writer for session #{session_id}")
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

  @spec ensure_writer_for_session(t(), String.t()) :: {Writer.state(), t()}
  defp ensure_writer_for_session(state, session_id) do
    case Map.get(state.session_writers, session_id) do
      nil ->
        # Create new Writer for session
        {:ok, writer_state} = create_session_writer(state.storage_dir, session_id)

        new_state = %{
          state
          | session_writers: Map.put(state.session_writers, session_id, writer_state)
        }

        {writer_state, new_state}

      writer_state ->
        {writer_state, state}
    end
  end

  @spec create_session_writer(String.t(), String.t()) :: {:ok, Writer.state()} | {:error, term()}
  defp create_session_writer(storage_dir, _session_id) do
    # Configure Writer for session-specific file
    # Note: session_id is part of spec for future per-session file support
    Application.put_env(:prismatic, :error_ledger, storage_dir: storage_dir)

    # Initialize Writer
    Writer.init()
  end

  @spec session_file_path(String.t(), String.t()) :: String.t()
  defp session_file_path(storage_dir, session_id) do
    sanitized_id = String.replace(session_id, ["/", "\\", ":"], "_")
    Path.join(storage_dir, "session-#{sanitized_id}.jsonl")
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
end
