defmodule PrismaticAgents.StateMachine do
  @moduledoc """
  Agent lifecycle state machine with transition validation and persistence.

  Provides robust state management for agent processes with:
  - Explicit state definitions (idle, initializing, running, paused, completed, failed)
  - Validated state transitions (invalid transitions rejected)
  - ETS-based state persistence with recovery support
  - Telemetry events for state changes
  - State history tracking for debugging

  ## States

  - `:idle` - Agent is registered but not executing tasks
  - `:initializing` - Agent is starting up and configuring
  - `:running` - Agent is actively executing a task
  - `:paused` - Agent execution is temporarily suspended
  - `:completed` - Agent has finished all work successfully
  - `:failed` - Agent encountered an error and cannot continue

  ## Valid Transitions

  ```
  idle          -> [initializing]
  initializing  -> [running, failed]
  running       -> [paused, completed, failed]
  paused        -> [running, failed]
  completed     -> [idle]
  failed        -> [idle]
  ```

  ## Usage

      # Transition agent state
      {:ok, :running} = StateMachine.transition("agent-1", :initializing, :running)

      # Get current state
      {:ok, :running} = StateMachine.get_state("agent-1")

      # Check if transition is valid
      true = StateMachine.valid_transition?(:running, :paused)

      # Get state history
      {:ok, history} = StateMachine.get_state_history("agent-1")

  ## Telemetry Events

  - `[:prismatic_agents, :state_machine, :transition]` - State transition occurred
  - `[:prismatic_agents, :state_machine, :invalid_transition]` - Invalid transition attempted
  - `[:prismatic_agents, :state_machine, :recovered]` - State recovered from persistence

  ## Related Modules

  - `PrismaticAgents.Registry` - Agent registration and metadata
  - `PrismaticAgents.Runtime.Agent` - Agent GenServer implementation
  - `PrismaticAgents.Telemetry` - Telemetry integration
  """

  require Logger

  @type state :: :idle | :initializing | :running | :paused | :completed | :failed
  @type agent_id :: String.t() | atom()
  @type transition_result :: {:ok, state()} | {:error, {:invalid_transition, state(), state()}}
  @type state_record :: %{
          agent_id: agent_id(),
          current_state: state(),
          previous_state: state() | nil,
          updated_at: DateTime.t(),
          history: [state_history_entry()]
        }
  @type state_history_entry :: %{
          from_state: state() | nil,
          to_state: state(),
          timestamp: DateTime.t(),
          reason: String.t() | nil
        }

  @states_table :agent_states
  @history_limit 100

  @valid_transitions %{
    idle: [:initializing],
    initializing: [:running, :failed],
    running: [:paused, :completed, :failed],
    paused: [:running, :failed],
    completed: [:idle],
    failed: [:idle]
  }

  @all_states [:idle, :initializing, :running, :paused, :completed, :failed]

  ## Public API

  @doc """
  Returns all valid agent states.

  ## Examples

      iex> StateMachine.all_states()
      [:idle, :initializing, :running, :paused, :completed, :failed]
  """
  @spec all_states() :: [state()]
  def all_states, do: @all_states

  @doc """
  Returns the valid transitions map.

  ## Examples

      iex> transitions = StateMachine.valid_transitions_map()
      iex> Map.get(transitions, :running)
      [:paused, :completed, :failed]
  """
  @spec valid_transitions_map() :: %{state() => [state()]}
  def valid_transitions_map, do: @valid_transitions

  @doc """
  Checks if a state transition is valid.

  ## Parameters

  - `from_state` - Current state
  - `to_state` - Target state

  ## Examples

      iex> StateMachine.valid_transition?(:idle, :initializing)
      true

      iex> StateMachine.valid_transition?(:idle, :running)
      false

      iex> StateMachine.valid_transition?(:running, :paused)
      true
  """
  @spec valid_transition?(state(), state()) :: boolean()
  def valid_transition?(from_state, to_state) do
    to_state in Map.get(@valid_transitions, from_state, [])
  end

  @doc """
  Returns the list of valid next states from the given state.

  ## Examples

      iex> StateMachine.next_valid_states(:running)
      [:paused, :completed, :failed]

      iex> StateMachine.next_valid_states(:completed)
      [:idle]
  """
  @spec next_valid_states(state()) :: [state()]
  def next_valid_states(state) do
    Map.get(@valid_transitions, state, [])
  end

  @doc """
  Transitions an agent from one state to another.

  Validates the transition, persists the new state, and emits telemetry.

  ## Parameters

  - `agent_id` - Agent identifier
  - `from_state` - Expected current state
  - `to_state` - Target state
  - `opts` - Optional keyword list:
    - `:reason` - Reason for the transition (for history tracking)

  ## Returns

  - `{:ok, to_state}` - Transition succeeded
  - `{:error, {:invalid_transition, from_state, to_state}}` - Invalid transition
  - `{:error, {:state_mismatch, actual_state, expected_state}}` - Current state doesn't match

  ## Examples

      iex> StateMachine.initialize_state("agent-1")
      iex> StateMachine.transition("agent-1", :idle, :initializing)
      {:ok, :initializing}

      iex> StateMachine.transition("agent-1", :idle, :running)
      {:error, {:invalid_transition, :idle, :running}}
  """
  @spec transition(agent_id(), state(), state(), keyword()) :: transition_result() | {:error, term()}
  def transition(agent_id, from_state, to_state, opts \\ []) do
    ensure_states_table()
    normalized_id = normalize_agent_id(agent_id)
    reason = Keyword.get(opts, :reason)

    # Verify current state matches expected
    case get_state(normalized_id) do
      {:ok, ^from_state} ->
        execute_transition(normalized_id, from_state, to_state, reason)

      {:ok, actual_state} ->
        Logger.warning(
          "State mismatch for agent #{normalized_id}: expected #{from_state}, actual #{actual_state}"
        )

        emit_invalid_transition_telemetry(normalized_id, from_state, to_state, :state_mismatch)
        {:error, {:state_mismatch, actual_state, from_state}}

      {:error, :not_found} ->
        # Agent not initialized, initialize and transition
        initialize_state(normalized_id)
        execute_transition(normalized_id, :idle, to_state, reason)
    end
  end

  @doc """
  Forces a state transition without validation.

  Use with caution - bypasses transition validation rules.
  Useful for state recovery and administrative overrides.

  ## Parameters

  - `agent_id` - Agent identifier
  - `to_state` - Target state
  - `opts` - Optional keyword list:
    - `:reason` - Reason for the forced transition

  ## Examples

      iex> StateMachine.force_transition("agent-1", :failed, reason: "Manual recovery")
      {:ok, :failed}
  """
  @spec force_transition(agent_id(), state(), keyword()) :: {:ok, state()}
  def force_transition(agent_id, to_state, opts \\ []) do
    ensure_states_table()
    normalized_id = normalize_agent_id(agent_id)
    reason = Keyword.get(opts, :reason, "forced")

    current_state =
      case get_state(normalized_id) do
        {:ok, state} -> state
        {:error, :not_found} -> nil
      end

    persist_state(normalized_id, current_state, to_state, reason)
    emit_transition_telemetry(normalized_id, current_state, to_state, forced: true)

    Logger.info("Forced state transition for #{normalized_id}: #{current_state} -> #{to_state}")

    {:ok, to_state}
  end

  @doc """
  Gets the current state of an agent.

  ## Examples

      iex> StateMachine.get_state("agent-1")
      {:ok, :running}

      iex> StateMachine.get_state("nonexistent")
      {:error, :not_found}
  """
  @spec get_state(agent_id()) :: {:ok, state()} | {:error, :not_found}
  def get_state(agent_id) do
    ensure_states_table()
    normalized_id = normalize_agent_id(agent_id)

    case :ets.lookup(@states_table, normalized_id) do
      [{^normalized_id, record}] ->
        {:ok, record.current_state}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Gets the full state record for an agent.

  Includes current state, previous state, timestamps, and history.

  ## Examples

      iex> {:ok, record} = StateMachine.get_state_record("agent-1")
      iex> record.current_state
      :running
  """
  @spec get_state_record(agent_id()) :: {:ok, state_record()} | {:error, :not_found}
  def get_state_record(agent_id) do
    ensure_states_table()
    normalized_id = normalize_agent_id(agent_id)

    case :ets.lookup(@states_table, normalized_id) do
      [{^normalized_id, record}] ->
        {:ok, record}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Gets the state history for an agent.

  Returns a list of state transitions, most recent first.

  ## Examples

      iex> {:ok, history} = StateMachine.get_state_history("agent-1")
      iex> Enum.map(history, & &1.to_state)
      [:running, :initializing, :idle]
  """
  @spec get_state_history(agent_id()) :: {:ok, [state_history_entry()]} | {:error, :not_found}
  def get_state_history(agent_id) do
    ensure_states_table()
    normalized_id = normalize_agent_id(agent_id)

    case :ets.lookup(@states_table, normalized_id) do
      [{^normalized_id, record}] ->
        {:ok, record.history}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Initializes state tracking for a new agent.

  Sets the initial state to `:idle`.

  ## Examples

      iex> StateMachine.initialize_state("new-agent")
      {:ok, :idle}
  """
  @spec initialize_state(agent_id()) :: {:ok, :idle}
  def initialize_state(agent_id) do
    ensure_states_table()
    normalized_id = normalize_agent_id(agent_id)

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    record = %{
      agent_id: normalized_id,
      current_state: :idle,
      previous_state: nil,
      updated_at: now,
      history: [
        %{
          from_state: nil,
          to_state: :idle,
          timestamp: now,
          reason: "initialized"
        }
      ]
    }

    :ets.insert(@states_table, {normalized_id, record})

    emit_transition_telemetry(normalized_id, nil, :idle, initialized: true)

    Logger.debug("Initialized state for agent #{normalized_id}")

    {:ok, :idle}
  end

  @doc """
  Removes state tracking for an agent.

  ## Examples

      iex> StateMachine.remove_state("agent-1")
      :ok
  """
  @spec remove_state(agent_id()) :: :ok
  def remove_state(agent_id) do
    ensure_states_table()
    normalized_id = normalize_agent_id(agent_id)

    :ets.delete(@states_table, normalized_id)

    Logger.debug("Removed state tracking for agent #{normalized_id}")

    :ok
  end

  @doc """
  Recovers agent state from persistence on process restart.

  If state exists in ETS, returns it. Otherwise initializes to `:idle`.
  Emits telemetry event for recovery tracking.

  ## Examples

      iex> StateMachine.recover_state("agent-1")
      {:ok, :running, :recovered}

      iex> StateMachine.recover_state("new-agent")
      {:ok, :idle, :initialized}
  """
  @spec recover_state(agent_id()) :: {:ok, state(), :recovered | :initialized}
  def recover_state(agent_id) do
    ensure_states_table()
    normalized_id = normalize_agent_id(agent_id)

    case get_state(normalized_id) do
      {:ok, state} ->
        emit_recovery_telemetry(normalized_id, state)
        Logger.info("Recovered state for agent #{normalized_id}: #{state}")
        {:ok, state, :recovered}

      {:error, :not_found} ->
        {:ok, :idle} = initialize_state(normalized_id)
        {:ok, :idle, :initialized}
    end
  end

  @doc """
  Lists all tracked agent states.

  ## Options

  - `:state` - Filter by state (atom or list of atoms)
  - `:limit` - Maximum number of results

  ## Examples

      iex> StateMachine.list_states()
      [{:ok, %{agent_id: "agent-1", current_state: :running, ...}}]

      iex> StateMachine.list_states(state: :running)
      [{:ok, %{agent_id: "agent-1", current_state: :running, ...}}]
  """
  @spec list_states(keyword()) :: [state_record()]
  def list_states(opts \\ []) do
    ensure_states_table()

    state_filter = Keyword.get(opts, :state)
    limit = Keyword.get(opts, :limit)

    records =
      :ets.tab2list(@states_table)
      |> Enum.map(fn {_id, record} -> record end)
      |> filter_by_state(state_filter)
      |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})

    if limit do
      Enum.take(records, limit)
    else
      records
    end
  end

  @doc """
  Gets statistics about agent states.

  ## Examples

      iex> StateMachine.get_statistics()
      %{
        total: 10,
        by_state: %{idle: 3, running: 5, paused: 2},
        transition_count: 45
      }
  """
  @spec get_statistics() :: map()
  def get_statistics do
    ensure_states_table()

    records =
      :ets.tab2list(@states_table)
      |> Enum.map(fn {_id, record} -> record end)

    by_state =
      Enum.reduce(records, %{}, fn record, acc ->
        Map.update(acc, record.current_state, 1, &(&1 + 1))
      end)

    total_transitions =
      Enum.reduce(records, 0, fn record, acc ->
        acc + length(record.history)
      end)

    %{
      total: length(records),
      by_state: by_state,
      transition_count: total_transitions,
      states: @all_states
    }
  end

  ## Private Functions

  defp execute_transition(agent_id, from_state, to_state, reason) do
    if valid_transition?(from_state, to_state) do
      persist_state(agent_id, from_state, to_state, reason)
      emit_transition_telemetry(agent_id, from_state, to_state, [])

      # Also update Registry metadata for compatibility
      update_registry_status(agent_id, to_state)

      Logger.info("State transition for #{agent_id}: #{from_state} -> #{to_state}")

      {:ok, to_state}
    else
      emit_invalid_transition_telemetry(agent_id, from_state, to_state, :invalid_transition)

      Logger.warning(
        "Invalid state transition attempted for #{agent_id}: #{from_state} -> #{to_state}"
      )

      {:error, {:invalid_transition, from_state, to_state}}
    end
  end

  defp persist_state(agent_id, from_state, to_state, reason) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    history_entry = %{
      from_state: from_state,
      to_state: to_state,
      timestamp: now,
      reason: reason
    }

    existing_history =
      case :ets.lookup(@states_table, agent_id) do
        [{^agent_id, record}] -> record.history
        [] -> []
      end

    # Limit history size
    new_history = Enum.take([history_entry | existing_history], @history_limit)

    record = %{
      agent_id: agent_id,
      current_state: to_state,
      previous_state: from_state,
      updated_at: now,
      history: new_history
    }

    :ets.insert(@states_table, {agent_id, record})
  end

  defp update_registry_status(agent_id, state) do
    # Map state machine states to Registry status values
    registry_status =
      case state do
        :idle -> :idle
        :initializing -> :idle
        :running -> :busy
        :paused -> :idle
        :completed -> :idle
        :failed -> :error
      end

    PrismaticAgents.Registry.update_metadata(agent_id, %{status: registry_status})
  end

  defp emit_transition_telemetry(agent_id, from_state, to_state, opts) do
    :telemetry.execute(
      [:prismatic_agents, :state_machine, :transition],
      %{count: 1, timestamp: System.system_time()},
      %{
        agent_id: agent_id,
        from_state: from_state,
        to_state: to_state,
        forced: Keyword.get(opts, :forced, false),
        initialized: Keyword.get(opts, :initialized, false)
      }
    )
  end

  defp emit_invalid_transition_telemetry(agent_id, from_state, to_state, reason) do
    :telemetry.execute(
      [:prismatic_agents, :state_machine, :invalid_transition],
      %{count: 1, timestamp: System.system_time()},
      %{
        agent_id: agent_id,
        from_state: from_state,
        to_state: to_state,
        reason: reason
      }
    )
  end

  defp emit_recovery_telemetry(agent_id, state) do
    :telemetry.execute(
      [:prismatic_agents, :state_machine, :recovered],
      %{count: 1, timestamp: System.system_time()},
      %{
        agent_id: agent_id,
        recovered_state: state
      }
    )
  end

  defp ensure_states_table do
    case :ets.whereis(@states_table) do
      :undefined ->
        :ets.new(@states_table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

      _ref ->
        :ok
    end
  end

  defp normalize_agent_id(agent_id) when is_atom(agent_id) do
    Atom.to_string(agent_id)
  end

  defp normalize_agent_id(agent_id) when is_binary(agent_id) do
    agent_id
  end

  defp normalize_agent_id(agent_id) do
    inspect(agent_id)
  end

  defp filter_by_state(records, nil), do: records

  defp filter_by_state(records, states) when is_list(states) do
    Enum.filter(records, &(&1.current_state in states))
  end

  defp filter_by_state(records, state) when is_atom(state) do
    Enum.filter(records, &(&1.current_state == state))
  end
end
