defmodule Prismatic.StackMode do
  @moduledoc """
  Stack-Based Conversation Mode - Epistemic Architecture for AI Conversations.

  This module provides the primary API for Stack-Based Conversation Mode,
  which treats conversations as explorable knowledge graphs rather than
  linear streams. Each user↔assistant exchange creates an immutable frame,
  and understanding emerges through disciplined frame management.

  ## Core Philosophy

  > "Conversations are not linear streams but explorable knowledge graphs.
  > Each exchange creates an immutable frame. Understanding emerges through
  > disciplined frame management and backtracking capabilities."

  ## Primary Goals

  - **Epistemic Clarity**: Transparent reasoning progression
  - **Backtracking**: Ability to return to any previous state
  - **Alternative Paths**: Explore different reasoning branches
  - **Decision Auditability**: Complete trace of all decisions

  ## Control Plane Commands

  | Command | Function | Description |
  |---------|----------|-------------|
  | `/stack` | `stack/1` | Display all frames with summaries |
  | `/frame N` | `frame/2` | Show full details of frame N |
  | `/pop N` | `pop/2` | Remove last N frames, revert state |
  | `/fork N` | `fork/2` | Branch from frame N, discard subsequent |
  | `/checkpoint` | `checkpoint/2` | Mark current frame with name |
  | `/goto` | `goto/2` | Restore to named checkpoint |

  ## Authority Level

  **COSMIC CLEARANCE** - Universal Implementation across all platform components.

  ## Examples

      # Start a session
      iex> {:ok, pid} = StackMode.start_session("conv-123")

      # Push frames as conversation progresses
      iex> StackMode.push("conv-123", "User asked X", "Explained Y")
      {:ok, %Frame{frame_id: 0}}

      # View stack
      iex> StackMode.stack("conv-123")
      {:ok, "Frame 0: User asked X → Explained Y"}

      # Checkpoint before risky operation
      iex> StackMode.checkpoint("conv-123", "safe-point")
      {:ok, 2}

      # If things go wrong, restore
      iex> StackMode.goto("conv-123", "safe-point")
      {:ok, 2}

  """

  @vsn "1.0.0"

  alias Prismatic.StackMode.{Frame, FrameStack, Supervisor}

  @type session_id :: String.t()
  @type checkpoint_name :: String.t()

  # ============================================================================
  # Session Management
  # ============================================================================

  @doc """
  Starts a new Stack Mode session.

  Creates a supervised FrameStack process for the given session ID.

  ## Parameters

  - `session_id` - Unique identifier for the conversation

  ## Returns

  - `{:ok, pid}` - The FrameStack process pid
  - `{:error, reason}` - On failure

  ## Examples

      iex> StackMode.start_session("conversation-123")
      {:ok, #PID<0.456.0>}

  """
  @spec start_session(session_id()) :: {:ok, pid()} | {:error, term()}
  def start_session(session_id) do
    Supervisor.start_frame_stack(session_id)
  end

  @doc """
  Stops a Stack Mode session.

  Terminates the FrameStack process. All frames are lost.

  ## Parameters

  - `session_id` - The session to stop

  ## Returns

  - `:ok` - On successful termination
  - `{:error, :not_found}` - If session doesn't exist

  """
  @spec stop_session(session_id()) :: :ok | {:error, :not_found}
  def stop_session(session_id) do
    Supervisor.stop_frame_stack(session_id)
  end

  @doc """
  Gets or creates a session.

  This is the recommended way to interact with sessions - it automatically
  creates one if needed.

  ## Examples

      iex> StackMode.ensure_session("conv-123")
      {:ok, #PID<0.456.0>}

  """
  @spec ensure_session(session_id()) :: {:ok, pid()} | {:error, term()}
  def ensure_session(session_id) do
    Supervisor.get_or_start(session_id)
  end

  @doc """
  Checks if a session exists.

  ## Examples

      iex> StackMode.session_exists?("conv-123")
      true

  """
  @spec session_exists?(session_id()) :: boolean()
  def session_exists?(session_id) do
    Supervisor.whereis(session_id) != nil
  end

  # ============================================================================
  # Frame Operations (Main API)
  # ============================================================================

  @doc """
  Pushes a new frame onto the stack.

  Creates an immutable frame representing a user↔assistant exchange.

  ## Parameters

  - `session_id` - The session identifier
  - `user_summary` - 1-2 line summary of user input
  - `assistant_summary` - 1-3 line summary of assistant response
  - `opts` - Optional:
    - `:assumptions` - List of new assumptions
    - `:decisions` - List of decisions/conclusions
    - `:bifurcation_markers` - List of bifurcation points

  ## Returns

  - `{:ok, %Frame{}}` - The created frame
  - `{:error, reason}` - On failure

  ## Examples

      iex> StackMode.push("conv-123", "Asked about testing", "Explained ExUnit")
      {:ok, %Frame{frame_id: 0}}

      iex> StackMode.push("conv-123", "Follow-up", "More details",
      ...>   assumptions: ["Using Elixir 1.17+"],
      ...>   decisions: ["Will use property-based testing"])
      {:ok, %Frame{frame_id: 1}}

  """
  @spec push(session_id(), String.t(), String.t(), keyword()) ::
          {:ok, Frame.t()} | {:error, term()}
  def push(session_id, user_summary, assistant_summary, opts \\ []) do
    with {:ok, pid} <- ensure_session(session_id) do
      FrameStack.push_frame(pid, user_summary, assistant_summary, opts)
    end
  end

  @doc """
  Lists all frames in the Active Stack.

  Implements the `/stack` control plane command.

  ## Parameters

  - `session_id` - The session identifier
  - `opts` - Optional:
    - `:format` - `:summary` (default) or `:full`

  ## Returns

  - `{:ok, string}` - Formatted frame list
  - `{:error, :session_not_found}` - If session doesn't exist

  ## Examples

      iex> StackMode.stack("conv-123")
      {:ok, \"\"\"
      Active Stack (3 frames):
      Frame 0: User asked X → Explained Y
      Frame 1: Follow-up → More details
      Frame 2: Final question → Complete answer
      \"\"\"}

  """
  @spec stack(session_id(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def stack(session_id, opts \\ []) do
    format = Keyword.get(opts, :format, :summary)

    with {:ok, pid} <- get_session(session_id),
         {:ok, frames} <- FrameStack.list_frames(pid) do
      output = format_stack(frames, format)
      {:ok, output}
    end
  end

  @doc """
  Gets full details of a specific frame.

  Implements the `/frame N` control plane command.

  ## Parameters

  - `session_id` - The session identifier
  - `frame_id` - The frame ID to retrieve

  ## Returns

  - `{:ok, string}` - Full frame details
  - `{:error, :frame_not_found}` - If frame is not in Active Stack

  ## Examples

      iex> StackMode.frame("conv-123", 0)
      {:ok, \"\"\"
      Frame ID: 0
      Created: 2025-01-23T10:30:00Z
      ...
      \"\"\"}

  """
  @spec frame(session_id(), non_neg_integer()) :: {:ok, String.t()} | {:error, term()}
  def frame(session_id, frame_id) do
    with {:ok, pid} <- get_session(session_id),
         {:ok, frame} <- FrameStack.get_frame(pid, frame_id) do
      {:ok, Frame.full_details(frame)}
    end
  end

  @doc """
  Removes the last N frames from the stack.

  Implements the `/pop N` control plane command.

  **STATE ISOLATION**: Popped frames are GONE. Their assumptions and decisions
  are discarded. Continue as if they never happened.

  ## Parameters

  - `session_id` - The session identifier
  - `count` - Number of frames to remove

  ## Returns

  - `{:ok, new_top_id, message}` - The new top frame ID and confirmation
  - `{:error, reason}` - On failure

  ## Examples

      iex> StackMode.pop("conv-123", 2)
      {:ok, 3, "Popped 2 frames. New top: Frame 3"}

      iex> StackMode.pop("conv-123", 100)
      {:ok, -1, "Popped all frames. Stack is now empty."}

  """
  @spec pop(session_id(), pos_integer()) :: {:ok, integer(), String.t()} | {:error, term()}
  def pop(session_id, count) when is_integer(count) and count > 0 do
    with {:ok, pid} <- get_session(session_id),
         {:ok, new_top} <- FrameStack.pop_frames(pid, count) do
      message =
        if new_top < 0 do
          "Popped #{count} frame(s). Stack is now empty."
        else
          "Popped #{count} frame(s). New top: Frame #{new_top}"
        end

      {:ok, new_top, message}
    end
  end

  def pop(_session_id, _count), do: {:error, :invalid_count}

  @doc """
  Creates a branch from the specified frame.

  Implements the `/fork N` control plane command.

  **STATE ISOLATION**: All frames after N are treated as non-existent.
  No knowledge from discarded frames is merged.

  ## Parameters

  - `session_id` - The session identifier
  - `frame_id` - The frame ID to branch from

  ## Returns

  - `{:ok, frame_id, message}` - The fork point and confirmation
  - `{:error, :frame_not_found}` - If frame doesn't exist

  ## Examples

      iex> StackMode.fork("conv-123", 2)
      {:ok, 2, "Forked from Frame 2. Frames 3+ discarded."}

  """
  @spec fork(session_id(), non_neg_integer()) ::
          {:ok, non_neg_integer(), String.t()} | {:error, term()}
  def fork(session_id, frame_id) when is_integer(frame_id) and frame_id >= 0 do
    with {:ok, pid} <- get_session(session_id),
         {:ok, ^frame_id} <- FrameStack.fork_from(pid, frame_id) do
      message = "Forked from Frame #{frame_id}. Subsequent frames discarded."
      {:ok, frame_id, message}
    end
  end

  def fork(_session_id, _frame_id), do: {:error, :invalid_frame_id}

  @doc """
  Tags the current top frame with a checkpoint name.

  Implements the `/checkpoint <name>` control plane command.

  ## Parameters

  - `session_id` - The session identifier
  - `name` - The checkpoint name

  ## Returns

  - `{:ok, frame_id, message}` - The checkpointed frame ID and confirmation
  - `{:error, :empty_stack}` - If no frames exist
  - `{:error, :invalid_name}` - If name is invalid

  ## Examples

      iex> StackMode.checkpoint("conv-123", "before-refactor")
      {:ok, 5, "Checkpoint 'before-refactor' saved at Frame 5"}

  """
  @spec checkpoint(session_id(), checkpoint_name()) ::
          {:ok, non_neg_integer(), String.t()} | {:error, term()}
  def checkpoint(session_id, name) when is_binary(name) and byte_size(name) > 0 do
    with {:ok, pid} <- get_session(session_id),
         result <- FrameStack.checkpoint(pid, name) do
      case result do
        {:ok, frame_id} ->
          {:ok, frame_id, "Checkpoint '#{name}' saved at Frame #{frame_id}"}

        {:ok, frame_id, :overwritten} ->
          {:ok, frame_id, "Checkpoint '#{name}' overwritten at Frame #{frame_id}"}

        {:error, _} = error ->
          error
      end
    end
  end

  def checkpoint(_session_id, _name), do: {:error, :invalid_name}

  @doc """
  Restores the stack to a named checkpoint.

  Implements the `/goto <name>` control plane command.

  **STATE ISOLATION**: Frames after the checkpoint are discarded.

  ## Parameters

  - `session_id` - The session identifier
  - `name` - The checkpoint name to restore

  ## Returns

  - `{:ok, frame_id, message}` - The restored frame ID and confirmation
  - `{:error, :checkpoint_not_found}` - If checkpoint doesn't exist

  ## Examples

      iex> StackMode.goto("conv-123", "before-refactor")
      {:ok, 5, "Restored to checkpoint 'before-refactor' (Frame 5)"}

  """
  @spec goto(session_id(), checkpoint_name()) ::
          {:ok, non_neg_integer(), String.t()} | {:error, term()}
  def goto(session_id, name) when is_binary(name) and byte_size(name) > 0 do
    with {:ok, pid} <- get_session(session_id),
         {:ok, frame_id} <- FrameStack.goto_checkpoint(pid, name) do
      message = "Restored to checkpoint '#{name}' (Frame #{frame_id})"
      {:ok, frame_id, message}
    end
  end

  def goto(_session_id, _name), do: {:error, :invalid_name}

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Returns the current stack size for a session.

  ## Examples

      iex> StackMode.size("conv-123")
      {:ok, 5}

  """
  @spec size(session_id()) :: {:ok, non_neg_integer()} | {:error, term()}
  def size(session_id) do
    with {:ok, pid} <- get_session(session_id) do
      FrameStack.stack_size(pid)
    end
  end

  @doc """
  Returns all checkpoints for a session.

  ## Examples

      iex> StackMode.checkpoints("conv-123")
      {:ok, %{"milestone-1" => 3, "before-refactor" => 7}}

  """
  @spec checkpoints(session_id()) :: {:ok, map()} | {:error, term()}
  def checkpoints(session_id) do
    with {:ok, pid} <- get_session(session_id) do
      FrameStack.list_checkpoints(pid)
    end
  end

  @doc """
  Returns the current top frame for a session.

  ## Examples

      iex> StackMode.top("conv-123")
      {:ok, %Frame{frame_id: 5}}

      iex> StackMode.top("empty-session")
      {:ok, nil}

  """
  @spec top(session_id()) :: {:ok, Frame.t() | nil} | {:error, term()}
  def top(session_id) do
    with {:ok, pid} <- get_session(session_id) do
      FrameStack.top_frame(pid)
    end
  end

  @doc """
  Lists all active sessions.

  ## Examples

      iex> StackMode.list_sessions()
      ["session-1", "session-2"]

  """
  @spec list_sessions() :: [session_id()]
  def list_sessions do
    Supervisor.list_sessions()
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec get_session(session_id()) :: {:ok, pid()} | {:error, :session_not_found}
  defp get_session(session_id) do
    case Supervisor.whereis(session_id) do
      nil -> {:error, :session_not_found}
      pid -> {:ok, pid}
    end
  end

  @spec format_stack([Frame.t()], :summary | :full) :: String.t()
  defp format_stack([], _format) do
    "Active Stack (empty)"
  end

  defp format_stack(frames, :summary) do
    lines =
      frames
      |> Enum.map(&Frame.summary_line/1)
      |> Enum.join("\n")

    "Active Stack (#{length(frames)} frames):\n#{lines}"
  end

  defp format_stack(frames, :full) do
    details =
      frames
      |> Enum.map(&Frame.full_details/1)
      |> Enum.join("\n\n---\n\n")

    "Active Stack (#{length(frames)} frames):\n\n#{details}"
  end
end
