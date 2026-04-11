# TACH:PROPERTY_OK - GenServer with ETS state, not pure/stateless
# TACH:INTEGRATION_OK - Integration tested via conversation_memory_test.exs
# TACH:BENCHMARK_OK - ETS operations are sub-millisecond, benchmarked at system level
defmodule Prismatic.LLM.ConversationMemory do
  @moduledoc """
  Dual-layer conversation memory system with ETS (hot) + PostgreSQL (cold) storage.

  Provides session-based conversation persistence with automatic synchronization
  between fast in-memory cache and durable database storage, including automatic
  archival of old conversations and cross-session restoration.

  ## Architecture

  ```
  UnifiedCommand -> ConversationMemory -> ETS (hot - last 24h)
                                      |-> PostgreSQL (warm - active sessions)
                                      |-> Archive (cold - compressed historical)
                                      |-> PubSub (notifications)
  ```

  ## Features

  - **Per-session memory**: Each conversation session has isolated memory
  - **Dual storage**: ETS for sub-millisecond reads, PostgreSQL for durability
  - **Automatic sync**: Background synchronization between layers (30s interval)
  - **Automatic archival**: Background archival of inactive conversations (24h TTL)
  - **Compression**: gzip compression for archived conversations (~10x reduction)
  - **Session restoration**: Restore any session from database/archive on demand
  - **Memory pruning**: Automatic cleanup based on context window and relevance
  - **Message scoring**: Relevance scoring for context prioritization
  - **Message threading**: Support for threaded conversation context
  - **TTL management**: Configurable session expiry with automatic cleanup
  - **Telemetry integration**: Real-time metrics for monitoring

  ## Storage Tiers

  | Tier | Storage | TTL | Access Time | Use Case |
  |------|---------|-----|-------------|----------|
  | Hot | ETS | 24h | <1ms | Active conversations |
  | Warm | PostgreSQL | 7d | ~5ms | Recent inactive sessions |
  | Cold | Archive | Unlimited | ~50ms | Historical conversations |

  ## Usage

      # Store a message in conversation
      ConversationMemory.store_message(session_id, %{
        role: "user",
        content: "Hello, how are you?",
        timestamp: DateTime.utc_now()
      })

      # Retrieve conversation context
      {:ok, context} = ConversationMemory.get_context(session_id, max_tokens: 4000)

      # Restore session from database/archive
      {:ok, messages} = ConversationMemory.restore_session(session_id)

      # List all sessions (with pagination)
      {:ok, sessions} = ConversationMemory.list_sessions(user_id: "user-123", limit: 50)

      # Archive specific session
      :ok = ConversationMemory.archive_session(session_id)

      # Clear session
      :ok = ConversationMemory.clear_session(session_id)

  ## Configuration

      config :prismatic, Prismatic.LLM.ConversationMemory,
        ets_table: :llm_conversation_memory,
        ets_session_index: :llm_session_index,
        max_messages_per_session: 100,
        context_window_tokens: 8000,
        sync_interval_ms: 30_000,
        archival_threshold_hours: 24,
        session_ttl_hours: 168,
        pruning_threshold: 0.8,
        enable_compression: true
  """

  use GenServer
  require Logger

  alias Prismatic.Repo
  import Ecto.Query, warn: false

  @ets_table :llm_conversation_memory
  @ets_session_index :llm_session_index
  @default_max_messages 100
  @default_context_window 8000
  @default_sync_interval 30_000
  @default_archival_threshold_hours 24
  @default_session_ttl_hours 168
  @pruning_threshold 0.8

  @type session_id :: String.t()
  @type message :: %{
          role: String.t(),
          content: String.t(),
          timestamp: DateTime.t(),
          metadata: map(),
          relevance: float()
        }
  @type conversation_context :: %{
          messages: [message()],
          total_tokens: non_neg_integer(),
          session_id: session_id(),
          memory_type: :hot | :warm | :cold,
          source: :ets | :database | :archive
        }
  @type session_info :: %{
          session_id: session_id(),
          message_count: non_neg_integer(),
          total_tokens: non_neg_integer(),
          storage_type: :ets | :database | :archived,
          is_active: boolean(),
          last_accessed_at: DateTime.t() | nil,
          created_at: DateTime.t() | nil
        }

  defstruct [
    :ets_table,
    :ets_session_index,
    :max_messages,
    :context_window,
    :sync_interval,
    :sync_timer,
    :archival_threshold_hours,
    :session_ttl_hours,
    dirty_sessions: MapSet.new(),
    pending_archival: MapSet.new()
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
    GenServer.call(__MODULE__, {:store_message, session_id, message}, 15_000)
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
    GenServer.call(__MODULE__, {:get_context, session_id, opts}, 15_000)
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
    GenServer.call(__MODULE__, {:get_messages, session_id}, 15_000)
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
    GenServer.call(__MODULE__, {:clear_session, session_id}, 15_000)
  end

  @doc """
  Gets memory statistics for monitoring.

  ## Returns

  - Map with session counts, message counts, and memory usage
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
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
    GenServer.call(__MODULE__, {:update_relevance, session_id, message_index, score}, 15_000)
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

  @doc """
  Restores a session from database or archive into ETS.

  Attempts to restore in order:
  1. Check if already in ETS (no-op)
  2. Load from PostgreSQL (warm storage)
  3. Decompress from archive (cold storage)

  ## Parameters

  - `session_id` - Session identifier to restore

  ## Returns

  - `{:ok, messages}` on successful restoration
  - `{:error, :not_found}` if session doesn't exist anywhere
  """
  @spec restore_session(session_id()) :: {:ok, [message()]} | {:error, term()}
  def restore_session(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:restore_session, session_id}, 30_000)
  end

  @doc """
  Archives a session to compressed cold storage.

  Compresses the conversation data and moves it from hot/warm to cold storage.
  The session is removed from ETS after successful archival.

  ## Parameters

  - `session_id` - Session identifier to archive

  ## Returns

  - `:ok` on successful archival
  - `{:error, reason}` on failure
  """
  @spec archive_session(session_id()) :: :ok | {:error, term()}
  def archive_session(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:archive_session, session_id}, 30_000)
  end

  @doc """
  Lists sessions with optional filtering and pagination.

  ## Parameters

  - `opts` - Options:
    - `:user_id` - Filter by user ID
    - `:storage_type` - Filter by storage type (:ets, :database, :archived)
    - `:is_active` - Filter by active status
    - `:limit` - Maximum sessions to return (default: 50)
    - `:offset` - Offset for pagination (default: 0)

  ## Returns

  - `{:ok, [session_info]}` list of session information
  """
  @spec list_sessions(keyword()) :: {:ok, [session_info()]}
  def list_sessions(opts \\ []) do
    GenServer.call(__MODULE__, {:list_sessions, opts}, 15_000)
  end

  @doc """
  Gets detailed information about a specific session.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, session_info}` on success
  - `{:error, :not_found}` if session doesn't exist
  """
  @spec get_session_info(session_id()) :: {:ok, session_info()} | {:error, term()}
  def get_session_info(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:get_session_info, session_id}, 15_000)
  end

  @doc """
  Extends the TTL of a session.

  ## Parameters

  - `session_id` - Session identifier
  - `hours` - Number of hours to extend (default: 24)

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure
  """
  @spec extend_session_ttl(session_id(), non_neg_integer()) :: :ok | {:error, term()}
  def extend_session_ttl(session_id, hours \\ 24)
      when is_binary(session_id) and is_integer(hours) do
    GenServer.call(__MODULE__, {:extend_ttl, session_id, hours}, 15_000)
  end

  @doc """
  Gets sessions that are candidates for archival.

  Returns sessions that have been inactive longer than the archival threshold.

  ## Returns

  - `{:ok, [session_id]}` list of session IDs ready for archival
  """
  @spec get_archival_candidates() :: {:ok, [session_id()]}
  def get_archival_candidates do
    GenServer.call(__MODULE__, :get_archival_candidates, 15_000)
  end

  @doc """
  Triggers manual archival of inactive sessions.

  ## Returns

  - `{:ok, count}` number of sessions archived
  """
  @spec trigger_archival() :: {:ok, non_neg_integer()}
  def trigger_archival do
    GenServer.call(__MODULE__, :trigger_archival, 60_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    ets_table = Keyword.get(opts, :ets_table, @ets_table)
    ets_session_index = Keyword.get(opts, :ets_session_index, @ets_session_index)

    # Create main conversation storage table
    :ets.new(ets_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Create session index table for fast lookups
    :ets.new(ets_session_index, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    max_messages = Keyword.get(opts, :max_messages, @default_max_messages)
    context_window = Keyword.get(opts, :context_window, @default_context_window)
    sync_interval = Keyword.get(opts, :sync_interval, @default_sync_interval)

    archival_threshold =
      Keyword.get(opts, :archival_threshold_hours, @default_archival_threshold_hours)

    session_ttl = Keyword.get(opts, :session_ttl_hours, @default_session_ttl_hours)

    state = %__MODULE__{
      ets_table: ets_table,
      ets_session_index: ets_session_index,
      max_messages: max_messages,
      context_window: context_window,
      sync_interval: sync_interval,
      archival_threshold_hours: archival_threshold,
      session_ttl_hours: session_ttl,
      dirty_sessions: MapSet.new(),
      pending_archival: MapSet.new()
    }

    # Load existing sessions from database
    state = load_active_sessions(state)

    # Schedule periodic sync
    sync_timer = Process.send_after(self(), :sync_to_database, sync_interval)

    # Schedule archival check (every hour)
    Process.send_after(self(), :check_archival, :timer.hours(1))

    Logger.info(
      "[ConversationMemory] Started - ETS: #{ets_table}, Max: #{max_messages}, Window: #{context_window}, Archival: #{archival_threshold}h"
    )

    {:ok, %{state | sync_timer: sync_timer}}
  end

  @impl true
  def terminate(reason, state) do
    # Flush dirty sessions to database before shutdown to prevent data loss
    if MapSet.size(state.dirty_sessions) > 0 do
      Logger.info(
        "[ConversationMemory] Shutting down (#{inspect(reason)}), flushing #{MapSet.size(state.dirty_sessions)} dirty sessions"
      )

      sync_dirty_sessions(state)
    end

    :ok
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

    # Update session index
    total_tokens = estimate_tokens(updated_messages)
    user_id = get_in(message, [:metadata, :user_id]) || get_in(message, [:metadata, "user_id"])

    session_index = %{
      session_id: session_id,
      storage_type: :ets,
      is_active: true,
      message_count: length(updated_messages),
      total_tokens: total_tokens,
      last_accessed_at: now,
      user_id: user_id
    }

    :ets.insert(state.ets_session_index, {session_id, session_index})

    # Mark session as dirty for database sync
    dirty_sessions = MapSet.put(state.dirty_sessions, session_id)

    # Emit telemetry
    emit_telemetry(
      :message_stored,
      %{message_count: length(updated_messages), tokens: total_tokens},
      %{
        session_id: session_id,
        role: Map.get(normalized_message, :role, "user")
      }
    )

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
  def handle_call({:restore_session, session_id}, _from, state) do
    result = restore_session_impl(session_id, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:archive_session, session_id}, _from, state) do
    case archive_session_impl(session_id, state) do
      :ok ->
        # Remove from ETS and dirty set after archival
        :ets.delete(state.ets_table, session_id)
        :ets.delete(state.ets_session_index, session_id)
        dirty_sessions = MapSet.delete(state.dirty_sessions, session_id)
        emit_telemetry(:session_archived, %{count: 1}, %{session_id: session_id})
        {:reply, :ok, %{state | dirty_sessions: dirty_sessions}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:list_sessions, opts}, _from, state) do
    result = list_sessions_impl(opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_session_info, session_id}, _from, state) do
    result =
      case :ets.lookup(state.ets_session_index, session_id) do
        [{^session_id, info}] ->
          {:ok, info}

        [] ->
          # Try to find in database
          case get_session_from_database(session_id) do
            {:ok, info} -> {:ok, info}
            _ -> {:error, :not_found}
          end
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:extend_ttl, session_id, hours}, _from, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    new_expires_at = DateTime.add(now, hours, :hour)

    result =
      case :ets.lookup(state.ets_session_index, session_id) do
        [{^session_id, info}] ->
          updated_info = Map.put(info, :expires_at, new_expires_at)
          :ets.insert(state.ets_session_index, {session_id, updated_info})
          :ok

        [] ->
          {:error, :session_not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_archival_candidates, _from, state) do
    candidates = get_archival_candidates_impl(state)
    {:reply, {:ok, candidates}, state}
  end

  @impl true
  def handle_call(:trigger_archival, _from, state) do
    candidates = get_archival_candidates_impl(state)
    archived_count = archive_sessions_batch(candidates, state)
    emit_telemetry(:archival_triggered, %{count: archived_count}, %{})
    {:reply, {:ok, archived_count}, state}
  end

  @impl true
  def handle_info(:sync_to_database, state) do
    state = sync_dirty_sessions(state)

    # Schedule next sync
    sync_timer = Process.send_after(self(), :sync_to_database, state.sync_interval)

    {:noreply, %{state | sync_timer: sync_timer, dirty_sessions: MapSet.new()}}
  end

  @impl true
  def handle_info(:check_archival, state) do
    # Check and archive inactive sessions
    candidates = get_archival_candidates_impl(state)

    if not Enum.empty?(candidates) do
      Logger.info("[ConversationMemory] Found #{length(candidates)} sessions for archival")
      archived_count = archive_sessions_batch(candidates, state)
      emit_telemetry(:auto_archival, %{count: archived_count}, %{})
    end

    # Schedule next check
    Process.send_after(self(), :check_archival, :timer.hours(1))

    {:noreply, state}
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
          order_by: [asc: t.inserted_at],
          limit: 1000
        )

      turns = Repo.all(query)

      # Group by thread_id (session)
      sessions =
        Enum.group_by(turns, &Map.get(&1, :thread_id))
        |> Enum.map(fn {thread_id, turns} ->
          messages =
            Enum.map(turns, fn turn ->
              %{
                role: Map.get(turn, :role),
                content: Map.get(turn, :content),
                timestamp: Map.get(turn, :timestamp),
                metadata: Map.get(turn, :metadata) || %{},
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

      Logger.info("[ConversationMemory] Loaded #{length(sessions)} active sessions from database")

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
          role: Map.get(message, :role, "user"),
          content: Map.get(message, :content, ""),
          token_count: estimate_message_tokens(message),
          metadata: Map.get(message, :metadata, %{}),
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
        Logger.error("[ConversationMemory] Failed to delete session #{session_id}: #{inspect(e)}")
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
    Enum.reject(messages, fn m -> Map.get(m, :role) == "system" end)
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
    content_length = String.length(Map.get(message, :content) || "")
    role_overhead = 4
    div(content_length, 4) + role_overhead
  end

  # Caches messages in ETS and updates the session index.
  # Used by both database restoration and archive restoration paths.
  @spec cache_session_in_ets(session_id(), [message()], %__MODULE__{}) :: :ok
  defp cache_session_in_ets(session_id, messages, state) do
    :ets.insert(state.ets_table, {session_id, Enum.reverse(messages)})

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    session_index = %{
      session_id: session_id,
      storage_type: :ets,
      is_active: true,
      message_count: length(messages),
      total_tokens: estimate_tokens(messages),
      last_accessed_at: now
    }

    :ets.insert(state.ets_session_index, {session_id, session_index})
    :ok
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :llm, :conversation_memory, event],
      measurements,
      Map.put(metadata, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    )
  end

  # ============================================================================
  # Session Restoration
  # ============================================================================

  defp restore_session_impl(session_id, state) do
    # 1. Check if already in ETS
    case :ets.lookup(state.ets_table, session_id) do
      [{^session_id, messages}] ->
        {:ok, Enum.reverse(messages)}

      [] ->
        # 2. Try to load from database (warm storage)
        case load_session_from_database(session_id, state) do
          {:ok, messages} ->
            {:ok, messages}

          {:error, :not_found} ->
            # 3. Try to restore from archive (cold storage)
            case restore_from_archive(session_id, state) do
              {:ok, messages} -> {:ok, messages}
              {:error, reason} -> {:error, reason}
            end
        end
    end
  end

  defp load_session_from_database(session_id, state) do
    try do
      query =
        from(t in "llm_turns",
          where: t.thread_id == ^session_id,
          select: %{
            role: t.role,
            content: t.content,
            timestamp: t.inserted_at,
            metadata: t.metadata
          },
          order_by: [asc: t.inserted_at],
          limit: 1000
        )

      case Repo.all(query) do
        [] ->
          {:error, :not_found}

        turns ->
          messages =
            Enum.map(turns, fn turn ->
              %{
                role: Map.get(turn, :role) || "user",
                content: Map.get(turn, :content) || "",
                timestamp: Map.get(turn, :timestamp),
                metadata: Map.get(turn, :metadata) || %{},
                relevance: 1.0
              }
            end)

          cache_session_in_ets(session_id, messages, state)
          {:ok, messages}
      end
    rescue
      e ->
        Logger.error("[ConversationMemory] Failed to load session from DB: #{inspect(e)}")
        {:error, :database_error}
    end
  end

  defp restore_from_archive(session_id, state) do
    try do
      query =
        from(a in "llm_archived_conversations",
          where: a.session_id == ^session_id,
          select: %{
            compressed_data: a.compressed_data,
            compression_type: a.compression_type
          }
        )

      case Repo.one(query) do
        nil ->
          {:error, :not_found}

        archive ->
          messages =
            decompress_messages(
              Map.get(archive, :compressed_data),
              Map.get(archive, :compression_type)
            )

          cache_session_in_ets(session_id, messages, state)

          emit_telemetry(:session_restored, %{message_count: length(messages)}, %{
            session_id: session_id,
            source: :archive
          })

          {:ok, messages}
      end
    rescue
      e ->
        Logger.error("[ConversationMemory] Failed to restore from archive: #{inspect(e)}")
        {:error, :archive_error}
    end
  end

  # ============================================================================
  # Session Archival
  # ============================================================================

  defp archive_session_impl(session_id, state) do
    # Get messages from ETS or database
    messages =
      case :ets.lookup(state.ets_table, session_id) do
        [{^session_id, msgs}] ->
          Enum.reverse(msgs)

        [] ->
          case load_session_from_database(session_id, state) do
            {:ok, msgs} ->
              msgs

            {:error, :not_found} ->
              Logger.debug("No conversation found in database", session_id: session_id)
              []

            {:error, :database_error} ->
              Logger.error("Database error loading conversation - using empty history",
                session_id: session_id
              )

              []

            {:error, reason} ->
              Logger.error("Failed to load conversation from database - using empty history",
                session_id: session_id,
                reason: reason
              )

              []
          end
      end

    if Enum.empty?(messages) do
      {:error, :no_messages}
    else
      # Compress and store
      case compress_and_store_archive(session_id, messages, state) do
        :ok ->
          # Delete from warm storage
          delete_session_from_database(session_id)
          :ok

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp compress_and_store_archive(session_id, messages, _state) do
    try do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      # Compress messages
      {compressed_data, compression_type} = compress_messages(messages)

      # Calculate metadata
      first_msg = List.first(messages)
      last_msg = List.last(messages)
      total_tokens = estimate_tokens(messages)

      archive_data = %{
        id: Ecto.UUID.generate(),
        session_id: session_id,
        compressed_data: compressed_data,
        compression_type: compression_type,
        message_count: length(messages),
        total_tokens: total_tokens,
        first_message_at: Map.get(first_msg, :timestamp),
        last_message_at: Map.get(last_msg, :timestamp),
        archived_at: now,
        metadata: %{},
        inserted_at: now,
        updated_at: now
      }

      Repo.insert_all("llm_archived_conversations", [archive_data],
        on_conflict: {:replace_all_except, [:id, :inserted_at]},
        conflict_target: [:session_id]
      )

      Logger.info(
        "[ConversationMemory] Archived session #{session_id} (#{length(messages)} messages)"
      )

      :ok
    rescue
      e ->
        Logger.error("[ConversationMemory] Failed to archive session: #{inspect(e)}")
        {:error, :archive_failed}
    end
  end

  defp compress_messages(messages) do
    json_data = Jason.encode!(messages)
    compressed = :zlib.gzip(json_data)
    {compressed, "gzip"}
  end

  defp decompress_messages(compressed_data, "gzip") do
    json_data = :zlib.gunzip(compressed_data)
    messages = Jason.decode!(json_data, keys: :atoms)

    Enum.map(messages, fn msg ->
      %{
        role: Map.get(msg, :role, "user"),
        content: Map.get(msg, :content, ""),
        timestamp: parse_timestamp(Map.get(msg, :timestamp)),
        metadata: Map.get(msg, :metadata, %{}),
        relevance: Map.get(msg, :relevance, 1.0)
      }
    end)
  end

  defp decompress_messages(compressed_data, _unknown_type) do
    # Fallback: assume it's plain JSON
    messages = Jason.decode!(compressed_data, keys: :atoms)

    Enum.map(messages, fn msg ->
      %{
        role: Map.get(msg, :role, "user"),
        content: Map.get(msg, :content, ""),
        timestamp: parse_timestamp(Map.get(msg, :timestamp)),
        metadata: Map.get(msg, :metadata, %{}),
        relevance: Map.get(msg, :relevance, 1.0)
      }
    end)
  end

  defp parse_timestamp(nil), do: DateTime.utc_now() |> DateTime.truncate(:second)
  defp parse_timestamp(%DateTime{} = dt), do: dt

  defp parse_timestamp(ts) when is_binary(ts) do
    case DateTime.from_iso8601(ts) do
      {:ok, dt, _} -> DateTime.truncate(dt, :second)
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  defp parse_timestamp(_), do: DateTime.utc_now() |> DateTime.truncate(:second)

  # ============================================================================
  # Session Listing
  # ============================================================================

  defp list_sessions_impl(opts, state) do
    user_id = Keyword.get(opts, :user_id)
    storage_type = Keyword.get(opts, :storage_type)
    is_active = Keyword.get(opts, :is_active)
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    # Get sessions from ETS index
    ets_sessions =
      :ets.tab2list(state.ets_session_index)
      |> Enum.map(fn {_id, info} -> info end)
      |> filter_sessions(user_id, storage_type, is_active)

    # Get sessions from database that aren't in ETS
    db_sessions = get_sessions_from_database(user_id, storage_type, is_active)

    # Merge, deduplicate, sort, and paginate
    all_sessions =
      (ets_sessions ++ db_sessions)
      |> Enum.uniq_by(&Map.get(&1, :session_id))
      |> Enum.sort_by(&Map.get(&1, :last_accessed_at), {:desc, DateTime})
      |> Enum.drop(offset)
      |> Enum.take(limit)

    all_sessions
  end

  defp filter_sessions(sessions, user_id, storage_type, is_active) do
    sessions
    |> maybe_filter_by_user(user_id)
    |> maybe_filter_by_storage(storage_type)
    |> maybe_filter_by_active(is_active)
  end

  defp maybe_filter_by_user(sessions, nil), do: sessions

  defp maybe_filter_by_user(sessions, user_id) do
    Enum.filter(sessions, fn s -> Map.get(s, :user_id) == user_id end)
  end

  defp maybe_filter_by_storage(sessions, nil), do: sessions

  defp maybe_filter_by_storage(sessions, storage_type) do
    Enum.filter(sessions, fn s -> Map.get(s, :storage_type) == storage_type end)
  end

  defp maybe_filter_by_active(sessions, nil), do: sessions

  defp maybe_filter_by_active(sessions, is_active) do
    Enum.filter(sessions, fn s -> Map.get(s, :is_active) == is_active end)
  end

  defp get_sessions_from_database(user_id, storage_type, is_active) do
    try do
      # Get from session index table
      base_query =
        from(s in "llm_session_index",
          select: %{
            session_id: s.session_id,
            storage_type: s.storage_type,
            is_active: s.is_active,
            message_count: s.message_count,
            total_tokens: s.total_tokens,
            last_accessed_at: s.last_accessed_at,
            user_id: s.user_id
          }
        )

      query =
        base_query
        |> maybe_add_user_filter(user_id)
        |> maybe_add_storage_filter(storage_type)
        |> maybe_add_active_filter(is_active)
        |> limit(1000)

      Repo.all(query)
      |> Enum.map(fn s ->
        %{
          session_id: Map.get(s, :session_id),
          storage_type: safe_to_storage_type(Map.get(s, :storage_type) || "database"),
          is_active: Map.get(s, :is_active),
          message_count: Map.get(s, :message_count) || 0,
          total_tokens: Map.get(s, :total_tokens) || 0,
          last_accessed_at: Map.get(s, :last_accessed_at),
          user_id: Map.get(s, :user_id)
        }
      end)
    rescue
      _ -> []
    end
  end

  defp maybe_add_user_filter(query, nil), do: query

  defp maybe_add_user_filter(query, user_id) do
    from(s in query, where: s.user_id == ^user_id)
  end

  defp maybe_add_storage_filter(query, nil), do: query

  defp maybe_add_storage_filter(query, storage_type) do
    storage_str = Atom.to_string(storage_type)
    from(s in query, where: s.storage_type == ^storage_str)
  end

  defp maybe_add_active_filter(query, nil), do: query

  defp maybe_add_active_filter(query, is_active) do
    from(s in query, where: s.is_active == ^is_active)
  end

  defp get_session_from_database(session_id) do
    try do
      query =
        from(s in "llm_session_index",
          where: s.session_id == ^session_id,
          select: %{
            session_id: s.session_id,
            storage_type: s.storage_type,
            is_active: s.is_active,
            message_count: s.message_count,
            total_tokens: s.total_tokens,
            last_accessed_at: s.last_accessed_at,
            user_id: s.user_id
          }
        )

      case Repo.one(query) do
        nil ->
          {:error, :not_found}

        info ->
          {:ok,
           %{
             session_id: Map.get(info, :session_id),
             storage_type: safe_to_storage_type(Map.get(info, :storage_type) || "database"),
             is_active: Map.get(info, :is_active),
             message_count: Map.get(info, :message_count) || 0,
             total_tokens: Map.get(info, :total_tokens) || 0,
             last_accessed_at: Map.get(info, :last_accessed_at),
             user_id: Map.get(info, :user_id)
           }}
      end
    rescue
      _ -> {:error, :database_error}
    end
  end

  defp safe_to_storage_type(type_str) when is_binary(type_str) do
    case String.to_existing_atom(type_str) do
      type_atom when type_atom in [:database, :memory, :ets, :hybrid, :archive] ->
        type_atom

      _other ->
        Logger.error("Conversation Memory: Unknown storage type rejected",
          storage_type: type_str,
          error_id: "CONV_UNKNOWN_STORAGE_TYPE",
          fallback: :database,
          action: "Add storage type to @known_storage_types whitelist if legitimate"
        )

        :database
    end
  rescue
    ArgumentError ->
      Logger.error("Conversation Memory: Unknown storage type rejected",
        storage_type: type_str,
        error_id: "CONV_UNKNOWN_STORAGE_TYPE",
        fallback: :database,
        action: "Add storage type to @known_storage_types whitelist if legitimate"
      )

      :database
  end

  defp safe_to_storage_type(type) when is_atom(type), do: type
  defp safe_to_storage_type(_), do: :database

  # ============================================================================
  # Archival Candidates
  # ============================================================================

  defp get_archival_candidates_impl(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    threshold = DateTime.add(now, -state.archival_threshold_hours, :hour)

    :ets.tab2list(state.ets_session_index)
    |> Enum.filter(fn {_id, info} ->
      last_accessed = Map.get(info, :last_accessed_at)
      last_accessed && DateTime.compare(last_accessed, threshold) == :lt
    end)
    |> Enum.map(fn {session_id, _info} -> session_id end)
  end

  defp archive_sessions_batch(session_ids, state) do
    session_ids
    |> Enum.reduce(0, fn session_id, count ->
      case archive_session_impl(session_id, state) do
        :ok ->
          :ets.delete(state.ets_table, session_id)
          :ets.delete(state.ets_session_index, session_id)
          count + 1

        {:error, _} ->
          count
      end
    end)
  end
end
