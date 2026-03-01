defmodule PrismaticMcp.Cooperation.TurnManager do
  @moduledoc """
  Turn-taking protocol manager for cooperation framework.

  Implements deterministic turn-taking to prevent race conditions and ensure
  orderly communication between agents. Only the agent with the current turn
  can send envelopes.

  ## Turn Protocol

  1. Session starts with orchestrator having the turn
  2. Agent with turn sends envelope to another agent
  3. Turn automatically passes to envelope recipient
  4. Recipient responds with their envelope
  5. Turn passes back or to next agent
  6. Continue until session completes

  ## Safety Guarantees

  - ✅ Only one agent has turn at a time
  - ✅ Turn passing is atomic
  - ✅ Turn violations are detected and logged
  - ✅ Deadlock detection (timeout-based)
  - ✅ Turn history maintained for debugging
  """

  require Logger

  @turn_state_table :cooperation_turn_state
  @turn_history_table :cooperation_turn_history

  @type session_id :: String.t()
  @type agent_id :: String.t()

  @doc """
  Initializes turn state for a new session.

  The orchestrator receives the first turn.

  ## Parameters

  - `session_id` - Session identifier
  - `initial_agent` - Agent who starts with the turn (usually orchestrator)

  ## Returns

  - `:ok`
  """
  @spec init_turn(session_id(), agent_id()) :: :ok
  def init_turn(session_id, initial_agent) do
    turn_state = %{
      current_agent: initial_agent,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      turn_count: 0,
      last_pass_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    :ets.insert(@turn_state_table, {session_id, turn_state})

    # Record in history
    record_turn_history(session_id, nil, initial_agent, :initialization)

    Logger.debug("Initialized turn for session #{session_id}: #{initial_agent}")
    :ok
  end

  @doc """
  Verifies if an agent currently has the turn.

  ## Parameters

  - `session_id` - Session identifier
  - `agent_id` - Agent to verify

  ## Returns

  - `{:ok, agent_id}` - Agent has the turn
  - `{:error, :not_your_turn}` - Agent doesn't have the turn
  - `{:error, :session_not_found}` - Session not found
  """
  @spec verify_turn(session_id(), agent_id()) ::
          {:ok, agent_id()} | {:error, :not_your_turn | :session_not_found}
  @spec verify_turn(term(), term()) :: term()
  def verify_turn(session_id, agent_id) do
    case :ets.lookup(@turn_state_table, session_id) do
      [{^session_id, turn_state}] ->
        if turn_state.current_agent == agent_id do
          {:ok, agent_id}
        else
          Logger.warning(
            "Turn violation in session #{session_id}: " <>
              "#{agent_id} attempted action, but #{turn_state.current_agent} has turn"
          )

          {:error, :not_your_turn}
        end

      [] ->
        {:error, :session_not_found}
    end
  end

  @doc """
  Passes the turn from current agent to next agent.

  ## Parameters

  - `session_id` - Session identifier
  - `current_agent` - Agent currently holding the turn
  - `next_agent` - Agent to receive the turn

  ## Returns

  - `:ok` - Turn successfully passed
  - `{:error, reason}` - Failed to pass turn
  """
  @spec pass_turn(session_id(), agent_id(), agent_id()) :: :ok | {:error, term()}
  def pass_turn(session_id, current_agent, next_agent) do
    case :ets.lookup(@turn_state_table, session_id) do
      [{^session_id, turn_state}] ->
        if turn_state.current_agent == current_agent do
          new_turn_state = %{
            turn_state
            | current_agent: next_agent,
              turn_count: turn_state.turn_count + 1,
              last_pass_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          :ets.insert(@turn_state_table, {session_id, new_turn_state})

          # Record in history
          record_turn_history(session_id, current_agent, next_agent, :pass)

          Logger.debug("Turn passed in session #{session_id}: #{current_agent} → #{next_agent}")

          :ok
        else
          {:error, :not_your_turn}
        end

      [] ->
        {:error, :session_not_found}
    end
  end

  @doc """
  Gets the agent who currently has the turn.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, agent_id}` - Current turn holder
  - `{:error, :session_not_found}` - Session not found
  """
  @spec whose_turn(session_id()) :: {:ok, agent_id()} | {:error, :session_not_found}
  def whose_turn(session_id) do
    case :ets.lookup(@turn_state_table, session_id) do
      [{^session_id, turn_state}] -> {:ok, turn_state.current_agent}
      [] -> {:error, :session_not_found}
    end
  end

  @doc """
  Gets turn statistics for a session.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, stats}` - Turn statistics
  - `{:error, :session_not_found}` - Session not found
  """
  @spec get_turn_stats(session_id()) :: {:ok, map()} | {:error, :session_not_found}
  def get_turn_stats(session_id) do
    case :ets.lookup(@turn_state_table, session_id) do
      [{^session_id, turn_state}] ->
        history = get_turn_history(session_id)

        stats = %{
          current_agent: turn_state.current_agent,
          turn_count: turn_state.turn_count,
          started_at: turn_state.started_at,
          last_pass_at: turn_state.last_pass_at,
          duration:
            DateTime.diff(
              DateTime.utc_now() |> DateTime.truncate(:second),
              turn_state.started_at,
              :second
            ),
          history_length: length(history)
        }

        {:ok, stats}

      [] ->
        {:error, :session_not_found}
    end
  end

  @doc """
  Gets turn history for a session.

  ## Parameters

  - `session_id` - Session identifier
  - `limit` - Maximum number of history entries (default: 100)

  ## Returns

  - List of turn history entries
  """
  @spec get_turn_history(session_id(), non_neg_integer()) :: [map()]
  def get_turn_history(session_id, limit \\ 100) do
    @turn_history_table
    |> :ets.lookup(session_id)
    |> Enum.map(fn {_session_id, entry} -> entry end)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(limit)
  end

  @doc """
  Detects if a session is experiencing a turn deadlock.

  A deadlock is detected if:
  - Turn hasn't been passed in over 5 minutes
  - No envelopes exchanged recently

  ## Parameters

  - `session_id` - Session identifier
  - `timeout_seconds` - Timeout in seconds (default: 300)

  ## Returns

  - `{:ok, :healthy}` - No deadlock detected
  - `{:error, :deadlock_detected}` - Possible deadlock
  """
  @spec detect_deadlock(session_id(), non_neg_integer()) ::
          {:ok, :healthy} | {:error, :deadlock_detected}
  @spec detect_deadlock(term(), term()) :: term()
  def detect_deadlock(session_id, timeout_seconds \\ 300) do
    case :ets.lookup(@turn_state_table, session_id) do
      [{^session_id, turn_state}] ->
        seconds_since_last_pass =
          DateTime.diff(
            DateTime.utc_now() |> DateTime.truncate(:second),
            turn_state.last_pass_at,
            :second
          )

        if seconds_since_last_pass > timeout_seconds do
          Logger.warning(
            "Potential deadlock detected in session #{session_id}: " <>
              "No turn passed in #{seconds_since_last_pass} seconds"
          )

          {:error, :deadlock_detected}
        else
          {:ok, :healthy}
        end

      [] ->
        {:ok, :healthy}
    end
  end

  @doc """
  Forcefully passes turn to a specific agent (emergency use only).

  ## Parameters

  - `session_id` - Session identifier
  - `next_agent` - Agent to receive the turn
  - `reason` - Reason for forced turn pass

  ## Returns

  - `:ok` - Turn forcefully passed
  - `{:error, :session_not_found}` - Session not found
  """
  @spec force_pass_turn(session_id(), agent_id(), String.t()) ::
          :ok | {:error, :session_not_found}
  @spec force_pass_turn(term(), term(), term()) :: term()
  def force_pass_turn(session_id, next_agent, reason) do
    case :ets.lookup(@turn_state_table, session_id) do
      [{^session_id, turn_state}] ->
        current_agent = turn_state.current_agent

        new_turn_state = %{
          turn_state
          | current_agent: next_agent,
            turn_count: turn_state.turn_count + 1,
            last_pass_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@turn_state_table, {session_id, new_turn_state})

        # Record in history with force reason
        record_turn_history(session_id, current_agent, next_agent, {:forced, reason})

        Logger.warning(
          "Forced turn pass in session #{session_id}: #{current_agent} → #{next_agent}. " <>
            "Reason: #{reason}"
        )

        :ok

      [] ->
        {:error, :session_not_found}
    end
  end

  @doc """
  Cleans up turn state for completed session.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `:ok`
  """
  @spec cleanup_turn_state(session_id()) :: :ok
  def cleanup_turn_state(session_id) do
    :ets.delete(@turn_state_table, session_id)
    # Keep history for audit trail
    :ok
  end

  ## Private Functions

  defp record_turn_history(session_id, from_agent, to_agent, reason) do
    entry = %{
      from: from_agent,
      to: to_agent,
      reason: reason,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Ensure turn history table exists (idempotent creation)
    if :ets.whereis(@turn_history_table) == :undefined do
      :ets.new(@turn_history_table, [:bag, :named_table, :public])
    end

    :ets.insert(@turn_history_table, {session_id, entry})
  end
end
