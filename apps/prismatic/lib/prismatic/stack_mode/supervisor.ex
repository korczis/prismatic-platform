defmodule Prismatic.StackMode.Supervisor do
  @moduledoc """
  DynamicSupervisor for managing per-session FrameStack processes.

  Each conversation session gets its own FrameStack GenServer, supervised
  by this DynamicSupervisor. This provides:

  - **Process Isolation**: Each session's stack is independent
  - **Fault Tolerance**: Crashed stacks are restarted automatically
  - **Resource Management**: Easy listing and cleanup of active sessions

  ## Authority Level

  COSMIC CLEARANCE - Core infrastructure for Stack-Based Conversation Mode.

  ## Examples

      iex> {:ok, pid} = Supervisor.start_frame_stack("session-123")
      iex> Supervisor.list_sessions()
      ["session-123"]
      iex> Supervisor.stop_frame_stack("session-123")
      :ok

  """

  use DynamicSupervisor
  require Logger

  alias Prismatic.StackMode.FrameStack

  @vsn "1.0.0"

  @type session_id :: String.t()

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the StackMode Supervisor.

  This should be added to the application supervision tree.

  ## Options

  - `:name` - Process name (default: `Prismatic.StackMode.Supervisor`)

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    DynamicSupervisor.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts a new FrameStack process for the given session.

  If a FrameStack already exists for this session, returns the existing pid.

  ## Parameters

  - `session_id` - Unique identifier for the conversation session
  - `opts` - Optional keyword list:
    - `:supervisor` - The supervisor to use (default: `__MODULE__`)

  ## Returns

  - `{:ok, pid}` - The FrameStack process pid
  - `{:error, reason}` - On failure

  ## Examples

      iex> Supervisor.start_frame_stack("session-123")
      {:ok, #PID<0.123.0>}

      iex> Supervisor.start_frame_stack("session-123")  # Already exists
      {:ok, #PID<0.123.0>}

  """
  @spec start_frame_stack(session_id(), keyword()) :: {:ok, pid()} | {:error, term()}
  def start_frame_stack(session_id, opts \\ []) do
    supervisor = Keyword.get(opts, :supervisor, __MODULE__)

    # Check if already exists
    case whereis(session_id) do
      nil ->
        child_spec = {
          FrameStack,
          session_id: session_id, name: via_tuple(session_id)
        }

        case DynamicSupervisor.start_child(supervisor, child_spec) do
          {:ok, pid} ->
            Logger.info("[StackMode.Supervisor] Started FrameStack for session: #{session_id}")

            :telemetry.execute(
              [:prismatic, :stack_mode, :supervisor, :session_started],
              %{count: 1},
              %{session_id: session_id}
            )

            {:ok, pid}

          {:error, {:already_started, pid}} ->
            {:ok, pid}

          {:error, reason} = error ->
            Logger.error(
              "[StackMode.Supervisor] Failed to start FrameStack for #{session_id}: #{inspect(reason)}"
            )

            error
        end

      pid ->
        {:ok, pid}
    end
  end

  @doc """
  Stops the FrameStack process for the given session.

  ## Parameters

  - `session_id` - The session identifier
  - `opts` - Optional keyword list:
    - `:supervisor` - The supervisor to use (default: `__MODULE__`)

  ## Returns

  - `:ok` - On successful termination
  - `{:error, :not_found}` - If no FrameStack exists for this session

  ## Examples

      iex> Supervisor.stop_frame_stack("session-123")
      :ok

  """
  @spec stop_frame_stack(session_id(), keyword()) :: :ok | {:error, :not_found}
  def stop_frame_stack(session_id, opts \\ []) do
    supervisor = Keyword.get(opts, :supervisor, __MODULE__)

    case whereis(session_id) do
      nil ->
        {:error, :not_found}

      pid ->
        case DynamicSupervisor.terminate_child(supervisor, pid) do
          :ok ->
            Logger.info("[StackMode.Supervisor] Stopped FrameStack for session: #{session_id}")

            :telemetry.execute(
              [:prismatic, :stack_mode, :supervisor, :session_stopped],
              %{count: 1},
              %{session_id: session_id}
            )

            :ok

          {:error, reason} ->
            Logger.warning(
              "[StackMode.Supervisor] Failed to stop FrameStack for #{session_id}: #{inspect(reason)}"
            )

            {:error, reason}
        end
    end
  end

  @doc """
  Looks up the FrameStack process for a session.

  ## Parameters

  - `session_id` - The session identifier

  ## Returns

  - `pid` - The process pid if found
  - `nil` - If no FrameStack exists for this session

  ## Examples

      iex> Supervisor.whereis("session-123")
      #PID<0.123.0>

      iex> Supervisor.whereis("nonexistent")
      nil

  """
  @spec whereis(session_id()) :: pid() | nil
  def whereis(session_id) do
    case Registry.lookup(Prismatic.StackMode.Registry, session_id) do
      [{pid, _}] -> pid
      [] -> nil
    end
  end

  @doc """
  Returns the FrameStack process for a session, starting one if needed.

  This is the recommended way to get a FrameStack for a session - it handles
  both the case where one exists and where one needs to be created.

  ## Parameters

  - `session_id` - The session identifier

  ## Returns

  - `{:ok, pid}` - The FrameStack process pid

  ## Examples

      iex> Supervisor.get_or_start("session-123")
      {:ok, #PID<0.123.0>}

  """
  @spec get_or_start(session_id()) :: {:ok, pid()} | {:error, term()}
  def get_or_start(session_id) do
    case whereis(session_id) do
      nil -> start_frame_stack(session_id)
      pid -> {:ok, pid}
    end
  end

  @doc """
  Lists all active session IDs.

  ## Returns

  - List of session IDs with active FrameStack processes

  ## Examples

      iex> Supervisor.list_sessions()
      ["session-1", "session-2", "session-3"]

  """
  @spec list_sessions() :: [session_id()]
  def list_sessions do
    Registry.select(Prismatic.StackMode.Registry, [{{:"$1", :_, :_}, [], [:"$1"]}])
  end

  @doc """
  Returns the count of active sessions.

  ## Examples

      iex> Supervisor.session_count()
      5

  """
  @spec session_count() :: non_neg_integer()
  def session_count do
    length(list_sessions())
  end

  @doc """
  Stops all FrameStack processes.

  **WARNING**: This will terminate all active conversation stacks.
  Use with caution.

  ## Returns

  - `{:ok, count}` - Number of sessions stopped

  """
  @spec stop_all(keyword()) :: {:ok, non_neg_integer()}
  def stop_all(opts \\ []) do
    supervisor = Keyword.get(opts, :supervisor, __MODULE__)
    sessions = list_sessions()

    Enum.each(sessions, fn session_id ->
      stop_frame_stack(session_id, supervisor: supervisor)
    end)

    Logger.warning("[StackMode.Supervisor] Stopped all #{length(sessions)} sessions")

    :telemetry.execute(
      [:prismatic, :stack_mode, :supervisor, :all_stopped],
      %{count: length(sessions)},
      %{}
    )

    {:ok, length(sessions)}
  end

  # ============================================================================
  # Registry Helper
  # ============================================================================

  @doc """
  Returns the via tuple for process registration.

  ## Examples

      iex> Supervisor.via_tuple("session-123")
      {:via, Registry, {Prismatic.StackMode.Registry, "session-123"}}

  """
  @spec via_tuple(session_id()) :: {:via, Registry, {atom(), session_id()}}
  def via_tuple(session_id) do
    {:via, Registry, {Prismatic.StackMode.Registry, session_id}}
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("[StackMode.Supervisor] Starting DynamicSupervisor")

    :telemetry.execute(
      [:prismatic, :stack_mode, :supervisor, :started],
      %{count: 1},
      %{}
    )

    DynamicSupervisor.init(strategy: :one_for_one)
  end
end
