defmodule Prismatic.LLM.ConversationMemory do
  @moduledoc """
  Dual-layer conversation memory system with ETS (fast) + PostgreSQL (durable) storage.

  Provides session-based conversation persistence with automatic synchronization
  between fast in-memory cache and durable database storage.

  ## Architecture

  ```
  UnifiedCommand -> ConversationMemory -> ETS (fast reads)
                                      |-> PostgreSQL (persistence)
                                      |-> PubSub (notifications)
  ```

  ## Features

  - **Per-session memory**: Each conversation session has isolated memory
  - **Dual storage**: ETS for sub-millisecond reads, PostgreSQL for durability
  - **Automatic sync**: Background synchronization between layers
  - **Memory pruning**: Automatic cleanup of old messages based on context window
  - **Message scoring**: Relevance scoring for context injection
  - **Telemetry integration**: Real-time metrics for monitoring

  ## Usage

      # Store a message in conversation
      ConversationMemory.store_message(session_id, %{
        role: "user",
        content: "Hello, how are you?",
        timestamp: DateTime.utc_now()
      })

      # Retrieve conversation context
      {:ok, messages} = ConversationMemory.get_context(session_id, max_tokens: 4000)

      # Clear session
      :ok = ConversationMemory.clear_session(session_id)

  ## Configuration

      config :prismatic, Prismatic.LLM.ConversationMemory,
        ets_table: :llm_conversation_memory,
        max_messages_per_session: 100,
        context_window_tokens: 8000,
        sync_interval_ms: 30_000,
        pruning_threshold: 0.8
  """

  use GenServer
  require Logger

  alias Prismatic.Repo
  import Ecto.Query, warn: false

  @ets_table :llm_conversation_memory
  @default_max_messages 100
  @default_context_window 8000
  @default_sync_interval 30_000
  @pruning_threshold 0.8

  @type session_id :: String.t()
  @type message :: %{
          role: String.t(),
          content: String.t(),
          timestamp: DateTime.t(),
          metadata: map()
        }
  @type conversation_context :: %{
          messages: [message()],
          total_tokens: non_neg_integer(),
          session_id: session_id(),
          memory_type: :short_term | :context_window
        }

  defstruct [
    :ets_table,
    :max_messages,
    :context_window,
    :sync_interval,
    :sync_timer,
    dirty_sessions: MapSet.new()
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the ConversationMemory GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Stores a message in the conversation memory.

  ## Parameters

  - `session_id` - Unique session identifier
  - `message` - Message map with :role, :content, and optional :metadata

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  ## Examples

      ConversationMemory.store_message("session-123", %{
        role: "user",
        content: "What is the weather?",
        metadata: %{source: "web_ui"}
      })
  """
  @spec store_message(session_id(), message()) :: :ok | {:error, term()}
  def store_message(session_id, message) when is_binary(session_id) and is_map(message) do
    GenServer.call(__MODULE__, {:store_message, session_id, message})
  end

  @doc """
  Retrieves conversation context for a session.

  Returns messages optimized for LLM context window constraints.

  ## Parameters

  - `session_id` - Unique session identifier
  - `opts` - Options:
    - `:max_tokens` - Maximum tokens for context (default: 8000)
    - `:max_messages` - Maximum messages to return (default: 50)
    - `:include_system` - Include system messages (default: true)

  ## Returns

  - `{:ok, context}` with messages and metadata
  - `{:error, :session_not_found}` if session doesn't exist
  """
  @spec get_context(session_id(), keyword()) :: {:ok, conversation_context()} | {:error, term()}
  def get_context(session_id, opts \\ []) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:get_context, session_id, opts})
  end

  @doc """
  Gets all messages for a session without token optimization.

  ## Parameters

  - `session_id` - Unique session identifier

  ## Returns

  - `{:ok, messages}` list of all messages
  - `{:error, :session_not_found}` if session doesn't exist
  """
  @spec get_messages(session_id()) :: {:ok, [message()]} | {:error, term()}
  def get_messages(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:get_messages, session_id})
  end

  @doc """
  Clears all messages for a session.

  ## Parameters

  - `session_id` - Unique session identifier

  ## Returns

  - `:ok` on success
  """
  @spec clear_session(session_id()) :: :ok
  def clear_session(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:clear_session, session_id})
  end

  @doc """
  Gets memory statistics for monitoring.

  ## Returns

  - Map with session counts, message counts, and memory usage
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Updates message relevance score for context prioritization.

  ## Parameters

  - `session_id` - Session identifier
  - `message_index` - Index of message in conversation
  - `score` - Relevance score (0.0 to 1.0)

  ## Returns

  - `:ok` on success
  """
  @spec update_relevance(session_id(), non_neg_integer(), float()) :: :ok | {:error, term()}
  def update_relevance(session_id, message_index, score) do
    GenServer.call(__MODULE__, {:update_relevance, session_id, message_index, score})
  end

  @doc """
  Stores a conversation turn (user + assistant message pair).

  Convenience function for storing complete turns.

  ## Parameters

  - `session_id` - Session identifier
  - `user_message` - User's message content
  - `assistant_message` - Assistant's response content
  - `opts` - Additional options (metadata, model, etc.)

  ## Returns

  - `:ok` on success
  """
  @spec store_turn(session_id(), String.t(), String.t(), keyword()) :: :ok | {:error, term()}
  def store_turn(session_id, user_message, assistant_message, opts \\ []) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    metadata = Keyword.get(opts, :metadata, %{})
    model = Keyword.get(opts, :model)
    usage = Keyword.get(opts, :usage, %{})

    user_msg = %{
      role: "user",
      content: user_message,
      timestamp: now,
      metadata: metadata
    }

    assistant_msg = %{
      role: "assistant",
      content: assistant_message,
      timestamp: DateTime.add(now, 1, :second),
      metadata:
        Map.merge(metadata, %{
          model: model,
          usage: usage
        })
    }

    with :ok <- store_message(session_id, user_msg),
         :ok <- store_message(session_id, assistant_msg) do
      :ok
    end
  end

  @doc """
  Forces synchronization of dirty sessions to database.
  """
  @spec force_sync() :: :ok
  def force_sync do
    GenServer.call(__MODULE__, :force_sync, 30_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    ets_table = Keyword.get(opts, :ets_table, @ets_table)

    :ets.new(ets_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    max_messages = Keyword.get(opts, :max_messages, @default_max_messages)
    context_window = Keyword.get(opts, :context_window, @default_context_window)
    sync_interval = Keyword.get(opts, :sync_interval, @default_sync_interval)

    state = %__MODULE__{
      ets_table: ets_table,
      max_messages: max_messages,
      context_window: context_window,
      sync_interval: sync_interval,
      dirty_sessions: MapSet.new()
    }

    # Load existing sessions from database
    state = load_active_sessions(state)

    # Schedule periodic sync
    sync_timer = Process.send_after(self(), :sync_to_database, sync_interval)

    Logger.info(
      "[ConversationMemory] Started - ETS: #{ets_table}, Max: #{max_messages}, Window: #{context_window}"
    )

    {:ok, %{state | sync_timer: sync_timer}}
  end

  @impl true
  def handle_call({:store_message, session_id, message}, _from, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    normalized_message = %{
      role: Map.get(message, :role, "user"),
      content: Map.get(message, :content, ""),
      timestamp: Map.get(message, :timestamp, now),
      metadata: Map.get(message, :metadata, %{}),
      relevance: Map.get(message, :relevance, 1.0)
    }

    # Get existing messages or initialize
    messages =
      case :ets.lookup(state.ets_table, session_id) do
        [{^session_id, existing}] -> existing
        [] -> []
      end

    # Add new message and prune if needed
    updated_messages = prune_messages([normalized_message | messages], state.max_messages)

    # Store in ETS
    :ets.insert(state.ets_table, {session_id, updated_messages})

    # Mark session as dirty for database sync
    dirty_sessions = MapSet.put(state.dirty_sessions, session_id)

    # Emit telemetry
    emit_telemetry(:message_stored, %{message_count: length(updated_messages)}, %{
      session_id: session_id,
      role: normalized_message.role
    })

    {:reply, :ok, %{state | dirty_sessions: dirty_sessions}}
  end

  @impl true
  def handle_call({:get_context, session_id, opts}, _from, state) do
    max_tokens = Keyword.get(opts, :max_tokens, state.context_window)
    max_messages = Keyword.get(opts, :max_messages, 50)
    include_system = Keyword.get(opts, :include_system, true)

    result =
      case :ets.lookup(state.ets_table, session_id) do
        [{^session_id, messages}] ->
          # Filter and optimize for context window
          filtered =
            messages
            |> Enum.reverse()
            |> maybe_filter_system(include_system)
            |> optimize_for_tokens(max_tokens)
            |> Enum.take(max_messages)

          total_tokens = estimate_tokens(filtered)

          context = %{
            messages: filtered,
            total_tokens: total_tokens,
            session_id: session_id,
            memory_type: :context_window
          }

          {:ok, context}

        [] ->
          {:error, :session_not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_messages, session_id}, _from, state) do
    result =
      case :ets.lookup(state.ets_table, session_id) do
        [{^session_id, messages}] -> {:ok, Enum.reverse(messages)}
        [] -> {:error, :session_not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:clear_session, session_id}, _from, state) do
    :ets.delete(state.ets_table, session_id)

    # Also remove from database
    delete_session_from_database(session_id)

    # Remove from dirty set
    dirty_sessions = MapSet.delete(state.dirty_sessions, session_id)

    emit_telemetry(:session_cleared, %{count: 1}, %{session_id: session_id})

    {:reply, :ok, %{state | dirty_sessions: dirty_sessions}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    sessions = :ets.match(state.ets_table, {:"$1", :"$2"})

    stats = %{
      total_sessions: length(sessions),
      total_messages: Enum.reduce(sessions, 0, fn [_id, msgs], acc -> acc + length(msgs) end),
      dirty_sessions: MapSet.size(state.dirty_sessions),
      ets_table: state.ets_table,
      max_messages: state.max_messages,
      context_window: state.context_window
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:update_relevance, session_id, message_index, score}, _from, state) do
    result =
      case :ets.lookup(state.ets_table, session_id) do
        [{^session_id, messages}] ->
          updated_messages =
            List.update_at(messages, message_index, fn msg ->
              Map.put(msg, :relevance, score)
            end)

          :ets.insert(state.ets_table, {session_id, updated_messages})
          dirty_sessions = MapSet.put(state.dirty_sessions, session_id)
          {:ok, %{state | dirty_sessions: dirty_sessions}}

        [] ->
          {:error, :session_not_found}
      end

    case result do
      {:ok, new_state} -> {:reply, :ok, new_state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:force_sync, _from, state) do
    state = sync_dirty_sessions(state)
    {:reply, :ok, %{state | dirty_sessions: MapSet.new()}}
  end

  @impl true
  def handle_info(:sync_to_database, state) do
    state = sync_dirty_sessions(state)

    # Schedule next sync
    sync_timer = Process.send_after(self(), :sync_to_database, state.sync_interval)

    {:noreply, %{state | sync_timer: sync_timer, dirty_sessions: MapSet.new()}}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp load_active_sessions(state) do
    # Load recent conversations from database into ETS
    try do
      # Get conversations from last 24 hours
      cutoff =
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.add(-24, :hour)

      query =
        from(t in "llm_turns",
          join: th in "llm_threads",
          on: th.id == t.thread_id,
          where: t.inserted_at > ^cutoff,
          select: %{
            thread_id: t.thread_id,
            role: t.role,
            content: t.content,
            timestamp: t.inserted_at,
            metadata: t.metadata
          },
          order_by: [asc: t.inserted_at]
        )

      turns = Repo.all(query)

      # Group by thread_id (session)
      sessions =
        Enum.group_by(turns, & &1.thread_id)
        |> Enum.map(fn {thread_id, turns} ->
          messages =
            Enum.map(turns, fn turn ->
              %{
                role: turn.role,
                content: turn.content,
                timestamp: turn.timestamp,
                metadata: turn.metadata || %{},
                relevance: 1.0
              }
            end)
            |> Enum.reverse()

          {thread_id, messages}
        end)

      # Insert into ETS
      Enum.each(sessions, fn {session_id, messages} ->
        :ets.insert(state.ets_table, {session_id, messages})
      end)

      Logger.info(
        "[ConversationMemory] Loaded #{length(sessions)} active sessions from database"
      )

      state
    rescue
      e ->
        Logger.warning("[ConversationMemory] Failed to load sessions: #{inspect(e)}")
        state
    end
  end

  defp sync_dirty_sessions(state) do
    if MapSet.size(state.dirty_sessions) > 0 do
      Logger.debug(
        "[ConversationMemory] Syncing #{MapSet.size(state.dirty_sessions)} dirty sessions"
      )

      Enum.each(state.dirty_sessions, fn session_id ->
        case :ets.lookup(state.ets_table, session_id) do
          [{^session_id, messages}] ->
            sync_session_to_database(session_id, messages)

          [] ->
            :ok
        end
      end)
    end

    state
  end

  defp sync_session_to_database(session_id, messages) do
    # Insert messages into llm_turns table
    # This is a simplified implementation - production would use proper thread management
    try do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      Enum.each(Enum.with_index(messages), fn {message, _index} ->
        turn_data = %{
          id: Ecto.UUID.generate(),
          thread_id: session_id,
          role: message.role,
          content: message.content,
          token_count: estimate_message_tokens(message),
          metadata: message.metadata,
          inserted_at: now,
          updated_at: now
        }

        # Upsert based on thread_id + timestamp
        Repo.insert_all("llm_turns", [turn_data],
          on_conflict: :nothing,
          conflict_target: [:id]
        )
      end)

      Logger.debug("[ConversationMemory] Synced session #{session_id}")
    rescue
      e ->
        Logger.error("[ConversationMemory] Failed to sync session #{session_id}: #{inspect(e)}")
    end
  end

  defp delete_session_from_database(session_id) do
    try do
      Repo.delete_all(from(t in "llm_turns", where: t.thread_id == ^session_id))
    rescue
      e ->
        Logger.error(
          "[ConversationMemory] Failed to delete session #{session_id}: #{inspect(e)}"
        )
    end
  end

  defp prune_messages(messages, max_messages) do
    if length(messages) > max_messages do
      # Keep most recent messages, but preserve high-relevance older messages
      {recent, older} = Enum.split(messages, div(max_messages, 2))

      high_relevance =
        older
        |> Enum.filter(fn m -> Map.get(m, :relevance, 0) > @pruning_threshold end)
        |> Enum.take(div(max_messages, 4))

      recent ++ high_relevance
    else
      messages
    end
  end

  defp maybe_filter_system(messages, true), do: messages

  defp maybe_filter_system(messages, false) do
    Enum.reject(messages, fn m -> m.role == "system" end)
  end

  defp optimize_for_tokens(messages, max_tokens) do
    {optimized, _total} =
      Enum.reduce_while(messages, {[], 0}, fn message, {acc, total} ->
        message_tokens = estimate_message_tokens(message)

        if total + message_tokens <= max_tokens do
          {:cont, {[message | acc], total + message_tokens}}
        else
          {:halt, {acc, total}}
        end
      end)

    Enum.reverse(optimized)
  end

  defp estimate_tokens(messages) do
    Enum.reduce(messages, 0, fn m, acc -> acc + estimate_message_tokens(m) end)
  end

  defp estimate_message_tokens(message) do
    # Simple heuristic: ~4 characters per token + overhead
    content_length = String.length(message.content || "")
    role_overhead = 4
    div(content_length, 4) + role_overhead
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :llm, :conversation_memory, event],
      measurements,
      Map.put(metadata, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    )
  end
end
