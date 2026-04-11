defmodule PrismaticClaude.StackConversation do
  @moduledoc """
  Stack-Based Conversation Mode for Prismatic Platform.

  Implements P0 ABSOLUTE ENFORCEMENT stack-based conversation tracking as specified
  in CLAUDE.md. Every conversation frame is immutable once created, and the active
  state is defined ONLY by the current stack.

  ## Frame Structure

  Each frame contains:
  - Frame ID (monotonically increasing)
  - User Input Summary (1-2 lines)
  - Assistant Output Summary (1-3 lines)
  - Key Assumptions
  - Key Decisions
  - Timestamp
  - Metadata

  ## Stack Control Commands

  - `/stack` - Display all frames
  - `/frame N` - Show frame N details
  - `/pop N` - Remove last N frames (DESTRUCTIVE)
  - `/fork N` - Branch from frame N (DESTRUCTIVE)
  - `/checkpoint <name>` - Mark current frame
  - `/goto <name>` - Restore to checkpoint

  ## Behavioral Rules (NON-NEGOTIABLE)

  - Frame Immutability: Once created, frames cannot be modified
  - Stack-Only Context: Active state defined ONLY by current stack
  - No Cross-Branch Merging: Never merge knowledge across branches
  - Explicit State Dependencies: Reference only active stack frames
  - Reconstruction Limits: Explain what cannot be recovered

  ## ETS Persistence

  Uses ETS tables for cross-session state persistence with automatic
  disk backup to ensure conversation continuity across restarts.

  ## Usage

      # Start the conversation stack server
      {:ok, pid} = PrismaticClaude.StackConversation.start_link([])

      # Push a new frame
      {:ok, frame} = PrismaticClaude.StackConversation.push_frame(%{
        user_input: "Implement feature X",
        assistant_output: "Created implementation with 3 modules",
        assumptions: ["Using existing patterns"],
        decisions: ["Chose GenServer approach"]
      })

      # Get the current stack
      {:ok, stack} = PrismaticClaude.StackConversation.get_stack()

      # Get a specific frame
      {:ok, frame} = PrismaticClaude.StackConversation.get_frame(5)

      # Pop last N frames
      {:ok, removed} = PrismaticClaude.StackConversation.pop(3)

      # Fork from frame N
      {:ok, branch} = PrismaticClaude.StackConversation.fork(5)

      # Create checkpoint
      :ok = PrismaticClaude.StackConversation.checkpoint("before-refactor")

      # Restore to checkpoint
      {:ok, stack} = PrismaticClaude.StackConversation.goto("before-refactor")

  """

  use GenServer

  require Logger

  # ETS table names
  @frames_table :stack_conversation_frames
  @checkpoints_table :stack_conversation_checkpoints
  @branches_table :stack_conversation_branches
  @metadata_table :stack_conversation_metadata

  # Persistence configuration
  @default_persistence_dir ".claude/stack-conversation"
  @persistence_file "stack_state.bin"
  @auto_persist_interval_ms 60_000

  # Frame limits
  @max_stack_depth 10_000
  @max_user_input_summary_lines 2
  @max_assistant_output_summary_lines 3

  # Type definitions
  @type frame_id :: non_neg_integer()
  @type branch_id :: String.t()
  @type checkpoint_name :: String.t()

  @type frame :: %{
          id: frame_id(),
          user_input_summary: String.t(),
          assistant_output_summary: String.t(),
          key_assumptions: [String.t()],
          key_decisions: [String.t()],
          created_at: DateTime.t(),
          metadata: map(),
          branch_id: branch_id(),
          parent_frame_id: frame_id() | nil
        }

  @type checkpoint :: %{
          name: checkpoint_name(),
          frame_id: frame_id(),
          branch_id: branch_id(),
          created_at: DateTime.t(),
          metadata: map()
        }

  @type branch :: %{
          id: branch_id(),
          name: String.t(),
          forked_from_frame: frame_id(),
          forked_from_branch: branch_id(),
          created_at: DateTime.t(),
          metadata: map()
        }

  @type state :: %{
          current_branch_id: branch_id(),
          next_frame_id: frame_id(),
          persistence_dir: String.t(),
          auto_persist_timer: reference() | nil,
          initialized_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the StackConversation GenServer.

  ## Options

  - `:persistence_dir` - Directory for state persistence (default: ".claude/stack-conversation")
  - `:auto_persist` - Enable automatic persistence (default: true)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Pushes a new frame onto the stack.

  The frame is immutable once created. User input and assistant output
  summaries are automatically truncated to comply with line limits.

  ## Parameters

  - `frame_data` - Map containing:
    - `:user_input` - User input summary (1-2 lines)
    - `:assistant_output` - Assistant output summary (1-3 lines)
    - `:assumptions` - List of key assumptions (optional)
    - `:decisions` - List of key decisions (optional)
    - `:metadata` - Additional metadata (optional)

  ## Returns

  - `{:ok, frame}` - The created frame
  - `{:error, reason}` - If creation fails

  ## Examples

      iex> StackConversation.push_frame(%{
      ...>   user_input: "Create a new module",
      ...>   assistant_output: "Created MyModule with functions",
      ...>   assumptions: ["Following existing patterns"],
      ...>   decisions: ["Using GenServer"]
      ...> })
      {:ok, %{id: 1, ...}}

  """
  @spec push_frame(map()) :: {:ok, frame()} | {:error, term()}
  def push_frame(frame_data) do
    GenServer.call(__MODULE__, {:push_frame, frame_data}, 15_000)
  end

  @doc """
  Returns the current conversation stack for the active branch.

  Frames are returned in chronological order (oldest first).

  ## Returns

  - `{:ok, [frame]}` - List of frames in current stack
  - `{:error, reason}` - If retrieval fails

  """
  @spec get_stack() :: {:ok, [frame()]} | {:error, term()}
  def get_stack do
    GenServer.call(__MODULE__, :get_stack, 15_000)
  end

  @doc """
  Returns a specific frame by ID.

  Only returns frames from the active branch.

  ## Parameters

  - `frame_id` - The frame ID to retrieve

  ## Returns

  - `{:ok, frame}` - The requested frame
  - `{:error, :not_found}` - If frame doesn't exist in active branch
  - `{:error, :popped}` - If frame was removed via pop operation

  """
  @spec get_frame(frame_id()) :: {:ok, frame()} | {:error, :not_found | :popped | term()}
  def get_frame(frame_id) do
    GenServer.call(__MODULE__, {:get_frame, frame_id}, 15_000)
  end

  @doc """
  Removes the last N frames from the stack.

  DESTRUCTIVE OPERATION - removed frames cannot be recovered unless
  a checkpoint was created.

  ## Parameters

  - `count` - Number of frames to remove (default: 1)

  ## Returns

  - `{:ok, [frame]}` - List of removed frames
  - `{:error, :insufficient_frames}` - If stack has fewer than N frames
  - `{:error, :cannot_pop_frame_zero}` - Cannot remove frame 0

  """
  @spec pop(non_neg_integer()) :: {:ok, [frame()]} | {:error, term()}
  def pop(count \\ 1) do
    GenServer.call(__MODULE__, {:pop, count}, 15_000)
  end

  @doc """
  Creates a new branch from frame N.

  DESTRUCTIVE OPERATION - creates a new branch and switches to it.
  The original branch remains unchanged but is no longer active.

  ## Parameters

  - `frame_id` - The frame ID to fork from
  - `branch_name` - Optional name for the new branch

  ## Returns

  - `{:ok, branch}` - The created branch
  - `{:error, :frame_not_found}` - If frame doesn't exist
  - `{:error, reason}` - Other errors

  """
  @spec fork(frame_id(), String.t() | nil) :: {:ok, branch()} | {:error, term()}
  def fork(frame_id, branch_name \\ nil) do
    GenServer.call(__MODULE__, {:fork, frame_id, branch_name}, 15_000)
  end

  @doc """
  Creates a checkpoint at the current frame.

  Checkpoints allow returning to a specific point in conversation history.

  ## Parameters

  - `name` - Unique checkpoint name
  - `metadata` - Optional metadata for the checkpoint

  ## Returns

  - `:ok` - Checkpoint created successfully
  - `{:error, :checkpoint_exists}` - Checkpoint with name already exists
  - `{:error, :empty_stack}` - No frames to checkpoint

  """
  @spec checkpoint(checkpoint_name(), map()) :: :ok | {:error, term()}
  def checkpoint(name, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:checkpoint, name, metadata}, 15_000)
  end

  @doc """
  Restores the stack to a named checkpoint.

  This switches to the branch and frame where the checkpoint was created.

  ## Parameters

  - `name` - The checkpoint name to restore

  ## Returns

  - `{:ok, stack}` - The restored stack
  - `{:error, :checkpoint_not_found}` - Checkpoint doesn't exist

  """
  @spec goto(checkpoint_name()) :: {:ok, [frame()]} | {:error, term()}
  def goto(name) do
    GenServer.call(__MODULE__, {:goto, name}, 15_000)
  end

  @doc """
  Lists all checkpoints.

  ## Returns

  - `{:ok, [checkpoint]}` - List of all checkpoints

  """
  @spec list_checkpoints() :: {:ok, [checkpoint()]}
  def list_checkpoints do
    GenServer.call(__MODULE__, :list_checkpoints, 15_000)
  end

  @doc """
  Lists all branches.

  ## Returns

  - `{:ok, [branch]}` - List of all branches

  """
  @spec list_branches() :: {:ok, [branch()]}
  def list_branches do
    GenServer.call(__MODULE__, :list_branches, 15_000)
  end

  @doc """
  Switches to a different branch.

  ## Parameters

  - `branch_id` - The branch ID to switch to

  ## Returns

  - `{:ok, stack}` - The stack for the new branch
  - `{:error, :branch_not_found}` - Branch doesn't exist

  """
  @spec switch_branch(branch_id()) :: {:ok, [frame()]} | {:error, term()}
  def switch_branch(branch_id) do
    GenServer.call(__MODULE__, {:switch_branch, branch_id}, 15_000)
  end

  @doc """
  Returns current status information.

  ## Returns

  Map containing:
  - `:current_branch_id` - Active branch ID
  - `:stack_depth` - Number of frames in current stack
  - `:total_frames` - Total frames across all branches
  - `:total_branches` - Number of branches
  - `:total_checkpoints` - Number of checkpoints
  - `:initialized_at` - When the server was started

  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  @doc """
  Forces immediate persistence of state to disk.

  ## Returns

  - `:ok` - State persisted successfully
  - `{:error, reason}` - Persistence failed

  """
  @spec persist() :: :ok | {:error, term()}
  def persist do
    GenServer.call(__MODULE__, :persist, 15_000)
  end

  @doc """
  Formats the stack for display.

  Returns a human-readable representation of all frames.

  ## Options

  - `:format` - Output format (`:text` or `:markdown`, default: `:text`)
  - `:include_metadata` - Include frame metadata (default: false)

  """
  @spec format_stack(keyword()) :: String.t()
  def format_stack(opts \\ []) do
    GenServer.call(__MODULE__, {:format_stack, opts}, 15_000)
  end

  @doc """
  Formats a single frame for display.

  ## Parameters

  - `frame_id` - The frame ID to format
  - `opts` - Formatting options

  """
  @spec format_frame(frame_id(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def format_frame(frame_id, opts \\ []) do
    GenServer.call(__MODULE__, {:format_frame, frame_id, opts}, 15_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(keyword()) :: {:ok, state()}
  def init(opts) do
    persistence_dir = Keyword.get(opts, :persistence_dir, get_config(:persistence_dir, @default_persistence_dir))
    auto_persist = Keyword.get(opts, :auto_persist, true)

    # Ensure persistence directory exists
    full_dir = Path.join(File.cwd!(), persistence_dir)
    File.mkdir_p!(full_dir)

    # Initialize ETS tables
    init_ets_tables()

    # Try to restore state from disk
    restore_state_from_disk(full_dir)

    # Ensure main branch exists
    ensure_main_branch()

    # Schedule auto-persistence if enabled
    timer_ref =
      if auto_persist do
        schedule_auto_persist()
      end

    state = %{
      current_branch_id: get_current_branch_id(),
      next_frame_id: get_next_frame_id(),
      persistence_dir: full_dir,
      auto_persist_timer: timer_ref,
      initialized_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("[StackConversation] Initialized with #{count_frames()} frames, #{count_branches()} branches")

    {:ok, state}
  end

  @impl GenServer
  @spec handle_call(term(), GenServer.from(), state()) :: {:reply, term(), state()}
  def handle_call({:push_frame, frame_data}, _from, state) do
    case do_push_frame(frame_data, state) do
      {:ok, frame, new_state} ->
        {:reply, {:ok, frame}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:get_stack, _from, state) do
    frames = get_branch_frames(state.current_branch_id)
    {:reply, {:ok, frames}, state}
  end

  def handle_call({:get_frame, frame_id}, _from, state) do
    case lookup_frame(frame_id, state.current_branch_id) do
      {:ok, frame} ->
        {:reply, {:ok, frame}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:pop, count}, _from, state) do
    case do_pop(count, state) do
      {:ok, removed, new_state} ->
        {:reply, {:ok, removed}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:fork, frame_id, branch_name}, _from, state) do
    case do_fork(frame_id, branch_name, state) do
      {:ok, branch, new_state} ->
        {:reply, {:ok, branch}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:checkpoint, name, metadata}, _from, state) do
    case do_checkpoint(name, metadata, state) do
      :ok ->
        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:goto, name}, _from, state) do
    case do_goto(name, state) do
      {:ok, stack, new_state} ->
        {:reply, {:ok, stack}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:list_checkpoints, _from, state) do
    checkpoints = :ets.tab2list(@checkpoints_table) |> Enum.map(&elem(&1, 1))
    {:reply, {:ok, checkpoints}, state}
  end

  def handle_call(:list_branches, _from, state) do
    branches = :ets.tab2list(@branches_table) |> Enum.map(&elem(&1, 1))
    {:reply, {:ok, branches}, state}
  end

  def handle_call({:switch_branch, branch_id}, _from, state) do
    case do_switch_branch(branch_id, state) do
      {:ok, stack, new_state} ->
        {:reply, {:ok, stack}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:status, _from, state) do
    status = %{
      current_branch_id: state.current_branch_id,
      stack_depth: length(get_branch_frames(state.current_branch_id)),
      total_frames: count_frames(),
      total_branches: count_branches(),
      total_checkpoints: count_checkpoints(),
      initialized_at: state.initialized_at,
      persistence_dir: state.persistence_dir,
      next_frame_id: state.next_frame_id
    }

    {:reply, status, state}
  end

  def handle_call(:persist, _from, state) do
    result = do_persist(state)
    {:reply, result, state}
  end

  def handle_call({:format_stack, opts}, _from, state) do
    frames = get_branch_frames(state.current_branch_id)
    formatted = format_frames(frames, opts)
    {:reply, formatted, state}
  end

  def handle_call({:format_frame, frame_id, opts}, _from, state) do
    case lookup_frame(frame_id, state.current_branch_id) do
      {:ok, frame} ->
        formatted = format_single_frame(frame, opts)
        {:reply, {:ok, formatted}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  @spec handle_info(term(), state()) :: {:noreply, state()}
  def handle_info(:auto_persist, state) do
    _ = do_persist(state)
    timer_ref = schedule_auto_persist()
    {:noreply, %{state | auto_persist_timer: timer_ref}}
  end

  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl GenServer
  @spec terminate(term(), state()) :: :ok
  def terminate(reason, state) do
    Logger.info("[StackConversation] Terminating: #{inspect(reason)}")
    _ = do_persist(state)
    :ok
  end

  # ============================================================================
  # Private Functions - Frame Operations
  # ============================================================================

  defp do_push_frame(frame_data, state) do
    current_frames = get_branch_frames(state.current_branch_id)

    if length(current_frames) >= @max_stack_depth do
      {:error, :stack_depth_exceeded}
    else
      frame_id = state.next_frame_id

      parent_frame_id =
        case current_frames do
          [] -> nil
          frames -> List.last(frames).id
        end

      frame = %{
        id: frame_id,
        user_input_summary: truncate_summary(Map.get(frame_data, :user_input, ""), @max_user_input_summary_lines),
        assistant_output_summary:
          truncate_summary(Map.get(frame_data, :assistant_output, ""), @max_assistant_output_summary_lines),
        key_assumptions: Map.get(frame_data, :assumptions, []),
        key_decisions: Map.get(frame_data, :decisions, []),
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: Map.get(frame_data, :metadata, %{}),
        branch_id: state.current_branch_id,
        parent_frame_id: parent_frame_id
      }

      :ets.insert(@frames_table, {{state.current_branch_id, frame_id}, frame})
      update_metadata(:next_frame_id, frame_id + 1)

      Logger.debug("[StackConversation] Pushed frame #{frame_id} to branch #{state.current_branch_id}")

      emit_telemetry(:frame_pushed, %{frame_id: frame_id}, %{branch_id: state.current_branch_id})

      {:ok, frame, %{state | next_frame_id: frame_id + 1}}
    end
  end

  defp do_pop(count, _state) when count < 1 do
    {:error, :invalid_count}
  end

  defp do_pop(count, state) do
    frames = get_branch_frames(state.current_branch_id)

    cond do
      Enum.empty?(frames) ->
        {:error, :empty_stack}

      count > length(frames) ->
        {:error, :insufficient_frames}

      count == length(frames) ->
        {:error, :cannot_pop_all_frames}

      true ->
        # Pop from the end (most recent frames)
        {_to_keep, to_remove} = Enum.split(frames, length(frames) - count)

        # Remove frames from ETS
        Enum.each(to_remove, fn frame ->
          :ets.delete(@frames_table, {state.current_branch_id, frame.id})
        end)

        Logger.info("[StackConversation] Popped #{count} frames from branch #{state.current_branch_id}")

        emit_telemetry(:frames_popped, %{count: count}, %{branch_id: state.current_branch_id})

        {:ok, to_remove, state}
    end
  end

  defp do_fork(frame_id, branch_name, state) do
    case lookup_frame(frame_id, state.current_branch_id) do
      {:ok, _frame} ->
        branch_id = generate_branch_id()
        name = branch_name || "branch-#{branch_id}"

        branch = %{
          id: branch_id,
          name: name,
          forked_from_frame: frame_id,
          forked_from_branch: state.current_branch_id,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{}
        }

        # Insert branch record
        :ets.insert(@branches_table, {branch_id, branch})

        # Copy frames up to and including fork point to new branch
        frames_to_copy =
          get_branch_frames(state.current_branch_id)
          |> Enum.filter(fn f -> f.id <= frame_id end)

        Enum.each(frames_to_copy, fn frame ->
          new_frame = %{frame | branch_id: branch_id}
          :ets.insert(@frames_table, {{branch_id, frame.id}, new_frame})
        end)

        # Update current branch
        update_metadata(:current_branch_id, branch_id)

        Logger.info("[StackConversation] Forked branch #{branch_id} from frame #{frame_id}")

        emit_telemetry(:branch_forked, %{}, %{
          new_branch_id: branch_id,
          from_branch_id: state.current_branch_id,
          from_frame_id: frame_id
        })

        {:ok, branch, %{state | current_branch_id: branch_id}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_checkpoint(name, metadata, state) do
    # Check if checkpoint already exists
    case :ets.lookup(@checkpoints_table, name) do
      [{^name, _}] ->
        {:error, :checkpoint_exists}

      [] ->
        frames = get_branch_frames(state.current_branch_id)

        if Enum.empty?(frames) do
          {:error, :empty_stack}
        else
          current_frame = List.last(frames)

          checkpoint = %{
            name: name,
            frame_id: current_frame.id,
            branch_id: state.current_branch_id,
            created_at: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: metadata
          }

          :ets.insert(@checkpoints_table, {name, checkpoint})

          Logger.info("[StackConversation] Created checkpoint '#{name}' at frame #{current_frame.id}")

          emit_telemetry(:checkpoint_created, %{}, %{
            name: name,
            frame_id: current_frame.id,
            branch_id: state.current_branch_id
          })

          :ok
        end
    end
  end

  defp do_goto(name, state) do
    case :ets.lookup(@checkpoints_table, name) do
      [{^name, checkpoint}] ->
        # Switch to checkpoint's branch
        new_state = %{state | current_branch_id: checkpoint.branch_id}
        update_metadata(:current_branch_id, checkpoint.branch_id)

        # Get stack up to checkpoint frame
        frames =
          get_branch_frames(checkpoint.branch_id)
          |> Enum.filter(fn f -> f.id <= checkpoint.frame_id end)

        Logger.info("[StackConversation] Restored to checkpoint '#{name}'")

        emit_telemetry(:checkpoint_restored, %{}, %{
          name: name,
          frame_id: checkpoint.frame_id,
          branch_id: checkpoint.branch_id
        })

        {:ok, frames, new_state}

      [] ->
        {:error, :checkpoint_not_found}
    end
  end

  defp do_switch_branch(branch_id, state) do
    case :ets.lookup(@branches_table, branch_id) do
      [{^branch_id, _branch}] ->
        update_metadata(:current_branch_id, branch_id)
        frames = get_branch_frames(branch_id)

        Logger.info("[StackConversation] Switched to branch #{branch_id}")

        {:ok, frames, %{state | current_branch_id: branch_id}}

      [] ->
        {:error, :branch_not_found}
    end
  end

  # ============================================================================
  # Private Functions - ETS Operations
  # ============================================================================

  defp init_ets_tables do
    # Frames table: key is {branch_id, frame_id}
    if :ets.whereis(@frames_table) == :undefined do
      :ets.new(@frames_table, [:set, :public, :named_table, {:read_concurrency, true}])
    end

    # Checkpoints table: key is checkpoint name
    if :ets.whereis(@checkpoints_table) == :undefined do
      :ets.new(@checkpoints_table, [:set, :public, :named_table, {:read_concurrency, true}])
    end

    # Branches table: key is branch_id
    if :ets.whereis(@branches_table) == :undefined do
      :ets.new(@branches_table, [:set, :public, :named_table, {:read_concurrency, true}])
    end

    # Metadata table: key is metadata key (atoms)
    if :ets.whereis(@metadata_table) == :undefined do
      :ets.new(@metadata_table, [:set, :public, :named_table, {:read_concurrency, true}])
    end

    :ok
  end

  defp ensure_main_branch do
    main_branch_id = "main"

    case :ets.lookup(@branches_table, main_branch_id) do
      [] ->
        main_branch = %{
          id: main_branch_id,
          name: "main",
          forked_from_frame: nil,
          forked_from_branch: nil,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{is_main: true}
        }

        :ets.insert(@branches_table, {main_branch_id, main_branch})
        update_metadata(:current_branch_id, main_branch_id)
        update_metadata(:next_frame_id, 0)

      _ ->
        :ok
    end
  end

  defp get_branch_frames(branch_id) do
    :ets.tab2list(@frames_table)
    |> Enum.filter(fn {{bid, _fid}, _frame} -> bid == branch_id end)
    |> Enum.map(fn {_key, frame} -> frame end)
    |> Enum.sort_by(& &1.id)
  end

  defp lookup_frame(frame_id, branch_id) do
    case :ets.lookup(@frames_table, {branch_id, frame_id}) do
      [{{^branch_id, ^frame_id}, frame}] ->
        {:ok, frame}

      [] ->
        {:error, :not_found}
    end
  end

  defp count_frames do
    :ets.info(@frames_table, :size)
  end

  defp count_branches do
    :ets.info(@branches_table, :size)
  end

  defp count_checkpoints do
    :ets.info(@checkpoints_table, :size)
  end

  defp update_metadata(key, value) do
    :ets.insert(@metadata_table, {key, value})
  end

  defp get_metadata(key, default) do
    case :ets.lookup(@metadata_table, key) do
      [{^key, value}] -> value
      [] -> default
    end
  end

  defp get_current_branch_id do
    get_metadata(:current_branch_id, "main")
  end

  defp get_next_frame_id do
    get_metadata(:next_frame_id, 0)
  end

  # ============================================================================
  # Private Functions - Persistence
  # ============================================================================

  defp do_persist(state) do
    persistence_data = %{
      frames: :ets.tab2list(@frames_table),
      checkpoints: :ets.tab2list(@checkpoints_table),
      branches: :ets.tab2list(@branches_table),
      metadata: :ets.tab2list(@metadata_table),
      persisted_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    file_path = Path.join(state.persistence_dir, @persistence_file)

    case File.write(file_path, :erlang.term_to_binary(persistence_data)) do
      :ok ->
        Logger.debug("[StackConversation] Persisted state to #{file_path}")
        :ok

      {:error, reason} ->
        Logger.error("[StackConversation] Failed to persist state: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp restore_state_from_disk(persistence_dir) do
    file_path = Path.join(persistence_dir, @persistence_file)

    case File.read(file_path) do
      {:ok, binary} ->
        data = :erlang.binary_to_term(binary, [:safe])

        # Restore frames
        Enum.each(Map.get(data, :frames, []), fn entry ->
          :ets.insert(@frames_table, entry)
        end)

        # Restore checkpoints
        Enum.each(Map.get(data, :checkpoints, []), fn entry ->
          :ets.insert(@checkpoints_table, entry)
        end)

        # Restore branches
        Enum.each(Map.get(data, :branches, []), fn entry ->
          :ets.insert(@branches_table, entry)
        end)

        # Restore metadata
        Enum.each(Map.get(data, :metadata, []), fn entry ->
          :ets.insert(@metadata_table, entry)
        end)

        Logger.info("[StackConversation] Restored state from disk")
        :ok

      {:error, :enoent} ->
        Logger.debug("[StackConversation] No persisted state found, starting fresh")
        :ok

      {:error, reason} ->
        Logger.warning("[StackConversation] Failed to restore state: #{inspect(reason)}")
        :ok
    end
  end

  defp schedule_auto_persist do
    Process.send_after(self(), :auto_persist, @auto_persist_interval_ms)
  end

  # ============================================================================
  # Private Functions - Formatting
  # ============================================================================

  defp format_frames(frames, opts) do
    format = Keyword.get(opts, :format, :text)
    include_metadata = Keyword.get(opts, :include_metadata, false)

    case format do
      :markdown -> format_frames_markdown(frames, include_metadata)
      :text -> format_frames_text(frames, include_metadata)
      _ -> format_frames_text(frames, include_metadata)
    end
  end

  defp format_frames_text(frames, include_metadata) do
    if Enum.empty?(frames) do
      "Stack is empty."
    else
      header = "=== Conversation Stack (#{length(frames)} frames) ===\n\n"

      body =
        frames
        |> Enum.map_join("\n---\n\n", fn frame ->
          format_frame_text(frame, include_metadata)
        end)

      header <> body
    end
  end

  defp format_frame_text(frame, include_metadata) do
    base = """
    Frame #{frame.id} [#{format_datetime(frame.created_at)}]
    User Input: #{frame.user_input_summary}
    Assistant Output: #{frame.assistant_output_summary}
    Assumptions: #{format_list(frame.key_assumptions)}
    Decisions: #{format_list(frame.key_decisions)}
    """

    if include_metadata and map_size(frame.metadata) > 0 do
      base <> "Metadata: #{inspect(frame.metadata)}\n"
    else
      base
    end
  end

  defp format_frames_markdown(frames, include_metadata) do
    if Enum.empty?(frames) do
      "*Stack is empty.*"
    else
      header = "## Conversation Stack (#{length(frames)} frames)\n\n"

      body =
        frames
        |> Enum.map_join("\n---\n\n", fn frame ->
          format_frame_markdown(frame, include_metadata)
        end)

      header <> body
    end
  end

  defp format_frame_markdown(frame, include_metadata) do
    base = """
    ### Frame #{frame.id}
    **Created**: #{format_datetime(frame.created_at)}

    **User Input**: #{frame.user_input_summary}

    **Assistant Output**: #{frame.assistant_output_summary}

    **Assumptions**:
    #{format_list_markdown(frame.key_assumptions)}

    **Decisions**:
    #{format_list_markdown(frame.key_decisions)}
    """

    if include_metadata and map_size(frame.metadata) > 0 do
      base <> "\n**Metadata**: `#{inspect(frame.metadata)}`\n"
    else
      base
    end
  end

  defp format_single_frame(frame, opts) do
    format = Keyword.get(opts, :format, :text)
    include_metadata = Keyword.get(opts, :include_metadata, false)

    case format do
      :markdown -> format_frame_markdown(frame, include_metadata)
      :text -> format_frame_text(frame, include_metadata)
      _ -> format_frame_text(frame, include_metadata)
    end
  end

  defp format_list([]), do: "(none)"
  defp format_list(items), do: Enum.join(items, "; ")

  defp format_list_markdown([]), do: "- (none)"

  defp format_list_markdown(items) do
    items
    |> Enum.map_join("\n", fn item -> "- #{item}" end)
  end

  defp format_datetime(dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp truncate_summary(text, max_lines) when is_binary(text) do
    lines = String.split(text, "\n", trim: true)

    if length(lines) > max_lines do
      lines
      |> Enum.take(max_lines)
      |> Enum.join("\n")
      |> Kernel.<>(" [truncated]")
    else
      Enum.join(lines, "\n")
    end
  end

  defp truncate_summary(text, _max_lines), do: inspect(text)

  defp generate_branch_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp get_config(key, default) do
    Application.get_env(:prismatic_claude, :stack_conversation, [])
    |> Keyword.get(key, default)
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_claude, :stack_conversation, event],
      Map.merge(%{timestamp: System.system_time(:millisecond)}, measurements),
      metadata
    )
  end
end
