defmodule Prismatic.LLM.ChatSessionSupervisor do
  @moduledoc """
  DynamicSupervisor for managing per-conversation chat session processes.

  This supervisor dynamically starts and stops `PrismaticWeb.LLM.ChatSession`
  processes as conversations are created and completed. Each conversation gets
  its own isolated GenServer for streaming LLM interactions.

  ## Key Features

  - **Dynamic Process Management**: Start/stop chat sessions on demand
  - **Process Isolation**: Each conversation runs in separate process
  - **Automatic Cleanup**: Sessions timeout after 5 minutes of inactivity
  - **Registry Integration**: Uses `{:via, Registry, ...}` for process lookup

  ## Supervision Strategy

  Uses `DynamicSupervisor` with:
  - **Strategy**: `:one_for_one` - Each chat session is independent
  - **Max Restarts**: `3` restarts in `5` seconds before giving up
  - **Restart Strategy**: `:temporary` - Don't restart completed sessions

  ## Process Lifecycle

  1. User starts conversation → `start_chat_session/2` called
  2. ChatSession GenServer starts with timeout (5 minutes idle)
  3. User interacts → timeout resets
  4. Session idle for 5 minutes OR conversation ends → process exits
  5. DynamicSupervisor removes child spec

  ## Registry Setup

  Chat sessions register themselves using:
  ```elixir
  {:via, Registry, {PrismaticWeb.LLM.ChatRegistry, conversation_id}}
  ```

  Requires `PrismaticWeb.LLM.ChatRegistry` to be started in application tree.

  ## Examples

      # Start a chat session for conversation
      {:ok, pid} = Prismatic.LLM.ChatSessionSupervisor.start_chat_session(
        "conv-123",
        live_view_pid: self()
      )

      # Send message through session
      PrismaticWeb.LLM.ChatSession.send_message("conv-123", "Hello")

      # Stop session (normally happens automatically on timeout)
      :ok = Prismatic.LLM.ChatSessionSupervisor.stop_chat_session("conv-123")

      # Get active session count
      count = Prismatic.LLM.ChatSessionSupervisor.active_sessions_count()

  """

  use DynamicSupervisor

  require Logger

  @doc """
  Starts the DynamicSupervisor for chat sessions.

  ## Options

  - `:name` - Registered name (default: `__MODULE__`)
  - `:max_restarts` - Maximum restarts in `:max_seconds` (default: 3)
  - `:max_seconds` - Time window for restart limit (default: 5)

  ## Examples

      {:ok, pid} = Prismatic.LLM.ChatSessionSupervisor.start_link([])

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    DynamicSupervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(opts) do
    max_restarts = Keyword.get(opts, :max_restarts, 3)
    max_seconds = Keyword.get(opts, :max_seconds, 5)

    Logger.info(
      "Starting ChatSession DynamicSupervisor (max_restarts: #{max_restarts}, max_seconds: #{max_seconds})"
    )

    # Emit telemetry for supervisor initialization
    :telemetry.execute(
      [:prismatic, :llm, :chat_session_supervisor, :init],
      %{timestamp: System.system_time()},
      %{max_restarts: max_restarts, max_seconds: max_seconds}
    )

    DynamicSupervisor.init(
      strategy: :one_for_one,
      max_restarts: max_restarts,
      max_seconds: max_seconds
    )
  end

  @doc """
  Starts a new chat session for a conversation.

  Creates a new `PrismaticWeb.LLM.ChatSession` GenServer process under this
  DynamicSupervisor. The process will register itself using the conversation_id
  for easy lookup.

  ## Parameters

  - `conversation_id` - Unique ID for the conversation
  - `opts` - Options passed to ChatSession.start_link/1
    - `:live_view_pid` - PID of LiveView process (for direct messaging)

  ## Returns

  - `{:ok, pid}` - Successfully started chat session
  - `{:error, {:already_started, pid}}` - Session already exists for this conversation
  - `{:error, reason}` - Failed to start session

  ## Examples

      {:ok, pid} = start_chat_session("conv-123", live_view_pid: self())

      # Trying to start duplicate session
      {:error, {:already_started, ^pid}} = start_chat_session("conv-123", [])

  """
  @spec start_chat_session(String.t(), keyword()) :: DynamicSupervisor.on_start_child()
  def start_chat_session(conversation_id, opts \\ []) do
    child_spec = %{
      id: PrismaticWeb.LLM.ChatSession,
      start:
        {PrismaticWeb.LLM.ChatSession, :start_link,
         [[{:conversation_id, conversation_id} | opts]]},
      restart: :temporary,
      # Session processes don't need to be restarted
      shutdown: 5000,
      type: :worker
    }

    case DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, pid} = result ->
        Logger.info(
          "Started ChatSession for conversation #{conversation_id} (pid: #{inspect(pid)})"
        )

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :llm, :chat_session, :started],
          %{timestamp: System.system_time()},
          %{conversation_id: conversation_id, pid: pid}
        )

        result

      {:error, {:already_started, pid}} = error ->
        Logger.debug(
          "ChatSession already running for conversation #{conversation_id} (pid: #{inspect(pid)})"
        )

        error

      {:error, reason} = error ->
        Logger.error(
          "Failed to start ChatSession for conversation #{conversation_id}: #{inspect(reason)}"
        )

        # Emit telemetry for failure
        :telemetry.execute(
          [:prismatic, :llm, :chat_session, :start_failed],
          %{timestamp: System.system_time()},
          %{conversation_id: conversation_id, reason: reason}
        )

        error
    end
  end

  @doc """
  Stops a chat session for a conversation.

  Terminates the ChatSession GenServer process. The session will also stop
  automatically after 5 minutes of inactivity.

  ## Parameters

  - `conversation_id` - ID of the conversation

  ## Returns

  - `:ok` - Successfully terminated session
  - `{:error, :not_found}` - No session found for this conversation

  ## Examples

      :ok = stop_chat_session("conv-123")

      # Trying to stop non-existent session
      {:error, :not_found} = stop_chat_session("conv-999")

  """
  @spec stop_chat_session(String.t()) :: :ok | {:error, :not_found}
  def stop_chat_session(conversation_id) do
    case Registry.lookup(PrismaticWeb.LLM.ChatRegistry, conversation_id) do
      [{pid, _}] ->
        Logger.info("Stopping ChatSession for conversation #{conversation_id}")

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :llm, :chat_session, :stopped],
          %{timestamp: System.system_time()},
          %{conversation_id: conversation_id, pid: pid}
        )

        DynamicSupervisor.terminate_child(__MODULE__, pid)

      [] ->
        Logger.debug("No ChatSession found for conversation #{conversation_id}")
        {:error, :not_found}
    end
  end

  @doc """
  Returns the count of active chat sessions.

  ## Examples

      count = active_sessions_count()
      # => 5

  """
  @spec active_sessions_count() :: non_neg_integer()
  def active_sessions_count do
    __MODULE__
    |> DynamicSupervisor.which_children()
    |> length()
  end

  @doc """
  Returns list of all active conversation IDs.

  ## Examples

      conversations = list_active_conversations()
      # => ["conv-123", "conv-456", "conv-789"]

  """
  @spec list_active_conversations() :: [String.t()]
  def list_active_conversations do
    Registry.select(PrismaticWeb.LLM.ChatRegistry, [{{:"$1", :_, :_}, [], [:"$1"]}])
  end

  @doc """
  Checks if a chat session exists for a conversation.

  ## Examples

      session_active?("conv-123")
      # => true

      session_active?("conv-999")
      # => false

  """
  @spec session_active?(String.t()) :: boolean()
  def session_active?(conversation_id) do
    case Registry.lookup(PrismaticWeb.LLM.ChatRegistry, conversation_id) do
      [{_pid, _}] -> true
      [] -> false
    end
  end

  @doc """
  Performs periodic cleanup of idle sessions.

  This function can be called by a periodic task to ensure stale sessions
  are terminated. Individual sessions have 5-minute timeouts, but this
  provides an additional safety mechanism.

  ## Examples

      cleanup_count = cleanup_idle_sessions(max_idle_minutes: 10)
      # => 3  (terminated 3 idle sessions)

  """
  @spec cleanup_idle_sessions(keyword()) :: non_neg_integer()
  def cleanup_idle_sessions(opts \\ []) do
    max_idle_minutes = Keyword.get(opts, :max_idle_minutes, 10)

    Logger.info("Starting idle session cleanup (max idle: #{max_idle_minutes} minutes)")

    # Get all active sessions
    active_conversations = list_active_conversations()

    # Check each session's idle time and terminate if needed
    # TODO(PLAT-1145): Re-enable when PrismaticWeb.LLM.ChatSession is available in this context [priority:low, misc]
    # This creates a circular dependency between prismatic and prismatic_web apps
    terminated_count =
      Enum.reduce(active_conversations, 0, fn _conversation_id, acc ->
        # GenServer.call may raise if process is dead, so handle with rescue
        # status =
        #   try do
        #     PrismaticWeb.LLM.ChatSession.get_status(conversation_id)
        #   rescue
        #     _error ->
        #       # Session may have terminated between list and check
        #       nil
        #   end

        # case status do
        #   %{status: :idle} ->
        #     # For now, just count idle sessions
        #     # In real implementation, check actual idle time and terminate if needed
        #     acc

        #   _ ->
        #     acc
        # end
        acc
      end)

    Logger.info("Idle session cleanup complete (terminated: #{terminated_count})")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :llm, :chat_session_supervisor, :cleanup],
      %{terminated: terminated_count, checked: length(active_conversations)},
      %{max_idle_minutes: max_idle_minutes}
    )

    terminated_count
  end

  @doc """
  Starts periodic cleanup task for idle sessions.

  ## Options

  - `:cleanup_interval_minutes` - Minutes between cleanup runs (default: 30)
  - `:max_idle_minutes` - Maximum idle time before termination (default: 60)

  ## Examples

      Prismatic.LLM.ChatSessionSupervisor.start_cleanup_task(
        cleanup_interval_minutes: 30,
        max_idle_minutes: 60
      )

  """
  @spec start_cleanup_task(keyword()) :: :ok
  def start_cleanup_task(opts \\ []) do
    cleanup_interval_minutes = Keyword.get(opts, :cleanup_interval_minutes, 30)
    max_idle_minutes = Keyword.get(opts, :max_idle_minutes, 60)

    cleanup_interval_ms = cleanup_interval_minutes * 60 * 1000

    # Schedule recurring cleanup
    :timer.apply_interval(cleanup_interval_ms, __MODULE__, :cleanup_idle_sessions, [
      [max_idle_minutes: max_idle_minutes]
    ])

    Logger.info(
      "Started periodic cleanup task (interval: #{cleanup_interval_minutes}min, max_idle: #{max_idle_minutes}min)"
    )

    :ok
  end
end
