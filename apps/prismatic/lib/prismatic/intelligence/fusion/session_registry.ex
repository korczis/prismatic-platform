defmodule Prismatic.Intelligence.Fusion.SessionRegistry do
  @moduledoc """
  Registry for Intelligence Fusion sessions with persistence and discovery.

  Provides session state persistence, discovery, and management capabilities
  for Intelligence Fusion workflows. Sessions are stored in ETS for fast
  access and optionally persisted to PostgreSQL for durability.

  ## Features

  - **Fast Session Lookup** - ETS-based session storage for sub-millisecond access
  - **Session Persistence** - Optional PostgreSQL persistence for session recovery
  - **Session Discovery** - Query sessions by various criteria (user, entity, status)
  - **Session Lifecycle** - Automatic cleanup of expired sessions
  - **Concurrent Access** - Thread-safe operations with read concurrency

  ## ETS Table Structure

  The registry uses a single ETS table with the following structure:
  - Table name: `:intelligence_fusion_sessions`
  - Key: `session_id` (string)
  - Value: `{session_data, last_accessed_at}`

  ## Persistence Strategy

  Sessions can be configured for different persistence levels:
  - `:memory_only` - ETS only, no persistence (default for testing)
  - `:memory_with_backup` - ETS primary, periodic PostgreSQL backup
  - `:persistent` - ETS + immediate PostgreSQL persistence

  ## Session Cleanup

  Automatic cleanup removes:
  - Expired sessions (configurable timeout)
  - Completed sessions older than retention period
  - Failed sessions older than retention period
  """

  use GenServer
  require Logger

  # Configuration
  @ets_table :intelligence_fusion_sessions
  # 30 minutes
  @default_session_timeout_ms 30 * 60 * 1000
  # 5 minutes
  @default_cleanup_interval_ms 5 * 60 * 1000
  # 24 hours
  @default_retention_period_ms 24 * 60 * 60 * 1000
  @max_sessions_per_user 10

  defstruct [
    :ets_table_ref,
    :persistence_mode,
    :cleanup_timer,
    :session_timeout_ms,
    :cleanup_interval_ms,
    :retention_period_ms
  ]

  @type session_id :: String.t()
  @type persistence_mode :: :memory_only | :memory_with_backup | :persistent
  @type session_status :: :active | :completed | :failed | :terminated
  @type entity_type :: :email | :domain | :ip | :ico | :phone | :person

  @type session_query :: %{
          user_id: String.t() | nil,
          entity_type: entity_type() | nil,
          status: session_status() | nil,
          workflow_type: atom() | nil,
          created_after: DateTime.t() | nil,
          created_before: DateTime.t() | nil
        }

  @type registry_config :: %{
          persistence_mode: persistence_mode(),
          session_timeout_ms: pos_integer(),
          cleanup_interval_ms: pos_integer(),
          retention_period_ms: pos_integer()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the Session Registry.

  ## Options

  - `:persistence_mode` - Persistence strategy (default: `:memory_only`)
  - `:session_timeout_ms` - Session timeout in milliseconds
  - `:cleanup_interval_ms` - Cleanup interval in milliseconds
  - `:retention_period_ms` - Retention period for completed sessions
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new session in the registry.

  ## Parameters

  - `session_data` - Complete session data map

  ## Returns

  - `:ok` - Session registered successfully
  - `{:error, reason}` - Registration failed

  ## Examples

      iex> session = %{
      ...>   session_id: "fusion_session_123",
      ...>   user_id: "user456",
      ...>   target_entity: "test@example.com",
      ...>   entity_type: :email,
      ...>   status: :active,
      ...>   workflow_state: %WorkflowState{},
      ...>   created_at: DateTime.utc_now(),
      ...>   updated_at: DateTime.utc_now()
      ...> }
      iex> SessionRegistry.register_session(session)
      :ok
  """
  @spec register_session(map()) :: :ok | {:error, term()}
  def register_session(session_data) do
    GenServer.call(__MODULE__, {:register_session, session_data}, 5_000)
  end

  @doc """
  Update an existing session in the registry.

  ## Parameters

  - `session_id` - Session identifier
  - `updated_data` - Updated session data

  ## Returns

  - `:ok` - Session updated successfully
  - `{:error, :session_not_found}` - Session doesn't exist
  - `{:error, reason}` - Update failed
  """
  @spec update_session(session_id(), map()) :: :ok | {:error, term()}
  def update_session(session_id, updated_data) do
    GenServer.call(__MODULE__, {:update_session, session_id, updated_data}, 5_000)
  end

  @doc """
  Get session by session ID.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, session_data}` - Session found
  - `{:error, :session_not_found}` - Session doesn't exist
  """
  @spec get_session(session_id()) :: {:ok, map()} | {:error, :session_not_found}
  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id}, 3_000)
  end

  @doc """
  Remove session from registry.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `:ok` - Session removed successfully
  - `{:error, :session_not_found}` - Session doesn't exist
  """
  @spec remove_session(session_id()) :: :ok | {:error, :session_not_found}
  def remove_session(session_id) do
    GenServer.call(__MODULE__, {:remove_session, session_id}, 5_000)
  end

  @doc """
  List sessions matching query criteria.

  ## Parameters

  - `query` - Session query criteria map
  - `opts` - Query options (limit, offset)

  ## Returns

  - `{:ok, sessions}` - List of matching sessions

  ## Examples

      iex> query = %{user_id: "user123", status: :active}
      iex> SessionRegistry.list_sessions(query, limit: 10)
      {:ok, [session1, session2, ...]}
  """
  @spec list_sessions(session_query(), keyword()) :: {:ok, [map()]}
  def list_sessions(query \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:list_sessions, query, opts}, 10_000)
  end

  @doc """
  Count sessions matching query criteria.

  ## Parameters

  - `query` - Session query criteria map

  ## Returns

  - `{:ok, count}` - Number of matching sessions
  """
  @spec count_sessions(session_query()) :: {:ok, non_neg_integer()}
  def count_sessions(query \\ %{}) do
    GenServer.call(__MODULE__, {:count_sessions, query}, 5_000)
  end

  @doc """
  Get registry statistics.

  ## Returns

  - `{:ok, stats}` - Registry statistics map
  """
  @spec get_registry_stats() :: {:ok, map()}
  def get_registry_stats do
    GenServer.call(__MODULE__, :get_registry_stats, 5_000)
  end

  @doc """
  Force cleanup of expired sessions.

  ## Returns

  - `{:ok, cleanup_count}` - Number of sessions cleaned up
  """
  @spec cleanup_expired_sessions() :: {:ok, non_neg_integer()}
  def cleanup_expired_sessions do
    GenServer.call(__MODULE__, :cleanup_expired_sessions, 15_000)
  end

  @doc """
  Get sessions for a specific user.

  ## Parameters

  - `user_id` - User identifier

  ## Returns

  - `{:ok, sessions}` - List of user's sessions
  """
  @spec get_user_sessions(String.t()) :: {:ok, [map()]}
  def get_user_sessions(user_id) do
    list_sessions(%{user_id: user_id})
  end

  @doc """
  Get active sessions count by user.

  ## Returns

  - `{:ok, user_session_counts}` - Map of user_id -> active_session_count
  """
  @spec get_active_sessions_by_user() :: {:ok, map()}
  def get_active_sessions_by_user do
    GenServer.call(__MODULE__, :get_active_sessions_by_user, 5_000)
  end

  @doc """
  Check if user has reached session limit.

  ## Parameters

  - `user_id` - User identifier

  ## Returns

  - `{:ok, boolean()}` - True if user has reached limit
  """
  @spec user_at_session_limit?(String.t()) :: {:ok, boolean()}
  def user_at_session_limit?(user_id) do
    with {:ok, count} <- count_sessions(%{user_id: user_id, status: :active}) do
      {:ok, count >= @max_sessions_per_user}
    end
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    Logger.info("[SessionRegistry] Starting Intelligence Fusion Session Registry")

    # Parse configuration
    persistence_mode = Keyword.get(opts, :persistence_mode, :memory_only)
    session_timeout_ms = Keyword.get(opts, :session_timeout_ms, @default_session_timeout_ms)
    cleanup_interval_ms = Keyword.get(opts, :cleanup_interval_ms, @default_cleanup_interval_ms)
    retention_period_ms = Keyword.get(opts, :retention_period_ms, @default_retention_period_ms)

    # Create ETS table
    ets_table_ref =
      :ets.new(@ets_table, [
        :set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    # Schedule periodic cleanup
    cleanup_timer = Process.send_after(self(), :cleanup_expired_sessions, cleanup_interval_ms)

    # Load persisted sessions if applicable
    if persistence_mode != :memory_only do
      load_persisted_sessions()
    end

    state = %__MODULE__{
      ets_table_ref: ets_table_ref,
      persistence_mode: persistence_mode,
      cleanup_timer: cleanup_timer,
      session_timeout_ms: session_timeout_ms,
      cleanup_interval_ms: cleanup_interval_ms,
      retention_period_ms: retention_period_ms
    }

    Logger.info("[SessionRegistry] Registry initialized with #{persistence_mode} persistence")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_session, session_data}, _from, state) do
    session_id = session_data.session_id

    case validate_session_data(session_data) do
      :ok ->
        # Check user session limit
        case check_user_session_limit(session_data.user_id) do
          :ok ->
            timestamp = DateTime.utc_now()
            session_with_timestamp = Map.put(session_data, :last_accessed_at, timestamp)

            # Store in ETS
            :ets.insert(@ets_table, {session_id, session_with_timestamp, timestamp})

            # Persist if configured
            if state.persistence_mode == :persistent do
              persist_session(session_with_timestamp)
            end

            Logger.debug("[SessionRegistry] Registered session: #{session_id}")
            {:reply, :ok, state}

          {:error, :session_limit_exceeded} ->
            Logger.warning(
              "[SessionRegistry] User #{session_data.user_id} exceeded session limit"
            )

            {:reply, {:error, :session_limit_exceeded}, state}
        end

      {:error, reason} ->
        Logger.warning("[SessionRegistry] Invalid session data: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:update_session, session_id, updated_data}, _from, state) do
    case :ets.lookup(@ets_table, session_id) do
      [] ->
        {:reply, {:error, :session_not_found}, state}

      [{_id, current_data, _timestamp}] ->
        timestamp = DateTime.utc_now()

        merged_data =
          Map.merge(current_data, updated_data)
          |> Map.put(:updated_at, timestamp)
          |> Map.put(:last_accessed_at, timestamp)

        # Update ETS
        :ets.insert(@ets_table, {session_id, merged_data, timestamp})

        # Persist if configured
        if state.persistence_mode == :persistent do
          persist_session(merged_data)
        end

        Logger.debug("[SessionRegistry] Updated session: #{session_id}")
        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case :ets.lookup(@ets_table, session_id) do
      [] ->
        {:reply, {:error, :session_not_found}, state}

      [{_id, session_data, _timestamp}] ->
        # Update last accessed timestamp
        current_time = DateTime.utc_now()
        updated_data = Map.put(session_data, :last_accessed_at, current_time)
        :ets.insert(@ets_table, {session_id, updated_data, current_time})

        {:reply, {:ok, updated_data}, state}
    end
  end

  @impl true
  def handle_call({:remove_session, session_id}, _from, state) do
    case :ets.lookup(@ets_table, session_id) do
      [] ->
        {:reply, {:error, :session_not_found}, state}

      [{_id, _session_data, _timestamp}] ->
        # Remove from ETS
        :ets.delete(@ets_table, session_id)

        # Remove from persistence if configured
        if state.persistence_mode == :persistent do
          remove_persisted_session(session_id)
        end

        Logger.debug("[SessionRegistry] Removed session: #{session_id}")
        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call({:list_sessions, query, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    # Get all sessions and filter
    sessions =
      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_id, session_data, _timestamp} -> session_data end)
      |> filter_sessions(query)
      |> sort_sessions()
      |> Enum.drop(offset)
      |> Enum.take(limit)

    {:reply, {:ok, sessions}, state}
  end

  @impl true
  def handle_call({:count_sessions, query}, _from, state) do
    count =
      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_id, session_data, _timestamp} -> session_data end)
      |> filter_sessions(query)
      |> length()

    {:reply, {:ok, count}, state}
  end

  @impl true
  def handle_call(:get_registry_stats, _from, state) do
    total_sessions = :ets.info(@ets_table, :size)

    sessions_by_status =
      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_id, session_data, _timestamp} -> session_data.status end)
      |> Enum.group_by(& &1)
      |> Map.new(fn {status, sessions} -> {status, length(sessions)} end)

    sessions_by_entity_type =
      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_id, session_data, _timestamp} -> session_data.entity_type end)
      |> Enum.group_by(& &1)
      |> Map.new(fn {type, sessions} -> {type, length(sessions)} end)

    memory_usage = :ets.info(@ets_table, :memory) * :erlang.system_info(:wordsize)

    stats = %{
      total_sessions: total_sessions,
      sessions_by_status: sessions_by_status,
      sessions_by_entity_type: sessions_by_entity_type,
      memory_usage_bytes: memory_usage,
      persistence_mode: state.persistence_mode,
      session_timeout_ms: state.session_timeout_ms,
      retention_period_ms: state.retention_period_ms
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:cleanup_expired_sessions, _from, state) do
    cleanup_count = perform_cleanup(state)
    {:reply, {:ok, cleanup_count}, state}
  end

  @impl true
  def handle_call(:get_active_sessions_by_user, _from, state) do
    user_counts =
      :ets.tab2list(@ets_table)
      |> Enum.filter(fn {_id, session_data, _timestamp} -> session_data.status == :active end)
      |> Enum.map(fn {_id, session_data, _timestamp} -> session_data.user_id end)
      |> Enum.group_by(& &1)
      |> Map.new(fn {user_id, sessions} -> {user_id, length(sessions)} end)

    {:reply, {:ok, user_counts}, state}
  end

  @impl true
  def handle_info(:cleanup_expired_sessions, state) do
    Logger.debug("[SessionRegistry] Running periodic session cleanup")

    cleanup_count = perform_cleanup(state)

    if cleanup_count > 0 do
      Logger.info("[SessionRegistry] Cleaned up #{cleanup_count} expired sessions")
    end

    # Schedule next cleanup
    cleanup_timer =
      Process.send_after(self(), :cleanup_expired_sessions, state.cleanup_interval_ms)

    {:noreply, %{state | cleanup_timer: cleanup_timer}}
  end

  @impl true
  def handle_info(info, state) do
    Logger.debug("[SessionRegistry] Unhandled info: #{inspect(info)}")
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("[SessionRegistry] Terminating: #{inspect(reason)}")

    # Cancel cleanup timer
    if state.cleanup_timer do
      Process.cancel_timer(state.cleanup_timer)
    end

    # Backup sessions if configured
    if state.persistence_mode == :memory_with_backup do
      backup_all_sessions()
    end

    :ok
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp validate_session_data(session_data) do
    required_fields = [
      :session_id,
      :user_id,
      :target_entity,
      :entity_type,
      :status,
      :workflow_state,
      :created_at,
      :updated_at
    ]

    case Enum.find(required_fields, &(!Map.has_key?(session_data, &1))) do
      nil ->
        if valid_session_status?(session_data.status) and
             valid_entity_type?(session_data.entity_type) do
          :ok
        else
          {:error, :invalid_enum_values}
        end

      missing_field ->
        {:error, {:missing_required_field, missing_field}}
    end
  end

  defp valid_session_status?(status) do
    status in [:active, :completed, :failed, :terminated]
  end

  defp valid_entity_type?(entity_type) do
    entity_type in [:email, :domain, :ip, :ico, :phone, :person]
  end

  defp check_user_session_limit(user_id) do
    active_count =
      :ets.tab2list(@ets_table)
      |> Enum.count(fn {_id, session_data, _timestamp} ->
        session_data.user_id == user_id and session_data.status == :active
      end)

    if active_count >= @max_sessions_per_user do
      {:error, :session_limit_exceeded}
    else
      :ok
    end
  end

  defp filter_sessions(sessions, query) do
    Enum.filter(sessions, fn session ->
      match_user_id?(session, query) and
        match_entity_type?(session, query) and
        match_status?(session, query) and
        match_workflow_type?(session, query) and
        match_created_after?(session, query) and
        match_created_before?(session, query)
    end)
  end

  defp match_user_id?(session, %{user_id: user_id}) when not is_nil(user_id) do
    session.user_id == user_id
  end

  defp match_user_id?(_session, _query), do: true

  defp match_entity_type?(session, %{entity_type: entity_type}) when not is_nil(entity_type) do
    session.entity_type == entity_type
  end

  defp match_entity_type?(_session, _query), do: true

  defp match_status?(session, %{status: status}) when not is_nil(status) do
    session.status == status
  end

  defp match_status?(_session, _query), do: true

  defp match_workflow_type?(session, %{workflow_type: workflow_type})
       when not is_nil(workflow_type) do
    session.workflow_type == workflow_type
  end

  defp match_workflow_type?(_session, _query), do: true

  defp match_created_after?(session, %{created_after: created_after})
       when not is_nil(created_after) do
    DateTime.compare(session.created_at, created_after) in [:gt, :eq]
  end

  defp match_created_after?(_session, _query), do: true

  defp match_created_before?(session, %{created_before: created_before})
       when not is_nil(created_before) do
    DateTime.compare(session.created_at, created_before) in [:lt, :eq]
  end

  defp match_created_before?(_session, _query), do: true

  defp sort_sessions(sessions) do
    Enum.sort_by(sessions, & &1.created_at, {:desc, DateTime})
  end

  defp perform_cleanup(state) do
    current_time = DateTime.utc_now()
    timeout_threshold = DateTime.add(current_time, -state.session_timeout_ms, :millisecond)
    retention_threshold = DateTime.add(current_time, -state.retention_period_ms, :millisecond)

    expired_sessions =
      :ets.tab2list(@ets_table)
      |> Enum.filter(fn {_id, session_data, last_access} ->
        is_session_expired?(session_data, last_access, timeout_threshold, retention_threshold)
      end)

    # Remove expired sessions
    for {session_id, _session_data, _timestamp} <- expired_sessions do
      :ets.delete(@ets_table, session_id)

      # Remove from persistence if configured
      if state.persistence_mode == :persistent do
        remove_persisted_session(session_id)
      end
    end

    length(expired_sessions)
  end

  defp is_session_expired?(session_data, last_access, timeout_threshold, retention_threshold) do
    case session_data.status do
      :active ->
        # Active sessions expire based on last access
        DateTime.compare(last_access, timeout_threshold) == :lt

      status when status in [:completed, :failed, :terminated] ->
        # Terminal sessions expire based on retention period
        DateTime.compare(session_data.updated_at, retention_threshold) == :lt

      _ ->
        false
    end
  end

  # Persistence stubs: Sessions currently stored in ETS only (volatile).
  # PostgreSQL persistence deferred until Intelligence Fusion reaches production readiness.
  # ETS-only storage is acceptable for the current MVP phase.
  @spec load_persisted_sessions() :: :ok
  defp load_persisted_sessions do
    Logger.debug("[SessionRegistry] Session persistence: ETS-only mode (no PostgreSQL backend)")
    :ok
  end

  @spec persist_session(map()) :: :ok
  defp persist_session(_session_data) do
    :ok
  end

  @spec remove_persisted_session(String.t()) :: :ok
  defp remove_persisted_session(_session_id) do
    :ok
  end

  @spec backup_all_sessions() :: :ok
  defp backup_all_sessions do
    Logger.debug("[SessionRegistry] Session backup: ETS-only mode (no PostgreSQL backend)")
    :ok
  end
end
