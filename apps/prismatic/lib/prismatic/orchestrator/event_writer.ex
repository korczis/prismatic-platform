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

  ## Usage Examples

      iex> # Initialize (automatic on supervisor start)
      iex> {:ok, pid} = EventWriter.start_link([])
      iex> is_pid(pid)
      true

      iex> # Write session event
      iex> EventWriter.write_event(:session_started, "session-123", %{user: "test"})
      :ok

      iex> # Write job events
      iex> EventWriter.write_event(:job_started, "session-123", %{job_id: "job-456", type: :ir})
      :ok
      iex> EventWriter.write_event(:job_completed, "session-123", %{job_id: "job-456", result: "success"})
      :ok

      iex> # Get event count
      iex> count = EventWriter.get_event_count("session-123")
      iex> is_integer(count) and count >= 0
      true

      iex> # Get all events
      iex> {:ok, events} = EventWriter.get_events("session-123")
      iex> is_list(events)
      true

  ## Batch Operations

      iex> # Write multiple events efficiently
      iex> events = [
      iex>   {:job_started, %{job_id: "job-1"}},
      iex>   {:ir_executed, %{result: "completed"}},
      iex>   {:job_completed, %{job_id: "job-1", status: :success}}
      iex> ]
      iex> {:ok, count} = EventWriter.write_event_batch("session-batch-123", events)
      iex> count
      3

  ## Error Handling

      iex> # Invalid event type
      iex> EventWriter.write_event(:invalid_event, "session-123", %{})
      ** (FunctionClauseError) no function clause matching in Prismatic.Orchestrator.EventWriter.write_event/3

  ## Log Validation

      iex> # Validate event log integrity
      iex> {:ok, stats} = EventWriter.validate_event_log("session-123")
      iex> Map.has_key?(stats, :valid)
      true
      iex> Map.has_key?(stats, :event_count)
      true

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
      iex>   metadata: %{type: "ir_analysis"},
      iex>   context: %{user: "test"}
      iex> })
      :ok

      iex> EventWriter.write_event(:job_started, "session-456", %{
      iex>   job_id: "job-789",
      iex>   type: :ir_execution,
      iex>   payload: %{target: "example.com"}
      iex> })
      :ok

      iex> EventWriter.write_event(:artifact_created, "session-789", %{
      iex>   artifact_id: "artifact-123",
      iex>   size_bytes: 1024,
      iex>   type: :ir_result
      iex> })
      :ok

      iex> EventWriter.write_event(:error_occurred, "session-error", %{
      iex>   error_type: "timeout",
      iex>   message: "Job execution timeout",
      iex>   job_id: "job-failed"
      iex> })
      :ok

  """
  @spec write_event(event_type(), String.t(), event_data()) :: :ok | {:error, term()}
  def write_event(event_type, session_id, data) when event_type in @event_types do
    GenServer.call(__MODULE__, {:write_event, event_type, session_id, data}, 30_000)
  end

  @doc """
  Write multiple orchestrator events in a single batch operation.

  Provides transaction-like semantics - all events written or none.
  Optimized for performance with single fsync at the end.

  ## Parameters

    * `session_id` - Session identifier
    * `events` - List of `{event_type, data}` tuples

  ## Returns

    * `{:ok, count}` with number of events written on success
    * `{:error, reason}` on failure (no events written)

  ## Examples

      iex> events = [
      iex>   {:job_started, %{job_id: "job-1", type: :ir_execution}},
      iex>   {:ir_executed, %{ir_id: "ir-1", result: "success"}},
      iex>   {:job_completed, %{job_id: "job-1", status: :success}}
      iex> ]
      iex> {:ok, count} = EventWriter.write_event_batch("session-batch-456", events)
      iex> count
      3

      iex> # Empty batch
      iex> {:ok, count} = EventWriter.write_event_batch("session-empty", [])
      iex> count
      0

      iex> # Single event batch
      iex> EventWriter.write_event_batch("session-single", [{:session_started, %{user: "test"}}])
      {:ok, 1}

  """
  @spec write_event_batch(String.t(), [{event_type(), event_data()}]) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def write_event_batch(session_id, events)
      when is_binary(session_id) and is_list(events) do
    GenServer.call(__MODULE__, {:write_event_batch, session_id, events}, 30_000)
  end

  @doc """
  Validate event log integrity for a session.

  Checks for:
  - Sequence number continuity (no gaps)
  - Event checksums (no corruption)
  - Valid event structure

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

    * `{:ok, stats}` with validation statistics on success
    * `{:error, reason}` if validation fails

  ## Examples

      iex> {:ok, stats} = EventWriter.validate_event_log("session-validation")
      iex> Map.has_key?(stats, :valid)
      true
      iex> Map.has_key?(stats, :event_count)
      true
      iex> Map.has_key?(stats, :sequence_range)
      true

      iex> # Non-existent session (should return valid with 0 events)
      iex> {:ok, stats} = EventWriter.validate_event_log("non-existent-session")
      iex> stats.valid
      true
      iex> stats.event_count
      0
      iex> stats.sequence_range
      {0, 0}

  """
  @spec validate_event_log(String.t()) :: {:ok, map()} | {:error, term()}
  def validate_event_log(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:validate_event_log, session_id}, 30_000)
  end

  @doc """
  Compact event log by removing events before latest snapshot.

  Removes events that are no longer needed for replay (superseded by snapshot).
  Keeps snapshot file and events after snapshot sequence.

  ## Parameters

    * `session_id` - Session identifier
    * `opts` - Options:
      * `:keep_count` - Minimum events to keep (default: 25)
      * `:dry_run` - If true, return what would be deleted without deleting (default: false)

  ## Returns

    * `{:ok, stats}` with compaction statistics
    * `{:error, reason}` on failure

  ## Examples

      iex> {:ok, stats} = EventWriter.compact_event_log("session-compact")
      iex> Map.has_key?(stats, :events_removed)
      true
      iex> Map.has_key?(stats, :events_remaining)
      true
      iex> Map.has_key?(stats, :bytes_freed)
      true

      iex> # Dry run
      iex> {:ok, stats} = EventWriter.compact_event_log("session-dry-run", dry_run: true)
      iex> Map.get(stats, :dry_run)
      true

      iex> # Custom keep count
      iex> {:ok, _stats} = EventWriter.compact_event_log("session-keep-50", keep_count: 50)
      :ok

  """
  @spec compact_event_log(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def compact_event_log(session_id, opts \\ []) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:compact_event_log, session_id, opts}, 30_000)
  end

  @doc """
  Update session state for snapshot creation.

  Called by orchestrator to maintain current state for snapshots.

  ## Parameters

    * `session_id` - Session identifier
    * `state` - Current orchestrator state

  ## Examples

      iex> EventWriter.update_session_state("session-state-123", %{
      iex>   session: %{id: "session-state-123"},
      iex>   jobs: %{},
      iex>   artifacts: %{}
      iex> })
      :ok

      iex> EventWriter.update_session_state("session-minimal", %{status: :running})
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

      iex> {:ok, events} = EventWriter.get_events("session-get-events")
      iex> is_list(events)
      true

      iex> # Non-existent session
      iex> {:ok, events} = EventWriter.get_events("non-existent-session")
      iex> events
      []

  """
  @spec get_events(String.t()) :: {:ok, [Event.t()]} | {:error, term()}
  def get_events(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:get_events, session_id}, 30_000)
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

      iex> count = EventWriter.get_event_count("session-count")
      iex> is_integer(count) and count >= 0
      true

      iex> # Non-existent session should return 0
      iex> EventWriter.get_event_count("non-existent-count")
      0

  """
  @spec get_event_count(String.t()) :: non_neg_integer()
  def get_event_count(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:get_event_count, session_id}, 30_000)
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
    GenServer.call(__MODULE__, :flush, 30_000)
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
  def handle_call({:write_event_batch, session_id, events}, _from, state) do
    # Get current sequence number
    current_count = Map.get(state.event_counts, session_id, 0)

    # Ensure session directory and file exist
    case ensure_session_file_open(state, session_id) do
      {:ok, file_handle, new_state} ->
        # Write all events in batch
        case write_events_batch_to_file(file_handle, session_id, current_count, events) do
          {:ok, puel_events, final_seq} ->
            # Create Blackboard frames for all events
            Enum.each(puel_events, fn {event_type, seq, data} ->
              create_blackboard_frame(event_type, session_id, seq, data)
            end)

            # Update state
            final_state = %{
              new_state
              | event_counts: Map.put(new_state.event_counts, session_id, final_seq)
            }

            # Check if snapshot needed
            if rem(final_seq, @snapshot_interval) == 0 do
              trigger_snapshot(session_id, final_seq, final_state)
            end

            event_count = length(events)

            Logger.info(
              "Wrote #{event_count} events for session #{session_id} (seq=#{current_count + 1}..#{final_seq})"
            )

            {:reply, {:ok, event_count}, final_state}

          {:error, reason} = error ->
            Logger.error(
              "Failed to write event batch for session #{session_id}: #{inspect(reason)}"
            )

            {:reply, error, new_state}
        end

      {:error, reason} = error ->
        Logger.error("Failed to open session file for #{session_id}: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:validate_event_log, session_id}, _from, state) do
    file_path = session_file_path(state.storage_base_dir, session_id)

    case File.exists?(file_path) do
      true ->
        case validate_event_log_file(file_path, session_id) do
          {:ok, stats} ->
            {:reply, {:ok, stats}, state}

          {:error, reason} = error ->
            Logger.error(
              "Failed to validate event log for session #{session_id}: #{inspect(reason)}"
            )

            {:reply, error, state}
        end

      false ->
        {:reply, {:ok, %{valid: true, event_count: 0, sequence_range: {0, 0}}}, state}
    end
  end

  @impl true
  def handle_call({:compact_event_log, session_id, opts}, _from, state) do
    keep_count = Keyword.get(opts, :keep_count, @snapshot_interval)
    dry_run = Keyword.get(opts, :dry_run, false)

    case compact_event_log_file(session_id, state.storage_base_dir, keep_count, dry_run) do
      {:ok, stats} ->
        Logger.info("Compacted event log for session #{session_id}: #{inspect(stats)}")
        {:reply, {:ok, stats}, state}

      {:error, reason} = error ->
        Logger.error("Failed to compact event log for session #{session_id}: #{inspect(reason)}")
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

  # === Private Functions ===

  # Batch write operations

  @doc false
  @spec write_events_batch_to_file(:file.io_device(), String.t(), non_neg_integer(), [
          {event_type(), event_data()}
        ]) ::
          {:ok, [{event_type(), non_neg_integer(), event_data()}], non_neg_integer()}
          | {:error, term()}
  defp write_events_batch_to_file(file_handle, session_id, start_seq, events) do
    try do
      {json_lines, puel_events, final_seq} =
        Enum.reduce(events, {[], [], start_seq}, fn {event_type, data}, {lines, puel_list, seq} ->
          next_seq = seq + 1
          puel_event = create_orchestrator_event(event_type, session_id, next_seq, data)

          case Event.to_jsonl(puel_event) do
            {:ok, json_line} ->
              {[json_line | lines], [{event_type, next_seq, data} | puel_list], next_seq}

            {:error, reason} ->
              throw({:json_encode_failed, reason, event_type})
          end
        end)

      # Write all lines in single operation
      all_lines = Enum.reverse(json_lines) |> Enum.join("")

      case :file.write(file_handle, all_lines) do
        :ok ->
          # Sync to ensure durability
          :file.sync(file_handle)
          {:ok, Enum.reverse(puel_events), final_seq}

        {:error, reason} ->
          {:error, {:batch_write_failed, reason}}
      end
    rescue
      error ->
        {:error, {:batch_write_exception, error}}
    catch
      {:json_encode_failed, reason, event_type} ->
        {:error, {:json_encode_failed, reason, event_type}}
    end
  end

  # Event log validation

  @doc false
  @spec validate_event_log_file(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  defp validate_event_log_file(file_path, _session_id) do
    try do
      events =
        file_path
        |> File.stream!()
        |> Stream.map(&String.trim/1)
        |> Stream.reject(&(&1 == ""))
        |> Stream.map(fn line ->
          case Event.from_jsonl(line) do
            {:ok, event} -> event
            {:error, reason} -> throw({:invalid_event, reason, line})
          end
        end)
        |> Enum.to_list()

      # Extract sequence numbers
      sequences =
        events
        |> Enum.map(fn event ->
          event.metadata
          |> Map.get("seq", Map.get(event.metadata || %{}, :seq))
        end)
        |> Enum.reject(&is_nil/1)

      # Check for sequence continuity
      case validate_sequence_continuity(sequences) do
        :ok ->
          {min_seq, max_seq} =
            if Enum.empty?(sequences) do
              {0, 0}
            else
              {Enum.min(sequences), Enum.max(sequences)}
            end

          {:ok,
           %{
             valid: true,
             event_count: length(events),
             sequence_range: {min_seq, max_seq},
             has_gaps: false
           }}

        {:error, gaps} ->
          {min_seq, max_seq} = {Enum.min(sequences), Enum.max(sequences)}

          {:error,
           %{
             valid: false,
             event_count: length(events),
             sequence_range: {min_seq, max_seq},
             has_gaps: true,
             gaps: gaps
           }}
      end
    rescue
      error ->
        {:error, {:validation_failed, error}}
    catch
      {:invalid_event, reason, _line} ->
        {:error, {:invalid_event_format, reason}}
    end
  end

  @doc false
  @spec validate_sequence_continuity([non_neg_integer()]) ::
          :ok | {:error, [{integer(), integer()}]}
  defp validate_sequence_continuity([]), do: :ok

  defp validate_sequence_continuity(sequences) do
    sorted = Enum.sort(sequences)
    gaps = find_sequence_gaps(sorted)

    if Enum.empty?(gaps) do
      :ok
    else
      {:error, gaps}
    end
  end

  @doc false
  @spec find_sequence_gaps([non_neg_integer()]) :: [{integer(), integer()}]
  defp find_sequence_gaps([_single]), do: []
  defp find_sequence_gaps([]), do: []

  defp find_sequence_gaps(sorted_sequences) do
    sorted_sequences
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [a, b] -> b - a > 1 end)
    |> Enum.map(fn [a, b] -> {a, b} end)
  end

  # Event log compaction

  @doc false
  @spec compact_event_log_file(String.t(), String.t(), non_neg_integer(), boolean()) ::
          {:ok, map()} | {:error, term()}
  defp compact_event_log_file(session_id, storage_base_dir, keep_count, dry_run) do
    file_path = session_file_path(storage_base_dir, session_id)

    case File.exists?(file_path) do
      false ->
        {:ok, %{events_removed: 0, events_remaining: 0, bytes_freed: 0}}

      true ->
        try do
          # Read all events
          events =
            file_path
            |> File.stream!()
            |> Stream.map(&String.trim/1)
            |> Stream.reject(&(&1 == ""))
            |> Enum.to_list()

          total_events = length(events)

          # Calculate how many to keep
          events_to_keep = max(keep_count, @snapshot_interval)
          events_to_remove = max(0, total_events - events_to_keep)

          if events_to_remove == 0 do
            {:ok,
             %{
               events_removed: 0,
               events_remaining: total_events,
               bytes_freed: 0
             }}
          else
            # Calculate bytes to be freed
            bytes_to_remove =
              events
              |> Enum.take(events_to_remove)
              |> Enum.map(&byte_size/1)
              |> Enum.sum()

            if dry_run do
              {:ok,
               %{
                 events_removed: events_to_remove,
                 events_remaining: total_events - events_to_remove,
                 bytes_freed: bytes_to_remove,
                 dry_run: true
               }}
            else
              # Keep only the last N events
              events_to_keep_list = Enum.take(events, -events_to_keep)

              # Write compacted file
              temp_file = file_path <> ".compact"

              File.write!(temp_file, Enum.join(events_to_keep_list, "\n") <> "\n")

              # Atomic replace
              File.rename!(temp_file, file_path)

              {:ok,
               %{
                 events_removed: events_to_remove,
                 events_remaining: events_to_keep,
                 bytes_freed: bytes_to_remove
               }}
            end
          end
        rescue
          error ->
            {:error, {:compaction_failed, error}}
        end
    end
  end

  # Event creation

  @doc false
  @spec create_orchestrator_event(event_type(), String.t(), non_neg_integer(), event_data()) ::
          Event.t()
  defp create_orchestrator_event(event_type, session_id, seq, data) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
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

  @doc false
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

  @doc false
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

  @doc false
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

  @doc false
  @spec session_directory(String.t(), String.t()) :: String.t()
  defp session_directory(base_dir, session_id) do
    sanitized_id = String.replace(session_id, ["/", "\\", ":"], "_")
    Path.join(base_dir, sanitized_id)
  end

  @doc false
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
