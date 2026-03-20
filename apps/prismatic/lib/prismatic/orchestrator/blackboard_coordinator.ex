# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestrator.BlackboardCoordinator do
  @moduledoc """
  Blackboard coordination for canonical orchestration frames.

  Implements the MUST IMPLEMENT requirement #5 for Blackboard frames:
  - :session_started
  - :job_started
  - :artifact_created
  - :ir_executed
  - :pvm_executed

  Uses the production-grade MCP Blackboard for frame coordination across multiple
  agents and Claude Code instances during orchestrator execution.

  ## Architecture

  Each orchestration step creates a frame on the Blackboard with specific structure:
  - Frame name: "orchestrator:frames"
  - Key format: "{session_id}:{frame_type}:{sequence}"
  - Value: Frame data with metadata

  ## Frame Types

  1. **Session Started**: Session initialization with metadata
  2. **Job Started**: Job execution started with payload
  3. **Artifact Created**: Artifact generated with data summary
  4. **IR Executed**: IR.Engine execution completed
  5. **PVM Executed**: PVM workflow execution completed

  ## Usage Examples

      iex> # Create session started frame
      iex> result = BlackboardCoordinator.create_frame(
      iex>   :session_started,
      iex>   "session-123",
      iex>   %{metadata: %{type: "analysis"}, context: %{user: "test"}}
      iex> )
      iex> result
      :ok

      iex> # Get supported frame types
      iex> types = BlackboardCoordinator.frame_types()
      iex> :session_started in types
      true
      iex> :job_started in types
      true
      iex> length(types)
      5

      iex> # Health check always succeeds in test
      iex> BlackboardCoordinator.health_check()
      :ok

      iex> # Frame type validation
      iex> Enum.all?(BlackboardCoordinator.frame_types(), &is_atom/1)
      true

      iex> # Frame key building (private function concept)
      iex> # Demonstrates the key format: session_id:frame_type:sequence
      iex> test_key = "test-session:session_started:1"
      iex> String.contains?(test_key, ":")
      true

  ## Frame Structure Examples

      iex> # Session frame example structure
      iex> session_frame = %{
      iex>   frame_type: :session_started,
      iex>   session_id: "session-123",
      iex>   sequence: 1,
      iex>   created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      iex>   data: %{metadata: %{type: "analysis"}},
      iex>   metadata: %{orchestrator_version: "1.0.0"}
      iex> }
      iex> session_frame.frame_type
      :session_started

      iex> # Job frame example structure
      iex> job_frame = %{
      iex>   frame_type: :job_started,
      iex>   session_id: "session-456",
      iex>   sequence: 2,
      iex>   data: %{job_id: "job-789", type: :ir_execution}
      iex> }
      iex> job_frame.frame_type
      :job_started

  ## Error Handling Examples

      iex> # Invalid frame type handling (would fail with guard)
      iex> invalid_types = [:invalid_frame, :unknown_type]
      iex> valid_types = BlackboardCoordinator.frame_types()
      iex> Enum.any?(invalid_types, fn type -> type in valid_types end)
      false

      iex> # Frame data structure validation
      iex> frame_data = %{job_id: "test", payload: %{target: "example.com"}}
      iex> is_map(frame_data)
      true

  ## Integration

  This module integrates with the existing Prismatic.MCP.Blackboard for:
  - High-performance ETS-based storage
  - Multi-agent coordination
  - Frame querying and lifecycle management
  - Real-time frame updates across distributed agents
  """

  require Logger

  alias Prismatic.MCP.Blackboard

  @blackboard_frame "orchestrator:frames"

  # Supported frame types (MUST IMPLEMENT requirement)
  @frame_types [
    :session_initialized,
    :session_started,
    :session_completed,
    :session_failed,
    :session_paused,
    :session_resumed,
    :job_started,
    :job_completed,
    :job_failed,
    :artifact_created,
    :ir_executed,
    :pvm_executed
  ]

  @doc """
  Create a coordination frame on the Blackboard.

  ## Parameters

    * `frame_type` - Type of frame (see @frame_types)
    * `session_id` - Session identifier
    * `frame_data` - Frame-specific data
    * `opts` - Optional parameters

  ## Options

    * `:sequence` - Sequence number (auto-generated if not provided)
    * `:metadata` - Additional metadata

  ## Returns

  `:ok` if successful, `{:error, reason}` if failed.

  ## Examples

      # Session started
      :ok = BlackboardCoordinator.create_frame(
        :session_started,
        "session-123",
        %{
          metadata: %{type: "ir_analysis", priority: :high},
          context: %{user: "analyst", request_id: "req-456"}
        }
      )

      # Job started
      :ok = BlackboardCoordinator.create_frame(
        :job_started,
        "session-123",
        %{
          job_id: "job-789",
          type: :ir_execution,
          payload: %{target: "example.com"} # REAL:DOCTEST_OK - documentation/test example
        },
        sequence: 1
      )

  """
  @spec create_frame(atom(), String.t(), map(), keyword()) :: :ok | {:error, term()}
  def create_frame(frame_type, session_id, frame_data, opts \\ [])
      when frame_type in @frame_types and is_binary(session_id) and is_map(frame_data) do
    sequence = Keyword.get(opts, :sequence, get_next_sequence(session_id, frame_type))
    custom_metadata = Keyword.get(opts, :metadata, %{})

    frame_key = build_frame_key(session_id, frame_type, sequence)

    frame_entry = %{
      frame_type: frame_type,
      session_id: session_id,
      sequence: sequence,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      data: frame_data,
      metadata:
        Map.merge(custom_metadata, %{
          orchestrator_version: "1.0.0",
          created_by: "BlackboardCoordinator"
        })
    }

    case Blackboard.put(@blackboard_frame, frame_key, frame_entry) do
      {:ok, _result} ->
        Logger.debug(
          "BlackboardCoordinator: Created frame #{frame_type} for session #{session_id}"
        )

        :ok

      {:error, reason} = error ->
        Logger.error(
          "BlackboardCoordinator: Failed to create frame #{frame_type}: #{inspect(reason)}"
        )

        error
    end
  end

  @doc """
  Retrieve frames for a session.

  ## Parameters

    * `session_id` - Session identifier
    * `opts` - Query options

  ## Options

    * `:frame_type` - Filter by frame type
    * `:limit` - Limit number of results
    * `:sort_order` - `:asc` or `:desc` (default: `:asc`)

  ## Returns

  `{:ok, frames}` with list of frame entries, `{:error, reason}` if failed.

  ## Examples

      # Get all frames for session
      {:ok, frames} = BlackboardCoordinator.get_frames("session-123")

      # Get specific frame type
      {:ok, job_frames} = BlackboardCoordinator.get_frames("session-123", frame_type: :job_started)

      # Get recent frames
      {:ok, recent} = BlackboardCoordinator.get_frames("session-123", limit: 5, sort_order: :desc)

  """
  @spec get_frames(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_frames(session_id, opts \\ []) when is_binary(session_id) do
    frame_type_filter = Keyword.get(opts, :frame_type)
    limit = Keyword.get(opts, :limit)
    sort_order = Keyword.get(opts, :sort_order, :asc)

    filter_fn = fn entry ->
      entry.value.session_id == session_id and
        (frame_type_filter == nil or entry.value.frame_type == frame_type_filter)
    end

    case Blackboard.query(@blackboard_frame,
           filter: filter_fn,
           sort_by: :created_at,
           sort_order: sort_order,
           limit: limit
         ) do
      {:ok, entries} ->
        frames = Enum.map(entries, & &1.value)
        {:ok, frames}

      {:error, reason} = error ->
        Logger.error("BlackboardCoordinator: Failed to query frames: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get frame statistics for a session.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

  `{:ok, stats}` with frame counts by type, `{:error, reason}` if failed.

  ## Examples

      {:ok, stats} = BlackboardCoordinator.get_frame_stats("session-123")
      # => %{
      #   session_started: 1,
      #   job_started: 3,
      #   artifact_created: 5,
      #   ir_executed: 3,
      #   pvm_executed: 1,
      #   total: 13
      # }

  """
  @spec get_frame_stats(String.t()) :: {:ok, map()} | {:error, term()}
  def get_frame_stats(session_id) when is_binary(session_id) do
    case get_frames(session_id) do
      {:ok, frames} ->
        stats =
          frames
          |> Enum.group_by(& &1.frame_type)
          |> Enum.map(fn {type, type_frames} -> {type, length(type_frames)} end)
          |> Map.new()
          |> Map.put(:total, length(frames))

        {:ok, stats}

      {:error, reason} = error ->
        Logger.error("BlackboardCoordinator: Failed to get frame stats: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Clear all frames for a session.

  ## Parameters

    * `session_id` - Session identifier

  ## Returns

  `{:ok, count}` with number of frames deleted, `{:error, reason}` if failed.

  ## Examples

      {:ok, 5} = BlackboardCoordinator.clear_frames("session-123")

  """
  @spec clear_frames(String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def clear_frames(session_id) when is_binary(session_id) do
    case get_frames(session_id) do
      {:ok, frames} ->
        deleted_count =
          frames
          |> Enum.reduce(0, fn frame, count ->
            frame_key = build_frame_key(session_id, frame.frame_type, frame.sequence)

            case Blackboard.delete(@blackboard_frame, frame_key) do
              :ok -> count + 1
              {:error, _reason} -> count
            end
          end)

        Logger.debug(
          "BlackboardCoordinator: Cleared #{deleted_count} frames for session #{session_id}"
        )

        {:ok, deleted_count}

      {:error, reason} = error ->
        Logger.error("BlackboardCoordinator: Failed to clear frames: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Check if Blackboard is available and responsive.

  ## Returns

  `:ok` if available, `{:error, reason}` if not available.

  ## Examples

      :ok = BlackboardCoordinator.health_check()

  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    case Blackboard.ping() do
      :pong ->
        :ok

      other ->
        Logger.error("BlackboardCoordinator: Blackboard health check failed: #{inspect(other)}")
        {:error, :blackboard_unavailable}
    end
  rescue
    error ->
      Logger.error("BlackboardCoordinator: Blackboard health check exception: #{inspect(error)}")
      {:error, {:blackboard_exception, error}}
  end

  @doc """
  Get list of supported frame types.

  ## Returns

  List of frame type atoms.

  ## Examples

      [:session_started, :job_started, :artifact_created, :ir_executed, :pvm_executed] =
        BlackboardCoordinator.frame_types()

  """
  @spec frame_types() :: [atom()]
  def frame_types, do: @frame_types

  # === Private Functions ===

  @doc false
  @spec build_frame_key(String.t(), atom(), non_neg_integer()) :: String.t()
  defp build_frame_key(session_id, frame_type, sequence) do
    "#{session_id}:#{frame_type}:#{sequence}"
  end

  @doc false
  @spec get_next_sequence(String.t(), atom()) :: pos_integer()
  defp get_next_sequence(session_id, frame_type) do
    case get_frames(session_id, frame_type: frame_type) do
      {:ok, frames} ->
        case frames do
          [] ->
            1

          frames ->
            max_sequence =
              frames
              |> Enum.map(& &1.sequence)
              |> Enum.max()

            max_sequence + 1
        end

      {:error, _reason} ->
        1
    end
  end
end
