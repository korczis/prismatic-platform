defmodule Prismatic.Orchestrator.EventLogger do
  @moduledoc """
  Append-only JSONL event logging for deterministic replay.

  Provides immutable event logging for all orchestrator operations, enabling
  complete audit trails and deterministic replay from any point in execution.

  ## Event Structure

  Every event contains:
  - `event_id` - Deterministic UUID
  - `session_id` - Parent session
  - `timestamp` - ISO8601 timestamp
  - `event_type` - Event category
  - `entity_type` - Entity being tracked
  - `entity_id` - Entity identifier
  - `data` - Event payload
  - `sequence` - Monotonic sequence number

  ## Usage

      iex> EventLogger.log_event("session-123", :session_started, "session", "session-123", %{metadata: %{}})
      :ok

      # Events are written to events.jsonl in append-only fashion
      # {"event_id":"evt-abc","session_id":"session-123","timestamp":"2025-11-26T10:00:00Z",...}

  ## Replay

      iex> {:ok, events} = EventLogger.load_events("session-123")
      iex> EventLogger.replay_session("session-123", events)
      {:ok, %{session: session, jobs: jobs, artifacts: artifacts}}

  """

  use GenServer
  require Logger

  alias Prismatic.Orchestrator.DeterministicUUID

  # Event types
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

  # Client API

  @doc """
  Start the event logger GenServer.

  ## Options

    * `:log_dir` - Directory for event logs (default: "logs/orchestrator")
    * `:buffer_size` - Events to buffer before writing (default: 10)

  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Log event for session with deterministic event ID.

  ## Parameters

    * `session_id` - Session identifier
    * `event_type` - Type of event (atom from @event_types)
    * `entity_type` - Type of entity ("session", "job", "artifact")
    * `entity_id` - Entity identifier
    * `data` - Event data (map)

  ## Examples

      iex> EventLogger.log_event("session-123", :session_started, "session", "session-123", %{
      ...>   request: %{type: "analysis"},
      ...>   context: %{user: "test"}
      ...> })
      :ok

  """
  @spec log_event(String.t(), atom(), String.t(), String.t(), map()) :: :ok
  def log_event(session_id, event_type, entity_type, entity_id, data)
      when event_type in @event_types do
    GenServer.call(
      __MODULE__,
      {
        :log_event,
        session_id,
        event_type,
        entity_type,
        entity_id,
        data
      },
      15_000
    )
  end

  @doc """
  Load all events for a session from JSONL file.

  ## Returns

  `{:ok, events}` where events is list of event maps ordered by sequence

  ## Examples

      iex> {:ok, events} = EventLogger.load_events("session-123")
      iex> length(events)
      15

  """
  @spec load_events(String.t()) :: {:ok, [map()]} | {:error, term()}
  def load_events(session_id) do
    case GenServer.call(__MODULE__, {:load_events, session_id}, 15_000) do
      {:ok, events} -> {:ok, events}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get current sequence number for session.

  Used to ensure monotonic sequence numbering across restarts.

  ## Examples

      iex> EventLogger.get_sequence("session-123")
      42

  """
  @spec get_sequence(String.t()) :: non_neg_integer()
  def get_sequence(session_id) do
    GenServer.call(__MODULE__, {:get_sequence, session_id}, 30_000)
  end

  @doc """
  Replay session from events to reconstruct state.

  Deterministically rebuilds session, jobs, and artifacts from event log.

  ## Returns

  `{:ok, state}` where state contains reconstructed entities

  ## Examples

      iex> {:ok, events} = EventLogger.load_events("session-123")
      iex> {:ok, state} = EventLogger.replay_session("session-123", events)
      iex> state.session.id
      "session-123"

  """
  @spec replay_session(String.t(), [map()]) :: {:ok, map()} | {:error, term()}
  def replay_session(session_id, events) do
    GenServer.call(__MODULE__, {:replay_session, session_id, events}, 30_000)
  end

  @doc """
  Force flush buffered events to disk.

  Ensures all events are written to JSONL file immediately.

  ## Examples

      iex> EventLogger.flush()
      :ok

  """
  @spec flush() :: :ok
  def flush do
    GenServer.call(__MODULE__, :flush, 30_000)
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    log_dir = Keyword.get(opts, :log_dir, "logs/orchestrator")
    buffer_size = Keyword.get(opts, :buffer_size, 10)

    # Ensure log directory exists
    File.mkdir_p!(log_dir)

    state = %{
      log_dir: log_dir,
      buffer_size: buffer_size,
      # session_id => [events]
      buffers: %{},
      # session_id => current_sequence
      sequences: %{},
      # session_id => file_handle
      file_handles: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call(
        {:log_event, session_id, event_type, entity_type, entity_id, data},
        _from,
        state
      ) do
    # Get next sequence number
    current_seq = Map.get(state.sequences, session_id, 0)
    next_seq = current_seq + 1

    # Create deterministic event
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    event =
      create_event(session_id, event_type, entity_type, entity_id, data, next_seq, timestamp)

    # Add to buffer
    buffer = Map.get(state.buffers, session_id, [])
    new_buffer = buffer ++ [event]

    # Update state
    new_state = %{
      state
      | buffers: Map.put(state.buffers, session_id, new_buffer),
        sequences: Map.put(state.sequences, session_id, next_seq)
    }

    # Flush if buffer is full
    final_state =
      if length(new_buffer) >= state.buffer_size do
        flush_session_buffer(new_state, session_id)
      else
        new_state
      end

    {:reply, :ok, final_state}
  end

  @impl true
  def handle_call({:load_events, session_id}, _from, state) do
    file_path = get_events_file_path(state.log_dir, session_id)

    case File.exists?(file_path) do
      true ->
        events =
          file_path
          |> File.stream!()
          |> Stream.map(&String.trim/1)
          |> Stream.reject(&(&1 == ""))
          |> Stream.map(&Jason.decode!/1)
          |> Enum.sort_by(& &1["sequence"])

        {:reply, {:ok, events}, state}

      false ->
        {:reply, {:ok, []}, state}
    end
  end

  @impl true
  def handle_call({:get_sequence, session_id}, _from, state) do
    sequence = Map.get(state.sequences, session_id, 0)
    {:reply, sequence, state}
  end

  @impl true
  def handle_call({:replay_session, session_id, events}, _from, state) do
    try do
      reconstructed_state = replay_events(events)
      {:reply, {:ok, reconstructed_state}, state}
    rescue
      error ->
        Logger.error("Replay failed for session #{session_id}: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl true
  def handle_call(:flush, _from, state) do
    # Flush all session buffers
    new_state =
      state.buffers
      |> Map.keys()
      |> Enum.reduce(state, fn session_id, acc_state ->
        flush_session_buffer(acc_state, session_id)
      end)

    {:reply, :ok, new_state}
  end

  @impl true
  def terminate(_reason, state) do
    # Flush all buffers on shutdown
    state.buffers
    |> Map.keys()
    |> Enum.each(fn session_id ->
      flush_session_buffer(state, session_id)
    end)

    # Close all file handles
    state.file_handles
    |> Map.values()
    |> Enum.each(&File.close/1)

    :ok
  end

  # Private functions

  defp create_event(session_id, event_type, entity_type, entity_id, data, sequence, timestamp) do
    # Create deterministic event ID
    event_data = %{
      event_type: event_type,
      entity_type: entity_type,
      entity_id: entity_id,
      sequence: sequence
    }

    event_id = DeterministicUUID.generate("event", event_data, timestamp)

    %{
      "event_id" => "evt-#{event_id}",
      "session_id" => session_id,
      "timestamp" => DateTime.to_iso8601(timestamp),
      "event_type" => to_string(event_type),
      "entity_type" => entity_type,
      "entity_id" => entity_id,
      "sequence" => sequence,
      "data" => data
    }
  end

  defp flush_session_buffer(state, session_id) do
    buffer = Map.get(state.buffers, session_id, [])

    if buffer != [] do
      file_path = get_events_file_path(state.log_dir, session_id)

      # Write events to JSONL file
      events_jsonl =
        buffer
        |> Enum.map(&Jason.encode!/1)
        |> Enum.join("\n")

      File.write!(file_path, events_jsonl <> "\n", [:append, :utf8])

      # Clear buffer
      %{state | buffers: Map.put(state.buffers, session_id, [])}
    else
      state
    end
  end

  defp get_events_file_path(log_dir, session_id) do
    sanitized_id = String.replace(session_id, ["/", "\\", ":"], "_")
    Path.join(log_dir, "#{sanitized_id}.jsonl")
  end

  defp replay_events(events) do
    # Initialize replay state
    initial_state = %{
      session: nil,
      jobs: %{},
      artifacts: %{},
      errors: []
    }

    # Process events in sequence order
    events
    |> Enum.sort_by(& &1["sequence"])
    |> Enum.reduce(initial_state, &apply_event/2)
  end

  defp apply_event(%{"event_type" => "session_started"} = event, state) do
    session = %{
      id: event["entity_id"],
      created_at: event["timestamp"],
      metadata: event["data"]["metadata"] || %{},
      context: event["data"]["context"] || %{}
    }

    %{state | session: session}
  end

  defp apply_event(%{"event_type" => "job_started"} = event, state) do
    job = %{
      id: event["entity_id"],
      session_id: event["data"]["session_id"],
      seq: event["data"]["seq"],
      type: String.to_existing_atom(event["data"]["type"] || "unknown"),
      payload: event["data"]["payload"] || %{},
      status: :running,
      started_at: event["timestamp"]
    }

    %{state | jobs: Map.put(state.jobs, job.id, job)}
  end

  defp apply_event(%{"event_type" => "job_completed"} = event, state) do
    job_id = event["entity_id"]

    updated_jobs =
      Map.update(state.jobs, job_id, nil, fn job ->
        job &&
          %{
            job
            | status: :completed,
              completed_at: event["timestamp"],
              result: event["data"]["result"]
          }
      end)

    %{state | jobs: updated_jobs}
  end

  defp apply_event(%{"event_type" => "artifact_created"} = event, state) do
    artifact = %{
      id: event["entity_id"],
      job_id: event["data"]["job_id"],
      seq: event["data"]["seq"],
      type: String.to_existing_atom(event["data"]["type"] || "unknown"),
      data: event["data"]["data"] || %{},
      metadata: event["data"]["metadata"] || %{},
      created_at: event["timestamp"]
    }

    %{state | artifacts: Map.put(state.artifacts, artifact.id, artifact)}
  end

  defp apply_event(%{"event_type" => "error_occurred"} = event, state) do
    error = %{
      entity_id: event["entity_id"],
      entity_type: event["entity_type"],
      error: event["data"]["error"],
      occurred_at: event["timestamp"]
    }

    %{state | errors: state.errors ++ [error]}
  end

  defp apply_event(_event, state) do
    # Unknown event type - maintain state
    state
  end
end
