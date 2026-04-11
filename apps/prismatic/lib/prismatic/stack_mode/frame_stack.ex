defmodule Prismatic.StackMode.FrameStack do
  @moduledoc """
  GenServer managing the Active Stack of immutable frames.

  This module implements the Stack-Based Conversation Mode with all 6 control
  plane operations as mandated by the Stack-Based Conversation Policy.

  ## Control Plane Commands

  | Command | Operation | Description |
  |---------|-----------|-------------|
  | /stack | `list_frames/1` | Display all frames with summaries |
  | /frame N | `get_frame/2` | Show full details of frame N |
  | /pop N | `pop_frames/2` | Remove last N frames, revert state |
  | /fork N | `fork_from/2` | Branch from frame N, discard subsequent |
  | /checkpoint | `checkpoint/2` | Mark current frame with name |
  | /goto | `goto_checkpoint/2` | Restore to named checkpoint |

  ## State Isolation (HARD RULE)

  The stack enforces strict state isolation:
  - Frames once popped are GONE - no reconstruction
  - Forked frames are discarded - no cross-branch merging
  - Only Active Stack content is accessible

  ## Authority Level

  COSMIC CLEARANCE - Enforces epistemic clarity and auditability.

  ## Examples

      iex> {:ok, pid} = FrameStack.start_link(session_id: "session-123")
      iex> FrameStack.push_frame(pid, "User query", "Assistant response")
      {:ok, %Frame{frame_id: 0}}
      iex> FrameStack.list_frames(pid)
      {:ok, [%Frame{frame_id: 0}]}

  """

  use GenServer
  require Logger

  alias Prismatic.StackMode.Frame

  @vsn "1.0.0"

  @type session_id :: String.t()
  @type checkpoint_name :: String.t()

  @type state :: %{
          session_id: session_id(),
          frames: [Frame.t()],
          checkpoints: %{checkpoint_name() => non_neg_integer()},
          next_frame_id: non_neg_integer()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts a new FrameStack process for the given session.

  ## Options

  - `:session_id` - Required. Unique identifier for the conversation session.
  - `:name` - Optional. Process registration name.

  ## Examples

      iex> FrameStack.start_link(session_id: "session-123")
      {:ok, pid}

      iex> FrameStack.start_link(session_id: "s1", name: {:global, {:frame_stack, "s1"}})
      {:ok, pid}

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    session_id = Keyword.fetch!(opts, :session_id)
    name = Keyword.get(opts, :name)

    gen_opts = if name, do: [name: name], else: []

    GenServer.start_link(__MODULE__, session_id, gen_opts)
  end

  @doc """
  Pushes a new frame onto the stack.

  Creates an immutable frame representing a single user↔assistant exchange.

  ## Parameters

  - `server` - The FrameStack process
  - `user_summary` - 1-2 line summary of user input
  - `assistant_summary` - 1-3 line summary of assistant response
  - `opts` - Optional frame options (assumptions, decisions, bifurcation_markers)

  ## Returns

  - `{:ok, %Frame{}}` - The newly created frame
  - `{:error, reason}` - On validation failure

  ## Examples

      iex> FrameStack.push_frame(pid, "User asked X", "Explained Y")
      {:ok, %Frame{frame_id: 0}}

      iex> FrameStack.push_frame(pid, "Query", "Response", assumptions: ["A1", "A2"])
      {:ok, %Frame{frame_id: 1, assumptions: ["A1", "A2"]}}

  """
  @spec push_frame(GenServer.server(), String.t(), String.t(), keyword()) ::
          {:ok, Frame.t()} | {:error, atom()}
  def push_frame(server, user_summary, assistant_summary, opts \\ []) do
    GenServer.call(server, {:push_frame, user_summary, assistant_summary, opts}, 15_000)
  end

  @doc """
  Lists all frames in the Active Stack.

  Implements the `/stack` control plane command.

  ## Returns

  - `{:ok, [%Frame{}]}` - List of frames (oldest first)

  ## Examples

      iex> FrameStack.list_frames(pid)
      {:ok, [%Frame{frame_id: 0}, %Frame{frame_id: 1}]}

  """
  @spec list_frames(GenServer.server()) :: {:ok, [Frame.t()]}
  def list_frames(server) do
    GenServer.call(server, :list_frames, 15_000)
  end

  @doc """
  Gets a specific frame by ID.

  Implements the `/frame N` control plane command.

  ## Parameters

  - `server` - The FrameStack process
  - `frame_id` - The frame ID to retrieve

  ## Returns

  - `{:ok, %Frame{}}` - The requested frame
  - `{:error, :frame_not_found}` - If frame is not in Active Stack

  ## Examples

      iex> FrameStack.get_frame(pid, 0)
      {:ok, %Frame{frame_id: 0}}

      iex> FrameStack.get_frame(pid, 999)
      {:error, :frame_not_found}

  """
  @spec get_frame(GenServer.server(), non_neg_integer()) ::
          {:ok, Frame.t()} | {:error, :frame_not_found}
  def get_frame(server, frame_id) do
    GenServer.call(server, {:get_frame, frame_id}, 15_000)
  end

  @doc """
  Removes the last N frames from the Active Stack.

  Implements the `/pop N` control plane command.

  **STATE ISOLATION**: Popped frames are GONE. Their assumptions and decisions
  are discarded. The system continues as if they never happened.

  ## Parameters

  - `server` - The FrameStack process
  - `count` - Number of frames to remove from the top

  ## Returns

  - `{:ok, new_top_frame_id}` - The ID of the new top frame (or -1 if empty)
  - `{:error, :invalid_count}` - If count is not a positive integer

  ## Examples

      iex> FrameStack.pop_frames(pid, 2)
      {:ok, 1}  # New top is frame 1

      iex> FrameStack.pop_frames(pid, 100)  # More than stack size
      {:ok, -1}  # Stack is now empty

  """
  @spec pop_frames(GenServer.server(), pos_integer()) ::
          {:ok, integer()} | {:error, :invalid_count}
  def pop_frames(server, count) when is_integer(count) and count > 0 do
    GenServer.call(server, {:pop_frames, count}, 15_000)
  end

  def pop_frames(_server, _count), do: {:error, :invalid_count}

  @doc """
  Creates a new branch starting from the specified frame.

  Implements the `/fork N` control plane command.

  **STATE ISOLATION**: All frames after N are treated as non-existent.
  No knowledge from discarded frames is merged.

  ## Parameters

  - `server` - The FrameStack process
  - `frame_id` - The frame ID to branch from

  ## Returns

  - `{:ok, frame_id}` - The ID of the new top frame (the fork point)
  - `{:error, :frame_not_found}` - If frame_id is not in Active Stack

  ## Examples

      iex> FrameStack.fork_from(pid, 2)
      {:ok, 2}  # Frames 3, 4, ... are now gone

  """
  @spec fork_from(GenServer.server(), non_neg_integer()) ::
          {:ok, non_neg_integer()} | {:error, :frame_not_found}
  def fork_from(server, frame_id) when is_integer(frame_id) and frame_id >= 0 do
    GenServer.call(server, {:fork_from, frame_id}, 15_000)
  end

  def fork_from(_server, _frame_id), do: {:error, :invalid_frame_id}

  @doc """
  Tags the current top frame with a checkpoint name.

  Implements the `/checkpoint <name>` control plane command.

  ## Parameters

  - `server` - The FrameStack process
  - `name` - The checkpoint name (must be non-empty string)

  ## Returns

  - `{:ok, frame_id}` - The frame ID that was checkpointed
  - `{:ok, frame_id, :overwritten}` - If checkpoint name already existed
  - `{:error, :empty_stack}` - If no frames exist to checkpoint
  - `{:error, :invalid_name}` - If name is not a valid string

  ## Examples

      iex> FrameStack.checkpoint(pid, "before-refactor")
      {:ok, 5}

      iex> FrameStack.checkpoint(pid, "before-refactor")  # Same name
      {:ok, 7, :overwritten}

  """
  @spec checkpoint(GenServer.server(), checkpoint_name()) ::
          {:ok, non_neg_integer()} | {:ok, non_neg_integer(), :overwritten} | {:error, atom()}
  def checkpoint(server, name) when is_binary(name) and byte_size(name) > 0 do
    GenServer.call(server, {:checkpoint, name}, 15_000)
  end

  def checkpoint(_server, _name), do: {:error, :invalid_name}

  @doc """
  Restores the Active Stack to a named checkpoint.

  Implements the `/goto <name>` control plane command.

  **STATE ISOLATION**: Frames after the checkpoint are treated as non-existent.

  ## Parameters

  - `server` - The FrameStack process
  - `name` - The checkpoint name to restore to

  ## Returns

  - `{:ok, frame_id}` - The restored top frame ID
  - `{:error, :checkpoint_not_found}` - If checkpoint name doesn't exist

  ## Examples

      iex> FrameStack.goto_checkpoint(pid, "before-refactor")
      {:ok, 5}

      iex> FrameStack.goto_checkpoint(pid, "nonexistent")
      {:error, :checkpoint_not_found}

  """
  @spec goto_checkpoint(GenServer.server(), checkpoint_name()) ::
          {:ok, non_neg_integer()} | {:error, :checkpoint_not_found}
  def goto_checkpoint(server, name) when is_binary(name) and byte_size(name) > 0 do
    GenServer.call(server, {:goto_checkpoint, name}, 15_000)
  end

  def goto_checkpoint(_server, _name), do: {:error, :invalid_name}

  @doc """
  Returns the current stack size (number of frames).

  ## Examples

      iex> FrameStack.stack_size(pid)
      {:ok, 5}

  """
  @spec stack_size(GenServer.server()) :: {:ok, non_neg_integer()}
  def stack_size(server) do
    GenServer.call(server, :stack_size, 15_000)
  end

  @doc """
  Returns all checkpoint names and their associated frame IDs.

  ## Examples

      iex> FrameStack.list_checkpoints(pid)
      {:ok, %{"milestone-1" => 3, "before-refactor" => 7}}

  """
  @spec list_checkpoints(GenServer.server()) :: {:ok, %{checkpoint_name() => non_neg_integer()}}
  def list_checkpoints(server) do
    GenServer.call(server, :list_checkpoints, 15_000)
  end

  @doc """
  Returns the current top frame, or nil if stack is empty.

  ## Examples

      iex> FrameStack.top_frame(pid)
      {:ok, %Frame{frame_id: 5}}

      iex> FrameStack.top_frame(empty_pid)
      {:ok, nil}

  """
  @spec top_frame(GenServer.server()) :: {:ok, Frame.t() | nil}
  def top_frame(server) do
    GenServer.call(server, :top_frame, 15_000)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(session_id) do
    Logger.info("[FrameStack] Initialized for session: #{session_id}")

    :telemetry.execute(
      [:prismatic, :stack_mode, :frame_stack, :started],
      %{count: 1},
      %{session_id: session_id}
    )

    state = %{
      session_id: session_id,
      frames: [],
      checkpoints: %{},
      next_frame_id: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:push_frame, user_summary, assistant_summary, opts}, _from, state) do
    case Frame.new(state.next_frame_id, user_summary, assistant_summary, opts) do
      {:ok, frame} ->
        new_state = %{
          state
          | frames: state.frames ++ [frame],
            next_frame_id: state.next_frame_id + 1
        }

        Logger.debug(
          "[FrameStack] Pushed frame #{frame.frame_id} for session #{state.session_id}"
        )

        :telemetry.execute(
          [:prismatic, :stack_mode, :frame_stack, :frame_pushed],
          %{frame_id: frame.frame_id},
          %{session_id: state.session_id}
        )

        {:reply, {:ok, frame}, new_state}

      {:error, reason} = error ->
        Logger.warning("[FrameStack] Failed to push frame: #{reason}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:list_frames, _from, state) do
    {:reply, {:ok, state.frames}, state}
  end

  @impl true
  def handle_call({:get_frame, frame_id}, _from, state) do
    case Enum.find(state.frames, fn f -> f.frame_id == frame_id end) do
      nil ->
        Logger.debug("[FrameStack] Frame #{frame_id} not found in active stack")
        {:reply, {:error, :frame_not_found}, state}

      frame ->
        {:reply, {:ok, frame}, state}
    end
  end

  @impl true
  def handle_call({:pop_frames, count}, _from, state) do
    frames_to_keep = max(0, length(state.frames) - count)
    new_frames = Enum.take(state.frames, frames_to_keep)

    # Clean up checkpoints pointing to removed frames
    max_valid_id = if new_frames == [], do: -1, else: List.last(new_frames).frame_id

    new_checkpoints =
      state.checkpoints
      |> Enum.filter(fn {_name, fid} -> fid <= max_valid_id end)
      |> Map.new()

    new_state = %{state | frames: new_frames, checkpoints: new_checkpoints}

    Logger.info(
      "[FrameStack] Popped #{count} frames. New top: #{max_valid_id}. Session: #{state.session_id}"
    )

    :telemetry.execute(
      [:prismatic, :stack_mode, :frame_stack, :frames_popped],
      %{count: count, new_top: max_valid_id},
      %{session_id: state.session_id}
    )

    {:reply, {:ok, max_valid_id}, new_state}
  end

  @impl true
  def handle_call({:forkfrom, frame_id}, _from, state) do
    case Enum.find_index(state.frames, fn f -> f.frame_id == frame_id end) do
      nil ->
        {:reply, {:error, :frame_not_found}, state}

      index ->
        # Keep frames up to and including the fork point
        new_frames = Enum.take(state.frames, index + 1)

        # Clean up checkpoints pointing to removed frames
        new_checkpoints =
          state.checkpoints
          |> Enum.filter(fn {_name, fid} -> fid <= frame_id end)
          |> Map.new()

        new_state = %{state | frames: new_frames, checkpoints: new_checkpoints}

        Logger.info("[FrameStack] Forked from frame #{frame_id}. Session: #{state.session_id}")

        :telemetry.execute(
          [:prismatic, :stack_mode, :frame_stack, :forked],
          %{fork_point: frame_id},
          %{session_id: state.session_id}
        )

        {:reply, {:ok, frame_id}, new_state}
    end
  end

  @impl true
  def handle_call({:checkpoint, name}, _from, state) do
    case state.frames do
      [] ->
        {:reply, {:error, :empty_stack}, state}

      frames ->
        top_frame = List.last(frames)
        frame_id = top_frame.frame_id

        # Check if overwriting
        overwriting = Map.has_key?(state.checkpoints, name)

        # Update checkpoints
        new_checkpoints = Map.put(state.checkpoints, name, frame_id)

        # Add checkpoint tag to the frame
        updated_frames =
          Enum.map(frames, fn f ->
            if f.frame_id == frame_id do
              case Frame.add_checkpoint_tag(f, name) do
                {:ok, updated} -> updated
                {:error, :tag_exists} -> f
              end
            else
              f
            end
          end)

        new_state = %{state | frames: updated_frames, checkpoints: new_checkpoints}

        Logger.info(
          "[FrameStack] Checkpoint '#{name}' set at frame #{frame_id}. Session: #{state.session_id}"
        )

        :telemetry.execute(
          [:prismatic, :stack_mode, :frame_stack, :checkpoint_set],
          %{frame_id: frame_id},
          %{session_id: state.session_id, checkpoint_name: name, overwritten: overwriting}
        )

        if overwriting do
          {:reply, {:ok, frame_id, :overwritten}, new_state}
        else
          {:reply, {:ok, frame_id}, new_state}
        end
    end
  end

  @impl true
  def handle_call({:goto_checkpoint, name}, _from, state) do
    case Map.get(state.checkpoints, name) do
      nil ->
        {:reply, {:error, :checkpoint_not_found}, state}

      frame_id ->
        # Fork to the checkpoint frame
        case Enum.find_index(state.frames, fn f -> f.frame_id == frame_id end) do
          nil ->
            # Checkpoint points to a frame that no longer exists - clean it up
            new_checkpoints = Map.delete(state.checkpoints, name)
            new_state = %{state | checkpoints: new_checkpoints}
            {:reply, {:error, :checkpoint_not_found}, new_state}

          index ->
            new_frames = Enum.take(state.frames, index + 1)

            # Clean up checkpoints pointing to removed frames
            new_checkpoints =
              state.checkpoints
              |> Enum.filter(fn {_n, fid} -> fid <= frame_id end)
              |> Map.new()

            new_state = %{state | frames: new_frames, checkpoints: new_checkpoints}

            Logger.info(
              "[FrameStack] Restored to checkpoint '#{name}' (frame #{frame_id}). Session: #{state.session_id}"
            )

            :telemetry.execute(
              [:prismatic, :stack_mode, :frame_stack, :checkpoint_restored],
              %{frame_id: frame_id},
              %{session_id: state.session_id, checkpoint_name: name}
            )

            {:reply, {:ok, frame_id}, new_state}
        end
    end
  end

  @impl true
  def handle_call(:stack_size, _from, state) do
    {:reply, {:ok, length(state.frames)}, state}
  end

  @impl true
  def handle_call(:list_checkpoints, _from, state) do
    {:reply, {:ok, state.checkpoints}, state}
  end

  @impl true
  def handle_call(:top_frame, _from, state) do
    top = List.last(state.frames)
    {:reply, {:ok, top}, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info(
      "[FrameStack] Terminating for session #{state.session_id}. Reason: #{inspect(reason)}"
    )

    :telemetry.execute(
      [:prismatic, :stack_mode, :frame_stack, :stopped],
      %{frame_count: length(state.frames)},
      %{session_id: state.session_id, reason: reason}
    )

    :ok
  end

  # Hot-swap support
  @impl true
  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end
end
