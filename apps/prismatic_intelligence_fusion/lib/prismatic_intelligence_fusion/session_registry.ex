defmodule PrismaticIntelligenceFusion.SessionRegistry do
  @moduledoc """
  ETS-backed session registry for managing active intelligence fusion sessions.

  This GenServer maintains a registry of active session coordinator processes,
  providing fast lookups, session management, and statistics collection.
  Uses ETS for sub-millisecond access performance with concurrent reads.

  ## ETS Tables

  * `:intelligence_sessions` - Primary registry {session_id, pid, metadata}
  * `:intelligence_stats` - Runtime statistics {key, value}

  ## Features

  * **Fast Lookups**: ETS read concurrency for session retrieval
  * **Process Monitoring**: Automatic cleanup on coordinator crashes
  * **Statistics**: Real-time metrics on session lifecycle
  * **Persistence**: Optional session state backup for recovery
  * **Health Monitoring**: Session timeout and health checks
  """

  use GenServer

  require Logger

  @table_name :intelligence_sessions
  @stats_table :intelligence_stats

  @doc """
  Start the session registry.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new session with the registry.

  ## Parameters
  * `session_id` - UUID string identifying the session
  * `pid` - Session coordinator process PID

  ## Returns
  * `:ok` - Session registered successfully
  * `{:error, :already_exists}` - Session ID already in use
  """
  @spec register_session(String.t(), pid()) :: :ok | {:error, :already_exists}
  def register_session(session_id, pid) do
    GenServer.call(__MODULE__, {:register_session, session_id, pid})
  end

  @doc """
  Unregister a session from the registry.

  ## Parameters
  * `session_id` - UUID string identifying the session

  ## Returns
  * `:ok` - Session unregistered (or was not registered)
  """
  @spec unregister_session(String.t()) :: :ok
  def unregister_session(session_id) do
    GenServer.call(__MODULE__, {:unregister_session, session_id})
  end

  @doc """
  Get the PID for a registered session.

  ## Parameters
  * `session_id` - UUID string identifying the session

  ## Returns
  * `{:ok, pid}` - Session found
  * `{:error, :not_found}` - Session not registered
  """
  @spec get_session(String.t()) :: {:ok, pid()} | {:error, :not_found}
  def get_session(session_id) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, pid, _metadata}] when is_pid(pid) ->
        if Process.alive?(pid) do
          {:ok, pid}
        else
          # Clean up dead process
          :ets.delete(@table_name, session_id)
          {:error, :not_found}
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  List all active sessions with summary information.

  ## Returns
  * `{:ok, sessions}` - List of session summary maps
  * `{:error, reason}` - Error retrieving sessions

  Each session summary contains:
  * `:session_id` - Session UUID
  * `:entity` - Entity being investigated
  * `:status` - Current workflow phase
  * `:started_at` - Session start timestamp
  * `:updated_at` - Last update timestamp
  """
  @spec list_sessions() :: {:ok, [map()]} | {:error, any()}
  def list_sessions do
    try do
      sessions =
        @table_name
        |> :ets.tab2list()
        |> Enum.map(fn {session_id, pid, metadata} ->
          case get_session_summary(pid) do
            {:ok, summary} ->
              Map.merge(summary, %{session_id: session_id, metadata: metadata})

            {:error, _reason} ->
              # Process might be dead, clean it up
              :ets.delete(@table_name, session_id)
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      {:ok, sessions}
    rescue
      error ->
        Logger.error("Error listing sessions: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Get comprehensive statistics about the session registry.

  ## Returns
  * `{:ok, stats}` - Statistics map
  * `{:error, reason}` - Error retrieving statistics

  The statistics map contains:
  * `:active_sessions` - Number of currently active sessions
  * `:total_sessions` - Total sessions started (lifetime)
  * `:sessions_by_status` - Count of sessions in each phase
  * `:sessions_by_entity_type` - Count of sessions by entity type
  * `:average_completion_time` - Average completion time in milliseconds
  * `:success_rate` - Percentage of sessions completing successfully
  * `:uptime_seconds` - Registry uptime in seconds
  """
  @spec get_statistics() :: {:ok, map()} | {:error, any()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  @doc """
  Perform health check on all active sessions.

  Checks that all registered session processes are alive and responsive.

  ## Returns
  * `{:ok, health_report}` - Health check results
  * `{:error, reason}` - Health check error

  Health report contains:
  * `:healthy_sessions` - Count of responsive sessions
  * `:unhealthy_sessions` - Count of unresponsive sessions
  * `:dead_sessions_cleaned` - Count of dead processes removed
  """
  @spec health_check() :: {:ok, map()} | {:error, any()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 10_000)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    Logger.info("Starting Intelligence Fusion Session Registry")

    # Create ETS tables
    @table_name = :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])
    @stats_table = :ets.new(@stats_table, [:named_table, :set, :public, read_concurrency: true])

    # Initialize statistics
    initialize_stats()

    # Schedule periodic health checks
    schedule_health_check()

    state = %{
      started_at: DateTime.utc_now(),
      total_sessions: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:register_session, session_id, pid}, _from, state) do
    case :ets.lookup(@table_name, session_id) do
      [] ->
        # Monitor the session process
        Process.monitor(pid)

        # Get session metadata
        metadata = %{
          registered_at: DateTime.utc_now(),
          registry_pid: self()
        }

        # Insert into ETS
        :ets.insert(@table_name, {session_id, pid, metadata})

        # Update statistics
        increment_stat(:total_sessions)
        increment_stat(:active_sessions)

        Logger.info("Registered intelligence session: #{session_id}")

        new_state = %{state | total_sessions: state.total_sessions + 1}
        {:reply, :ok, new_state}

      [_existing] ->
        Logger.warning("Attempted to register duplicate session: #{session_id}")
        {:reply, {:error, :already_exists}, state}
    end
  end

  @impl true
  def handle_call({:unregister_session, session_id}, _from, state) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, _pid, _metadata}] ->
        :ets.delete(@table_name, session_id)
        decrement_stat(:active_sessions)
        Logger.info("Unregistered intelligence session: #{session_id}")

      [] ->
        Logger.debug("Attempted to unregister non-existent session: #{session_id}")
    end

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    try do
      active_sessions = :ets.info(@table_name, :size) || 0

      # Collect detailed statistics
      sessions = :ets.tab2list(@table_name)
      {sessions_by_status, sessions_by_entity_type} = analyze_active_sessions(sessions)

      uptime_seconds = DateTime.diff(DateTime.utc_now(), state.started_at, :second)

      stats = %{
        active_sessions: active_sessions,
        total_sessions: state.total_sessions,
        sessions_by_status: sessions_by_status,
        sessions_by_entity_type: sessions_by_entity_type,
        average_completion_time: get_stat(:average_completion_time, 0),
        success_rate: calculate_success_rate(state.total_sessions, active_sessions),
        uptime_seconds: uptime_seconds
      }

      {:reply, {:ok, stats}, state}
    rescue
      error ->
        Logger.error("Error getting statistics: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    try do
      sessions = :ets.tab2list(@table_name)

      {healthy, unhealthy, cleaned} =
        Enum.reduce(sessions, {0, 0, 0}, fn {session_id, pid, _metadata}, {h, u, c} ->
          cond do
            not Process.alive?(pid) ->
              :ets.delete(@table_name, session_id)
              {h, u, c + 1}

            responsive?(pid) ->
              {h + 1, u, c}

            true ->
              {h, u + 1, c}
          end
        end)

      if cleaned > 0 do
        # Update active sessions count
        set_stat(:active_sessions, :ets.info(@table_name, :size))
      end

      health_report = %{
        healthy_sessions: healthy,
        unhealthy_sessions: unhealthy,
        dead_sessions_cleaned: cleaned,
        timestamp: DateTime.utc_now()
      }

      {:reply, {:ok, health_report}, state}
    rescue
      error ->
        Logger.error("Error during health check: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
    # A monitored session process has died
    Logger.info("Session process died: #{inspect(pid)}, reason: #{inspect(reason)}")

    # Find and remove the session from ETS
    sessions = :ets.tab2list(@table_name)

    case Enum.find(sessions, fn {_id, p, _meta} -> p == pid end) do
      {session_id, ^pid, _metadata} ->
        :ets.delete(@table_name, session_id)
        decrement_stat(:active_sessions)
        Logger.info("Cleaned up dead session: #{session_id}")

      nil ->
        Logger.debug("Dead process not found in sessions table")
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Periodic health check - call handle_call logic directly to avoid self-call deadlock
    try do
      sessions = :ets.tab2list(@table_name)

      {healthy, unhealthy, cleaned} =
        Enum.reduce(sessions, {0, 0, 0}, fn {session_id, pid, _metadata}, {h, u, c} ->
          cond do
            not Process.alive?(pid) ->
              :ets.delete(@table_name, session_id)
              {h, u, c + 1}

            true ->
              {h + 1, u, c}
          end
        end)

      report = %{
        healthy_sessions: healthy,
        unhealthy_sessions: unhealthy,
        dead_sessions_cleaned: cleaned,
        total_sessions: state.total_sessions
      }

      Logger.debug("Health check completed: #{inspect(report)}")
    rescue
      error ->
        Logger.error("Health check failed: #{inspect(error)}")
    end

    # Schedule next health check
    schedule_health_check()

    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("Unhandled message in SessionRegistry: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  def terminate(reason, _state) do
    Logger.info("Intelligence Fusion Session Registry terminating: #{inspect(reason)}")
    :ok
  end

  # Private helper functions

  @spec initialize_stats() :: :ok
  defp initialize_stats do
    :ets.insert(@stats_table, {:total_sessions, 0})
    :ets.insert(@stats_table, {:active_sessions, 0})
    :ets.insert(@stats_table, {:completed_sessions, 0})
    :ets.insert(@stats_table, {:failed_sessions, 0})
    :ets.insert(@stats_table, {:average_completion_time, 0})
    :ok
  end

  @spec increment_stat(atom()) :: boolean()
  defp increment_stat(key) do
    :ets.update_counter(@stats_table, key, 1)
    true
  rescue
    ArgumentError ->
      :ets.insert(@stats_table, {key, 1})
      true
  end

  @spec decrement_stat(atom()) :: boolean()
  defp decrement_stat(key) do
    :ets.update_counter(@stats_table, key, -1)
    true
  rescue
    ArgumentError ->
      :ets.insert(@stats_table, {key, 0})
      true
  end

  @spec set_stat(atom(), any()) :: boolean()
  defp set_stat(key, value) do
    :ets.insert(@stats_table, {key, value})
  end

  @spec get_stat(atom(), any()) :: any()
  defp get_stat(key, default) do
    case :ets.lookup(@stats_table, key) do
      [{^key, value}] -> value
      [] -> default
    end
  end

  @spec get_session_summary(pid()) :: {:ok, map()} | {:error, any()}
  defp get_session_summary(pid) do
    if Process.alive?(pid) do
      try do
        state = GenServer.call(pid, :get_state, 1000)

        summary = %{
          entity: state.entity,
          status: state.status,
          started_at: state.started_at,
          updated_at: state.updated_at,
          osint_results_count: map_size(state.osint_results),
          academy_cases_count: length(state.academy_cases),
          evidence_chain_length: length(state.evidence_chain)
        }

        {:ok, summary}
      catch
        :exit, reason ->
          {:error, reason}
      end
    else
      {:error, :process_dead}
    end
  end

  @spec analyze_active_sessions([tuple()]) :: {map(), map()}
  defp analyze_active_sessions(sessions) do
    {status_counts, entity_type_counts} =
      Enum.reduce(sessions, {%{}, %{}}, fn {_id, pid, _meta}, {status_acc, entity_acc} ->
        case get_session_summary(pid) do
          {:ok, summary} ->
            status = summary.status
            entity_type = summary.entity.type

            new_status_acc = Map.update(status_acc, status, 1, &(&1 + 1))
            new_entity_acc = Map.update(entity_acc, entity_type, 1, &(&1 + 1))

            {new_status_acc, new_entity_acc}

          {:error, _reason} ->
            {status_acc, entity_acc}
        end
      end)

    {status_counts, entity_type_counts}
  end

  @spec calculate_success_rate(integer(), integer()) :: float()
  defp calculate_success_rate(total_sessions, _active_sessions) when total_sessions > 0 do
    completed_sessions = get_stat(:completed_sessions, 0)
    failed_sessions = get_stat(:failed_sessions, 0)

    if (completed_sessions + failed_sessions) > 0 do
      (completed_sessions / (completed_sessions + failed_sessions)) * 100.0
    else
      0.0
    end
  end

  defp calculate_success_rate(_total, _active), do: 0.0

  @spec responsive?(pid()) :: boolean()
  defp responsive?(pid) do
    try do
      GenServer.call(pid, :get_state, 1000)
      true
    catch
      :exit, _reason ->
        false
    end
  end

  @spec schedule_health_check() :: reference()
  defp schedule_health_check do
    # Health check every 30 seconds
    Process.send_after(self(), :health_check, 30_000)
  end
end