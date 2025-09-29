defmodule Prismatic.LLM.ChatSessionSupervisor do
  @moduledoc """
  DynamicSupervisor for managing ChatSession processes.

  Handles:
  - Starting and stopping chat sessions
  - Session lifecycle management
  - Session registry and lookup
  - Session cleanup and timeout handling
  - Load balancing across sessions

  ## Usage

      # Start a new chat session
      {:ok, session_pid} = ChatSessionSupervisor.start_session(
        conversation_id: "conv_123",
        agent_id: "agent_456"
      )

      # Find existing session
      session_pid = ChatSessionSupervisor.find_session("conv_123")

      # List all active sessions
      sessions = ChatSessionSupervisor.list_sessions()

  """
  use DynamicSupervisor
  require Logger

  alias Prismatic.LLM.ChatSession

  @registry_name Prismatic.LLM.ChatSessionRegistry

  # Client API

  @doc """
  Start the ChatSessionSupervisor.
  """
  def start_link(opts \\ []) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start a new chat session.

  Returns `{:ok, pid}` if successful, `{:error, reason}` if failed.
  If a session for the conversation already exists, returns the existing session.
  """
  @spec start_session(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_session(opts) do
    conversation_id = Keyword.fetch!(opts, :conversation_id)

    case find_session(conversation_id) do
      nil ->
        # Create new session
        session_name = {:via, Registry, {@registry_name, conversation_id}}
        child_spec = {ChatSession, Keyword.put(opts, :name, session_name)}

        case DynamicSupervisor.start_child(__MODULE__, child_spec) do
          {:ok, pid} ->
            Logger.info("Started new chat session for conversation #{conversation_id}")
            {:ok, pid}

          {:error, {:already_started, pid}} ->
            Logger.debug("Chat session already exists for conversation #{conversation_id}")
            {:ok, pid}

          {:error, reason} ->
            Logger.error("Failed to start chat session: #{inspect(reason)}")
            {:error, reason}
        end

      existing_pid ->
        Logger.debug("Using existing chat session for conversation #{conversation_id}")
        {:ok, existing_pid}
    end
  end

  @doc """
  Find an existing chat session by conversation ID.

  Returns the session PID if found, `nil` otherwise.
  """
  @spec find_session(String.t()) :: pid() | nil
  def find_session(conversation_id) do
    case Registry.lookup(@registry_name, conversation_id) do
      [{pid, _value}] when is_pid(pid) ->
        if Process.alive?(pid), do: pid, else: nil
      [] ->
        nil
    end
  end

  @doc """
  Stop a chat session by conversation ID.
  """
  @spec stop_session(String.t()) :: :ok | {:error, :not_found}
  def stop_session(conversation_id) do
    case find_session(conversation_id) do
      nil ->
        {:error, :not_found}

      pid ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)
        Logger.info("Stopped chat session for conversation #{conversation_id}")
        :ok
    end
  end

  @doc """
  List all active chat sessions.

  Returns a list of `{conversation_id, pid}` tuples.
  """
  @spec list_sessions() :: [{String.t(), pid()}]
  def list_sessions do
    Registry.select(@registry_name, [{{:"$1", :"$2", :_}, [], [{{:"$1", :"$2"}}]}])
  end

  @doc """
  Get session statistics.
  """
  @spec get_stats() :: %{
    active_sessions: non_neg_integer(),
    total_memory_usage: non_neg_integer(),
    oldest_session: DateTime.t() | nil,
    newest_session: DateTime.t() | nil
  }
  def get_stats do
    sessions = list_sessions()
    session_count = length(sessions)

    case session_count do
      0 ->
        %{
          active_sessions: 0,
          total_memory_usage: 0,
          oldest_session: nil,
          newest_session: nil
        }

      _ ->
        # Get memory usage for all sessions
        memory_usage = sessions
        |> Enum.map(fn {_id, pid} ->
          case Process.info(pid, :memory) do
            {:memory, memory} -> memory
            nil -> 0
          end
        end)
        |> Enum.sum()

        # Get session start times
        start_times = sessions
        |> Enum.map(fn {_id, pid} ->
          try do
            state = ChatSession.get_state(pid)
            state.started_at
          rescue
            _ -> DateTime.utc_now()
          end
        end)
        |> Enum.sort(DateTime)

        %{
          active_sessions: session_count,
          total_memory_usage: memory_usage,
          oldest_session: List.first(start_times),
          newest_session: List.last(start_times)
        }
    end
  end

  @doc """
  Send a message to a session, starting one if needed.
  """
  @spec send_message(String.t(), map(), keyword()) :: :ok | {:error, term()}
  def send_message(conversation_id, message, opts \\ []) do
    case start_session(Keyword.put(opts, :conversation_id, conversation_id)) do
      {:ok, session_pid} ->
        ChatSession.send_message(session_pid, message)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Cleanup inactive sessions based on configuration.
  """
  @spec cleanup_inactive_sessions(keyword()) :: :ok
  def cleanup_inactive_sessions(opts \\ []) do
    max_idle_time = Keyword.get(opts, :max_idle_minutes, 60)
    cutoff_time = DateTime.add(DateTime.utc_now(), -max_idle_time, :minute)

    sessions_to_cleanup = list_sessions()
    |> Enum.filter(fn {_id, pid} ->
      try do
        state = ChatSession.get_state(pid)
        DateTime.compare(state.last_activity, cutoff_time) == :lt
      rescue
        _ -> true  # If we can't get state, consider it for cleanup
      end
    end)

    Enum.each(sessions_to_cleanup, fn {conversation_id, _pid} ->
      Logger.info("Cleaning up inactive session: #{conversation_id}")
      stop_session(conversation_id)
    end)

    Logger.info("Cleaned up #{length(sessions_to_cleanup)} inactive sessions")
    :ok
  end

  # Supervisor Callbacks

  @impl true
  def init(_opts) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end

  # Periodic Cleanup

  @doc """
  Start periodic cleanup task.
  """
  def start_cleanup_task(opts \\ []) do
    interval_minutes = Keyword.get(opts, :cleanup_interval_minutes, 30)
    cleanup_opts = Keyword.take(opts, [:max_idle_minutes])

    Task.start(fn ->
      cleanup_loop(interval_minutes, cleanup_opts)
    end)
  end

  defp cleanup_loop(interval_minutes, cleanup_opts) do
    Process.sleep(interval_minutes * 60 * 1000)
    cleanup_inactive_sessions(cleanup_opts)
    cleanup_loop(interval_minutes, cleanup_opts)
  end
end