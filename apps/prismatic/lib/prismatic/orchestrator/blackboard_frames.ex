defmodule Prismatic.Orchestrator.BlackboardFrames do
  @moduledoc """
  Blackboard frame management for Orchestrator events.

  Creates real-time coordination frames for session, job, and artifact lifecycle events.
  Frames are stored in Blackboard ETS for fast coordination between agents and monitoring systems.

  ## Frame Types

  - `:session_started` - Session initialization
  - `:session_completed` - Session completed successfully
  - `:session_failed` - Session failed with error
  - `:job_started` - Job execution started
  - `:job_completed` - Job completed successfully
  - `:job_failed` - Job execution failed
  - `:artifact_created` - Artifact generated
  - `:ir_executed` - IR Engine execution
  - `:pvm_executed` - PVM execution

  ## Frame Structure

  All frames follow a consistent schema:

      %{
        frame_id: "orchestrator:session:{session_id}:{seq}",
        session_id: session_id,
        seq: seq,
        event_type: :session_started | :job_started | ...,
        timestamp: ~U[2025-11-26 10:00:00Z],
        data: %{...}  # Event-specific data
      }

  ## Frame IDs

  Frame IDs are deterministic and hierarchical:

  - Session frames: `"orchestrator:session:{session_id}:{seq}"`
  - Job frames: `"orchestrator:job:{job_id}:{seq}"`
  - Artifact frames: `"orchestrator:artifact:{artifact_id}:{seq}"`

  ## Performance

  - Frame creation: <1ms latency (ETS insertion)
  - Frame queries: <5ms for 1000 frames (ETS lookup)
  - Memory usage: O(n) where n = number of active sessions
  - No persistence: Frames are ephemeral coordination data

  ## Usage Examples

      iex> # Create session frame
      iex> session = %Prismatic.Orchestrator.Session{id: "session-123", sequence: 1, status: :pending, job_count: 0, artifact_count: 0}
      iex> BlackboardFrames.create_session_frame(session, :session_started, %{user: "test"})
      :ok

      iex> # Create job frame
      iex> job = %Prismatic.Orchestrator.Job{id: "job-456", session_id: "session-123", seq: 1, type: :ir_analysis, status: :pending, priority: :normal}
      iex> BlackboardFrames.create_job_frame(job, :job_started, %{payload: %{target: "example.com"}})
      :ok

      iex> # Create artifact frame
      iex> artifact = %Prismatic.Orchestrator.Artifact{id: "artifact-789", job_id: "job-456", seq: 1, type: :ir_result, data: %{result: "success"}, metadata: %{}}
      iex> BlackboardFrames.create_artifact_frame(artifact, :artifact_created)
      :ok

      iex> # Query session frames
      iex> {:ok, frames} = BlackboardFrames.get_session_frames("session-get-test")
      iex> is_list(frames)
      true

      iex> # Get latest frame (non-existent session)
      iex> BlackboardFrames.get_latest_frame("non-existent-session")
      {:error, :not_found}

      iex> # Subscribe to updates
      iex> BlackboardFrames.subscribe_to_session_frames("session-subscribe-123")
      :ok

  ## Real-time Updates

      iex> # Put raw frame
      iex> frame = %{frame_id: "test-frame", session_id: "session-raw", seq: 1, event_type: :session_started, timestamp: DateTime.utc_now() |> DateTime.truncate(:second), data: %{}}
      iex> BlackboardFrames.put_frame(frame)
      :ok

      iex> # Broadcast update
      iex> frame = %{frame_id: "test-broadcast", session_id: "session-broadcast", seq: 1, event_type: :session_started, timestamp: DateTime.utc_now() |> DateTime.truncate(:second), data: %{}}
      iex> BlackboardFrames.broadcast_frame_update(frame)
      :ok

  """

  require Logger

  alias Prismatic.Kernel.Blackboard
  alias Prismatic.Orchestrator.{Artifact, Job, Session}

  @type frame_id :: String.t()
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

  @type frame :: %{
          frame_id: frame_id(),
          session_id: String.t(),
          seq: non_neg_integer(),
          event_type: event_type(),
          timestamp: DateTime.t(),
          data: map()
        }

  # Blackboard keys for frame storage
  @session_frames_key "orchestrator:session_frames"
  @job_frames_key "orchestrator:job_frames"
  @artifact_frames_key "orchestrator:artifact_frames"
  @latest_frame_key "orchestrator:latest_frame"

  # === Frame Creation API ===

  @doc """
  Create session frame for orchestrator event.

  ## Parameters

    * `session` - Session struct
    * `event_type` - Event type (:session_started, :session_completed, :session_failed)
    * `data` - Event-specific data (default: %{})

  ## Returns

    * `:ok` on success

  ## Examples

      iex> session = %Session{id: "session-create-123", sequence: 1, status: :pending, job_count: 0, artifact_count: 0}
      iex> BlackboardFrames.create_session_frame(session, :session_started)
      :ok

      iex> session = %Session{id: "session-create-456", sequence: 5, status: :completed, job_count: 3, artifact_count: 8}
      iex> BlackboardFrames.create_session_frame(session, :session_completed, %{duration_ms: 1234, jobs_completed: 5})
      :ok

      iex> session = %Session{id: "session-create-789", sequence: 2, status: :failed, job_count: 1, artifact_count: 0}
      iex> BlackboardFrames.create_session_frame(session, :session_failed, %{error: "timeout"})
      :ok

  """
  @spec create_session_frame(Session.t(), event_type(), map()) :: :ok
  def create_session_frame(%Session{} = session, event_type, data \\ %{})
      when is_atom(event_type) and is_map(data) do
    frame_id = generate_session_frame_id(session.id, session.sequence)

    frame = %{
      frame_id: frame_id,
      session_id: session.id,
      seq: session.sequence,
      event_type: event_type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data:
        Map.merge(data, %{
          status: session.status,
          job_count: session.job_count,
          artifact_count: session.artifact_count
        })
    }

    # Store frame in Blackboard
    store_frame(@session_frames_key, session.id, session.sequence, frame)

    # Update latest frame pointer
    update_latest_frame(session.id, frame)

    Logger.debug(
      "Created session frame: #{frame_id} (type=#{event_type}, seq=#{session.sequence})"
    )

    :ok
  end

  @doc """
  Create job frame for orchestrator event.

  ## Parameters

    * `job` - Job struct
    * `event_type` - Event type (:job_started, :job_completed, :job_failed)
    * `data` - Event-specific data (default: %{})

  ## Returns

    * `:ok` on success

  ## Examples

      iex> job = %Job{id: "job-create-123", session_id: "session-123", seq: 1, type: :ir_analysis, status: :pending, priority: :normal}
      iex> BlackboardFrames.create_job_frame(job, :job_started)
      :ok

      iex> job = %Job{id: "job-create-456", session_id: "session-456", seq: 2, type: :pvm_execution, status: :completed, priority: :high}
      iex> BlackboardFrames.create_job_frame(job, :job_completed, %{duration_ms: 500, artifacts: 3})
      :ok

      iex> job = %Job{id: "job-create-789", session_id: "session-789", seq: 1, type: :ir_analysis, status: :failed, priority: :normal}
      iex> BlackboardFrames.create_job_frame(job, :job_failed, %{error: "execution timeout"})
      :ok

  """
  @spec create_job_frame(Job.t(), event_type(), map()) :: :ok
  def create_job_frame(%Job{} = job, event_type, data \\ %{})
      when is_atom(event_type) and is_map(data) do
    frame_id = generate_job_frame_id(job.id, job.seq)

    frame = %{
      frame_id: frame_id,
      session_id: job.session_id,
      job_id: job.id,
      seq: job.seq,
      event_type: event_type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data:
        Map.merge(data, %{
          job_type: job.type,
          status: job.status,
          priority: job.priority
        })
    }

    # Store frame in Blackboard
    store_frame(@job_frames_key, job.id, job.seq, frame)

    # Update latest frame pointer for session
    update_latest_frame(job.session_id, frame)

    Logger.debug("Created job frame: #{frame_id} (type=#{event_type}, seq=#{job.seq})")

    :ok
  end

  @doc """
  Create artifact frame for orchestrator event.

  ## Parameters

    * `artifact` - Artifact struct
    * `event_type` - Event type (:artifact_created)
    * `data` - Event-specific data (default: %{})

  ## Returns

    * `:ok` on success

  ## Examples

      iex> artifact = %Artifact{id: "artifact-create-123", job_id: "job-123", seq: 1, type: :ir_result, data: %{result: "success"}, metadata: %{}}
      iex> BlackboardFrames.create_artifact_frame(artifact, :artifact_created)
      :ok

      iex> artifact = %Artifact{id: "artifact-create-456", job_id: "job-456", seq: 2, type: :pvm_result, data: %{output: "completed"}, metadata: %{}}
      iex> BlackboardFrames.create_artifact_frame(artifact, :artifact_created, %{source: "PVM engine"})
      :ok

  """
  @spec create_artifact_frame(Artifact.t(), event_type(), map()) :: :ok
  def create_artifact_frame(%Artifact{} = artifact, event_type, data \\ %{})
      when is_atom(event_type) and is_map(data) do
    frame_id = generate_artifact_frame_id(artifact.id, artifact.seq)

    frame = %{
      frame_id: frame_id,
      artifact_id: artifact.id,
      job_id: artifact.job_id,
      seq: artifact.seq,
      event_type: event_type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data:
        Map.merge(data, %{
          artifact_type: artifact.type,
          data_size_bytes: calculate_data_size(artifact.data)
        })
    }

    # Store frame in Blackboard
    store_frame(@artifact_frames_key, artifact.id, artifact.seq, frame)

    Logger.debug("Created artifact frame: #{frame_id} (type=#{event_type}, seq=#{artifact.seq})")

    :ok
  end

  # === Query API ===

  @doc """
  Get all frames for a session.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

    * `{:ok, frames}` - List of frames ordered by sequence number

  ## Examples

      iex> {:ok, frames} = BlackboardFrames.get_session_frames("session-frames-123")
      iex> is_list(frames)
      true

      iex> # Empty result for non-existent session
      iex> {:ok, frames} = BlackboardFrames.get_session_frames("non-existent-session")
      iex> frames
      []

  """
  @spec get_session_frames(String.t()) :: {:ok, [frame()]} | {:error, term()}
  def get_session_frames(session_id) when is_binary(session_id) do
    try do
      frames = get_frames_for_entity(@session_frames_key, session_id)
      {:ok, frames}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  @doc """
  Get all frames for a job.

  ## Parameters

    * `job_id` - Job identifier

  ## Returns

    * `{:ok, frames}` - List of frames ordered by sequence number

  ## Examples

      iex> {:ok, frames} = BlackboardFrames.get_job_frames("job-frames-456")
      iex> is_list(frames)
      true

      iex> {:ok, frames} = BlackboardFrames.get_job_frames("non-existent-job")
      iex> frames
      []

  """
  @spec get_job_frames(String.t()) :: {:ok, [frame()]}
  def get_job_frames(job_id) when is_binary(job_id) do
    frames = get_frames_for_entity(@job_frames_key, job_id)
    {:ok, frames}
  end

  @doc """
  Get latest frame for a session (most recent event).

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

    * `{:ok, frame}` - Latest frame
    * `{:error, :not_found}` - No frames exist for session

  ## Examples

      iex> # Get latest frame - none exists
      iex> BlackboardFrames.get_latest_frame("session-latest-123")
      {:error, :not_found}

      iex> # After creating a frame, it becomes available
      iex> frame = %{frame_id: "latest-test", session_id: "session-latest-456", seq: 1, event_type: :session_started, timestamp: DateTime.utc_now() |> DateTime.truncate(:second), data: %{}}
      iex> BlackboardFrames.put_frame(frame)
      iex> {:ok, latest} = BlackboardFrames.get_latest_frame("session-latest-456")
      iex> latest.event_type
      :session_started

  """
  @spec get_latest_frame(String.t()) :: {:ok, frame()} | {:error, :not_found}
  def get_latest_frame(session_id) when is_binary(session_id) do
    case Blackboard.get(@latest_frame_key, session_id) do
      nil -> {:error, :not_found}
      frame -> {:ok, frame}
    end
  end

  @doc """
  Store a raw frame in the Blackboard.

  Used by EventWriter to create frames directly from event data.

  ## Parameters

    * `frame` - Frame map with required keys (:frame_id, :session_id, :seq, :event_type, :timestamp, :data)

  ## Returns

    * `:ok` on success

  """
  @spec put_frame(frame()) :: :ok
  def put_frame(%{session_id: session_id, seq: seq} = frame) do
    # Store in session frames collection
    frame_key = {session_id, seq}
    Blackboard.put(@session_frames_key, frame_key, frame)

    # Update latest frame pointer
    update_latest_frame(session_id, frame)

    :ok
  end

  # === Real-time Monitoring API ===

  @doc """
  Subscribe to frame updates for a session.

  Uses Phoenix.PubSub to broadcast frame updates in real-time.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

    * `:ok`

  ## Examples

      iex> BlackboardFrames.subscribe_to_session_frames("session-subscribe-456")
      :ok

      iex> BlackboardFrames.subscribe_to_session_frames("session-monitor-789")
      :ok

  """
  @spec subscribe_to_session_frames(String.t()) :: :ok
  def subscribe_to_session_frames(session_id) when is_binary(session_id) do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "orchestrator:session:#{session_id}")
  end

  @doc """
  Broadcast frame update to subscribers.

  ## Parameters

    * `frame` - Frame to broadcast

  ## Returns

    * `:ok`

  """
  @spec broadcast_frame_update(frame()) :: :ok
  def broadcast_frame_update(%{session_id: session_id} = frame) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "orchestrator:session:#{session_id}",
      {:frame_update, frame}
    )
  end

  # === Private Functions ===

  @doc false
  @spec generate_session_frame_id(String.t(), non_neg_integer()) :: frame_id()
  defp generate_session_frame_id(session_id, seq) do
    "orchestrator:session:#{session_id}:#{seq}"
  end

  @doc false
  @spec generate_job_frame_id(String.t(), non_neg_integer()) :: frame_id()
  defp generate_job_frame_id(job_id, seq) do
    "orchestrator:job:#{job_id}:#{seq}"
  end

  @doc false
  @spec generate_artifact_frame_id(String.t(), non_neg_integer()) :: frame_id()
  defp generate_artifact_frame_id(artifact_id, seq) do
    "orchestrator:artifact:#{artifact_id}:#{seq}"
  end

  @doc false
  @spec store_frame(String.t(), String.t(), non_neg_integer(), frame()) :: :ok
  defp store_frame(frames_key, entity_id, seq, frame) do
    # Store frame indexed by entity_id and sequence number
    frame_key = {entity_id, seq}
    Blackboard.put(frames_key, frame_key, frame)
    :ok
  end

  @doc false
  @spec get_frames_for_entity(String.t(), String.t()) :: [frame()]
  defp get_frames_for_entity(frames_key, entity_id) do
    # Scan all frames for entity and collect them
    # This is a simple implementation - could be optimized with secondary indexes
    all_frames_for_entity(frames_key, entity_id)
    |> Enum.sort_by(& &1.seq)
  end

  @doc false
  @spec all_frames_for_entity(String.t(), String.t()) :: [frame()]
  defp all_frames_for_entity(frames_key, entity_id) do
    # Get all frames by scanning ETS table
    # Note: This is a brute-force approach - could be optimized
    table = :prismatic_kernel_blackboard

    case :ets.whereis(table) do
      :undefined ->
        []

      _table ->
        :ets.foldl(
          fn
            {{^frames_key, {^entity_id, _seq}}, frame}, acc ->
              [frame | acc]

            _other, acc ->
              acc
          end,
          [],
          table
        )
    end
  end

  @doc false
  @spec update_latest_frame(String.t(), frame()) :: :ok
  defp update_latest_frame(session_id, frame) do
    Blackboard.put(@latest_frame_key, session_id, frame)
    :ok
  end

  @doc false
  @spec calculate_data_size(term()) :: non_neg_integer()
  defp calculate_data_size(data) do
    try do
      byte_size(Jason.encode!(data))
    rescue
      _ ->
        byte_size(inspect(data))
    end
  end
end
